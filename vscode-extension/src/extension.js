'use strict';
const vscode = require('vscode');
const fs = require('node:fs/promises');
const path = require('node:path');
const { SessionHost } = require('./session');
const { fileKey, inside, projectFor, localLink, relevantFile } = require('./projects');
const { resolveExecutable, assetDirectory, resourceBases, setupShell, shell } = require('./document');

let shutdown;
function activate(context) {
  const output = vscode.window.createOutputChannel('Markit Preview');
  const status = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Right, 80);
  status.command = 'markit.selectLanguage';
  let host, panel, assets, selectedDocument, shellReady = false, stopped = false, following = 0;
  let opening = Promise.resolve(), echo = 0, fileVersion = 0, workerSettingsKey, viewPrepared = false;
  const selectionEchoes = new WeakMap(), scrollEchoes = new WeakMap(), editorTops = new WeakMap(), configBuffers = new Map();
  let pendingScroll;
  const report = error => {
    if (['E_CANCELLED', 'E_SUPERSEDED', 'CHOICE'].includes(error?.code)) return;
    output.appendLine('[error] ' + (error.message || error));
    status.text = '$(warning) Markit'; status.tooltip = String(error.message || error); status.command = 'markit.showLogs'; status.show();
    host?.status(false, error);
  };
  const settingsFor = document => vscode.workspace.getConfiguration('markit', document?.uri);
  function currentEditor() { return vscode.window.visibleTextEditors.find(e => fileKey(e.document.uri.fsPath) === host?.active?.key); }
  function currentSelection(editor) {
    const record = host?.active;
    if (!editor || editor.document !== record?.document || !record?.applied || record.document.version !== record.versions.get(record.applied.sourceVersion) ||
        record.sourceVersion !== record.applied.sourceVersion) return;
    return { view: host.view(), sourceVersion: record.applied.sourceVersion, renderRevision: record.applied.renderRevision };
  }
  function sendSelection(editor) {
    const identity = currentSelection(editor);
    if (!identity || !panel?.visible) return;
    const selected = editor.selections?.[0] || editor.selection;
    if (!selected) return;
    const anchorUtf16 = editor.document.offsetAt(selected.anchor), activeUtf16 = editor.document.offsetAt(selected.active);
    const key = JSON.stringify([editor.document.version, anchorUtf16, activeUtf16]);
    if (selectionEchoes.get(editor) === key) { selectionEchoes.delete(editor); return; }
    void host.post({ type: 'select', ...identity, anchorUtf16, activeUtf16, echoToken: ++echo });
  }
  function flushScroll() {
    const editor = pendingScroll;
    if (!editor || editor !== currentEditor()) return;
    const identity = currentSelection(editor), start = editor?.visibleRanges?.[0]?.start;
    if (!identity || start == null || !panel?.visible || host.active.flushTicket || host.active.submitted.size) return;
    pendingScroll = undefined;
    void host.post({ type: 'scroll', ...identity, offsetUtf16: editor.document.offsetAt(start), echoToken: ++echo });
  }
  function editorScrolled(editor) {
    if (!editor || editor !== currentEditor()) return;
    const range = editor.visibleRanges?.[0], top = range?.start;
    if (top == null) return;
    const lastTop = editorTops.get(editor);
    editorTops.set(editor, top);
    const previous = scrollEchoes.get(editor);
    if (previous) {
      const target = previous.position;
      if (previous.version === editor.document.version && Date.now() <= previous.until) {
        const sameTop = top === target || (top.line !== undefined && top.line === target.line);
        // VS Code can animate revealRange through several unrelated top lines.
        // While the preview is driving, none of those are editor gestures.
        if (sameTop || (previous.mode === vscode.TextEditorRevealType.AtTop && top.line !== undefined)) return;
        if (range.end?.line !== undefined && target.line >= top.line && target.line <= range.end.line &&
            (previous.mode === vscode.TextEditorRevealType.Default || range.end.line === editor.document.lineCount - 1)) {
          scrollEchoes.set(editor, { ...previous, position: top, mode: undefined });
          return;
        }
      }
      scrollEchoes.delete(editor);
    }
    if (top === lastTop || (top.line !== undefined && top.line === lastTop?.line && top.character === lastTop.character)) return;
    pendingScroll = editor;
    flushScroll();
  }
  function revealFromPreview(editor, range, mode) {
    scrollEchoes.set(editor, { position: range.start, mode, version: editor.document.version, until: Date.now() + 250 });
    editor.revealRange(range, mode);
  }
  async function language(force = false) {
    const record = host?.active;
    if (!record || (!force && record.hasSavedLanguage)) return;
    const project = projectFor(host.projects, record.projectId);
    const choices = [...new Set([...(project?.languages || []), record.language])].filter(Boolean).map(label => ({ label }));
    choices.push({ label: 'Enter another language code…', custom: true });
    const generation = host.generation, chosen = await vscode.window.showQuickPick(choices, {
      title: (project?.title || 'Markit') + ' · Preview language', placeHolder: 'Saved for this documentation project'
    });
    if (!chosen || generation !== host.generation) return;
    const value = chosen.custom ? await vscode.window.showInputBox({ title: 'Markit language code', prompt: 'For example en, zh, or ja',
      validateInput: text => /^[a-z][a-z\d-]*$/i.test(text) ? null : 'Enter a valid language code' }) : chosen.label;
    if (value && generation === host.generation) await host.language(value);
  }
  function updateView({ record }) {
    if (!panel || !record) return;
    const project = projectFor(host.projects, record.projectId);
    host.setSettings({ language: record.language, editEffects: settingsFor(record.document).get('editEffects', true),
      resourceBases: resourceBases(panel.webview, vscode.Uri, { file: record.uri, projectRoot: project?.workspaceRoot || path.dirname(record.uri), assets }) });
    const roots = [...new Set([...(vscode.workspace.workspaceFolders || []).map(f => f.uri.fsPath), assets, context.extensionUri.fsPath])];
    const rootsKey = roots.join('\0');
    if (panel.resourceKey !== rootsKey) { panel.webview.options = { enableScripts: true, localResourceRoots: roots.map(f => vscode.Uri.file(f)) }; panel.resourceKey = rootsKey; }
    panel.title = 'Markit · ' + record.language + ' · ' + path.basename(record.uri);
    status.text = '$(globe) Markit: ' + record.language; status.command = 'markit.selectLanguage';
    status.tooltip = (project?.title || 'Markit') + '\nSwitch this documentation project’s preview language'; status.show();
  }
  async function ensureHost(document) {
    const settings = settingsFor(document), roots = (vscode.workspace.workspaceFolders || []).filter(f => f.uri.scheme === 'file').map(f => f.uri.fsPath);
    if (!roots.length) throw new Error('Open a workspace folder containing a Markit documentation project.');
    const root = vscode.workspace.getWorkspaceFolder?.(document.uri)?.uri.fsPath || roots[0];
    const environment = settings.get('environment', {});
    const executable = await resolveExecutable(settings.get('executablePath', 'markit'), root, environment);
    const key = JSON.stringify([executable, environment, roots]);
    if (host && workerSettingsKey === key) return host;
    await host?.dispose(); host = undefined; workerSettingsKey = key;
    assets = await assetDirectory(executable);
    const next = new SessionHost({ roots, executable, environment, cwd: root,
      startupTimeoutMs: settings.get('startupTimeoutMs', 120000), debounceMs: settings.get('debounceMs', 24),
      postMessage: message => panel?.visible ? panel.webview.postMessage(message) : false });
    next.on('failure', failure => { if (host === next) report(failure); }); next.on('log', text => output.append(text));
    next.on('view', value => {
      if (host !== next) return;
      updateView(value);
      pendingScroll = currentEditor();
      if (pendingScroll) editorTops.set(pendingScroll, pendingScroll.visibleRanges?.[0]?.start);
    });
    next.on('language', value => { if (host === next) { updateView(value); void next.sendInit(); } });
    next.on('applied', () => { if (host === next) sendSelection(currentEditor()); });
    next.on('status', ({ busy, error }) => {
      if (host !== next) return;
      status.text = '$(' + (error ? 'warning' : busy ? 'sync~spin' : 'globe') + ') Markit' + (next.active ? ': ' + next.active.language : '');
      if (error) status.tooltip = error.message || String(error);
      status.show();
      if (!busy && !error) flushScroll();
    });
    next.on('disconnect', () => { if (host === next) output.appendLine('Worker disconnected. Refresh to reopen the current editor buffer.'); });
    host = next;
    await next.start();
    // Configuration transport takes whole JSON values. Capture open configs
    // once, then update this input buffer with editor UTF16 deltas too.
    configBuffers.clear();
    for (const configDocument of vscode.workspace.textDocuments) {
      if (configDocument.uri.scheme !== 'file') continue;
      const project = next.projects.find(p => fileKey(p.configPath) === fileKey(configDocument.uri.fsPath));
      if (!project) continue;
      const text = configDocument.getText();
      configBuffers.set(fileKey(configDocument.uri.fsPath), { version: configDocument.version, text });
      if (configDocument.isDirty) await next.config(project.projectId, project.configPath, text);
    }
    const dirtyInputs = vscode.workspace.textDocuments.filter(d => d.uri.scheme === 'file' && d.isDirty &&
      d.languageId === 'markdown' && fileKey(d.uri.fsPath) !== fileKey(document.uri.fsPath) &&
      roots.some(r => inside(r, d.uri.fsPath)) && relevantFile(d.uri.fsPath));
    if (dirtyInputs.length) await next.files(dirtyInputs.map(d => ({ uri: d.uri.fsPath, version: ++fileVersion,
      kind: 'changed', text: d.getText() })));
    if (panel) {
      shellReady = false;
      panel.webview.options = { enableScripts: true, localResourceRoots: [context.extensionUri, vscode.Uri.file(assets), ...roots.map(f => vscode.Uri.file(f))] };
      panel.setup = false;
      panel.webview.html = shell(panel.webview, vscode.Uri, context.extensionUri, assets);
    }
    return next;
  }
  async function chooseProject(candidates) {
    const picked = await vscode.window.showQuickPick(candidates.map(project => ({
      label: project.title, description: project.configPath, project
    })), { title: 'This Markdown file belongs to multiple projects. Choose its preview project.' });
    return picked?.project.projectId;
  }
  async function follow(document, explicit = false) {
    if (stopped || !document || document.uri.scheme !== 'file' || document.languageId !== 'markdown') return;
    selectedDocument = document;
    if (!panel && !explicit) return;
    if (!vscode.workspace.isTrusted) { report(new Error('Trust this workspace before running Markit.')); return; }
    const ticket = ++following;
    viewPrepared = false;
    if (host?.active && host.active.key !== fileKey(document.uri.fsPath)) host.deactivateView();
    if (explicit) createPanel();
    if (explicit && !panel.visible) panel.reveal(vscode.ViewColumn.Beside, true);
    // Opening is ordered; source ACK queues do not wait for render completion.
    opening = opening.catch(() => {}).then(async () => {
      if (ticket !== following) return;
      let current;
      try { current = await ensureHost(document); }
      catch (error) {
        if (ticket !== following || !panel) return;
        if (!['MARKIT_EXECUTABLE', 'MARKIT_ASSETS'].includes(error.code)) throw error;
        const old = host;
        host = undefined;
        shellReady = false;
        panel.setup = true;
        panel.title = 'Markit Preview';
        panel.webview.html = setupShell(error.code, /^zh/i.test(vscode.env.language));
        report(error);
        status.command = 'markit.selectExecutable';
        await old?.dispose();
        return;
      }
      if (ticket !== following || host !== current) return;
      if (current.disconnected) await current.restart();
      current.ready = false;
      const record = await current.show(document, chooseProject);
      if (!record || ticket !== following || host !== current) return;
      await language();
      if (ticket !== following || host !== current) return;
      viewPrepared = true;
      if (shellReady) await current.setReady();
      current.schedule(record);
    }).catch(report);
    return opening;
  }
  async function receive(message) {
    if (!panel || typeof message !== 'object' || !message) return;
    if (panel.setup) {
      if (!panel.visible || !vscode.workspace.isTrusted) return;
      if (message.type === 'select-executable') return vscode.commands.executeCommand('markit.selectExecutable');
      if (message.type === 'download-cli') return vscode.env.openExternal(vscode.Uri.parse('https://markit.cangjie.design/#download'));
      return;
    }
    if (!host) return;
    if (message.type === 'ready') { shellReady = true; if (viewPrepared) await host.setReady(); return; }
    if (message.type === 'applied') { host.applied(message); return; }
    if (message.type === 'resync-needed') { await host.resync(message); return; }
    if (message.type === 'language') { await language(true); return; }
    if (message.type === 'refresh') { await refresh(); return; }
    const currentSource = message.type !== 'copy' || message.mode !== 'visible';
    const record = host.interaction(message, currentSource && message.type !== 'scroll');
    if (!record || !panel.visible) return;
    const editor = currentEditor();
    const bounded = n => Number.isSafeInteger(n) && n >= 0 && n <= record.length;
    if (message.type === 'selection' && editor && bounded(message.anchorUtf16) && bounded(message.activeUtf16)) {
      selectionEchoes.set(editor, JSON.stringify([editor.document.version, message.anchorUtf16, message.activeUtf16]));
      editor.selection = new vscode.Selection(editor.document.positionAt(message.anchorUtf16), editor.document.positionAt(message.activeUtf16));
      pendingScroll = undefined;
      revealFromPreview(editor, editor.selection, vscode.TextEditorRevealType.Default);
    } else if (message.type === 'scroll' && editor && Number.isSafeInteger(message.offsetUtf16) && message.offsetUtf16 >= 0) {
      // The preview owns its viewport even while its source map is one edit behind.
      pendingScroll = undefined;
      if (!bounded(message.offsetUtf16) || !host.interaction(message)) return;
      const position = editor.document.positionAt(message.offsetUtf16);
      const previous = scrollEchoes.get(editor);
      if (position.line !== undefined && previous?.mode === vscode.TextEditorRevealType.AtTop &&
          previous.version === editor.document.version && previous.position.line === position.line &&
          Date.now() <= previous.until) return;
      revealFromPreview(editor, new vscode.Range(position, position), vscode.TextEditorRevealType.AtTop);
    } else if (message.type === 'copy' && panel.active) {
      if (message.mode === 'visible' && typeof message.text === 'string' && message.text.length <= 16 * 1024 * 1024) await vscode.env.clipboard.writeText(message.text);
      else if (message.mode === 'source' && bounded(message.startUtf16) && bounded(message.endUtf16) && message.endUtf16 >= message.startUtf16)
        await vscode.env.clipboard.writeText(record.document.getText(new vscode.Range(record.document.positionAt(message.startUtf16), record.document.positionAt(message.endUtf16))));
    } else if (message.type === 'local-link') {
      const target = localLink(record, projectFor(host.projects, record.projectId), message.href);
      if (target?.external) await vscode.env.openExternal(vscode.Uri.parse(target.external));
      else if (target?.file) {
        const project = projectFor(host.projects, record.projectId), realFile = await fs.realpath(target.file);
        const realRoot = await fs.realpath(project.workspaceRoot);
        if (!inside(realRoot, realFile)) return;
        await vscode.window.showTextDocument(vscode.Uri.file(realFile), { viewColumn: vscode.ViewColumn.One, preserveFocus: false });
      }
    }
  }
  function createPanel() {
    if (panel) return;
    panel = vscode.window.createWebviewPanel('markit.preview', 'Markit Preview', { viewColumn: vscode.ViewColumn.Beside, preserveFocus: true },
      { enableScripts: true, retainContextWhenHidden: true, localResourceRoots: [] });
    panel.webview.onDidReceiveMessage(message => { void receive(message).catch(report); }, undefined, context.subscriptions);
    panel.onDidChangeViewState(() => host?.setVisible(Boolean(panel?.visible)), undefined, context.subscriptions);
    panel.onDidDispose(() => {
      panel = undefined; shellReady = false; following++; status.hide();
      const old = host; host = undefined; workerSettingsKey = undefined; void old?.dispose().catch(report);
    }, undefined, context.subscriptions);
  }
  async function refresh() {
    if (host?.disconnected) { await host.restart(); if (shellReady) await host.setReady(); host.schedule(); }
    else if (host?.active) await host.flush(host.active.key, true);
    else if (selectedDocument) await follow(selectedDocument, true);
  }
  async function disk(uri, kind) {
    if (!host || !relevantFile(uri.fsPath)) return;
    const document = vscode.workspace.textDocuments.find(d => fileKey(d.uri.fsPath) === fileKey(uri.fsPath));
    if (document?.isDirty) return;
    const project = host.projects.find(p => fileKey(p.configPath) === fileKey(uri.fsPath));
    if (project && kind !== 'deleted') await host.config(project.projectId, project.configPath, await fs.readFile(uri.fsPath, 'utf8'));
    else await host.files([{ uri: uri.fsPath, version: ++fileVersion, kind }]);
  }
  context.subscriptions.push(output, status,
    vscode.commands.registerCommand('markit.showLogs', () => output.show(true)),
    vscode.commands.registerCommand('markit.preview', async uri => follow(uri ? await vscode.workspace.openTextDocument(uri) : vscode.window.activeTextEditor?.document || selectedDocument, true)),
    vscode.commands.registerCommand('markit.selectLanguage', () => language(true).catch(report)),
    vscode.commands.registerCommand('markit.refresh', () => refresh().catch(report)),
    vscode.commands.registerCommand('markit.selectExecutable', async () => {
      const selected = await vscode.window.showOpenDialog({ canSelectMany: false, canSelectFiles: true, canSelectFolders: false, title: 'Select the Markit executable' });
      if (!selected?.length) return;
      const resource = selectedDocument?.uri || vscode.window.activeTextEditor?.document.uri;
      await vscode.workspace.getConfiguration('markit', resource).update('executablePath', selected[0].fsPath,
        resource && vscode.workspace.getWorkspaceFolder(resource) ? vscode.ConfigurationTarget.WorkspaceFolder : vscode.ConfigurationTarget.Global);
      if (selectedDocument) await follow(selectedDocument, true);
    }),
    vscode.window.onDidChangeActiveTextEditor(editor => {
      if (editor?.document.languageId !== 'markdown') return;
      scrollEchoes.delete(editor);
      if (viewPrepared && !host?.disconnected && host?.active?.document === editor.document) return;
      void follow(editor.document);
    }),
    vscode.workspace.onDidChangeTextDocument(event => {
      if (!host || event.document.uri.scheme !== 'file' || !event.contentChanges.length) return;
      const project = host.projects.find(p => fileKey(p.configPath) === fileKey(event.document.uri.fsPath));
      if (project) {
        const key = fileKey(event.document.uri.fsPath), old = configBuffers.get(key);
        if (old && event.document.version <= old.version) return;
        let text;
        if (!old) text = event.document.getText(); // first observation of this config buffer
        else {
          text = old.text;
          for (const change of [...event.contentChanges].sort((a, b) => b.rangeOffset - a.rangeOffset))
            text = text.slice(0, change.rangeOffset) + change.text + text.slice(change.rangeOffset + change.rangeLength);
        }
        configBuffers.set(key, { version: event.document.version, text });
        void host.config(project.projectId, project.configPath, text).catch(report); return;
      }
      if (host.documents.has(fileKey(event.document.uri.fsPath))) host.change(event.document, event.contentChanges);
      else if (event.document.languageId === 'markdown') void host.open(event.document).catch(report);
    }),
    vscode.workspace.onDidCloseTextDocument(document => {
      configBuffers.delete(fileKey(document.uri.fsPath));
      if (host?.active?.key === fileKey(document.uri.fsPath)) {
        const view = host.view();
        void panel?.webview.postMessage({ type: 'status', view, busy: false, error: 'Document closed. Open a Markdown file to preview.' });
        status.hide();
      }
      void host?.close(document).catch(report);
    }),
    vscode.window.onDidChangeTextEditorSelection(event => sendSelection(event.textEditor)),
    vscode.window.onDidChangeTextEditorVisibleRanges(event => editorScrolled(event.textEditor)),
    vscode.workspace.onDidChangeWorkspaceFolders(() => { workerSettingsKey = undefined; if (panel && selectedDocument) void follow(selectedDocument); }),
    vscode.workspace.onDidChangeConfiguration(event => { if (event.affectsConfiguration('markit') && panel && selectedDocument) void follow(selectedDocument); })
  );
  const watcher = vscode.workspace.createFileSystemWatcher('**/*');
  context.subscriptions.push(watcher, watcher.onDidCreate(uri => { void disk(uri, 'created').catch(report); }),
    watcher.onDidChange(uri => { void disk(uri, 'changed').catch(report); }), watcher.onDidDelete(uri => { void disk(uri, 'deleted').catch(report); }));
  shutdown = async () => { stopped = true; following++; await host?.dispose(); host = undefined; };
  context.subscriptions.push({ dispose() { void shutdown().catch(() => {}); } });
}
module.exports = { activate, deactivate: () => shutdown?.() };
