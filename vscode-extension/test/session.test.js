'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const { SessionHost } = require('../src/session');
const { stage } = require('../media/native-view');

const blank = () => ({ nodes: new Map(), parents: new Map(), history: [], version: -1 });
function editor(file, initial) {
  let text = initial;
  return { uri: { fsPath: file }, version: 4, reads: 0,
    getText() { this.reads++; return text; },
    replace(start, length, inserted, version) { text = text.slice(0, start) + inserted + text.slice(start + length); this.version = version; },
    text: () => text };
}
// Inspect native text/visibility facts; this is not an HTML renderer or Markdown parser.
function visibleText(state) {
  return [...state.nodes.values()].filter(node => {
    for (let current = node; current; current = state.nodes.get(state.parents.get(current.nodeId))) if (current.hidden) return false;
    return node.type === 'text';
  }).map(node => node.text).join('\n');
}
test('current editor, project language and document switches use one persistent native session without writing source',
  { skip: !process.env.MARKIT_TEST_BINARY, timeout: 120000 }, async t => {
    const root = await fs.mkdtemp(path.join(os.tmpdir(), 'markit-session-migration-'));
    const original = '# 标题:en{Title}:\n\n初始正文\n\n[第二章:en{Second}:](*second*#~)\n\n:::en\nInitial prose\n:::\n';
    const secondSource = '# 第二章:en{Second}:\n\n:::en\nSECOND_DOC\n:::\n';
    await fs.mkdir(path.join(root, 'build', 'website'), { recursive: true });
    await fs.mkdir(path.join(root, 'docs'));
    const config = path.join(root, 'build', 'website', 'markit.json');
    await fs.writeFile(config, JSON.stringify({ title: 'Preview test', format: 'website', codeBlock: { enabled: false },
      i18n: { default: 'zh', target: 'zh' }, summary: [{ home: true, label: 'Home' }, { file: 'markit.md', label: 'Docs', showDrafts: false }] }));
    await fs.writeFile(path.join(root, 'build', 'website', 'markit.md'), '- [章节:en{Chapter}:](../../docs/chapter.md)\n- [第二章:en{Second}:](../../docs/second.md)\n');
    const current = path.join(root, 'docs', 'chapter.md'), other = path.join(root, 'docs', 'second.md');
    await fs.writeFile(current, original); await fs.writeFile(other, secondSource);
    const doc = editor(current, original), second = editor(other, secondSource), messages = [], failures = [];
    let state = blank(), identity, host;
    host = new SessionHost({ roots: [root], executable: process.env.MARKIT_TEST_BINARY, debounceMs: 0,
      postMessage: async message => {
        messages.push(message);
        if (message.type === 'init' && identity !== JSON.stringify(message.view)) { identity = JSON.stringify(message.view); state = blank(); }
        if (message.type === 'transaction') {
          state = stage(state, message.transaction);
          const b = message.begin;
          assert(host.applied({ view: message.view, sourceVersion: b.sourceVersion, contextVersion: b.contextVersion,
            renderEpoch: b.renderEpoch, renderRevision: b.targetRenderRevision }));
        }
        return true;
      } });
    host.on('failure', error => failures.push(error)); host.scheduler.pause();
    t.after(async () => { await host.dispose(); await fs.rm(root, { recursive: true, force: true, maxRetries: 3 }); });
    const record = await host.show(doc); await host.setReady(); host.scheduler.pause();
    const pid = host.client.connection.child.pid, openedVersion = record.sourceVersion;
    assert.equal(messages.filter(m => m.type === 'transaction').length, 0, 'open acknowledges identity without rendering');
    await host.flush(); await host.outgoing;
    assert(messages.filter(m => m.type === 'transaction').length > 1, 'first flush publishes independently committed prefixes');
    assert(visibleText(state).includes('初始正文')); assert(!visibleText(state).includes('SECOND_DOC'));
    assert(!JSON.stringify([...state.nodes.values()]).includes('link-error'), 'other-page headings participate in link resolution');
    assert.match(JSON.stringify([...state.nodes.values()]), /second\.html#/, 'original smart link resolves through the project heading index');
    const at = doc.text().indexOf('初始正文');
    doc.replace(at, 4, '未保存内容', 9); await host.change(doc, [{ rangeOffset: at, rangeLength: 4, text: '未保存内容' }]); host.scheduler.pause();
    const before = messages.length;
    await host.flush(); await host.outgoing;
    assert(visibleText(state).includes('未保存内容'));
    assert(messages.slice(before).filter(m => m.type === 'transaction').every(m => !m.transaction.operations.some(op => op.op === 'initialize')));
    let old = '未保存内容';
    for (const [next, version] of [['FIRST_EDIT', 12], ['SECOND_EDIT', 19], ['LATEST_EDIT', 27]]) {
      doc.replace(at, old.length, next, version);
      await host.change(doc, [{ rangeOffset: at, rangeLength: old.length, text: next }]); old = next;
    }
    host.scheduler.pause(); await host.flush(); await host.outgoing;
    assert.equal(record.sourceVersion, openedVersion + 4); assert(visibleText(state).includes('LATEST_EDIT'));
    assert.equal(doc.reads, 1); assert.equal(await fs.readFile(current, 'utf8'), original, 'dirty source never goes through a disk mirror');
    const sourceVersion = record.sourceVersion;
    await host.language('en'); host.scheduler.pause(); await host.flush(); await host.outgoing;
    assert.equal(record.sourceVersion, sourceVersion); assert(visibleText(state).includes('Initial prose'));
    assert(!visibleText(state).includes('LATEST_EDIT'), 'default-language prose is hidden by the actual native projection');
    await host.show(second); host.scheduler.pause(); await host.flush(); await host.outgoing;
    assert(visibleText(state).includes('SECOND_DOC')); assert(!visibleText(state).includes('Initial prose'));
    await host.show(doc); host.scheduler.pause(); await host.flush(); await host.outgoing;
    assert.equal(host.active, record); assert(visibleText(state).includes('Initial prose')); assert.equal(doc.reads, 1);
    assert.equal(host.client.connection.child.pid, pid);
    await host.close(second); assert(![...host.documents.values()].some(r => r.uri === other));
    assert.equal(await fs.readFile(other, 'utf8'), secondSource); assert.deepEqual(failures, []);
    await host.dispose(); await host.dispose();
  });
