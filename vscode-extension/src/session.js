'use strict';
const { EventEmitter } = require('node:events');
const { EditScheduler } = require('./edit-scheduler');
const { fileKey, workspaceRoots } = require('./projects');

const viewFields = ['workerEpoch', 'workspaceId', 'sessionId', 'documentId'];
const sameView = (a, b) => Boolean(a && b && a.generation === b.generation && viewFields.every(k => a[k] === b[k]));
const cancellation = code => ['E_CANCELLED', 'E_SUPERSEDED', 'E_NOT_PENDING'].includes(code);
function workerError(response) {
  const error = new Error(response.message || response.code || 'Worker request failed.');
  error.code = response.code; error.response = response; return error;
}
function accepted(response, codes = ['OK']) {
  if (!codes.includes(response.code)) throw workerError(response);
  return response;
}

class SessionHost extends EventEmitter {
  constructor({ roots, client, clientFactory, executable, environment, cwd, startupTimeoutMs, debounceMs = 24, postMessage = async () => false }) {
    super();
    this.roots = workspaceRoots(roots);
    this.client = client;
    this.clientFactory = clientFactory || (options => new (require('./worker-client').WorkerClient)(options));
    this.clientOptions = { executable, environment, cwd, startupTimeoutMs };
    this.postMessage = postMessage;
    this.documents = new Map(); this.projects = []; this.generation = 0; this.selection = 0;
    this.ready = false; this.visible = true; this.disposed = false;
    this.outgoing = Promise.resolve(); this.control = Promise.resolve();
    this.scheduler = new EditScheduler({ debounceMs, run: key => this.flush(key), onError: e => this.emit('failure', e) });
  }
  async start() {
    if (this.disposed) throw new Error('Preview session is closed.');
    if (!this.starting) this.starting = (async () => {
      const client = this.client || this.clientFactory(this.clientOptions);
      this.client = client;
      client.on('transaction', value => this.receive(value));
      client.on('log', text => this.emit('log', text));
      client.on('disconnect', details => { if (client === this.client) this.disconnect(details); });
      const initialized = await client.start();
      this.workerEpoch = initialized.workerEpoch;
      const opened = accepted(await this.call('workspace/open', { roots: this.roots }));
      this.workspaceId = opened.result.workspaceId; this.projects = opened.result.projects || [];
      return this.projects;
    })();
    return this.starting;
  }
  async call(method, fields) {
    const ticket = this.client.request(method, fields);
    return ticket.completion;
  }
  fields(record) {
    return { workspaceId: this.workspaceId, sessionId: record.sessionId, documentId: record.documentId, uri: record.uri };
  }
  view(record = this.active) {
    return record && { generation: this.generation, workerEpoch: this.workerEpoch, workspaceId: this.workspaceId,
      sessionId: record.sessionId, documentId: record.documentId };
  }
  async open(document, chooseProject) {
    await this.start();
    const uri = document.uri.fsPath, key = fileKey(uri);
    const existing = this.documents.get(key);
    if (existing) { await existing.pending; return existing; }
    // Capture once, synchronously with its editor version. Subsequent events queue behind open.
    const text = document.getText(), editorVersion = document.version;
    const record = { uri, key, document, editorVersion, queuedEditorVersion: editorVersion, length: text.length,
      versions: new Map(), sourceVersion: undefined, receivedRevision: -1, receivedEpoch: -1,
      applied: undefined, submitted: new Map(), needsResync: false, work: 0 };
    this.documents.set(key, record);
    record.pending = (async () => {
      let response = await this.call('document/open', { workspaceId: this.workspaceId, uri, version: 0, text });
      if (response.code === 'CHOICE') {
        if (!chooseProject) throw workerError(response);
        const projectId = await chooseProject(response.result.candidates);
        if (!projectId) { const e = new Error('Project selection cancelled.'); e.code = 'E_CANCELLED'; throw e; }
        response = await this.call('document/open', { workspaceId: this.workspaceId, uri, version: 0, text, projectId });
      }
      accepted(response);
      const result = response.result;
      record.sessionId = result.sessionId; record.documentId = result.documentId; record.projectId = result.projectId;
      record.language = result.language; record.hasSavedLanguage = result.hasSavedLanguage;
      record.sourceVersion = response.sourceVersion; record.parseVersion = response.parseVersion; record.contextVersion = response.contextVersion;
      record.versions.set(record.sourceVersion, editorVersion);
      return record;
    })().catch(error => { if (this.documents.get(key) === record) this.documents.delete(key); throw error; });
    return record.pending;
  }
  async show(document, chooseProject) {
    const selection = ++this.selection;
    const old = this.active;
    if (old) { this.active = undefined; this.generation++; void this.cancel(old).catch(e => this.emit('failure', e)); }
    const record = await this.open(document, chooseProject);
    if (this.disposed || (Number.isFinite(selection) && selection !== this.selection)) return undefined;
    this.active = record; this.generation++; record.applied = undefined; record.submitted.clear();
    record.work++; record.completed = undefined; this.status(true);
    record.needsResync = record.receivedRevision >= 0;
    this.emit('view', { view: this.view(), record });
    await this.sendInit();
    return record;
  }
  deactivateView() {
    const old = this.active;
    this.active = undefined; this.generation++; this.ready = false; this.scheduler.cancel();
    if (old) void this.cancel(old).catch(e => this.emit('failure', e));
  }
  async sendInit() {
    if (this.ready && this.active) await this.post({ type: 'init', view: this.view(), settings: this.settings || {} });
  }
  async setReady() {
    this.ready = true;
    await this.sendInit();
    if (this.active && this.visible) this.schedule(this.active);
  }
  setSettings(settings) { this.settings = settings; }
  post(message) {
    this.outgoing = this.outgoing.catch(() => {}).then(() => {
      if (message.view && !sameView(message.view, this.view())) return false;
      return this.postMessage(message);
    });
    return this.outgoing;
  }
  status(busy, error) {
    if (this.active && this.ready) void this.post({ type: 'status', view: this.view(), busy, ...(error ? { error: String(error.message || error) } : {}) });
    this.emit('status', { busy, error, record: this.active });
  }
  change(document, contentChanges) {
    const record = this.documents.get(fileKey(document.uri.fsPath));
    if (!record) return undefined;
    if (!contentChanges.length || document.version <= record.queuedEditorVersion) return record.pending;
    const editorVersion = document.version;
    const edits = contentChanges.map(c => ({ startUtf16: c.rangeOffset, endUtf16: c.rangeOffset + c.rangeLength, text: c.text }))
      .sort((a, b) => a.startUtf16 - b.startUtf16);
    for (let i = 0; i < edits.length; i++) {
      const e = edits[i];
      if (!Number.isSafeInteger(e.startUtf16) || !Number.isSafeInteger(e.endUtf16) || e.startUtf16 < 0 ||
          e.endUtf16 < e.startUtf16 || (i && edits[i - 1].endUtf16 > e.startUtf16)) throw new Error('Invalid editor change ranges.');
    }
    record.queuedEditorVersion = editorVersion; record.document = document;
    record.work++; if (record === this.active) this.status(true);
    const publishing = record.flushTicket?.completion;
    record.pending = record.pending.then(async () => {
      // Sending a change during a flush supersedes the native publication.
      // Let it establish the render base before sending queued editor deltas.
      if (publishing) await publishing.catch(() => {});
      if (record.desynchronized) throw record.desynchronized;
      if (edits.length > 256) throw new Error('Editor change exceeds one native batch; resynchronization required.');
      const base = record.sourceVersion;
      let response;
      for (let attempt = 0; ; attempt++) {
        try { response = await this.call('document/change', { ...this.fields(record), baseVersion: base, newVersion: base + 1, edits }); }
        catch (error) { if (error.code !== 'E_BACKPRESSURE' || attempt >= 15) throw error; }
        if (response?.code !== 'E_BACKPRESSURE' && response) break;
        if (attempt >= 15) throw workerError(response);
        await new Promise(resolve => setTimeout(resolve, 25));
      }
      accepted(response);
      if (response.sourceVersion !== base + 1) throw new Error('Worker change ACK did not advance its source version.');
      record.sourceVersion = response.sourceVersion; record.parseVersion = response.parseVersion; record.contextVersion = response.contextVersion;
      record.editorVersion = editorVersion;
      record.length += edits.reduce((n, e) => n + e.text.length - (e.endUtf16 - e.startUtf16), 0);
      record.versions.set(record.sourceVersion, editorVersion);
      while (record.versions.size > 128) record.versions.delete(record.versions.keys().next().value);
      this.emit('accepted', { record, response });
      this.schedule(record);
      return record;
    }).catch(error => {
      record.desynchronized = error;
      if (this.documents.get(record.key) === record) { this.status(false, error); this.emit('failure', error); }
      return record;
    });
    return record.pending;
  }
  schedule(record = this.active) {
    if (record && this.visible) this.scheduler.schedule(record.key);
  }
  async flush(key = this.active?.key, forceResync = false) {
    let record = this.documents.get(key);
    if (!record || this.disposed) return;
    await record.pending;
    if (record.desynchronized) record = await this.reopen(record);
    if (!record || !this.visible || !this.ready || record !== this.active) return;
    const resync = forceResync || record.needsResync;
    if (forceResync) record.work++;
    const work = record.work;
    this.status(true);
    const ticket = this.client.request(resync ? 'resync' : 'document/flush', { ...this.fields(record), version: record.sourceVersion,
      ...(resync ? { lastRenderRevision: record.applied?.renderRevision ?? -1 } : {}) });
    record.flushTicket = ticket;
    if (resync) record.resyncRequest = ticket.id;
    try {
      const result = await ticket.completion;
      if (!cancellation(result.code)) accepted(result, ['COMMITTED']);
      if (result.code === 'COMMITTED') record.completed = { work, sourceVersion: result.sourceVersion,
        renderRevision: result.result?.renderRevision ?? record.receivedRevision };
      return result;
    } finally {
      if (record.flushTicket === ticket) { record.flushTicket = undefined; this.maybeIdle(record); }
    }
  }
  receive({ begin, transaction, commit }) {
    const record = [...this.documents.values()].find(r => r.sessionId === begin.sessionId && r.documentId === begin.documentId);
    if (!record || this.disposed || begin.workerEpoch !== this.workerEpoch || begin.workspaceId !== this.workspaceId) return;
    const revision = begin.targetRenderRevision;
    if (!Number.isSafeInteger(revision) || revision <= record.receivedRevision) return;
    const initialize = transaction.operations?.some(op => op.op === 'initialize');
    const explicitResync = initialize && begin.requestId === record.resyncRequest;
    const continuous = begin.baseRenderRevision === record.receivedRevision;
    record.receivedRevision = revision; record.receivedEpoch = begin.renderEpoch;
    if ((!continuous && !explicitResync) || begin.parseVersion !== begin.sourceVersion) {
      record.needsResync = true; this.schedule(record); return;
    }
    this.emit('received', { record, begin });
    if (record !== this.active || !this.ready || !this.visible) { record.needsResync = true; return; }
    if (!initialize && (record.needsResync || (record.submitted.size === 0 && begin.baseRenderRevision !== (record.applied?.renderRevision ?? -1)))) {
      record.needsResync = true; this.schedule(record); return;
    }
    record.needsResync = false;
    const view = this.view(record);
    record.submitted.set(revision, { sourceVersion: begin.sourceVersion, contextVersion: begin.contextVersion, renderEpoch: begin.renderEpoch, renderRevision: revision });
    void this.post({ type: 'transaction', view, begin, transaction, commit }).then(delivered => {
      if (delivered === false && sameView(view, this.view())) { record.needsResync = true; this.emit('failure', new Error('Preview could not receive its render transaction.')); }
    }).catch(error => { record.needsResync = true; this.status(false, error); this.emit('failure', error); });
  }
  applied(message) {
    const record = this.active;
    if (!sameView(message.view, this.view(record))) return false;
    const pending = record.submitted.get(message.renderRevision);
    if (!pending || Object.keys(pending).some(k => message[k] !== pending[k]) ||
        (record.applied && message.renderRevision <= record.applied.renderRevision)) return false;
    record.applied = { ...pending };
    for (const revision of record.submitted.keys()) if (revision <= message.renderRevision) record.submitted.delete(revision);
    this.emit('applied', { record, applied: record.applied });
    this.maybeIdle(record);
    return true;
  }
  maybeIdle(record) {
    const done = record.completed, applied = record.applied;
    if (record === this.active && done && applied && !record.flushTicket && !record.desynchronized && !record.needsResync &&
        done.work === record.work && done.sourceVersion === record.sourceVersion && applied.sourceVersion === record.sourceVersion &&
        applied.renderRevision >= done.renderRevision && record.document.version === record.editorVersion &&
        record.queuedEditorVersion === record.editorVersion) this.status(false);
  }
  interaction(message, currentSource = true) {
    const record = this.active, applied = record?.applied;
    if (!sameView(message.view, this.view(record)) || !applied ||
        message.sourceVersion !== applied.sourceVersion || message.renderRevision !== applied.renderRevision) return undefined;
    if (currentSource && (record.sourceVersion !== message.sourceVersion || record.document.version !== record.versions.get(message.sourceVersion))) return undefined;
    return record;
  }
  async resync(message) {
    if (!sameView(message.view, this.view()) || message.renderRevision !== (this.active.applied?.renderRevision ?? -1)) return;
    this.active.needsResync = true;
    return this.flush(this.active.key, true);
  }
  async cancel(record = this.active) {
    const ticket = record?.flushTicket;
    if (!ticket) return;
    const response = await this.call('cancel', { ...this.fields(record), targetRequestId: ticket.id });
    if (!cancellation(response.code) && response.code !== 'CANCELLED') accepted(response);
  }
  setVisible(visible) {
    if (visible === this.visible) return;
    this.visible = visible;
    if (!visible) { this.scheduler.pause(); void this.cancel().catch(e => this.emit('failure', e)); }
    else { this.scheduler.resume(); if (this.active) this.schedule(this.active); }
  }
  requireWorkspace(workspaceId, workerEpoch) {
    if (this.disposed || this.disconnected || this.workspaceId !== workspaceId || this.workerEpoch !== workerEpoch) {
      const error = new Error('The previous worker workspace is no longer current.'); error.code = 'E_CANCELLED'; throw error;
    }
  }
  serialize(task) {
    const workspaceId = this.workspaceId;
    const workerEpoch = this.workerEpoch;
    this.control = this.control.catch(() => {}).then(() => { this.requireWorkspace(workspaceId, workerEpoch); return task(workspaceId, workerEpoch); });
    return this.control;
  }
  async language(language) {
    const active = this.active;
    if (!active) return;
    return this.serialize(async (workspaceId, workerEpoch) => {
      active.work++; this.status(true);
      await Promise.all([...this.documents.values()].map(r => r.pending));
      this.requireWorkspace(workspaceId, workerEpoch);
      const result = accepted(await this.call('workspace/language', { workspaceId, projectId: active.projectId, language }));
      this.requireWorkspace(workspaceId, workerEpoch);
      for (const record of this.documents.values()) if (record.projectId === active.projectId) {
        record.language = result.result.language || language; record.hasSavedLanguage = true;
      }
      this.emit('language', { record: active }); this.invalidate(result.result.invalidatedDocuments);
      this.schedule(this.active); return result;
    });
  }
  async config(projectId, configPath, content) {
    return this.serialize(async (workspaceId, workerEpoch) => {
      if (this.active?.projectId === projectId) { this.active.work++; this.status(true); }
      await Promise.all([...this.documents.values()].map(r => r.pending));
      this.requireWorkspace(workspaceId, workerEpoch);
      const result = accepted(await this.call('workspace/config', { workspaceId, projectId, configPath, content }));
      this.requireWorkspace(workspaceId, workerEpoch);
      if (typeof result.result?.language === 'string') {
        for (const record of this.documents.values()) if (record.projectId === projectId) record.language = result.result.language;
        if (this.active?.projectId === projectId) this.emit('language', { record: this.active });
      }
      this.invalidate(result.result.invalidatedDocuments);
      if (this.active?.projectId === projectId) this.schedule(this.active);
      return result;
    });
  }
  async files(events) {
    await this.start();
    return this.serialize(async (workspaceId, workerEpoch) => {
      await Promise.all([...this.documents.values()].map(r => r.pending));
      this.requireWorkspace(workspaceId, workerEpoch);
      const result = accepted(await this.call('workspace/files', { workspaceId, events }));
      this.requireWorkspace(workspaceId, workerEpoch);
      this.invalidate(result.result.invalidatedDocuments); return result;
    });
  }
  invalidate(ids = []) {
    if (ids.includes(this.active?.documentId)) { this.active.work++; this.status(true); this.schedule(this.active); }
  }
  async close(document) {
    const key = fileKey(document.uri.fsPath), record = this.documents.get(key);
    if (!record) return;
    if (record === this.active) this.deactivateView();
    await record.pending;
    if (this.documents.get(key) !== record) return;
    if (record.sessionId && !this.disconnected) accepted(await this.call('document/close', this.fields(record)));
    this.documents.delete(key);
  }
  async reopen(record) {
    const active = record === this.active, document = record.document;
    const ready = this.ready, generation = this.generation, epoch = this.workerEpoch;
    await this.close(document);
    const next = await this.open(document, candidates => candidates.find(p => p.projectId === record.projectId)?.projectId);
    if (active && !this.active && this.generation === generation + 1 && this.workerEpoch === epoch) {
      // Closing the native session invalidates its view, not the loaded shell.
      this.active = next; this.ready = ready; this.generation++;
      this.emit('view', { view: this.view(), record: next }); await this.sendInit();
    }
    return next;
  }
  disconnect(details) {
    if (this.disposed) return;
    this.disconnected = true; this.ready = false; this.scheduler.pause();
    this.status(false, new Error('Markit worker disconnected. Refresh the preview to reconnect without replaying uncertain changes.'));
    this.emit('disconnect', details);
  }
  async restart() {
    const document = this.active?.document;
    await this.client?.dispose();
    this.client = undefined; this.starting = undefined; this.disconnected = false;
    this.documents.clear(); this.active = undefined; this.generation++;
    await this.start(); this.scheduler.resume();
    if (document) return this.show(document);
  }
  async dispose() {
    if (this.disposed) return;
    this.disposed = true; this.selection = (this.selection || 0) + 1; this.scheduler.dispose();
    await this.client?.dispose(); this.documents.clear(); this.active = undefined;
  }
}
module.exports = { SessionHost, sameView, accepted, workerError };
