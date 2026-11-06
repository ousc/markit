'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const { WorkerClient } = require('../../src/worker-client');
const { stage } = require('../../media/native-view');

// Test-only setup over the real WorkerClient; no second IPC or HTML renderer.
async function nativeWorkspace(t, config, files, { expectedProjects = 1 } = {}) {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'markit-media-native-'));
  t.after(() => fs.rm(root, { recursive: true, force: true, maxRetries: 3 }));
  const put = async (name, value) => { const file = path.join(root, name); await fs.mkdir(path.dirname(file), { recursive: true }); await fs.writeFile(file, value); return file; };
  await put('markit.json', JSON.stringify(config));
  for (const [name, value] of Object.entries(files)) await put(name, value);
  const client = new WorkerClient({ executable: process.env.MARKIT_TEST_BINARY, environment: { cjHeapSize: '1GB' }, startupTimeoutMs: 120000 });
  t.after(() => client.dispose());
  const commits = []; client.on('transaction', value => commits.push(structuredClone(value)));
  await client.start();
  const request = async (method, fields, expected = 'OK') => { const result = await client.request(method, fields).completion; assert.equal(result.code, expected, result.message); return result; };
  const openedWorkspace = (await request('workspace/open', { roots: [root] })).result;
  assert.equal(openedWorkspace.projects.length, expectedProjects, 'original native config/discovery outcome');
  const workspace = openedWorkspace.workspaceId;
  async function open(name) {
    const uri = path.join(root, name), response = await request('document/open', { workspaceId: workspace, uri, version: 0, text: await fs.readFile(uri, 'utf8') });
    return { response, identity: { workspaceId: workspace, uri, sessionId: response.sessionId }, sourceVersion: response.sourceVersion,
      state: { nodes: new Map(), parents: new Map(), history: [], version: -1 }, index: commits.length };
  }
  async function flush(document) {
    await request('document/flush', { ...document.identity, version: document.sourceVersion }, 'COMMITTED');
    const changes = commits.slice(document.index).filter(value => value.begin.sessionId === document.identity.sessionId);
    for (const { transaction } of changes) document.state = stage(document.state, transaction);
    document.index = commits.length; return changes;
  }
  async function language(document, language) { await request('workspace/language', { workspaceId: workspace, projectId: document.response.projectId, language }); return flush(document); }
  return { root, put, client, request, workspace, commits, open, flush, language };
}
module.exports = { nativeWorkspace };
