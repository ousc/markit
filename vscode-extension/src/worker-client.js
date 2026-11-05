'use strict';

const { spawn } = require('node:child_process');
const { createServer } = require('node:net');
const { randomBytes } = require('node:crypto');
const { EventEmitter } = require('node:events');
const { StringDecoder } = require('node:string_decoder');
const { LIMITS, ProtocolError, FrameDecoder, encodeFrame } = require('./worker-protocol');

const CONTROL = new Set(['cancel', 'shutdown']);
const METHODS_RENDER = new Set(['document/flush', 'resync']);
const IDENTITY = ['workspaceId', 'sessionId', 'documentId', 'uri'];
const MAX_TRANSACTION_BYTES = LIMITS.pendingBytes * 2;

function failure(code, message, extra = {}) { return Object.assign(new Error(message), { code, ...extra }); }
function integer(value, minimum = 0) { return Number.isSafeInteger(value) && value >= minimum; }
function requiredString(value) { return typeof value === 'string' && value.length > 0; }
function childEnvironment(overrides) {
  const environment = { ...process.env };
  for (const [key, value] of Object.entries(overrides)) {
    if (process.platform === 'win32') {
      for (const existing of Object.keys(environment)) if (existing.toLowerCase() === key.toLowerCase()) delete environment[existing];
    }
    environment[key] = value;
  }
  return environment;
}

// Transport only: Host owns document/source queues and received render chains.
// Media owns applied DOM revisions. Neither authority is replicated here.
class WorkerClient extends EventEmitter {
  constructor({ executable, environment = {}, cwd, startupTimeoutMs = 120000 }) {
    super();
    this.options = { executable, environment: { ...environment }, cwd, startupTimeoutMs };
    this.nextId = 0;
    this.pending = new Map();
    this.normalCount = 0; this.normalBytes = 0; this.controlCount = 0;
    this.outbound = []; this.waitingDrain = false;
    this.disposed = false;
  }

  start() {
    if (this.disposed) return Promise.reject(failure('E_DISPOSED', 'The worker client is closed.', { notSent: true }));
    if (this.connection?.closed || this.connection?.failed || this.connection?.shutdownAcknowledged) return Promise.reject(failure('E_DISCONNECTED', 'The worker connection is closed.', { notSent: true }));
    if (!this.starting) this.starting = this.startProcess();
    return this.starting;
  }

  async startProcess() {
    const connection = { epoch: '', ended: false, closed: false, ready: false, transaction: null,
      server: createServer(), candidates: new Set(), token: randomBytes(32).toString('hex') };
    this.connection = connection;
    connection.closedPromise = new Promise(resolve => { connection.resolveClose = resolve; });
    const connected = new Promise((resolve, reject) => {
      connection.resolveStartup = resolve; connection.rejectStartup = reject;
    });
    connection.server.on('connection', socket => this.acceptSocket(connection, socket));
    connection.server.on('error', error => this.terminate(connection, error));
    connection.startupTimer = setTimeout(() => this.terminate(connection,
      failure('E_TIMEOUT', 'Timed out waiting for the Markit worker connection.')), this.options.startupTimeoutMs);
    try {
      connection.server.listen(0, '127.0.0.1', () => {
        if (connection.closed || connection.failed) { connection.server.close(); return; }
        try {
          const port = connection.server.address().port;
          const child = spawn(this.options.executable, ['worker', '--client', String(port)], {
            cwd: this.options.cwd,
            env: childEnvironment({ ...this.options.environment, MARKIT_WORKER_TOKEN: connection.token }),
            shell: false, windowsHide: true, stdio: ['ignore', 'pipe', 'pipe']
          });
          connection.child = child;
          child.once('error', error => this.terminate(connection, error));
          child.once('close', (code, signal) => this.closed(connection, code, signal));
          for (const [name, stream] of [['stdout', child.stdout], ['stderr', child.stderr]]) {
            const decoder = new StringDecoder('utf8');
            stream.on('error', error => this.emit('log', `Worker ${name} failed: ${error.message}\n`));
            stream.on('data', chunk => { const text = decoder.write(chunk); if (text) this.emit('log', text); });
            stream.once('end', () => { const text = decoder.end(); if (text) this.emit('log', text); });
          }
        } catch (error) { this.terminate(connection, error); }
      });
      await connected;
      if (this.disposed || connection.failed || connection.closed) throw connection.failed || failure('E_DISPOSED', 'The worker client is closed.');
      const response = await this.enqueue('initialize', {}, true).completion;
      if (response.code !== 'OK' || !requiredString(response.workerEpoch)) throw new ProtocolError('Worker initialization failed.');
      if (this.disposed) throw failure('E_DISPOSED', 'The worker client is closed.');
      connection.ready = true;
      return response;
    } catch (error) { this.terminate(connection, error); throw error; }
  }

