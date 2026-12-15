'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const http = require('node:http');
const { execFile } = require('node:child_process');
const { promisify } = require('node:util');
const { harness, until } = require('./helpers/extension-host-harness');
const execute = promisify(execFile);
const enabled = Boolean(process.env.MARKIT_TEST_BINARY && process.env.MARKIT_TEST_CHROMIUM);

async function browserHost(t, initialText, duringFirstRender) {
  const { chromium } = require('playwright');
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'markit-host-browser-'));
  const config = { title: 'Native browser preview', format: 'website', theme: 'arctic', codeBlock: { enabled: false },
    heading: { number: { enabled: false } }, i18n: { default: 'en', target: 'en', summary: { en: ['Docs'], zh: ['文档'] } },
    summary: [{ file: 'markit.md', showDrafts: false }] };
  await fs.writeFile(path.join(root, 'markit.json'), JSON.stringify(config));
  await fs.writeFile(path.join(root, 'markit.md'), '- [Page](page.md)\n'); await fs.writeFile(path.join(root, 'page.md'), initialText);
  const roots = { workspace: root, assets: path.join(path.dirname(process.env.MARKIT_TEST_BINARY), 'assets'), extension: path.resolve(__dirname, '..') };
  let shell, receiver, loads = 0;
  const missing = [], mediaMessages = [], errors = [];
  const server = http.createServer(async (request, response) => {
    try {
      const url = new URL(request.url, 'http://localhost');
      if (url.pathname === '/preview') { response.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' }); response.end(shell); return; }
      const [, name, ...segments] = url.pathname.split('/'), base = roots[name];
      if (!base) { response.writeHead(404); response.end(); return; }
      const file = path.resolve(base, ...segments.map(decodeURIComponent));
      const relative = path.relative(base, file); if (relative.startsWith('..') || path.isAbsolute(relative)) throw new Error('Outside test resource root');
      const types = { '.js': 'text/javascript', '.css': 'text/css', '.svg': 'image/svg+xml', '.json': 'application/json', '.woff2': 'font/woff2', '.ttf': 'font/ttf', '.png': 'image/png' };
      response.writeHead(200, { 'content-type': types[path.extname(file)] || 'application/octet-stream' }); response.end(await fs.readFile(file));
    } catch (error) { missing.push({ url: request.url, error: error.message }); if (!response.headersSent) response.writeHead(404); response.end(); }
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const origin = `http://127.0.0.1:${server.address().port}`;
  const browser = await chromium.launch({ executablePath: process.env.MARKIT_TEST_CHROMIUM, headless: true });
  const page = await browser.newPage({ viewport: { width: 1100, height: 750 }, permissions: ['clipboard-read', 'clipboard-write'] });
  page.on('pageerror', error => errors.push(error.message));
  await page.exposeFunction('__markitHostMessage', message => { mediaMessages.push(message); return receiver?.(message); });
  await page.addInitScript(() => {
    window.acquireVsCodeApi = () => ({ postMessage: message => window.__markitHostMessage(message), setState: state => { window.persistedPreviewState = state; } });
  });
  const asWebviewUri = uri => {
    const file = path.resolve(uri.fsPath);
    for (const [name, base] of Object.entries(roots)) {
      const relative = path.relative(base, file);
      if (!relative.startsWith('..') && !path.isAbsolute(relative)) return new URL(`${origin}/${name}/${relative.split(path.sep).map(encodeURIComponent).join('/')}`);
    }
    throw new Error('Untrusted test webview resource');
  };
  const adapter = { cspSource: origin, asWebviewUri,
    async load(html, receive) { loads++; shell = html; receiver = receive; await page.goto(origin + '/preview'); },
    async postMessage(message) {
      const delivered = await page.evaluate(data => window.dispatchEvent(new MessageEvent('message', { data })), message);
      if (message.type === 'transaction' && await duringFirstRender?.(h, page, mediaMessages)) duringFirstRender = undefined;
      return delivered;
    } };
  const h = harness({ root, nativeExecutable: process.env.MARKIT_TEST_BINARY, initialText, webviewAdapter: adapter });
  t.after(async () => { await h.dispose(); await browser.close(); await new Promise(resolve => server.close(resolve)); await fs.rm(root, { recursive: true, force: true, maxRetries: 3 }); });
  const opening = h.commands.get('markit.preview')(); await until(() => h.chooseLanguage); h.chooseLanguage({ label: 'en' }); await opening; await h.browserLoad;
  await until(() => h.host.active.applied && h.posted.some(message => message.type === 'status' && !message.busy));
  await page.waitForFunction(() => document.querySelector('#markit-preview-article')?.textContent.includes('cold_ui_body_sentinel'));
  return { h, page, root, config, mediaMessages, errors, missing, get loads() { return loads; } };
}

test('actual extension Host, worker and themed Chromium keep one shell through warm edits and native interactions', { skip: !enabled, timeout: 120000 }, async t => {
  const initialText = '# :{Title}:\n\n:{Hello 😀}:\n\n```text\ncold_ui_body_sentinel\n```\n\n' + Array.from({ length: 30 }, (_, index) => `:{Filler ${index} paragraph.}:\n\n`).join('');
  const context = await browserHost(t, initialText), { h, page, root } = context;
  const host = h.host, record = host.active, pid = host.client.connection.child.pid, base = record.sourceVersion;
  assert(context.mediaMessages.some(message => message.type === 'ready'));
  assert(context.mediaMessages.filter(message => message.type === 'applied').length > 1, 'actual first display uses multiple committed prefixes');
  assert.equal(h.nativeState.nodes.size, 0, 'webviewAdapter must bypass the harness fake reducer/applied path');
  await page.evaluate(() => {
    const view = MarkitPreview.nativeView;
    const cold = view.textEntries().find(entry => entry.node.data.includes('cold_ui_body_sentinel'));
    window.coldDOM = { id: cold.id, text: cold.node, code: cold.node.parentNode, pre: cold.node.parentNode.closest('pre'), button: cold.node.parentNode.closest('pre').querySelector('.copy-btn') };
  });
  let source = initialText;
  const at = source.indexOf('Hello') + 1;
  source = source.slice(0, at) + '中' + source.slice(at + 1); h.doc.update(source, 10);
  h.events.change({ document: h.doc, contentChanges: [{ rangeOffset: at, rangeLength: 1, text: '中' }] });
  source = source.slice(0, at + 1) + '😀' + source.slice(at + 1); h.doc.update(source, 21);
  h.events.change({ document: h.doc, contentChanges: [{ rangeOffset: at + 1, rangeLength: 0, text: '😀' }] });
  await until(() => record.sourceVersion === base + 2 && record.applied?.sourceVersion === base + 2);
  await page.waitForFunction(() => document.querySelector('#markit-preview-article').textContent.includes('H中😀llo'));
  assert.equal(h.doc.fullReads, 1); assert.equal(h.clients.length, 1); assert.equal(host.client.connection.child.pid, pid); assert.equal(context.loads, 1);
  assert.equal(record.versions.get(base + 1), 10); assert.equal(record.versions.get(base + 2), 21);
  const retained = await page.evaluate(() => ({ text: coldDOM.text === MarkitPreview.nativeView.textNode(coldDOM.id), code: coldDOM.text.parentNode === coldDOM.code,
    pre: coldDOM.text.parentNode.closest('pre') === coldDOM.pre, button: coldDOM.pre.querySelector('.copy-btn') === coldDOM.button, reachable: document.contains(coldDOM.button) }));
  assert.deepEqual(retained, { text: true, code: true, pre: true, button: true, reachable: true });
  const warm = h.posted.filter(message => message.type === 'transaction' && message.begin.sourceVersion > base);
  assert(warm.length > 0); assert(warm.every(message => !JSON.stringify(message.transaction).includes('cold_ui_body_sentinel')));
  assert(warm.every(message => !message.transaction.operations.some(operation => operation.op === 'initialize')));
  const actualOffset = await page.evaluate(() => {
    const entry = MarkitPreview.nativeView.textEntries().find(entry => entry.node.data.includes('H中😀llo'));
    return MarkitPreview.selection.sourcePoint(entry.node, 1);
  });
  assert.equal(actualOffset, source.indexOf('H中😀llo') + 1);
  const view = h.host.view(), applied = record.applied;
  const anchor = source.indexOf('H中😀llo'), active = anchor + 'H中😀llo'.length;
  h.editor.selections = [{ anchor, active }]; h.events.selection({ textEditor: h.editor }); await h.host.outgoing;
  await page.waitForFunction(() => CSS.highlights.get('markit-selection')?.size > 0);
  const colors = await page.evaluate(() => {
    const node = document.querySelector('#markit-preview-article p');
    return ['::selection', '::highlight(markit-selection)'].map(pseudo => {
      const style = getComputedStyle(node, pseudo);
      return [style.backgroundColor, style.color];
    });
  });
  assert.deepEqual(colors[0], colors[1]);
  assert.notEqual(colors[0][0], 'rgba(0, 0, 0, 0)');
  await page.evaluate(() => MarkitPreview.selection.copy('source')); await until(() => h.clipboard.length > 0);
  assert.equal(h.clipboard.at(-1), source.slice(anchor, active)); assert.equal(h.doc.fullReads, 1);
  h.editor.visibleRanges = [{ start: source.indexOf('Filler 10') }]; h.events.scroll({ textEditor: h.editor }); await h.host.outgoing;
  await page.waitForFunction(() => {
    const paragraph = [...document.querySelectorAll('p')].find(node => node.textContent.includes('Filler 10'));
    return paragraph && Math.abs(paragraph.getBoundingClientRect().top - 24) < 10;
  });
  assert.equal(h.host.interaction({ view, sourceVersion: applied.sourceVersion, renderRevision: applied.renderRevision }), record);
  // Reverse direction mid-document without rebuilding the layout on every frame.
  const motion = await page.evaluate(async () => {
    const view = MarkitPreview.nativeView, original = view.blockEntries;
    let scans = 0;
    view.blockEntries = () => { scans++; return original(); };
    const start = scrollY;
    for (const step of [24, 24, 24, -16, -16]) {
      window.scrollBy(0, step);
      await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
    }
    view.blockEntries = original;
    return { start, end: scrollY, scans };
  });
  assert(motion.start > 0);
  assert.equal(motion.end, motion.start + 40);
  assert(motion.scans <= 1);
  await page.evaluate(() => { document.querySelector('#markit-preview-article').scrollIntoView(); });
  if (process.env.MARKIT_QA_DIR) { await fs.mkdir(process.env.MARKIT_QA_DIR, { recursive: true }); await page.screenshot({ path: path.join(process.env.MARKIT_QA_DIR, 'actual-host-theme.png'), fullPage: true }); }
  assert.deepEqual(context.errors, []); assert.deepEqual(context.missing, []);
  // Legacy rendering remains an independent oracle with the same original
  // config. This write is test-only; the live edit path never mirrors source.
  await fs.writeFile(path.join(root, 'page.md'), source);
  const output = path.join(root, 'fresh');
  await execute(process.env.MARKIT_TEST_BINARY, ['render', '-i', root, '-o', output, '-c', path.join(root, 'markit.json'), '--page', path.join(root, 'page.md'), '-j', '1'], { timeout: 30000, maxBuffer: 4 * 1024 * 1024 });
  const fresh = await fs.readFile(path.join(output, 'en/page.html'), 'utf8');
  const equality = await page.evaluate(fresh => {
    const parsed = new DOMParser().parseFromString(fresh, 'text/html'), expected = parsed.querySelector('.content');
    expected.querySelectorAll('#markit-page-markdown-source,.article-extra,.chapter-navigation').forEach(node => node.remove());
    // The arctic page template wraps its content slot in exactly two newline
    // Text nodes. They are page chrome, not AST Text or code whitespace.
    if (expected.firstChild?.nodeType !== 3 || expected.firstChild.data !== '\n' || expected.lastChild?.nodeType !== 3 || expected.lastChild.data !== '\n') throw new Error('Unexpected original page content-slot boundaries');
    expected.firstChild.remove(); expected.lastChild.remove();
    expected.querySelectorAll('pre code').forEach(node => MarkitRenderer.enhanceCodeBlock(node));
    const actual = document.querySelector('#markit-preview-article').cloneNode(true), walker = document.createTreeWalker(actual, 128), comments = [];
    while (walker.nextNode()) if (/^markit-native:(start|end|text):-?\d+$/.test(walker.currentNode.data)) comments.push(walker.currentNode);
    comments.forEach(node => node.remove());
    actual.querySelectorAll('[data-markit-cursor]').forEach(node => node.removeAttribute('data-markit-cursor'));
    return { actual: actual.innerHTML, expected: expected.innerHTML };
  }, fresh);
  assert.equal(equality.actual, equality.expected, 'complete current article matches original full page content, including original code controls');
});

test('edits during progressive display preserve its visible prefix and keep later edits local', { skip: !enabled, timeout: 120000 }, async t => {
  const initial = '# :{Title}:\n\n```text\ncold_ui_body_sentinel\n```\n\n' +
    Array.from({ length: 60 }, (_, index) => `:{Filler ${index} paragraph.}:\n\n`).join('');
  const inserted = 'New opening paragraph.\n\n';
  const { h, page } = await browserHost(t, initial, async (host, preview, messages) => {
    if (!await preview.evaluate(() => document.documentElement.scrollHeight - innerHeight >= 400)) return false;
    assert(!await preview.getByText('Filler 59 paragraph.', { exact: true }).count());
    const revision = await preview.evaluate(() => MarkitPreview.nativeView.cursor.renderRevision);
    await until(() => host.host.active.applied?.renderRevision === revision);
    host.doc.update(inserted + initial, 5);
    host.events.change({ document: host.doc, contentChanges: [{ rangeOffset: 0, rangeLength: 0, text: inserted }] });
    await preview.evaluate(() => {
      window.coldPrefix = [...document.querySelectorAll('p')].find(node => node.textContent.includes('Filler 5'));
      window.scrollTo(0, 400);
    });
    await until(() => messages.some(message => message.type === 'scroll' && message.renderRevision === revision));
    return true;
  });
  const first = h.posted.find(message => message.type === 'transaction').begin;
  const afterEdit = version => until(() => h.host.active.applied?.sourceVersion === version &&
    h.posted.findLast(message => message.type === 'status')?.busy === false);
  await afterEdit(first.sourceVersion + 1);
  assert.equal(await page.evaluate(() => document.querySelector('p').textContent), 'New opening paragraph.');
  const firstEdit = await page.evaluate(() => ({ retained: window.coldPrefix?.isConnected, top: scrollY }));
  assert(firstEdit.retained && firstEdit.top >= 400, JSON.stringify(firstEdit));
  const before = await page.evaluate(() => {
    window.coldTail = [...document.querySelectorAll('p')].find(node => node.textContent.includes('Filler 59'));
    window.scrollTo(0, 400);
    return { top: scrollY, height: document.documentElement.scrollHeight };
  });
  assert.equal(before.top, 400);
  const edited = inserted + initial, at = edited.indexOf('Filler 0');
  h.doc.update(edited.slice(0, at) + 'f' + edited.slice(at + 1), 6);
  h.events.change({ document: h.doc, contentChanges: [{ rangeOffset: at, rangeLength: 1, text: 'f' }] });
  await afterEdit(first.sourceVersion + 2);
  assert.deepEqual(await page.evaluate(() => ({
    top: scrollY, height: document.documentElement.scrollHeight, retained: window.coldTail.isConnected
  })), { ...before, retained: true });
  const updates = h.posted.filter(message => message.type === 'transaction' && message.begin.sourceVersion > first.sourceVersion);
  assert.deepEqual([...new Set(updates.map(message => message.begin.sourceVersion))], [first.sourceVersion + 1, first.sourceVersion + 2]);
  assert(updates.every(message => message.begin.renderEpoch === first.renderEpoch &&
    !message.transaction.operations.some(operation => operation.op === 'initialize')));
});
