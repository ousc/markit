'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');

// Only the preview.js adapter is under test. Native transaction staging/DOM,
// IPC chunk assembly and Host received/applied cursors have their own tests.
// This spy neither parses HTML nor implements another transaction consumer.
function harness() {
  const elements = new Map(['article','loading','updating','error','data'].map(name => [name, {
    hidden:true,textContent:name==='data'?'{}':'',attributes:{},setAttribute(key,value){this.attributes[key]=value;}
  }]));
  const callbacks = new Map(), messages = [], calls = [], effects = [], selection = [];
  const timers = new Map(); let now = 0, timerId = 0, frame;
  const advance = milliseconds => {
    const end = now + milliseconds;
    for (;;) {
      const due = [...timers].filter(([, timer]) => timer.at <= end).sort((a, b) => a[1].at - b[1].at)[0];
      if (!due) break;
      timers.delete(due[0]); now = due[1].at; due[1].callback();
    }
    now = end;
  };
  const identity = view => ['generation','workerEpoch','workspaceId','sessionId','documentId'].map(key=>view?.[key]).join('\n');
  const nativeView = {view:undefined,cursor:{renderRevision:-1},changedRoots:[],blockEntries:()=>[],textNode:()=>undefined,
    init(view,settings){if(identity(view)!==identity(this.view))this.cursor={renderRevision:-1};this.view=view;calls.push(['init',view,settings]);},
    apply(message){calls.push(['apply',message]);return this.accept!==false;}};
  const bridge = {reset(){selection.push('reset');},suspend(){selection.push('suspend');},refresh(){selection.push('refresh');},
    captureNative(){selection.push('capture');return 'native range';},restoreNative(value){selection.push(['restore',value]);},show(value){selection.push(['show',value]);}};
  const document = {getElementById:id=>elements.get(id.replace('markit-preview-','')),documentElement:{lang:''},addEventListener:(key,value)=>callbacks.set('document:'+key,value)};
  const window = {MarkitNativeView:{identity,create:()=>nativeView},MarkitSelection:{create:()=>bridge},
    MarkitEditEffects:{create:()=>({cancel:()=>effects.push('cancel'),run:(changes,enabled)=>effects.push(['run',changes,enabled])})},scrollTo(){}};
  const sandbox = {
    window,document,acquireVsCodeApi:()=>({postMessage:value=>messages.push(value),setState(){}}),
    addEventListener:(key,value)=>callbacks.set(key,value),performance:{now:()=>now},scrollY:0,
    requestAnimationFrame:callback=>{frame=callback;return 1;},
    setTimeout(callback,delay){timers.set(++timerId,{callback,at:now+delay});return timerId;},clearTimeout:id=>timers.delete(id)
  };
  vm.runInNewContext(fs.readFileSync(path.join(__dirname,'../media/preview.js'),'utf8'), sandbox);
  return {elements,messages,calls,effects,selection,nativeView,document,advance,scroll(y = 0){sandbox.scrollY = y; callbacks.get('scroll')();},
    send:message=>callbacks.get('message')({data:message})};
}
const view = {generation:1,workerEpoch:'worker',workspaceId:'workspace',sessionId:'session',documentId:'doc'};
const initialize = h => h.send({type:'init',view,settings:{language:'en',editEffects:false}});

test('native first-load/update status stays English, accessible and scoped to the active view',()=>{
  const h=harness();initialize(h);
  h.send({type:'status',view,busy:true});
  assert.equal(h.elements.get('article').attributes['aria-busy'],'true');
  assert.equal(h.elements.get('loading').hidden,false);assert.equal(h.elements.get('loading').textContent,'Loading preview…');
  assert.equal(h.elements.get('updating').hidden,true);
  h.nativeView.cursor.renderRevision=0;
  h.send({type:'status',view,busy:true});
  assert.equal(h.elements.get('loading').hidden,true);assert.equal(h.elements.get('updating').hidden,true);
  h.advance(199); assert.equal(h.elements.get('updating').hidden,true,'fast updates do not flash a badge');
  h.send({type:'status',view,busy:false}); h.advance(1);
  assert.equal(h.elements.get('updating').hidden,true,'completion cancels the pending badge');
  h.send({type:'status',view,busy:true}); h.advance(199);
  assert.equal(h.elements.get('updating').hidden,true); h.advance(1);
  assert.equal(h.elements.get('updating').hidden,false);
  assert.equal(h.elements.get('updating').textContent,'Updating preview…');
  h.send({type:'status',view:{...view,generation:0},busy:false,error:'stale'});
  assert.equal(h.elements.get('updating').hidden,false);assert.equal(h.elements.get('error').hidden,true);
  h.send({type:'status',view,busy:false,error:'Native computation failed.'});
  assert.equal(h.elements.get('article').attributes['aria-busy'],'false');assert.equal(h.elements.get('updating').hidden,true);
  assert.equal(h.elements.get('error').textContent,'Native computation failed.');assert.equal(h.elements.get('error').hidden,false);
});

