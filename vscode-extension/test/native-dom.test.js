'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const fs = require('node:fs/promises');
const http = require('node:http');
const enabled = Boolean(process.env.MARKIT_TEST_CHROMIUM);

const { pageFor } = require('./helpers/native-browser');

test('Chromium native Text splice keeps cold DOM and rejects a broken transaction atomically', { skip: !enabled }, async t => {
  const page = await pageFor(t);
  const result = await page.evaluate(() => {
    apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, 'a😀b', [[0, 4, 0, 4]])]), element(3, 'p', [text(4, 'cold outside')])]) }]);
    const hot = native.textNode(2), cold = native.textNode(4), coldParent = cold.parentNode;
    const accepted = apply([{ op: 'textSplice', nodeId: 2, field: 'text', startUtf16: 1, endUtf16: 3, text: '中', insertedUtf16Length: 1, sourceRuns: [[0, 1, 1, 2]] }], 1, [[0, 1, 5, 1, 3, 3, 1]]);
    const html = article.innerHTML, revision = native.cursor.renderRevision;
    const rejected = apply([{ op: 'nodeTemplate', node: { nodeId: 0, type: 'element', htmlTemplate: '<p><markit-slot data-node-id="999"></markit-slot></p>', childIds: [] } }], 1);
    return { accepted, rejected, hotSame: hot === native.textNode(2), coldSame: cold === native.textNode(4) && coldParent === cold.parentNode,
      text: hot.data, stable: html === article.innerHTML && revision === native.cursor.renderRevision, resync: resyncs.at(-1)?.reason };
  });
  assert.deepEqual(result, { accepted: true, rejected: false, hotSame: true, coldSame: true, text: 'a中b', stable: true, resync: 'E_CHILD' });
});

test('Chromium protocol slots preserve table/tbody hierarchy without foster parenting', { skip: !enabled }, async t => {
  const page = await pageFor(t);
  const result = await page.evaluate(() => {
    const row = (id, cell, value) => element(id, 'tr', [element(cell, id === 2 ? 'th' : 'td', [text(cell + 1, value)])]);
    const table = { nodeId: 1, type: 'element', htmlTemplate: '<table><thead><markit-slot data-children-start="0" data-children-end="1"></markit-slot></thead><tbody><markit-slot data-children-start="1" data-children-end="2"></markit-slot></tbody></table>', childIds: [2, 5], children: [row(2, 3, 'head'), row(5, 6, 'body')] };
    const accepted = apply([{ op: 'initialize', root: element(0, 'main', [table]) }]);
    return { accepted, html: comparable(article), bodyParent: native.textNode(7).parentElement.parentElement.parentElement.tagName, slots: article.querySelectorAll('markit-slot').length };
  });
  assert.deepEqual(result, { accepted: true, html: '<main><table><thead><tr><th>head</th></tr></thead><tbody><tr><td>body</td></tr></tbody></table></main>', bodyParent: 'TBODY', slots: 0 });
});

test('Chromium same-source initialize resolves retain against old table and keeps Text/DOM', { skip: !enabled }, async t => {
  const page = await pageFor(t);
  const result = await page.evaluate(() => {
    apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, 'cold')])]) }]);
    const cold = native.textNode(2), paragraph = cold.parentNode;
    const accepted = apply([{ op: 'initialize', root: { nodeId: 0, type: 'element', htmlTemplate: '<main><markit-slot data-children="preserve"></markit-slot></main>', childIds: [1], children: [{ nodeId: 1, retain: true }] } }]);
    return { accepted, textSame: cold === native.textNode(2), paragraphSame: paragraph === cold.parentNode, reachable: article.contains(cold), html: comparable(article), revision: native.cursor.renderRevision };
  });
  assert.deepEqual(result, { accepted: true, textSame: true, paragraphSame: true, reachable: true, html: '<main><p>cold</p></main>', revision: 1 });
});

test('Chromium native header updates preserve the original bundle code controls and renderer-owned DOM', { skip: !enabled }, async t => {
  const server = http.createServer((request, response) => response.end('<!doctype html>'));
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve)); t.after(() => new Promise(resolve => server.close(resolve)));
  const page = await pageFor(t, false, `http://127.0.0.1:${server.address().port}`);
  const bundle = process.env.MARKIT_TEST_RENDERER_BUNDLE || path.resolve(__dirname, '../../markit-cli/target/release/bin/assets/js/markit.bundle.js');
  await page.addScriptTag({ path: bundle });
  const result = await page.evaluate(() => {
    const template = value => `<section class="code-container" data-source-start-byte="${value}"><pre><code class="language-json"><markit-slot data-children="preserve"></markit-slot></code></pre></section>`;
    apply([{ op: 'initialize', root: { nodeId: 0, type: 'element', htmlTemplate: template(0), childIds: [1], children: [text(1, 'cold literal')] } }]);
    const code = article.querySelector('code'), pre = code.parentNode, literal = native.textNode(1), section = article.querySelector('section');
    MarkitRenderer.enhanceCodeBlock(code);
    const button = pre.querySelector('.copy-btn');
    section.classList.add('client-interactive'); section.style.transform = 'translateX(7px)';
    const accepted = apply([{ op: 'nodeTemplate', node: { nodeId: 0, type: 'element', htmlTemplate: template(12), preserveChildren: true } }]);
    return { accepted, codeSame: code === article.querySelector('code'), preSame: pre === article.querySelector('pre'), buttonSame: !!button && button === pre.querySelector('.copy-btn') && article.contains(button),
      literalSame: literal === native.textNode(1), source: section.getAttribute('data-source-start-byte'), clientClass: section.classList.contains('client-interactive'), transform: section.style.transform };
  });
  assert.deepEqual(result, { accepted: true, codeSame: true, preSame: true, buttonSame: true, literalSame: true, source: '12', clientClass: true, transform: 'translateX(7px)' });
});

