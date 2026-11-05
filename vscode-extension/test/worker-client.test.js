'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const { createRequire } = require('node:module');
const childProcess = require('node:child_process');
const fsp = require('node:fs/promises');
const os = require('node:os');
const net = require('node:net');

function fixtureClient({ environment = {}, processOverride = process, startupTimeoutMs = 5000 } = {}) {
  const filename = path.resolve(__dirname, '../src/worker-client.js');
  const fixture = path.resolve(__dirname, 'fixtures/worker-client.js');
  const productionRequire = createRequire(filename); let launches = 0, spawnOptions, spawnArguments;
  const shim = name => name === 'node:child_process' ? { ...childProcess, spawn: (_exe, args, options) => {
    launches++; spawnOptions = options; spawnArguments = args;
    assert.deepEqual(args.slice(0, 2), ['worker', '--client']);
    assert(Number(args[2]) > 0 && Number(args[2]) <= 65535);
    assert.match(options.env.MARKIT_WORKER_TOKEN, /^[0-9a-f]{64}$/);
    return childProcess.spawn(process.execPath, [fixture, ...args], options);
  } } : productionRequire(name);
  const loaded = { exports: {} };
  vm.compileFunction(fs.readFileSync(filename, 'utf8'), ['require', 'module', 'exports', 'process'], { filename })(shim, loaded, loaded.exports, processOverride);
  return { client: new loaded.exports.WorkerClient({ executable: 'fixture', environment, startupTimeoutMs }),
    launches: () => launches, spawnOptions: () => spawnOptions, port: () => Number(spawnArguments?.[2]) };
}
const identity = { workspaceId: 'workspace-1', sessionId: 'session-1', documentId: 'doc-1', uri: '/page.md', version: 1 };

async function expectClosedPort(port) {
  await new Promise((resolve, reject) => {
    const socket = net.connect({ host: '127.0.0.1', port });
    socket.on('connect', () => { socket.destroy(); reject(new Error('Worker listener is still accepting connections.')); });
    socket.on('error', error => error.code === 'ECONNREFUSED' ? resolve() : reject(error));
  });
}

test('only the authenticated worker receives initialization and the listener closes after connection', async t => {
  const fixture = fixtureClient({ environment: { MARKIT_TEST_CONNECT_MODE: 'bad-then-good', MARKIT_WORKER_TOKEN: 'caller-token' } });
  const { client } = fixture; t.after(() => client.dispose());
  const logs = []; client.on('log', text => logs.push(text));
  assert.equal((await client.start()).code, 'OK');
  assert.notEqual(fixture.spawnOptions().env.MARKIT_WORKER_TOKEN, 'caller-token');
  assert(logs.join('').includes('fixture stdout diagnostics'));
  const stats = (await client.request('test/stats').completion).result.received;
  assert.equal(stats['client-1'], 1);
  await expectClosedPort(fixture.port());
});

test('connection timeout and child exit before authentication release startup and listener', async () => {
  for (const mode of ['no-connect', 'early-exit']) {
    const fixture = fixtureClient({ environment: { MARKIT_TEST_CONNECT_MODE: mode }, startupTimeoutMs: 250 });
    const { client } = fixture;
    await assert.rejects(client.start(), error => error.code === (mode === 'no-connect' ? 'E_TIMEOUT' : 'E_DISCONNECTED'));
    await client.dispose();
    assert.equal(client.connection.closed, true);
    await expectClosedPort(fixture.port());
  }
});

test('disposal before launch and during authentication closes all transport resources', async () => {
  const immediate = fixtureClient();
  const opening = immediate.client.start();
  const immediateRejected = assert.rejects(opening, error => error.code === 'E_DISPOSED');
  await immediate.client.dispose();
  await immediateRejected;
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(immediate.launches(), 0);
  assert.equal(immediate.client.connection.server.listening, false);
  const delayed = fixtureClient({ environment: { MARKIT_TEST_CONNECT_MODE: 'delayed-auth' } });
  const connecting = delayed.client.start();
  const connectingRejected = assert.rejects(connecting, error => error.code === 'E_DISPOSED');
  while (!delayed.launches()) await new Promise(resolve => setImmediate(resolve));
  await delayed.client.dispose();
  await connectingRejected;
  assert.equal(delayed.client.connection.candidates.size, 0);
  await expectClosedPort(delayed.port());
});

