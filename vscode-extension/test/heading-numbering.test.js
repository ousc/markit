'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { execFile } = require('node:child_process');
const { promisify } = require('node:util');
const { nativeWorkspace } = require('./helpers/native-worker');
const execute = promisify(execFile);

// Read the original renderer's heading attributes; never derive a number,
// slug or navigation order in the editor. The native tree owns those facts.
function headingHeaders(html) {
  return [...html.matchAll(/<h([1-6])\b([^>]*)>/g)].flatMap(match => {
    const number = /\bdata-number="([^"]*)"/.exec(match[2]);
    if (!number) return [];
    return [{ level: Number(match[1]), number: number[1].trim(), id: /\bid="([^"]*)"/.exec(match[2])?.[1] }];
  });
}
function nativeHeadings(state) {
  const result = [];
  const visit = id => {
    const node = state.nodes.get(id); assert(node);
    if (node.hidden) return;
    if (node.type === 'element') result.push(...headingHeaders(node.htmlTemplate));
    for (const child of node.childIds.slice(node.childStart || 0, node.childEnd)) visit(child);
  };
  visit(state.root); return result;
}

test('actual worker numbering matches original website Summary/reset/language order and unlisted/no-navigation fallback', { skip: !process.env.MARKIT_TEST_BINARY, timeout: 120000 }, async t => {
  const original = { title: 'Numbering', format: 'website', theme: 'arctic', codeBlock: { enabled: false },
    heading: { number: { enabled: true, resetFor: 'never', startFrom: [4, 1, 1, 1, 1, 1] } },
    i18n: { default: 'zh', target: 'zh', summary: { zh: ['正文', '附录'], en: ['Docs', 'Appendix'] } },
    summary: [{ file: 'markit.md', showDrafts: false }, { file: 'appendix.md', showDrafts: false }] };
  const files = { 'markit.md': '- [第一章:en{First}:](chapters/z-first.md)\n- [第二章:en{Second}:](chapters/a-second.md)\n<!-- homepage -->\n# 首页\n',
    'appendix.md': '- [附录:en{Appendix}:](appendix/third.md)\n',
    'chapters/z-first.md': '# 第一章:en{First}:\n\n## 第一节:en{First section}:\n',
    'chapters/a-second.md': '# 第二章:en{Second}:\n\n## 第二节:en{Second section}:\n',
    'appendix/third.md': '# 附录:en{Appendix}:\n', 'unlisted.md': '# 草稿:en{Draft}:\n' };
  for (const resetFor of ['never', 'directory', 'always']) {
    await t.test(resetFor, async t => {
      const config = { ...original, heading: { number: { ...original.heading.number, resetFor } } };
      const fixture = await nativeWorkspace(t, config, files), document = await fixture.open('chapters/a-second.md');
      await fixture.flush(document);
      const old = document.state, oldJson = JSON.stringify([...old.nodes]);
      for (const language of ['zh', 'en']) {
        const changes = await fixture.language(document, language);
        const fullConfig = await fixture.put(`full-${language}.json`, JSON.stringify({ ...config, i18n: { ...config.i18n, target: language } }));
        const output = path.join(fixture.root, `full-${language}`);
        await execute(process.env.MARKIT_TEST_BINARY, ['render', '-i', fixture.root, '-o', output, '-c', fullConfig, '-j', '1'], { timeout: 30000, maxBuffer: 4 * 1024 * 1024 });
        const full = await fs.readFile(path.join(output, language, 'chapters/a-second.html'), 'utf8');
        assert.deepEqual(nativeHeadings(document.state), headingHeaders(full), `${resetFor}/${language}: original full website headings`);
        assert.equal(nativeHeadings(document.state)[0].number, resetFor === 'always' ? '4' : '5');
        assert(changes.length > 0); assert.equal(JSON.stringify([...old.nodes]), oldJson, 'old native heading snapshot remains immutable');
      }
      if (resetFor === 'never') {
        await fixture.request('document/close', document.identity);
        const third = await fixture.open('appendix/third.md'); await fixture.flush(third); assert.equal(nativeHeadings(third.state)[0].number, '6');
        await fixture.request('document/open', { workspaceId: fixture.workspace, uri: path.join(fixture.root, 'unlisted.md'), version: 0, text: files['unlisted.md'] }, 'E_NOT_OPEN');
      }
    });
  }
  await t.test('explicit empty Summary has no UI owner', async t => {
    const fixture = await nativeWorkspace(t, { ...original, summary: [], i18n: { ...original.i18n, summary: { zh: [], en: [] } } }, files, { expectedProjects: 0 });
    await fixture.request('document/open', { workspaceId: fixture.workspace, uri: path.join(fixture.root, 'unlisted.md'), version: 0, text: files['unlisted.md'] }, 'E_NOT_OPEN');
  });
  await t.test('explicit draft membership keeps unlisted numbering after the project menus', async t => {
    const fixture = await nativeWorkspace(t, { ...original, summary: original.summary.map(entry => ({ ...entry, showDrafts: true })) }, files);
    const document = await fixture.open('unlisted.md'); await fixture.flush(document); await fixture.language(document, 'en');
    assert.equal(nativeHeadings(document.state)[0].number, '7');
  });
  await t.test('a real draft input without navigation links starts at the configured number', async t => {
    const config = { ...original, summary: [{ file: 'markit.md', showDrafts: true }],
      i18n: { ...original.i18n, summary: { zh: ['正文'], en: ['Docs'] } } };
    const fixture = await nativeWorkspace(t, config, { 'markit.md': '# Project\n', 'unlisted.md': files['unlisted.md'] });
    const document = await fixture.open('unlisted.md'); await fixture.flush(document); await fixture.language(document, 'en');
    assert.equal(nativeHeadings(document.state)[0].number, '4');
  });
});
