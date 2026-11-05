'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),path=require('node:path');
const {inside,fileKey,workspaceRoots,projectFor,localLink,relevantFile}=require('../src/projects');
test('project helpers consume native descriptors without duplicating discovery or language files',()=>{
  const roots=workspaceRoots(['docs',path.resolve('docs')]);assert.equal(roots.length,1);
  const projects=[{projectId:'opaque-project',workspaceRoot:roots[0]}];
  assert.equal(projectFor(projects,'opaque-project'),projects[0]);assert.equal(projectFor(projects,'missing'),undefined);
  assert(inside(roots[0],path.join(roots[0],'a.md')));assert(!inside(roots[0],path.join(roots[0],'../outside.md')));
  assert.equal(fileKey(path.join(roots[0],'x','..','a.md')),fileKey(path.join(roots[0],'a.md')));
  assert(!relevantFile(path.join(roots[0],'.config','.markit-current-lang.json')));assert(!relevantFile(path.join(roots[0],'node_modules','a.md')));
});
test('resolved local links stay inside native project root; schemes and traversal cannot reach the editor',()=>{
  const root=path.resolve('docs'),project={workspaceRoot:root},record={uri:path.join(root,'chapters','one.md')};
  assert.deepEqual(localLink(record,project,'two.html#here'),{file:path.join(root,'chapters','two.md'),fragment:'here'});
  assert.deepEqual(localLink(record,project,'../other.html'),{file:path.join(root,'other.md'),fragment:''});
  assert.deepEqual(localLink(record,project,'#title'),{fragment:'title'});
  assert.deepEqual(localLink(record,project,'https://example.com/a'),{external:'https://example.com/a'});
  for(const link of ['../../../outside.html','command:run','javascript:alert(1)','file:///secret.md','//remote/a.html','%broken.html'])
    assert.equal(localLink(record,project,link),undefined);
});
