'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const { SessionHost } = require('../../src/session');
const { sameView } = require('../../src/session');
const sourceText=fs.readFileSync(path.join(__dirname,'../../src/extension.js'),'utf8');
const turn=()=>new Promise(r=>setImmediate(r));
async function until(predicate) {
  const deadline=Date.now()+10000;
  while(Date.now()<deadline){if(predicate())return;await new Promise(r=>setTimeout(r,2));}
  assert(predicate(),'expected bounded asynchronous progress');
}
function harness({saved=false,trusted=true,root,nativeExecutable,initialText='alpha😀',webviewAdapter,setup,showOpenDialog=async()=>undefined}={}) {
  const commands=new Map(),events={},posted=[],clipboard=[],clients=[],notifications=[],settings={debounceMs:0,...setup}, subscriptions=[];
  const folder=root||path.resolve('host-fixture'),file=path.join(folder,'page.md');
  let text=initialText,panel,receive,host,uiLanguageResolve,heldApplied=false,browserLoad;
  let nativeState={nodes:new Map(),parents:new Map(),history:[],version:-1},nativeIdentity;
  const doc={uri:{scheme:'file',fsPath:file,toString:()=>file},languageId:'markdown',version:4,isDirty:true,fullReads:0,
    getText(range){ if(range)return text.slice(range.start,range.end);this.fullReads++;return text; },
    offsetAt:p=>typeof p==='number'?p:0,positionAt:p=>p,lineCount:1,lineAt:()=>({text}),
    update(next,version){text=next;this.version=version;}};
  const editor={document:doc,selections:[{anchor:0,active:0}],selection:{anchor:0,active:0},visibleRanges:[{start:0}],revealRange(){}};
  class Client extends EventEmitter {
    constructor(){super();clients.push(this);this.calls=[];this.n=0;this.version=1;this.revision=-1;this.context=0;this.language='en';}
    async start(){return {workerEpoch:'epoch-1'};}
    request(method,fields) {
      const id='q'+(++this.n);this.calls.push({method,fields,id});
      const completion=Promise.resolve().then(()=>{
        if(method==='workspace/open')return {code:'OK',result:{workspaceId:'w1',projects:[{projectId:'p1',title:'Docs',configPath:path.join(folder,'markit.json'),workspaceRoot:folder,languages:['en','zh']}]}};
        if(method==='document/open')return {code:'OK',sourceVersion:this.version,parseVersion:this.version,contextVersion:this.context,
          result:{sessionId:'s1',documentId:'d1',projectId:'p1',language:this.language,hasSavedLanguage:saved}};
        if(method==='document/change'){assert.equal(fields.baseVersion,this.version);this.version++;this.context++;return {code:'OK',sourceVersion:this.version,parseVersion:this.version-1,contextVersion:this.context,result:{sourceDamage:[]}};}
        if(method==='workspace/language'){this.language=fields.language;this.context++;return {code:'OK',result:{language:this.language,invalidatedDocuments:['d1']}};}
        if(method==='document/flush'||method==='resync') {
          const revision=++this.revision;
          const begin={workerEpoch:'epoch-1',workspaceId:'w1',sessionId:'s1',documentId:'d1',uri:fields.uri,requestId:id,
            sourceVersion:this.version,parseVersion:this.version,contextVersion:this.context,renderEpoch:method==='resync'?revision:0,
            baseRenderRevision:method==='resync'?fields.lastRenderRevision:revision-1,targetRenderRevision:revision};
          this.emit('transaction',{begin,transaction:{operations:[{op:revision===0||method==='resync'?'initialize':'nodeTemplate'}]},commit:{phase:'commit'}});
          return {code:'COMMITTED',sourceVersion:this.version,result:{renderRevision:revision}};
        }
        return {code:method==='cancel'?'CANCELLED':'OK',result:{invalidatedDocuments:[]}};
      });
      return {id,completion};
    }
    async dispose(){this.closed=true;}
  }
  class Host extends SessionHost {
    constructor(options){
      const client=nativeExecutable?new (require('../../src/worker-client').WorkerClient)({executable:nativeExecutable,cwd:folder,startupTimeoutMs:60000}):new Client();
      if(nativeExecutable)clients.push(client);
      super({...options,client});host=this;
    }
  }
  const disposable=()=>({dispose(){}});
  const bind=name=>callback=>{events[name]=callback;return disposable();};
  const vscode={
    env:{clipboard:{writeText:async value=>clipboard.push(value)},openExternal:async value=>notifications.push(value)},
    StatusBarAlignment:{Right:1},ViewColumn:{Beside:2,One:1},TextEditorRevealType:{Default:0,AtTop:1},ConfigurationTarget:{WorkspaceFolder:2,Global:1},
    Selection:class{constructor(anchor,active){this.anchor=anchor;this.active=active;this.start=Math.min(anchor,active);this.end=Math.max(anchor,active);}},
    Range:class{constructor(start,end){this.start=start;this.end=end;}},
    Uri:{file:file=>({fsPath:file,toString:()=>file}),joinPath:(base,...parts)=>({fsPath:path.join(base.fsPath,...parts),toString:()=>path.join(base.fsPath,...parts)}),parse:v=>v},
    window:{activeTextEditor:editor,visibleTextEditors:[editor],
      createOutputChannel:()=>({append(){},appendLine(){},show(){},dispose(){}}),createStatusBarItem:()=>({show(){},hide(){},dispose(){}}),
      createWebviewPanel(){
        panel={visible:true,active:true,reveal(){this.visible=true;events.viewState?.();},onDidDispose:bind('disposePanel'),onDidChangeViewState:bind('viewState')};
        panel.webview={cspSource:webviewAdapter?.cspSource||'webview:',options:{},asWebviewUri:uri=>webviewAdapter?webviewAdapter.asWebviewUri(uri):uri,
          set html(value){this._html=value;if(webviewAdapter)browserLoad=webviewAdapter.load(value,message=>receive(message));else setImmediate(()=>receive({type:'ready',generation:0}));},get html(){return this._html;},
          onDidReceiveMessage(callback){receive=callback;return disposable();},
          async postMessage(message){
            posted.push(message);
            if(webviewAdapter)return webviewAdapter.postMessage(message);
            if(nativeExecutable&&message.type==='init'&&nativeIdentity!==JSON.stringify(message.view)){
              nativeIdentity=JSON.stringify(message.view);nativeState={nodes:new Map(),parents:new Map(),history:[],version:-1};
            }
            if(nativeExecutable&&message.type==='transaction')nativeState=require('../../media/native-view').stage(nativeState,message.transaction);
            if(message.type==='transaction'&&!heldApplied)setImmediate(()=>apply(message));return true;
          }};
        return panel;
      },
      showQuickPick:async()=>new Promise(resolve=>{uiLanguageResolve=resolve;}),
      showInputBox:async()=>undefined,showWarningMessage:async text=>notifications.push(text),
      onDidChangeActiveTextEditor:bind('active'),onDidChangeTextEditorSelection:bind('selection'),onDidChangeTextEditorVisibleRanges:bind('scroll'),
      showTextDocument:async()=>{},showOpenDialog},
    workspace:{isTrusted:trusted,workspaceFolders:[{uri:{scheme:'file',fsPath:folder}}],textDocuments:[doc],
      getConfiguration:()=>({get:(key,fallback)=>settings[key]??fallback,update:async(key,value)=>{settings[key]=value;}}),getWorkspaceFolder:()=>({uri:{fsPath:folder}}),
      onDidChangeTextDocument:bind('change'),onDidCloseTextDocument:bind('closeDocument'),onDidChangeWorkspaceFolders:bind('folders'),onDidChangeConfiguration:bind('configuration'),
      createFileSystemWatcher:()=>({dispose(){},onDidCreate:bind('create'),onDidChange:bind('disk'),onDidDelete:bind('delete')})},
    commands:{executeCommand:name=>commands.get(name)(),registerCommand(name,fn){commands.set(name,fn);return disposable();}}
  };
  function apply(message){
    const b=message.begin;
    receive({type:'applied',view:message.view,sourceVersion:b.sourceVersion,contextVersion:b.contextVersion,renderEpoch:b.renderEpoch,renderRevision:b.targetRenderRevision});
  }
  const module={exports:{}};
  vm.runInNewContext(sourceText,{module,require:name=>name==='vscode'?vscode:name==='./session'?{SessionHost:Host}:
    name==='./document'&&!setup?{...require('../../src/document'),resolveExecutable:async()=>nativeExecutable||path.join(folder,'markit.exe'),assetDirectory:nativeExecutable?require('../../src/document').assetDirectory:async()=>path.join(folder,'assets')}:
    name.startsWith('./')?require(path.join(__dirname,'../../src',name)):require(name),setTimeout,clearTimeout,console});
  module.exports.activate({subscriptions,extensionUri:{fsPath:path.resolve(__dirname,'../..')}});
  return {commands,events,posted,clipboard,clients,doc,editor,notifications,documents:vscode.workspace.textDocuments,get host(){return host;},get panel(){return panel;},
    get chooseLanguage(){return uiLanguageResolve;},get nativeState(){return nativeState;},get browserLoad(){return browserLoad;},receive:message=>receive(message),apply,holdApplied:value=>{heldApplied=value;},dispose:()=>module.exports.deactivate()};
}

module.exports={harness,until,turn};
