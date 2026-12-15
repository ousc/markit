'use strict';
const fs = require('node:fs/promises');
const path = require('node:path');
const { randomBytes } = require('node:crypto');
const escape = value => String(value).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
async function resolveExecutable(command, root, environment = {}) {
  let executable = command.replace(/\$\{workspaceFolder\}/g, root);
  if (path.isAbsolute(executable) || /[/\\]/.test(executable)) {
    const file = path.resolve(root, executable);
    if (await fs.stat(file).then(stat => stat.isFile(), () => false)) return file;
    throw Object.assign(new Error('Configured Markit executable was not found.'), { code: 'MARKIT_EXECUTABLE' });
  }
  const env = { ...process.env, ...environment };
  const searchPath = Object.entries(environment).find(([key]) => key.toLowerCase() === 'path')?.[1] ||
    Object.entries(process.env).find(([key]) => key.toLowerCase() === 'path')?.[1] || '';
  const extensions = process.platform === 'win32' ? (path.extname(executable) ? [''] : (env.PATHEXT || '.EXE;.CMD;.BAT;.COM').split(';')) : [''];
  for (const directory of searchPath.split(path.delimiter)) for (const extension of extensions) {
    const candidate = path.join(directory.replace(/^"|"$/g, ''), executable + extension);
    try { if ((await fs.stat(candidate)).isFile()) return candidate; } catch { /* Search the next PATH entry. */ }
  }
  throw Object.assign(new Error('Markit executable was not found. Select Executable or configure markit.environment PATH.'), { code: 'MARKIT_EXECUTABLE' });
}
async function assetDirectory(executable) {
  const assets = path.join(path.dirname(executable), 'assets');
  try { if ((await fs.stat(path.join(assets, 'js', 'markit.bundle.js'))).isFile()) return assets; } catch { /* Report complete distribution requirement. */ }
  throw Object.assign(new Error('Markit needs its complete assets directory next to the executable.'), { code: 'MARKIT_ASSETS' });
}
function resourceBases(webview, uri, { file, projectRoot, assets }) {
  const directoryUri = directory => webview.asWebviewUri(uri.file(directory)).toString().replace(/\/?$/, '/');
  return { document: directoryUri(path.dirname(file)), project: directoryUri(projectRoot), assets: directoryUri(assets) };
}
function setupShell(reason, chinese) {
  const nonce = randomBytes(18).toString('hex');
  const heading = reason === 'MARKIT_ASSETS'
    ? (chinese ? '缺少 Markit 资源文件' : 'Missing Markit assets')
    : (chinese ? '找不到 Markit 可执行文件' : 'Markit executable not found');
  return `<!doctype html><html lang="${chinese ? 'zh' : 'en'}"><head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'nonce-${nonce}'; script-src 'nonce-${nonce}'">
<style nonce="${nonce}">
body{color:var(--vscode-foreground);font-family:var(--vscode-font-family);margin:0}
main{max-width:420px;padding:clamp(20px,7vw,64px);margin:8vh auto;line-height:1.65}
h1{font-size:1.35em;font-weight:600}p{margin:12px 0 22px}
code{font-family:var(--vscode-editor-font-family);color:var(--vscode-textPreformat-foreground)}
button{font:inherit;padding:6px 14px;border:0;border-radius:4px;cursor:pointer;background:var(--vscode-button-background);color:var(--vscode-button-foreground)}
button:hover{background:var(--vscode-button-hoverBackground)}
button:focus-visible{outline:2px solid var(--vscode-focusBorder);outline-offset:3px}
button+button{background:transparent;color:var(--vscode-textLink-foreground)}
button+button:hover{background:transparent;text-decoration:underline}
</style></head><body><main>
<strong>Markit Preview</strong><h1>${heading}</h1>
<p>${chinese ? '完整解压 CLI 安装包，保留同目录下的 <code>assets</code> 和运行库，然后选择 <code>markit</code>（Windows 下为 <code>markit.exe</code>）。' :
    'Extract the entire CLI archive, keeping the <code>assets</code> folder and runtime libraries. Select <code>markit</code> or <code>markit.exe</code> on Windows.'}</p>
<button id="select">${chinese ? '选择 Markit 可执行文件' : 'Select Executable'}</button>
<button id="download">${chinese ? '下载 CLI' : 'Download CLI'}</button>
<script nonce="${nonce}">
const api = acquireVsCodeApi();
document.getElementById('select').onclick = () => api.postMessage({type:'select-executable'});
document.getElementById('download').onclick = () => api.postMessage({type:'download-cli'});
</script></main></body></html>`;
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
module.exports = { escape, resolveExecutable, assetDirectory, resourceBases, setupShell, shell };