test('Chromium native maps drive exact mouse selection, echo preservation and source copy', { skip: !enabled }, async t => {
  const page = await pageFor(t, true);
  await page.evaluate(() => apply([{ op: 'initialize', root: element(0, 'main', [element(1, 'p', [text(2, 'English selectable passage 😀', [[0, 29, 7, 36]])])]) }]));
  const point = offset => page.evaluate(offset => { const range = document.createRange(); range.setStart(native.textNode(2), offset); range.collapse(true); const rect = range.getBoundingClientRect(); return { x: rect.x + 0.5, y: rect.y + rect.height / 2 }; }, offset);
  const first = await point(0), last = await point(18);
  await page.mouse.move(first.x, first.y); await page.mouse.down(); await page.mouse.move(last.x, last.y, { steps: 8 });
  await page.waitForTimeout(80);
  assert.equal(await page.evaluate(() => events.filter(event => event.type === 'selection').length), 0);
  await page.mouse.up(); await page.waitForTimeout(80);
  const result = await page.evaluate(() => {
    const selected = events.filter(event => event.type === 'selection').at(-1), before = getSelection().toString();
    selectionBridge.show(selected); dispatchEvent(new Event('resize'));
    selectionBridge.copy('source');
    return { selected, before, after: getSelection().toString(), copied: events.at(-1) };
  });
  assert.equal(result.before, 'English selectable'); assert.equal(result.after, result.before);
  assert.equal(result.selected.anchorUtf16, 7); assert.equal(result.selected.activeUtf16, 25);
  assert.equal(result.copied.mode, 'source'); assert.equal(result.copied.startUtf16, 7); assert.equal(result.copied.endUtf16, 25);
});

for (const sampleName of ['html', 'table', 'maps']) test(`Chromium actual native ${sampleName} transactions match the browser-parsed original oracle`, { skip: !enabled, timeout: 60000 }, async t => {
  const page = await pageFor(t);
  const fixture = JSON.parse(await fs.readFile(process.env.MARKIT_NATIVE_FIXTURE || path.join(__dirname, 'fixtures/native-137-transactions.json'), 'utf8'));
  for (const sample of fixture.cases.filter(value => value.name === sampleName)) {
    await page.evaluate(sample => { window.view = sample.view; native.init(view); }, sample);
    for (const step of sample.steps) {
      const result = await page.evaluate(step => {
        const ok = native.apply({ view, begin: step.begin, transaction: step.transaction, commit: {} });
        const fresh = document.createElement('template'); fresh.innerHTML = step.fresh ?? step.html;
        const container = document.createElement('div'); container.append(fresh.content);
        return { ok, actual: comparable(article), expected: container.innerHTML, resync: resyncs.at(-1)?.reason };
      }, step);
      assert.equal(result.ok, true, `${sample.name}/${step.label}: ${result.resync}`);
      assert.equal(result.actual, result.expected, `${sample.name}/${step.label}`);
      if (step.fresh) {
        const retained = await page.evaluate(() => {
          const outside = native.textEntries().find(item => item.node.data === 'outside')?.node;
          const walker = document.createTreeWalker(article, 4); let cold;
          while (walker.nextNode()) if (walker.currentNode.data.includes('cold_map_sentinel')) { cold = walker.currentNode; break; }
          const outsideId = native.textEntries().find(item => item.node === outside)?.id;
          if (!window.coldCapture) window.coldCapture = { outside, outsideId, outsideParent: outside?.parentNode, cold, coldParent: cold?.parentNode };
          const before = window.coldCapture;
          return { outsideSame: !before.outside || before.outside === outside && before.outsideParent === outside.parentNode && article.contains(outside),
            outsideId, oldOutsideId: before.outsideId, oldOutsideRemoved: !native.nodes.has(before.outsideId) && !article.contains(before.outside),
            codeSame: !before.cold || before.cold === cold && before.coldParent === cold.parentNode && article.contains(cold) };
        });
        if (sample.name === 'table' && /table-(insert|remove)-row/.test(step.label)) {
          // Native Table structural recovery consumes through EOF here. Root
          // reviewed the old-ID change: this is not an unchanged native unit.
          assert.notEqual(retained.outsideId, retained.oldOutsideId);
          assert.equal(retained.oldOutsideRemoved, true, 'install the true new native topology, never match equal text to the old ID');
        } else assert.equal(retained.outsideSame, true, `${sample.name}/${step.label}: cold outside DOM identity`);
        assert.equal(retained.codeSame, true, `${sample.name}/${step.label}: cold native row/token DOM identity`);
      }
    }
    if (process.env.MARKIT_QA_DIR) { await fs.mkdir(process.env.MARKIT_QA_DIR, { recursive: true }); await page.screenshot({ path: path.join(process.env.MARKIT_QA_DIR, `${sample.name}.png`), fullPage: true }); }
  }
});
