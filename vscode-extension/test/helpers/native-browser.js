'use strict';
const path=require('node:path');
async function pageFor(t, selection = false, url) {
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ executablePath: process.env.MARKIT_TEST_CHROMIUM, headless: true });
  t.after(() => browser.close());
  const page = await browser.newPage({ viewport: { width: 1100, height: 750 }, permissions: ['clipboard-read', 'clipboard-write'] });
  if (url) await page.goto(url);
  await page.setContent('<!doctype html><meta charset="utf-8"><style>body{font:20px monospace;margin:24px}p{white-space:pre-wrap}</style><article></article>');
  await page.addScriptTag({ path: path.resolve(__dirname, '../../media/native-view.js') });
  if (selection) await page.addScriptTag({ path: path.resolve(__dirname, '../../media/selection.js') });
  await page.evaluate(selection => {
    window.events = []; window.resyncs = [];
    window.article = document.querySelector('article');
    window.native = MarkitNativeView.create({ article, onApplied: value => events.push(value), onResync: value => resyncs.push(value) });
    window.view = { generation: 1, workerEpoch: 'worker', workspaceId: 'workspace', sessionId: 'session', documentId: 'doc' };
    native.init(view, { resourceBases: { document: 'https://example.test/project/', assets: 'https://example.test/assets/' } });
    window.apply = (operations, version = 0, damage = []) => {
      const before = native.cursor;
      return native.apply({ view, begin: { documentId: view.documentId, sourceVersion: version, parseVersion: version, contextVersion: 0,
        renderEpoch: 0, baseRenderRevision: before.renderRevision, targetRenderRevision: before.renderRevision + 1 }, commit: {},
      transaction: { documentId: view.documentId, coordinate: 'logical-text-utf8', baseVersion: before.sourceVersion, targetVersion: version, sourceDamage: damage, operations } });
    };
    window.text = (id, value, runs) => ({ nodeId: id, type: 'text', text: value, ...(runs ? { sourceRuns: runs } : {}) });
    window.element = (id, tag, children) => ({ nodeId: id, type: 'element', htmlTemplate: `<${tag}><markit-slot data-children="preserve"></markit-slot></${tag}>`, childIds: children.map(node => node.nodeId), children });
    if (selection) window.selectionBridge = MarkitSelection.create({ article, nativeView: native, postMessage: value => events.push(value) });
    window.comparable = node => { const copy = node.cloneNode(true); const walker = document.createTreeWalker(copy, 128), comments = []; while (walker.nextNode()) comments.push(walker.currentNode); comments.forEach(node => node.remove()); return copy.innerHTML; };
  }, selection);
  return page;
}

module.exports={pageFor};
