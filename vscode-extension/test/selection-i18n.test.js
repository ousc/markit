'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { pageFor } = require('./helpers/native-browser');
const enabled = Boolean(process.env.MARKIT_TEST_CHROMIUM);

test('native language maps keep translated physical offsets and require the applied render revision', { skip: !enabled }, async t => {
  const page = await pageFor(t, true);
  const result = await page.evaluate(() => {
    const zh = '很长的中文默认段落😀', en = 'English selected 😀 text';
    apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, zh, [[0, zh.length, 0, zh.length]])])]) }]);
    const select = { view, sourceVersion: 0, renderRevision: 0, anchorUtf16: 38, activeUtf16: 46, echoToken: 'editor-one' };
    selectionBridge.show(select); const hidden = CSS.highlights.get('markit-selection').size;
    apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, en, [[0, en.length, 30, 30 + en.length]])])]) }]);
    const stale = selectionBridge.show(select);
    const current = selectionBridge.show({ ...select, renderRevision: 1, echoToken: 'editor-two' });
    const range = [...CSS.highlights.get('markit-selection')][0];
    return { hidden, stale, current, first: range.startOffset, last: range.endOffset,
      forward: selectionBridge.sourcePoint(native.textNode(2), 8), reverse: selectionBridge.sourcePoint(native.textNode(2), 16, true) };
  });
  assert.deepEqual(result, { hidden: 0, stale: false, current: true, first: 8, last: 16, forward: 38, reverse: 46 });
});

test('native pointer drag ignores host echoes; genuine editor clear is one-shot and stale actions are ignored', { skip: !enabled }, async t => {
  const page = await pageFor(t, true);
  const result = await page.evaluate(() => {
    const value = 'Text selected here';
    apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, value, [[0, value.length, 0, value.length]])])]) }]);
    const node = native.textNode(2), selected = getSelection(); selected.setBaseAndExtent(node, 5, node, 8);
    node.parentNode.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }));
    const message = { view, sourceVersion: 0, renderRevision: 0, anchorUtf16: 0, activeUtf16: 0, echoToken: 'editor-one' };
    selectionBridge.show(message); const dragging = selected.toString();
    document.dispatchEvent(new PointerEvent('pointerup', { bubbles: true }));
    selectionBridge.show({ ...message, echoToken: 'editor-two' }); const cleared = selected.rangeCount;
    selected.setBaseAndExtent(node, 5, node, 8); selectionBridge.refresh(); dispatchEvent(new Event('resize'));
    selectionBridge.show({ ...message, echoToken: 'editor-two' }); const afterLayout = selected.toString();
    const ignored = selectionBridge.show({ ...message, view: { ...view, sessionId: 'stale' }, echoToken: 'stale' });
    return { dragging, cleared, afterLayout, ignored, last: selected.toString() };
  });
  assert.deepEqual(result, { dragging: 'sel', cleared: 0, afterLayout: 'sel', ignored: false, last: 'sel' });
});

test('native background commits restore only unchanged surviving DOM range boundaries', { skip: !enabled }, async t => {
  const page = await pageFor(t, true);
  const result = await page.evaluate(() => {
    apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, 'selected')]), element(3, 'p', [text(4, 'other')])]) }]);
    const node = native.textNode(2); getSelection().setBaseAndExtent(node, 1, node, 6); const saved = selectionBridge.captureNative();
    apply([{ op: 'nodeTemplate', node: text(4, 'changed') }]); const restored = selectionBridge.restoreNative(saved);
    const exact = getSelection().toString();
    apply([{ op: 'nodeTemplate', node: text(2, 'replacement') }]); const rejectsChanged = selectionBridge.restoreNative(saved);
    return { restored, exact, rejectsChanged };
  });
  assert.deepEqual(result, { restored: true, exact: 'elect', rejectsChanged: false });
});

test('native visible copy uses rendered selection; source copy carries only physical bounds; controls retain clipboard authority', { skip: !enabled }, async t => {
  const page = await pageFor(t, true);
  const result = await page.evaluate(() => {
    const value = 'English selected 😀';
    apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, value, [[0, value.length, 30, 30 + value.length]])])]) }]);
    const node = native.textNode(2); getSelection().setBaseAndExtent(node, 0, node, 8);
    selectionBridge.copy('visible'); const visible = events.at(-1);
    selectionBridge.copy('source'); const source = events.at(-1);
    const input = document.createElement('input'); document.body.append(input); input.focus(); const count = events.length;
    const control = selectionBridge.copy('visible'); return { visible, source, control, unchanged: count === events.length };
  });
  assert.equal(result.visible.mode, 'visible'); assert.equal(result.visible.text, 'English ');
  assert.equal(result.source.mode, 'source'); assert.equal(result.source.startUtf16, 30); assert.equal(result.source.endUtf16, 38);
  assert.equal(result.control, false); assert.equal(result.unchanged, true);
});