test('socket EOF disconnects and terminates a worker that stays alive', async t => {
  const { client } = fixtureClient(); t.after(() => client.dispose());
  await client.start();
  const pending = client.request('test/socket-close');
  await assert.rejects(pending.completion, error => error.code === 'E_DISCONNECTED' && error.uncertain);
  assert.equal(client.connection.closed, true);
});

test('explicit shutdown finishes with normal process exit and no forced kill', async t => {
  const { client } = fixtureClient(); t.after(() => client.dispose());
  await client.start();
  const child = client.connection.child, kill = child.kill.bind(child);
  let kills = 0;
  child.kill = signal => { kills++; return kill(signal); };
  assert.equal((await client.request('shutdown').completion).code, 'OK');
  await assert.rejects(client.request('test/stats').completion, error => error.notSent);
  await client.dispose();
  assert.equal(child.exitCode, 0);
  assert.equal(kills, 0);
});

test('launch error releases startup and closes its listener', async () => {
  const { WorkerClient } = require('../src/worker-client');
  const client = new WorkerClient({ executable: path.join(os.tmpdir(), 'missing-markit-worker-' + process.pid), startupTimeoutMs: 500 });
  const opening = client.start();
  let port;
  client.connection.server.once('listening', () => { port = client.connection.server.address().port; });
  await assert.rejects(opening, error => error.code === 'ENOENT');
  await client.dispose();
  assert.equal(client.connection.closed, true);
  await expectClosedPort(port);
});

test('one child and immediate tickets preserve native errors and deliver only complete commits', async t => {
  const { client, launches } = fixtureClient(); t.after(() => client.dispose());
  const logs = [], transactions = []; client.on('log', value => logs.push(value)); client.on('transaction', value => transactions.push(value));
  const initialized = await client.start(); assert.equal(await client.start(), initialized);
  const ticket = client.request('document/flush', identity);
  assert.equal(typeof ticket.id, 'string'); assert.equal(transactions.length, 0);
  const result = await ticket.completion; assert.equal(result.code, 'COMMITTED');
  assert.equal(transactions.length, 1); assert.equal(transactions[0].transaction.operations[0].root.text, '中😀');
  assert.equal((await client.request('test/native-error', {}).completion).code, 'E_BACKPRESSURE');
  assert.equal(launches(), 1); assert.ok(logs.join('').includes('fixture log 中😀'));
});

test('Windows environment overrides replace all Path spellings without changing the parent environment', async t => {
  const base = { ...process.env, Path: 'base-Path', PATH: 'base-PATH', Mixed: 'base' };
  const original = { ...base };
  const { client, spawnOptions } = fixtureClient({ environment: { PATH: 'user-PATH', MIXED: 'user-value' },
    processOverride: { platform: 'win32', env: base } });
  t.after(() => client.dispose()); await client.start();
  const environment = spawnOptions().env;
  assert.deepEqual(Object.keys(environment).filter(key => key.toLowerCase() === 'path'), ['PATH']);
  assert.equal(environment.PATH, 'user-PATH'); assert.equal(environment.MIXED, 'user-value');
  assert.equal(Object.hasOwn(environment, 'Mixed'), false); assert.deepEqual(base, original);
});

test('abort never emits a transaction; invalid sequence disconnects with uncertain requests', async t => {
  const { client } = fixtureClient(); t.after(() => client.dispose());
  let committed = 0; client.on('transaction', () => committed++); await client.start();
  assert.equal((await client.request('document/flush', { ...identity, mode: 'abort' }).completion).code, 'E_CANCELLED');
  assert.equal(committed, 0);
  const disconnected = new Promise(resolve => client.once('disconnect', resolve));
  const bad = client.request('document/flush', { ...identity, mode: 'bad-sequence' });
  await assert.rejects(bad.completion, error => error.uncertain === true);
  const event = await disconnected; assert.ok(event.pendingUncertain.includes(bad.id)); assert.equal(committed, 0);
});