  acceptSocket(connection, socket) {
    if (connection.closed || connection.failed || connection.socket) { socket.destroy(); return; }
    connection.candidates.add(socket);
    socket.setNoDelay(true);
    const decoder = new FrameDecoder(message => {
      if (connection.socket !== socket) {
        if (message.protocolVersion !== 1 || message.type !== 'worker-connect' || message.token !== connection.token) {
          throw new ProtocolError('Worker connection authentication failed.');
        }
        connection.socket = socket; connection.decoder = decoder;
        connection.candidates.delete(socket);
        connection.server.close();
        for (const candidate of connection.candidates) candidate.destroy();
        connection.candidates.clear();
        clearTimeout(connection.startupTimer);
        connection.token = undefined;
        connection.resolveStartup();
        return;
      }
      this.receive(connection, message);
    });
    socket.on('data', chunk => {
      if (connection.closed || connection.failed) return;
      try { decoder.accept(chunk); }
      catch (error) { if (connection.socket === socket) this.terminate(connection, error); else socket.destroy(); }
    });
    socket.on('error', error => { if (connection.socket === socket) this.terminate(connection, error); else socket.destroy(); });
    socket.once('end', () => {
      if (connection.socket !== socket) return;
      connection.ended = true;
      try { decoder.finish(); } catch (error) { this.terminate(connection, error); return; }
      if (!this.disposed && !connection.shutdownAcknowledged) this.terminate(connection, failure('E_DISCONNECTED', 'Markit worker connection ended.'));
    });
    socket.once('close', () => {
      connection.candidates.delete(socket);
      if (connection.socket === socket && !connection.closed && !connection.failed && !this.disposed && !connection.shutdownAcknowledged) {
        this.terminate(connection, failure('E_DISCONNECTED', 'Markit worker connection closed.'));
      }
    });
  }

  closeTransport(connection) {
    clearTimeout(connection.startupTimer);
    if (connection.server.listening) connection.server.close();
    for (const candidate of connection.candidates) candidate.destroy();
    connection.candidates.clear();
    connection.socket?.destroy();
  }

  request(method, fields = {}) { return this.enqueue(method, fields, false); }

  enqueue(method, fields, internal) {
    const id = `client-${++this.nextId}`;
    let resolve, reject;
    const completion = new Promise((yes, no) => { resolve = yes; reject = no; });
    // Callers can cancel a ticket before awaiting it without an unhandled
    // rejection; the original promise still rejects for its actual consumer.
    completion.catch(() => {});
    const ticket = { id, completion };
    const connection = this.connection;
    try {
      if (!connection || connection.closed || connection.failed || connection.shutdownAcknowledged || (!internal && (!connection.ready || this.disposed))) {
        throw failure('E_NOT_STARTED', 'The worker is not connected.', { notSent: true });
      }
      if (!requiredString(method) || !fields || Array.isArray(fields) || typeof fields !== 'object' ||
          ['protocolVersion', 'workerEpoch', 'requestId', 'method'].some(key => Object.hasOwn(fields, key))) {
        throw failure('E_REQUEST', 'Invalid worker request fields.', { notSent: true });
      }
      const encoded = encodeFrame({ protocolVersion: 1, workerEpoch: connection.epoch, requestId: id, method, ...fields });
      const control = CONTROL.has(method);
      if (control ? this.controlCount >= 2 : this.normalCount >= LIMITS.pendingRequests || this.normalBytes + encoded.bodyBytes > LIMITS.pendingBytes) {
        throw failure('E_BACKPRESSURE', 'The worker request queue is full. Retry after an acknowledged request.', { notSent: true });
      }
      // Retain only identity/target facts, not open text or source-edit payloads.
      const identity = {};
      for (const key of [...IDENTITY, 'version']) if (Object.hasOwn(fields, key)) identity[key] = fields[key];
      const entry = { id, method, identity, bytes: encoded.bodyBytes, control, resolve, reject, sent: false, connection };
      this.pending.set(id, entry);
      if (control) this.controlCount++; else { this.normalCount++; this.normalBytes += entry.bytes; }
      if (control) this.outbound.unshift({ entry, buffer: encoded.bytes });
      else this.outbound.push({ entry, buffer: encoded.bytes });
      this.pump();
    } catch (error) { reject(Object.assign(error, { requestId: id, uncertain: false, notSent: true })); }
    return ticket;
  }

