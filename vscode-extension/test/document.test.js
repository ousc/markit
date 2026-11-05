'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs/promises'),os=require('node:os'),path=require('node:path');
const {shell,resourceBases,resolveExecutable,assetDirectory}=require('../src/document');
test('trusted shell contains only native view entrypoints and no full source/website payload',()=>{
  const uri={file:fsPath=>({fsPath,toString:()=>fsPath}),joinPath:(root,...parts)=>({toString:()=>path.join(root.fsPath,...parts)})};
  const webview={cspSource:'webview-resource:',asWebviewUri:value=>({toString:()=> 'safe://'+value.toString()})};
  const assets=path.resolve('binary/assets'),html=shell(webview,uri,{fsPath:path.resolve('vscode-extension')},assets);
  assert.match(html,/default-src 'none'/);assert.match(html,/nonce-/);
  assert(html.indexOf('native-view.js')<html.indexOf('selection.js'));assert(html.indexOf('selection.js')<html.indexOf('preview.js'));
  assert.match(html,/markit-preview-article/);assert.match(html,/styles\.css/);
  assert.doesNotMatch(html,/markit-page-markdown-source|source-hex|<nav|<footer|preview-stream/);
  assert.deepEqual(resourceBases(webview,uri,{file:path.resolve('docs/page.md'),projectRoot:path.resolve('docs'),assets}),
    {document:'safe://'+path.resolve('docs')+'/',project:'safe://'+path.resolve('docs')+'/',assets:'safe://'+assets+'/'});
});
test('executable and complete assets resolution preserves configured environment and workspace-relative paths',async t=>{
  const root=await fs.mkdtemp(path.join(os.tmpdir(),'markit-assets-'));t.after(()=>fs.rm(root,{recursive:true,force:true}));
  const name=process.platform==='win32'?'markit.exe':'markit',exe=path.join(root,'bin',name);
  await fs.mkdir(path.dirname(exe));await fs.writeFile(exe,'fixture');
  assert.equal(await resolveExecutable('./bin/'+name,root),exe);
  assert.equal(await resolveExecutable('$'+'{workspaceFolder}/bin/'+name,root),exe);
  assert.equal(await resolveExecutable(name,root,{PATH:path.dirname(exe)}),exe);
  await assert.rejects(assetDirectory(exe),/complete assets/);
  await fs.mkdir(path.join(root,'bin/assets/js'),{recursive:true});await fs.writeFile(path.join(root,'bin/assets/js/markit.bundle.js'),'');
  assert.equal(await assetDirectory(exe),path.join(root,'bin/assets'));
});
