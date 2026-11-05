'use strict';
const fs = require('node:fs/promises');
const path = require('node:path');
const { randomBytes } = require('node:crypto');
const escape = value => String(value).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
async function resolveExecutable(command, root, environment = {}) {
  let executable = command.replace(/\$\{workspaceFolder\}/g, root);
  if (path.isAbsolute(executable) || /[/\\]/.test(executable)) return path.resolve(root, executable);
  const env = { ...process.env, ...environment };
  const searchPath = Object.entries(environment).find(([key]) => key.toLowerCase() === 'path')?.[1] ||
    Object.entries(process.env).find(([key]) => key.toLowerCase() === 'path')?.[1] || '';
  const extensions = process.platform === 'win32' ? (path.extname(executable) ? [''] : (env.PATHEXT || '.EXE;.CMD;.BAT;.COM').split(';')) : [''];
  for (const directory of searchPath.split(path.delimiter)) for (const extension of extensions) {
    const candidate = path.join(directory.replace(/^"|"$/g, ''), executable + extension);
    try { if ((await fs.stat(candidate)).isFile()) return candidate; } catch { /* Search the next PATH entry. */ }
  }
  throw new Error('Markit executable was not found. Select Executable or configure markit.environment PATH.');
}
async function assetDirectory(executable) {
  const assets = path.join(path.dirname(executable), 'assets');
  try { if ((await fs.stat(path.join(assets, 'js', 'markit.bundle.js'))).isFile()) return assets; } catch { /* Report complete distribution requirement. */ }
  throw new Error('Markit needs its complete assets directory next to the executable.');
}
function resourceBases(webview, uri, { file, projectRoot, assets }) {
  const directoryUri = directory => webview.asWebviewUri(uri.file(directory)).toString().replace(/\/?$/, '/');
  return { document: directoryUri(path.dirname(file)), project: directoryUri(projectRoot), assets: directoryUri(assets) };
}
function shell(webview, uri, extensionUri, assets) {
  const nonce = randomBytes(18).toString('hex');
  const local = file => escape(webview.asWebviewUri(uri.file(file)).toString());
  const media = name => escape(webview.asWebviewUri(uri.joinPath(extensionUri, 'media', name)).toString());
  const csp = webview.cspSource;
  return '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<meta http-equiv="Content-Security-Policy" content="default-src \'none\'; img-src ' + csp + ' https: data:; font-src ' + csp +
    ' data: https:; style-src ' + csp + ' https: \'unsafe-inline\'; script-src ' + csp + ' \'nonce-' + nonce + '\';">' +
    '<link rel="stylesheet" href="' + local(path.join(assets, 'themes', 'arctic', 'styles.css')) + '">' +
    '<link rel="stylesheet" href="' + local(path.join(assets, 'css', 'katex.min.css')) + '">' +
    '<style>html{overflow-anchor:none;scroll-behavior:auto!important}html,body{margin:0;padding:0;min-width:0;height:auto!important}' +
    '.content{box-sizing:border-box;max-width:1000px;margin:auto;padding:24px 32px}.chapter-navigation,.article-extra{display:none!important}' +
    '#markit-preview-loading,#markit-preview-updating,#markit-preview-error{position:fixed;z-index:100;right:12px;padding:8px 12px;' +
    'background:var(--vscode-editor-background,#fff);color:var(--vscode-editor-foreground,#333);font:13px sans-serif;border-radius:4px}' +
    '#markit-preview-loading{top:12px}#markit-preview-updating,#markit-preview-error{bottom:12px}' +
    '#markit-preview-error{color:var(--vscode-errorForeground)}[hidden]{display:none!important}' +
    '#markit-preview-loading:before{content:"";display:inline-block;width:12px;height:12px;margin-right:8px;border:2px solid currentColor;' +
    'border-right-color:transparent;border-radius:50%;animation:spin .8s linear infinite}@keyframes spin{to{transform:rotate(360deg)}}' +
    '@media(prefers-reduced-motion:reduce){#markit-preview-loading:before{animation:none}}@media(max-width:600px){.content{padding:16px}}</style>' +
    '<script defer src="' + local(path.join(assets, 'js', 'markit.bundle.js')) + '"></script>' +
    ['native-view.js', 'selection.js', 'edit-effects.js', 'preview.js'].map(name => '<script defer src="' + media(name) + '"></script>').join('') +
    '</head><body><main class="content" id="markit-preview-article" aria-busy="true"></main>' +
    '<div id="markit-preview-loading" role="status" aria-live="polite">Loading preview…</div>' +
    '<div id="markit-preview-updating" role="status" hidden>Updating…</div><div id="markit-preview-error" role="alert" hidden></div>' +
    '<script type="application/json" id="markit-preview-data">{"generation":0}</script></body></html>';
}
module.exports = { escape, resolveExecutable, assetDirectory, resourceBases, shell };