  pump() {
    const connection = this.connection;
    if (!connection || connection.closed || connection.failed || this.waitingDrain) return;
    while (this.outbound.length) {
      const { entry, buffer } = this.outbound.shift();
      if (!this.pending.has(entry.id)) continue;
      // write(false) accepted this entire buffer. Never enqueue it a second time.
      entry.sent = true;
      entry.timer = setTimeout(() => this.terminate(connection,
        failure('E_TIMEOUT', 'Timed out waiting for the Markit worker.', { requestId: entry.id })), this.options.startupTimeoutMs);
      entry.timer.unref?.();
      let writable;
      try { writable = connection.socket.write(buffer); }
      catch (error) { this.terminate(connection, error); return; }
      if (!writable) {
        this.waitingDrain = true;
        connection.socket.once('drain', () => {
          if (this.connection !== connection) return;
          this.waitingDrain = false; this.pump();
        });
        return;
      }
    }
  }

  receive(connection, message) {
    if (message.protocolVersion !== 1 || !requiredString(message.workerEpoch) || !requiredString(message.requestId)) {
      throw new ProtocolError('Invalid worker message identity.');
    }
    const entry = this.pending.get(message.requestId);
    if (!entry || entry.connection !== connection) throw new ProtocolError('Worker replied to an unknown request.');
    if (!connection.epoch) {
      if (entry.method !== 'initialize' || message.type !== 'response') throw new ProtocolError('Worker omitted its initialization response.');
      connection.epoch = message.workerEpoch;
    } else if (message.workerEpoch !== connection.epoch) throw new ProtocolError('Worker epoch changed on a live connection.');
    if (message.type === 'transaction') { this.transaction(connection, entry, message); return; }
    if (message.type !== 'response' || !requiredString(message.code)) throw new ProtocolError('Invalid worker response.');
    for (const key of ['sourceVersion', 'parseVersion', 'contextVersion', 'renderVersion']) {
      if (Object.hasOwn(message, key) && !integer(message[key], key === 'renderVersion' ? -1 : 0)) throw new ProtocolError('Invalid worker response version field.');
    }
    if (connection.transaction?.begin.requestId === entry.id) throw new ProtocolError('Worker ended a request with an incomplete transaction.');
    if (message.code === 'QUEUED') return;
    if (entry.method === 'shutdown' && message.code === 'OK') connection.shutdownAcknowledged = true;
    this.release(entry);
    // Native terminal errors resolve with their real version facts. Only local
    // admission/transport errors reject; Host alone decides source retries.
    entry.resolve(message);
  }

