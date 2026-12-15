'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const { harness, until } = require('./helpers/extension-host-harness');

test('preview offers setup before worker startup and resumes after choosing a complete CLI', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'markit-setup-'));
  const file = path.join(root, 'markit');
  await fs.writeFile(file, 'fixture');
  let picked, dialogs = 0;
  const h = harness({ root, saved: true, setup: { environment: { PATH: path.join(root, 'empty') } },
    showOpenDialog: async () => { dialogs++; return picked; } });
  t.after(async () => { await h.dispose(); await fs.rm(root, { recursive: true, force: true }); });
  await h.commands.get('markit.preview')();
  assert.match(h.panel.webview.html, /Select Executable/);
  assert.equal(h.clients.length, 0);
  h.receive({type:'download-cli'});
  assert.deepEqual(h.notifications, ['https://markit.cangjie.design/#download']);
  h.receive({type:'select-executable'});
  await until(() => dialogs === 1);
  assert.match(h.panel.webview.html, /Select Executable/);
  picked = [{fsPath: file}];
  h.receive({type:'select-executable'});
  await until(() => h.panel.webview.html.includes('Missing Markit assets'));
  await fs.mkdir(path.join(root,'assets/js'),{recursive:true});
  await fs.writeFile(path.join(root,'assets/js/markit.bundle.js'),'');
  h.receive({type:'select-executable'});
  await until(() => h.posted.some(m => m.type === 'transaction'));
  assert.match(h.panel.webview.html, /markit-preview-article/);
  h.receive({type:'select-executable'});
  assert.equal(dialogs, 3);
});

test('stale absolute path opens the same configuration screen', async t => {
  const h = harness({ setup: { executablePath: path.resolve('missing-cli-fixture/markit') } });
  t.after(() => h.dispose());
  await h.commands.get('markit.preview')();
  assert.match(h.panel.webview.html, /Select Executable/);
  assert.equal(h.clients.length, 0);
});
