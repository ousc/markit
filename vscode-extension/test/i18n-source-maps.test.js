'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { nativeWorkspace } = require('./helpers/native-worker');
const { mapPoint } = require('../media/native-view');

test('actual worker i18n source maps remain physical through target switches, prefix commits and old snapshots', { skip: !process.env.MARKIT_TEST_BINARY, timeout: 90000 }, async t => {
  const source = '# 标题:en{English heading}:\r\n\r\n:{Universal 😀}:\r\n\r\n:::en\r\nEnglish paragraph 😀\r\n\r\n- English list\r\n\r\n> English quote\r\n\r\n```text\r\nEnglish code\r\n```\r\n:::\r\n\r\n:::ja\r\n日本語の本文😀\r\n:::\r\n';
  const fixture = await nativeWorkspace(t, { format: 'website', codeBlock: { enabled: false }, i18n: { default: 'zh', target: 'zh' }, heading: { number: { enabled: false } }, summary: [{ file: 'markit.md', showDrafts: false }] }, { 'markit.md': '- [Page](page.md)\n', 'page.md': source });
  const document = await fixture.open('page.md'); await fixture.flush(document);
  const old = document.state, oldJson = JSON.stringify([...old.nodes]);
  const markers = { zh: ['标题', 'Universal 😀'], en: ['English heading', 'Universal 😀', 'English paragraph 😀', 'English list', 'English quote', 'English code'], ja: ['Universal 😀', '日本語の本文😀'] };
  for (const language of ['en', 'ja', 'zh', 'en']) {
    const changes = await fixture.language(document, language);
    assert.equal(document.sourceVersion, document.response.sourceVersion);
    assert(changes.length > 0);
    for (const marker of markers[language]) {
      const found = [...document.state.nodes.values()].find(record => record.type === 'text' && !record.hidden && record.text.includes(marker));
      assert(found, `${language}: actual selected Text for ${marker}`);
      const start = found.text.indexOf(marker), expected = source.indexOf(marker);
      assert.equal(mapPoint(found.sourceRuns, start), expected, `${language}: ${marker} physical UTF16 start; native=${JSON.stringify(found)}`);
      assert.equal(mapPoint(found.sourceRuns, start + marker.length), expected + marker.length);
    }
    assert.equal(JSON.stringify([...old.nodes]), oldJson, 'published old nodes/maps are immutable across target switches');
  }
});