  transaction(connection, entry, message) {
    if (!METHODS_RENDER.has(entry.method) || !requiredString(message.transactionId) ||
        IDENTITY.some(key => !requiredString(message[key]) || (entry.identity[key] !== undefined && entry.identity[key] !== message[key]))) {
      throw new ProtocolError('Worker transaction identity does not match its request.');
    }
    if (message.phase === 'begin') {
      if (connection.transaction) throw new ProtocolError('Worker interleaved incomplete transactions.');
      if (!['sourceVersion', 'parseVersion', 'contextVersion', 'renderEpoch', 'targetRenderRevision', 'targetVersion'].every(key => integer(message[key])) ||
          !integer(message.baseRenderRevision, -1) || !integer(message.baseVersion, -1) || message.sourceVersion !== message.parseVersion ||
          message.targetRenderRevision <= message.baseRenderRevision || message.targetVersion !== message.sourceVersion ||
          (entry.identity.version !== undefined && message.sourceVersion !== entry.identity.version)) {
        throw new ProtocolError('Invalid worker transaction version fields.');
      }
      connection.transaction = { begin: message, chunks: [], bytes: 0 };
      return;
    }
    const current = connection.transaction;
    if (!current || message.transactionId !== current.begin.transactionId || message.requestId !== current.begin.requestId ||
        IDENTITY.some(key => message[key] !== current.begin[key])) throw new ProtocolError('Worker transaction lost its begin frame.');
    if (message.phase === 'abort') { connection.transaction = null; return; }
    if (message.phase === 'patch') {
      if (message.chunkIndex !== current.chunks.length || typeof message.data !== 'string') throw new ProtocolError('Worker transaction chunks are out of order.');
      const bytes = Buffer.byteLength(message.data, 'utf8');
      if (bytes > LIMITS.chunkBytes || current.bytes + bytes > MAX_TRANSACTION_BYTES) throw new ProtocolError('Worker transaction exceeds the client staging limit.', 'E_TRANSACTION_LIMIT');
      current.chunks.push(message.data); current.bytes += bytes;
      return;
    }
    if (message.phase !== 'commit' || message.chunkCount !== current.chunks.length || !message.chunkCount) throw new ProtocolError('Worker transaction has an invalid commit.');
    let transaction;
    try { transaction = JSON.parse(current.chunks.join('')); } catch { throw new ProtocolError('Worker transaction JSON is invalid.'); }
    const begin = current.begin;
    if (!transaction || transaction.documentId !== begin.documentId || transaction.baseVersion !== begin.baseVersion ||
        transaction.targetVersion !== begin.targetVersion || transaction.coordinate !== 'logical-text-utf8' || !Array.isArray(transaction.operations)) {
      throw new ProtocolError('Worker transaction headers disagree.');
    }
    connection.transaction = null;
    // No current-document filter, render cursor or asynchronous paint wait here.
    // Host must observe every server commit before routing it to a panel.
    this.emit('transaction', { begin, transaction, commit: message });
  }

  release(entry) {
    if (!this.pending.delete(entry.id)) return;
    clearTimeout(entry.timer);
    if (entry.control) this.controlCount--; else { this.normalCount--; this.normalBytes -= entry.bytes; }
  }

  terminate(connection, reason) {
    if (connection.closed || connection.failed) return;
    connection.failed = reason;
    connection.rejectStartup(reason);
    this.closeTransport(connection);
    if (connection.child) connection.child.kill();
    else this.closed(connection, null, null);
  }

  closed(connection, code, signal) {
    if (connection.closed) return;
    connection.closed = true;
    let reason = connection.failed;
    this.closeTransport(connection);
    try { connection.decoder?.finish(); } catch (error) { reason ||= error; }
    if (connection.transaction) reason ||= new ProtocolError('Worker closed with an uncommitted transaction.');
    reason ||= failure('E_DISCONNECTED', `Markit worker closed (${signal || code}).`);
    connection.rejectStartup(reason);
    const pendingUncertain = [];
    for (const entry of [...this.pending.values()]) {
      if (entry.connection !== connection) continue;
      if (entry.sent) pendingUncertain.push(entry.id);
      this.release(entry);
      entry.reject(failure(reason.code || 'E_DISCONNECTED', reason.message,
        { requestId: entry.id, uncertain: entry.sent, notSent: !entry.sent }));
    }
    connection.transaction = null; this.outbound = []; this.waitingDrain = false;
    this.emit('disconnect', { epoch: connection.epoch, pendingUncertain, reason });
    connection.resolveClose();
  }

  dispose() {
    if (this.disposal) return this.disposal;
    this.disposed = true;
    this.disposal = (async () => {
      const connection = this.connection;
      if (!connection || connection.closed) return;
      const force = setTimeout(() => connection.child?.kill('SIGKILL'), 2000);
      force.unref?.();
      try {
        if (connection.ready && !connection.failed && !connection.shutdownAcknowledged) await this.enqueue('shutdown', {}, true).completion.catch(() => {});
        else if (!connection.shutdownAcknowledged) this.terminate(connection, failure('E_DISPOSED', 'The worker client is closed.'));
        await connection.closedPromise;
      } finally { clearTimeout(force); }
    })();
    return this.disposal;
  }
}

module.exports = { WorkerClient };
