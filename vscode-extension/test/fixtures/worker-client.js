'use strict';
// Real child/socket fixture for IPC only. It emits typed JSON records, without a
// Markdown parser, renderer or alternate transaction consumer.
const { FrameDecoder, encodeFrame } = require('../../src/worker-protocol');
const { connect } = require('node:net');
const port = Number(process.argv[process.argv.indexOf('--client') + 1]);
const mode = process.env.MARKIT_TEST_CONNECT_MODE;
let socket;
const epoch = `fixture-${process.pid}`;
const held = [];
const received = new Map();
const send = value => socket.write(encodeFrame({ protocolVersion: 1, workerEpoch: epoch, ...value }).bytes);
const reply = (request, code = 'OK', result = {}) => send({ type: 'response', requestId: request.requestId, code, result });
function transaction(request, extra = {}) {
  const begin = { type: 'transaction', requestId: request.requestId, transactionId: request.requestId,
    workspaceId: request.workspaceId, sessionId: request.sessionId, uri: request.uri, documentId: request.documentId,
    phase: 'begin', sourceVersion: request.version, parseVersion: request.version, contextVersion: 0,
    renderEpoch: 0, baseRenderRevision: -1, targetRenderRevision: 0, baseVersion: -1, targetVersion: request.version };
  const inner = { documentId: request.documentId, baseVersion: -1, targetVersion: request.version,
    coordinate: 'logical-text-utf8', sourceDamage: [], operations: [{ op: 'initialize', root: { nodeId: 1, type: 'text', text: '中😀' } }] };
  if (request.mode === 'other-chain') { begin.baseRenderRevision = 7; begin.targetRenderRevision = 8; }
  if (request.mode === 'wrong-epoch') begin.workerEpoch = 'old-process';
  if (request.mode === 'bad-inner') inner.targetVersion++;
  const encoded = JSON.stringify(inner); const middle = Math.floor(encoded.length / 2);
  send(begin);
  send({ ...begin, phase: 'patch', chunkIndex: 0, data: encoded.slice(0, middle) });
  if (request.mode === 'abort') { send({ ...begin, phase: 'abort', code: 'E_CANCELLED' }); reply(request, 'E_CANCELLED'); return; }
  if (request.mode === 'truncated') { socket.end('Content-Length: 100\r\n\r\n{', () => process.exit(0)); return; }
  send({ ...begin, phase: 'patch', chunkIndex: request.mode === 'bad-sequence' ? 9 : 1, data: encoded.slice(middle) });
  send({ ...begin, phase: 'commit', chunkCount: 2, ...extra });
  reply(request, 'COMMITTED');
}
const decoder = new FrameDecoder(request => {
  received.set(request.requestId, (received.get(request.requestId) || 0) + 1);
  if (request.method === 'initialize') { process.stderr.write('fixture log 中😀\n'); process.stdout.write('fixture stdout diagnostics\n'); reply(request, 'OK', { pid: process.pid }); }
  else if (request.method === 'shutdown') { reply(request); socket.end(() => process.exit(0)); }
  else if (request.method === 'test/hold') held.push(request);
  else if (request.method === 'cancel') { reply(request, 'CANCELLED'); for (const item of held.splice(0)) reply(item, 'E_CANCELLED'); }
  else if (request.method === 'test/exit') process.exit(7);
  else if (request.method === 'test/socket-close') { socket.end(); setInterval(() => {}, 1000); }
  else if (request.method === 'test/native-error') reply(request, 'E_BACKPRESSURE');
  else if (request.method === 'test/stats') reply(request, 'OK', { received: Object.fromEntries(received) });
  else if (request.method === 'document/flush') { reply(request, 'QUEUED'); transaction(request); }
  else reply(request, 'OK', { pid: process.pid });
});
function startConnection() {
  socket = connect({ host: '127.0.0.1', port }, () => {
    const hello = encodeFrame({ protocolVersion: 1, type: 'worker-connect', token: process.env.MARKIT_WORKER_TOKEN }).bytes;
    const sendHello = () => {
      socket.write(hello.subarray(0, 7));
      setImmediate(() => socket.write(hello.subarray(7)));
    };
    if (mode === 'delayed-auth') setTimeout(sendHello, 500);
    else sendHello();
  });
  socket.on('data', bytes => decoder.accept(bytes));
  socket.on('end', () => { decoder.finish(); process.exit(0); });
  socket.on('error', () => process.exit(1));
}
if (mode === 'no-connect') setInterval(() => {}, 1000);
else if (mode === 'early-exit') process.exit(7);
else if (mode === 'bad-then-good') {
  const unrelated = connect({ host: '127.0.0.1', port }, () => unrelated.write(encodeFrame({
    protocolVersion: 1, type: 'worker-connect', token: 'incorrect'
  }).bytes));
  unrelated.on('close', startConnection);
  unrelated.on('error', () => {});
  unrelated.on('data', () => process.exit(11));
} else startConnection();
