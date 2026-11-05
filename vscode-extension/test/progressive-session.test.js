'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');
const path = require('node:path');
const { SessionHost } = require('../src/session');
const { stage } = require('../media/native-view');
const tick = () => new Promise(resolve => setImmediate(resolve));
const deferred = () => { let resolve, reject; const promise = new Promise((a,b) => { resolve=a; reject=b; }); return {promise,resolve,reject}; };
const blank = () => ({nodes:new Map(),parents:new Map(),history:[],version:-1});
function editor(name='a.md') { return {uri:{fsPath:path.resolve(name)},version:7,reads:0,getText(){this.reads++;return 'same source';}}; }
// A controllable request transport, not a parser/renderer: tests supply complete typed transactions.
class Client extends EventEmitter {
  constructor(){ super();this.calls=[];this.docs=new Map();this.waiting=new Map();this.sequence=0;this.nextSession=0; }
  async start(){ return {workerEpoch:'worker-1',code:'OK'}; }
  request(method,fields){
    const id='request-'+(++this.sequence), gate=deferred();
    const call={id,method,fields,gate};this.calls.push(call);
    Promise.resolve().then(async()=>{
      try {
        if(this.handle){const answer=await this.handle(call);if(answer!==undefined){gate.resolve(answer);return;}}
        if(method==='workspace/open'){gate.resolve({code:'OK',result:{workspaceId:'workspace-1',projects:[{projectId:'project-1',languages:['en','zh']}]}});return;}
        if(method==='document/open'){
          const n=++this.nextSession,r={sourceVersion:1,parseVersion:1,contextVersion:0,result:{sessionId:'session-'+n,documentId:'document-'+n,projectId:'project-1',language:'en',hasSavedLanguage:true}};
          this.docs.set(fields.uri,r);gate.resolve({code:'OK',...r});return;
        }
        const r=this.docs.get(fields.uri);
        if(method==='document/change'){assert.equal(fields.baseVersion,r.sourceVersion);r.sourceVersion++;r.contextVersion++;gate.resolve({code:'OK',...r,result:{sourceDamage:[]}});return;}
        if(method==='document/flush'||method==='resync'){this.waiting.set(id,call);this.emit('compute',call);return;}
        if(method==='cancel'){const pending=this.waiting.get(fields.targetRequestId);if(pending){pending.gate.resolve({code:'E_CANCELLED'});this.waiting.delete(pending.id);}gate.resolve({code:'CANCELLED'});return;}
        if(method==='document/close')this.docs.delete(fields.uri);
        gate.resolve({code:'OK',result:{language:fields.language,invalidatedDocuments:[]}});
      }catch(error){gate.reject(error);}
    });
    return {id,completion:gate.promise};
  }
  finish(call,response={}){this.waiting.delete(call.id);call.gate.resolve({...this.docs.get(call.fields.uri),code:'COMMITTED',...response});}
  async dispose(){this.closed=true;for(const call of this.waiting.values())call.gate.resolve({code:'E_CANCELLED'});this.waiting.clear();}
}
async function fixture(t,{post,client=new Client()}={}){
  const posted=[],failures=[],host=new SessionHost({roots:[process.cwd()],client,debounceMs:0,postMessage:async message=>{posted.push(message);return post?post(message):true;}});
  host.on('failure',error=>failures.push(error));host.scheduler.pause();t.after(()=>host.dispose());
  const doc=editor(),record=await host.show(doc);await host.setReady();host.scheduler.pause();
  return {host,client,doc,record,posted,failures};
}
function computing(f){ const ready=new Promise(resolve=>f.client.once('compute',resolve));const done=f.host.flush();return ready.then(call=>({call,done})); }
function tx(f,call,{base=-1,target=0,text='First viewport',source=f.record.sourceVersion,baseSource=source,initialize=base===-1,epoch=0}={}){
  const begin={workerEpoch:f.host.workerEpoch,workspaceId:f.host.workspaceId,sessionId:f.record.sessionId,documentId:f.record.documentId,
    requestId:call.id,sourceVersion:source,parseVersion:source,contextVersion:source-1,renderEpoch:epoch,baseRenderRevision:base,targetRenderRevision:target};
  const node={nodeId:2,type:'text',text};
  const operations=initialize?[{op:'initialize',root:{nodeId:1,type:'element',htmlTemplate:'<p><markit-slot data-children="preserve"></markit-slot></p>',children:[node],childIds:[2]}}]:[{op:'nodeTemplate',node}];
  return {begin,transaction:{documentId:f.record.documentId,coordinate:'logical-text-utf8',baseVersion:baseSource,targetVersion:source,sourceDamage:[],operations},commit:{phase:'commit'}};
}
function applied(f,message,view=f.host.view()) {const b=message.begin;return f.host.applied({view,sourceVersion:b.sourceVersion,contextVersion:b.contextVersion,renderEpoch:b.renderEpoch,renderRevision:b.targetRenderRevision});}
async function publish(f,call,options){const value=tx(f,call,options);f.client.emit('transaction',value);await f.host.outgoing;return value;}

