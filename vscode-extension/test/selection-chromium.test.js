'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { pageFor } = require('./helpers/native-browser');

test('Chromium native drag, clipboard, one-shot clear and target refresh use committed native maps', { skip: !process.env.MARKIT_TEST_CHROMIUM, timeout: 30000 }, async t => {
  const server = http.createServer((request, response) => { response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); response.end('<!doctype html><article></article>'); });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise(resolve => server.close(resolve)));
  const page = await pageFor(t, true, `http://127.0.0.1:${server.address().port}`);
  await page.evaluate(() => {
    window.copyEvents = [];
    const push = events.push.bind(events);
    events.push = value => { push(value); if (value.type === 'copy' && value.mode === 'visible') void navigator.clipboard.writeText(value.text); };
    document.addEventListener('copy', () => copyEvents.push(getSelection().toString()));
    const value = 'English selectable passage for native mouse drag.';
    apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, value, [[0, value.length, 20, 20 + value.length]])])]) }]);
  });
  const position = offset => page.evaluate(offset => { const range = document.createRange(); range.setStart(native.textNode(2), offset); range.collapse(true); const rect = range.getBoundingClientRect(); return { x: rect.x + 0.5, y: rect.y + rect.height / 2 }; }, offset);
  const start = await position(0), middle = await position(8), end = await position(26);
  await page.mouse.move(start.x, start.y); await page.mouse.down(); await page.mouse.move(middle.x, middle.y, { steps: 8 }); await page.waitForTimeout(80);
  assert.equal(await page.evaluate(() => getSelection().toString()), 'English ');
  assert.equal(await page.evaluate(() => events.filter(event => event.type === 'selection').length), 0);
  await page.mouse.move(end.x, end.y, { steps: 10 }); await page.mouse.up(); await page.waitForTimeout(80);
  const selected = await page.evaluate(() => { const message = events.filter(value => value.type === 'selection').at(-1); selectionBridge.show(message); return message; });
  assert.equal(selected.anchorUtf16, 20); assert.equal(selected.activeUtf16, 46);
  assert.equal(await page.evaluate(() => getSelection().toString()), 'English selectable passage');
  await page.keyboard.press('Control+c');
  await page.waitForFunction(async () => await navigator.clipboard.readText() === 'English selectable passage');
  assert.equal(await page.evaluate(() => events.at(-1).mode), 'visible');
  await page.evaluate(() => document.execCommand('copy'));
  assert.equal(await page.evaluate(() => copyEvents.at(-1)), 'English selectable passage');
  await page.evaluate(() => { dispatchEvent(new Event('resize')); dispatchEvent(new Event('scroll')); });
  assert.equal(await page.evaluate(() => getSelection().toString()), 'English selectable passage');
  await page.evaluate(() => {
    selectionBridge.show({ view, sourceVersion: 0, renderRevision: 0, anchorUtf16: 20, activeUtf16: 20, echoToken: 'real-editor-cursor' });
    if (getSelection().rangeCount) throw new Error('A genuine editor action must clear the old native selection once.');
    getSelection().setBaseAndExtent(native.textNode(2), 0, native.textNode(2), 8); dispatchEvent(new Event('resize')); selectionBridge.refresh();
  });
  assert.equal(await page.evaluate(() => getSelection().toString()), 'English ');
  const click = await position(3);
  const hit = await page.evaluate(point => ({ tag: document.elementFromPoint(point.x, point.y)?.outerHTML, text: native.textNode(2).data, point }), click);
  await page.mouse.click(click.x, click.y); await page.waitForTimeout(80);
  const clicked = await page.evaluate(() => ({ last: events.filter(value => value.type === 'selection').at(-1), focus: document.hasFocus(), collapsed: getSelection().isCollapsed,
    offset: getSelection().focusOffset, node: getSelection().focusNode?.nodeName, parent: getSelection().focusNode?.parentElement?.tagName,
    actual: selectionBridge.sourcePoint(getSelection().focusNode, getSelection().focusOffset) }));
  assert.equal(clicked.last.activeUtf16, 23, JSON.stringify({ clicked, hit }));
  await page.evaluate(() => {
    selectionBridge.suspend(); apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, '中文选区。', [[0, 5, 0, 5]])])]) }]); selectionBridge.refresh();
    getSelection().setBaseAndExtent(native.textNode(2), 0, native.textNode(2), 4);
  });
  await page.waitForTimeout(80);
  const translated = await page.evaluate(() => events.filter(value => value.type === 'selection').at(-1));
  assert.equal(translated.anchorUtf16, 0); assert.equal(translated.activeUtf16, 4); assert.equal(translated.renderRevision, 1);
  if (process.env.MARKIT_QA_DIR) await page.screenshot({ path: require('node:path').join(process.env.MARKIT_QA_DIR, 'native-selection.png') });
});