test('preview delegates each complete native transaction unchanged and never manufactures a DOM acknowledgement',()=>{
  const h=harness();initialize(h);
  const message={type:'transaction',view,begin:{targetRenderRevision:0},transaction:{operations:[]},commit:{phase:'commit'}};
  h.send(message);
  assert.equal(h.calls.filter(call=>call[0]==='apply').length,1);assert.equal(h.calls.at(-1)[1],message);
  assert.equal(h.messages.filter(value=>value.type==='applied').length,0,'only the native DOM owner can acknowledge application');
  assert.equal(h.effects.filter(value=>Array.isArray(value)&&value[0]==='run').length,1);
  assert.equal(h.effects.at(-1)[2],false,'settings flow to the existing edit-effects implementation');
  h.nativeView.accept=false;h.send({...message,begin:{targetRenderRevision:1}});
  assert.equal(h.effects.filter(value=>Array.isArray(value)&&value[0]==='run').length,1,'rejected candidate never animates');
  assert.equal(h.selection.filter(value=>Array.isArray(value)&&value[0]==='restore').length,1);
  h.send({...message,view:{...view,sessionId:'closed-session'}});
  assert.equal(h.calls.filter(call=>call[0]==='apply').length,2,'stale session is rejected before touching native DOM owner');
});

test('same-view settings preserve native selection; document switch resets it before any new transaction',()=>{
  const h=harness();initialize(h);assert.equal(h.selection.filter(value=>value==='reset').length,1);
  h.send({type:'init',view,settings:{language:'zh'}});
  assert.equal(h.selection.filter(value=>value==='reset').length,1);assert.equal(h.document.documentElement.lang,'zh');
  const select={type:'select',view,sourceVersion:1,renderRevision:0,anchorUtf16:1,activeUtf16:2};h.send(select);
  assert.equal(h.selection.at(-1)[1],select,'selection rules remain delegated to their native-map owner');
  h.nativeView.cursor.renderRevision=0; h.send({type:'status',view,busy:true}); h.advance(199);
  h.send({type:'init',view:{...view,generation:2,sessionId:'next-session'},settings:{language:'en'}});
  h.advance(1); assert.equal(h.elements.get('updating').hidden,true,'old-view timer cannot show a badge after the switch');
  assert.equal(h.selection.filter(value=>value==='reset').length,2);
  assert.equal(h.effects.filter(value=>value==='cancel').length,2);
});

test('scrolling pauses progressive DOM growth and releases queued transactions in order', () => {
  const h = harness(); initialize(h);
  h.nativeView.cursor = { sourceVersion: 0, renderEpoch: 0, renderRevision: 0 };
  const continuation = { type: 'transaction', view, begin: { sourceVersion: 0, renderEpoch: 0 }, transaction: { operations: [] } };
  const edit = { ...continuation, begin: { sourceVersion: 1, renderEpoch: 0 } };
  h.scroll();
  h.send(continuation);
  h.advance(100);
  h.scroll();
  h.send(edit);
  h.advance(119);
  assert.equal(h.calls.filter(call => call[0] === 'apply').length, 0);
  h.advance(1);
  assert.deepEqual(h.calls.filter(call => call[0] === 'apply').map(call => call[1]), [continuation, edit]);
});

test('preview scrolling continuously tracks the latest offset and ignores stale editor reveals', () => {
  const h = harness(); initialize(h);
  h.nativeView.cursor = { sourceVersion: 0, renderRevision: 1 };
  let scans = 0, top = 0;
  const node = { closest: () => null, matches: () => true,
    getBoundingClientRect: () => ({ top, bottom: top + 100, height: 100 }) };
  h.nativeView.blockEntries = () => { scans++; return [{ node, start: 0, end: 100 }]; };
  const positions = () => h.messages.filter(m => m.type === 'scroll').map(m => m.offsetUtf16);
  for (const y of [10, 20, 30, 40, 35, 30]) {
    top = -y; h.scroll(y);
    h.send({ type: 'scroll', view, ...h.nativeView.cursor, offsetUtf16: 0 });
    h.advance(16);
    if (y === 20) assert.deepEqual(positions(), [44]);
  }
  assert.deepEqual(positions(), [44, 64, 54]);
  assert.equal(scans, 1);
});