test('first and later committed prefixes are delivered before terminal; postMessage is not a DOM acknowledgement',async t=>{
  const f=await fixture(t),statuses=[];f.host.on('status',value=>statuses.push(value));
  const {call,done}=await computing(f);
  const first=await publish(f,call,{});
  assert.equal(f.record.receivedRevision,0);assert.equal(f.record.applied,undefined);assert(f.record.flushTicket);
  const one=stage(blank(),first.transaction);assert.equal(one.nodes.get(2).text,'First viewport');
  assert(applied(f,first));
  const last=await publish(f,call,{base:0,target:1,text:'Complete page'});
  const two=stage(one,last.transaction);assert.equal(two.nodes.get(2).text,'Complete page');
  f.client.finish(call,{code:'COMMITTED',result:{renderRevision:1}});await done;
  assert.equal(statuses.at(-1).busy,true,'terminal cannot claim unapplied DOM');
  assert(applied(f,last));assert.equal(statuses.at(-1).busy,false);
  assert.equal(f.posted.filter(m=>m.type==='transaction').length,2);
});

test('cancel after an accepted edit preserves old applied snapshot and the source ACK; the next flush continues',async t=>{
  const f=await fixture(t);let current=await computing(f);
  const first=await publish(f,current.call,{});let state=stage(blank(),first.transaction);assert(applied(f,first));
  f.client.finish(current.call,{result:{renderRevision:0}});await current.done;
  const old=state,oldText=state.nodes.get(2);f.doc.version=12;
  await f.host.change(f.doc,[{rangeOffset:0,rangeLength:1,text:'S'}]);f.host.scheduler.pause();
  current=await computing(f);await f.host.cancel();await current.done;
  assert.equal(f.record.sourceVersion,2);assert.equal(f.record.applied.sourceVersion,1);assert.equal(state,old);assert.equal(state.nodes.get(2),oldText);
  assert.equal(f.posted.filter(m=>m.type==='transaction').length,1,'no partial/aborted candidate is presented');
  current=await computing(f);const final=await publish(f,current.call,{base:0,target:1,baseSource:1,text:'Source after cancel'});
  state=stage(state,final.transaction);assert(applied(f,final));f.client.finish(current.call,{result:{renderRevision:1}});await current.done;
  assert.equal(state.nodes.get(2).text,'Source after cancel');assert.equal(f.record.applied.sourceVersion,2);assert.equal(f.doc.reads,1);
});

test('an edit arriving during open waits for its actual source ACK and never recaptures the whole buffer',async t=>{
  const client=new Client(),opened=deferred(),entered=deferred();client.handle=async call=>{if(call.method==='document/open'){entered.resolve();await opened.promise;}};
  const host=new SessionHost({roots:[process.cwd()],client});host.on('failure',error=>assert.fail(error));host.scheduler.pause();t.after(()=>host.dispose());
  const doc=editor(),show=host.show(doc);await entered.promise;doc.version=21;
  const changed=host.change(doc,[{rangeOffset:0,rangeLength:1,text:'S'}]);await tick();
  assert.equal(client.calls.filter(c=>c.method==='document/change').length,0);
  opened.resolve();const record=await show;await changed;
  const change=client.calls.find(c=>c.method==='document/change');assert.equal(change.fields.baseVersion,1);assert.equal(change.fields.newVersion,2);
  assert.equal(record.sourceVersion,2);assert.equal(record.versions.get(2),21);assert.equal(doc.reads,1);
});