test('normal request quota rejects before send while cancel retains admission', async t => {
  const { client } = fixtureClient(); t.after(() => client.dispose()); await client.start();
  const held = Array.from({ length: 16 }, () => client.request('test/hold', {}));
  await assert.rejects(client.request('test/hold', {}).completion, error => error.code === 'E_BACKPRESSURE' && error.notSent === true);
  assert.equal((await client.request('cancel', { targetRequestId: held[0].id }).completion).code, 'CANCELLED');
  assert.ok((await Promise.all(held.map(item => item.completion))).every(item => item.code === 'E_CANCELLED'));
});

test('process exit and partial EOF never replay a change or publish partial chunks', async t => {
  const { client, launches } = fixtureClient(); t.after(() => client.dispose()); await client.start();
  const held = client.request('test/hold', {}); const exit = client.request('test/exit', {});
  await assert.rejects(held.completion, error => error.uncertain === true);
  await assert.rejects(exit.completion, error => error.uncertain === true);
  assert.equal(launches(), 1);
  await assert.rejects(client.start(), error => error.code === 'E_DISCONNECTED');
  const next = fixtureClient().client; t.after(() => next.dispose()); await next.start();
  let commits = 0; next.on('transaction', () => commits++);
  await assert.rejects(next.request('document/flush', { ...identity, mode: 'truncated' }).completion);
  assert.equal(commits, 0);
});

test('write(false) drains once and does not resend the accepted frame', async t => {
  const { client } = fixtureClient(); t.after(() => client.dispose()); await client.start();
  const socket = client.connection.socket, write = socket.write.bind(socket);
  let firstWrite = true;
  socket.write = buffer => {
    const writable = write(buffer);
    if (!firstWrite) return writable;
    firstWrite = false;
    // TCP buffering varies by OS. Force its accepted-but-backpressured return
    // contract once while still sending the real frame to the actual child.
    if (writable) setImmediate(() => socket.emit('drain'));
    return false;
  };
  const held = client.request('test/hold', { padding: 'x'.repeat(1024 * 1024) });
  assert.equal(client.waitingDrain, true);
  assert.equal((await client.request('cancel', { targetRequestId: held.id }).completion).code, 'CANCELLED');
  assert.equal((await held.completion).code, 'E_CANCELLED');
  const stats = (await client.request('test/stats', {}).completion).result.received;
  assert.equal(stats[held.id], 1);
});

test('byte quota and frame size reject before send while dispose retains a control slot', async t => {
  const { client } = fixtureClient(); t.after(() => client.dispose()); await client.start();
  const first = client.request('test/hold', { padding: 'x'.repeat(12 * 1024 * 1024) });
  const second = client.request('test/hold', { padding: 'y'.repeat(12 * 1024 * 1024) });
  await assert.rejects(client.request('test/hold', { padding: 'z'.repeat(12 * 1024 * 1024) }).completion,
    error => error.code === 'E_BACKPRESSURE' && error.notSent && !error.uncertain);
  await assert.rejects(client.request('test/hold', { padding: 'z'.repeat(16 * 1024 * 1024) }).completion,
    error => error.code === 'E_BODY_LIMIT' && error.notSent);
  await client.dispose();
  await Promise.all([first, second].map(ticket => ticket.completion.catch(error => assert.equal(typeof error.notSent, 'boolean'))));
});

test('all complete background commits reach Host without an IPC render-chain authority', async t => {
  const { client } = fixtureClient(); t.after(() => client.dispose()); await client.start();
  const seen = []; client.on('transaction', value => seen.push(value));
  await client.request('document/flush', identity).completion;
  await client.request('document/flush', { ...identity, sessionId: 'background', documentId: 'doc-2', uri: '/other.md', mode: 'other-chain' }).completion;
  assert.equal(seen.length, 2); assert.equal(seen[1].begin.sessionId, 'background');
  assert.equal(seen[1].begin.baseRenderRevision, 7); assert.equal(seen[1].begin.targetRenderRevision, 8);
});

test('epoch or inner-header mismatch rejects before any transaction is delivered', async t => {
  for (const mode of ['wrong-epoch', 'bad-inner']) {
    const { client } = fixtureClient(); t.after(() => client.dispose()); await client.start();
    let commits = 0; client.on('transaction', () => commits++);
    await assert.rejects(client.request('document/flush', { ...identity, mode }).completion, error => error.uncertain);
    assert.equal(commits, 0);
  }
});