test('switching identical source documents isolates views while retaining legal background server commits',async t=>{
  const f=await fixture(t);const pending=await computing(f);const first=await publish(f,pending.call,{});assert(applied(f,first));
  f.client.finish(pending.call,{result:{renderRevision:0}});await pending.done;
  const oldView=f.host.view(),other=editor('identical.md');await f.host.show(other);f.host.scheduler.pause();
  const before=f.posted.filter(m=>m.type==='transaction').length;
  f.client.emit('transaction',tx(f,pending.call,{base:0,target:1,text:'Legal background'}));await f.host.outgoing;
  assert.equal(f.record.receivedRevision,1);assert.equal(f.posted.filter(m=>m.type==='transaction').length,before);
  assert.notEqual(f.host.active.sessionId,f.record.sessionId);assert.equal(applied(f,first,oldView),false);
  await f.host.show(f.doc);f.host.scheduler.pause();assert(f.record.needsResync);assert.equal(f.doc.reads,1);
  const resume=await computing(f);assert.equal(resume.call.method,'resync');assert.equal(resume.call.fields.lastRenderRevision,-1);
  const value=await publish(f,resume.call,{base:-1,target:2,text:'Resynchronized original',epoch:1});assert(applied(f,value));
  f.client.finish(resume.call,{result:{renderRevision:2}});await resume.done;
});

test('rejected presentation does not advance applied state and requests resynchronization',async t=>{
  let deliver=true;const f=await fixture(t,{post:message=>message.type!=='transaction'||deliver});
  const first=await computing(f),initial=await publish(f,first.call,{});let state=stage(blank(),initial.transaction);assert(applied(f,initial));
  f.client.finish(first.call,{result:{renderRevision:0}});await first.done;
  deliver=false;const second=await computing(f);await publish(f,second.call,{base:0,target:1,text:'Not installed'});
  f.client.finish(second.call,{result:{renderRevision:1}});await second.done;
  assert(f.record.needsResync);assert.equal(f.record.receivedRevision,1);assert.equal(f.record.applied.renderRevision,0);
  assert.equal(state.nodes.get(2).text,'First viewport');assert.equal(f.failures.length,1);
  const old=state;assert.throws(()=>stage(state,{coordinate:'logical-text-utf8',targetVersion:1,baseVersion:1,operations:[{op:'textSplice',nodeId:2,field:'text',startUtf16:999,endUtf16:999,text:'x',insertedUtf16Length:1,sourceRuns:null}]}),/E_TEXT_SPLICE/);
  assert.equal(state,old,'native reducer rejects invalid candidate without mutating its input');
});

test('close and dispose do not wait for a missing DOM acknowledgement or let late records revive a closed view',async t=>{
  const f=await fixture(t);const pending=await computing(f),value=await publish(f,pending.call,{});
  f.client.finish(pending.call,{result:{renderRevision:0}});await pending.done;
  assert.equal(f.record.applied,undefined);const view=f.host.view();await f.host.close(f.doc);
  assert.equal(f.host.active,undefined);assert.equal(f.host.documents.size,0);assert.equal(applied(f,value,view),false);
  const before=f.posted.filter(m=>m.type==='transaction').length;f.client.emit('transaction',tx(f,pending.call,{base:0,target:1}));await f.host.outgoing;
  assert.equal(f.posted.filter(m=>m.type==='transaction').length,before);
  await f.host.dispose();await f.host.dispose();assert(f.client.closed);
});

test('a failed computation retains applied content and accepted source; transport disconnect never replays uncertain edits',async t=>{
  const f=await fixture(t);let pending=await computing(f);const initial=await publish(f,pending.call,{});const state=stage(blank(),initial.transaction);assert(applied(f,initial));
  f.client.finish(pending.call,{result:{renderRevision:0}});await pending.done;
  f.doc.version=8;await f.host.change(f.doc,[{rangeOffset:0,rangeLength:1,text:'S'}]);f.host.scheduler.pause();
  pending=await computing(f);f.client.finish(pending.call,{code:'E_COMPUTE',message:'Native computation failed'});await assert.rejects(pending.done,e=>e.code==='E_COMPUTE');
  assert.equal(f.record.sourceVersion,2);assert.equal(state.nodes.get(2).text,'First viewport');assert.equal(f.record.applied.sourceVersion,1);
  const changes=f.client.calls.filter(c=>c.method==='document/change').length;f.client.emit('disconnect',{uncertain:['unanswered']});
  assert(f.host.disconnected);assert.equal(f.client.calls.filter(c=>c.method==='document/change').length,changes);assert.equal(f.doc.reads,1);
});