test('dispose acknowledges shutdown and is idempotent', async () => {
  const { client } = fixtureClient(); await client.start();
  const pending = client.request('test/hold', {});
  await client.dispose(); await client.dispose();
  await assert.rejects(pending.completion, error => error.uncertain === true);
  await assert.rejects(client.request('test/hold', {}).completion, error => error.notSent === true);
});

test('actual worker IPC preserves ACKs, native maps and progressive commits in one process',
  { skip: !process.env.MARKIT_TEST_BINARY, timeout: 120000 }, async t => {
    const { WorkerClient } = require('../src/worker-client');
    const root = await fsp.mkdtemp(path.join(os.tmpdir(), 'markit-ipc-'));
    const configuredPath = process.env.Path ?? process.env.PATH ?? '';
    const client = new WorkerClient({ executable: process.env.MARKIT_TEST_BINARY,
      environment: { PATH: configuredPath }, startupTimeoutMs: 60000 });
    t.after(async () => { await client.dispose(); await fsp.rm(root, { recursive: true, force: true }); });
    await fsp.writeFile(path.join(root, 'markit.json'), JSON.stringify({ format: 'website', codeBlock: { enabled: false },
      i18n: { default: 'en', target: 'en' }, heading: { number: { enabled: false } }, summary: [{ file: 'markit.md', showDrafts: false }] }));
    await fsp.writeFile(path.join(root, 'markit.md'), '- [Page](page.md)\r\n');
    const source = '中😀a\\*b\r\n\r\n> quote\r\n\r\n```text\r\ncold-native-sentinel\r\n```\r\n';
    const uri = path.join(root, 'page.md'); await fsp.writeFile(uri, source);
    const commits = []; client.on('transaction', value => commits.push(value));
    const initialized = await client.start(); assert.equal(initialized.code, 'OK');
    const pid = client.connection.child.pid;
    const workspace = await client.request('workspace/open', { roots: [root] }).completion;
    const opened = await client.request('document/open', { workspaceId: workspace.result.workspaceId, uri, version: 0, text: source }).completion;
    assert.equal(opened.code, 'OK'); assert.equal(opened.renderVersion, -1); assert.equal(commits.length, 0);
    const scope = { workspaceId: workspace.result.workspaceId, uri, sessionId: opened.sessionId, documentId: opened.documentId };
    const first = client.request('document/flush', { ...scope, version: opened.sourceVersion });
    assert.equal((await first.completion).code, 'COMMITTED');
    assert.ok(commits.filter(value => value.begin.requestId === first.id).length > 1);
    const before = commits.length;
    const ack = await client.request('document/change', { ...scope, baseVersion: opened.sourceVersion, newVersion: opened.sourceVersion + 1,
      edits: [{ startUtf16: 3, endUtf16: 4, text: '日😀' }] }).completion;
    assert.equal(ack.code, 'OK'); assert.equal(ack.sourceVersion, opened.sourceVersion + 1); assert.equal(ack.parseVersion, opened.sourceVersion);
    assert.deepEqual(ack.result.sourceDamage, [[opened.sourceVersion, 7, 8, 3, 4, 7, 3]]);
    assert.equal(commits.length, before, 'source ACK rendered without a flush');
    const hot = client.request('document/flush', { ...scope, version: ack.sourceVersion });
    assert.equal((await hot.completion).code, 'COMMITTED');
    const updates = commits.filter(value => value.begin.requestId === hot.id);
    assert.ok(updates.length);
    for (const value of updates) {
      assert.equal(value.begin.sourceVersion, ack.sourceVersion);
      assert.deepEqual(value.transaction.sourceDamage, ack.result.sourceDamage);
      assert.equal(value.transaction.operations.some(operation => operation.op === 'initialize'), false);
      assert.equal(JSON.stringify(value.transaction).includes('cold-native-sentinel'), false);
    }
    const invalid = await client.request('document/change', { ...scope, baseVersion: ack.sourceVersion, newVersion: ack.sourceVersion + 1,
      edits: [{ startUtf16: 2, endUtf16: 2, text: 'bad' }] }).completion;
    assert.equal(invalid.code, 'E_REQUEST'); assert.equal(invalid.sourceVersion, ack.sourceVersion);
    assert.equal(client.connection.child.pid, pid); assert.equal(client.connection.child.exitCode, null);
  });
