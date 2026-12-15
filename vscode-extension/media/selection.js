'use strict';

const MarkitSelection = {
  create({ article, nativeView, postMessage, environment = window }) {
    const document = article.ownerDocument;
    let lastSelection, lastToken, emittedToken, serial = 0, frame, pointerSelecting = false, pointerStart, pendingClick, suspended = false, mirroredText = '';
    const caret = document.createElement('div'); caret.id = 'markit-preview-caret'; caret.hidden = true; caret.setAttribute('aria-hidden', 'true');
    caret.style.cssText = 'position:absolute;width:2px;background:var(--vscode-editorCursor-foreground,#2376bc);pointer-events:none;z-index:100';
    document.body.append(caret);
    const style = document.createElement('style');
    style.textContent = '::selection,::highlight(markit-selection){background-color:var(--accent-primary,#2563eb);color:white}[data-markit-cursor]{outline:1px solid var(--vscode-editor-rangeHighlightBorder,#75a6d6);outline-offset:3px}';
    document.head.append(style);
    const disposables = [];
    function listen(target, name, action, options) { target.addEventListener(name, action, options); disposables.push(() => target.removeEventListener(name, action, options)); }
    const current = () => ({ view: nativeView.view, sourceVersion: nativeView.cursor.sourceVersion, renderRevision: nativeView.cursor.renderRevision });
    const same = message => environment.MarkitNativeView.identity(message.view) === environment.MarkitNativeView.identity(nativeView.view) &&
      message.sourceVersion === nativeView.cursor.sourceVersion && message.renderRevision === nativeView.cursor.renderRevision;
    const visible = node => {
      const parent = node.parentElement;
      return parent && !parent.closest('script,style,button,svg,math,textarea,.katex,.mermaid,.heading-number,.heading-anchor,.code-tabs,.code-language-label,.link-error') &&
        environment.getComputedStyle(parent).visibility !== 'hidden';
    };
    const entries = () => nativeView.textEntries().filter(entry => visible(entry.node));
    function clear() { environment.CSS?.highlights?.delete('markit-selection'); caret.hidden = true; mirroredText = ''; article.querySelectorAll('[data-markit-cursor]').forEach(node => node.removeAttribute('data-markit-cursor')); }
    function sourcePoint(node, offset, end = false) {
      const all = entries(); let record = all.find(entry => entry.node === node);
      if (!record && node?.nodeType === 1) {
        const candidate = end ? node.childNodes[Math.max(0, offset - 1)] : node.childNodes[offset];
        const found = all.filter(entry => candidate && (candidate === entry.node || candidate.contains?.(entry.node)));
        record = end ? found.at(-1) : found[0]; offset = end ? record?.node.length : 0;
      }
      if (record) {
        const point = nativeView.mapPoint(record.runs, offset, end);
        if (point !== undefined) return point;
        if (record.range) return record.range[end ? 1 : 0];
      }
      // Opaque content has native whole-span precision only. Do not infer an
      // interior offset from its rendered characters or decode its grammar.
      const element = node?.nodeType === 1 ? node : node?.parentElement;
      const blocks = nativeView.blockEntries().filter(item => element && (item.node === element || item.node.contains(element)));
      blocks.sort((a, b) => a.end - a.start - (b.end - b.start));
      return blocks.length ? (end ? blocks[0].end : blocks[0].start) : undefined;
    }
    function show(message, { layout = false } = {}) {
      if (!same(message)) return false;
      lastSelection = message;
      if (pointerSelecting || suspended) return false;
      const echo = message.echoToken && message.echoToken === emittedToken;
      if (!layout && !echo && message.echoToken !== lastToken && article.contains(environment.getSelection()?.anchorNode)) environment.getSelection().removeAllRanges();
      if (!layout) lastToken = message.echoToken;
      clear();
      const start = Math.min(message.anchorUtf16, message.activeUtf16), end = Math.max(message.anchorUtf16, message.activeUtf16), ranges = [], selected = [];
      let previousBlock;
      for (const record of entries()) {
        for (const [a, b, c, d] of record.runs || []) {
          if (start === end || c >= end || d <= start) continue;
          const first = b - a === d - c ? a + Math.max(0, start - c) : a;
          const last = b - a === d - c ? b - Math.max(0, d - end) : b;
          const range = document.createRange(); range.setStart(record.node, first); range.setEnd(record.node, last); ranges.push(range);
          const block = record.node.parentElement.closest('p,li,tr,pre,blockquote,h1,h2,h3,h4,h5,h6');
          if (selected.length && block !== previousBlock) selected.push('\n');
          selected.push(record.node.data.slice(first, last)); previousBlock = block;
        }
      }
      mirroredText = selected.join('');
      if (environment.CSS?.highlights && typeof environment.Highlight === 'function') environment.CSS.highlights.set('markit-selection', new environment.Highlight(...ranges));
      if (start !== end) return true;
      const blocks = nativeView.blockEntries().filter(item => item.start <= message.activeUtf16 && message.activeUtf16 <= item.end).sort((a, b) => a.end - a.start - (b.end - b.start));
      blocks[0]?.node.setAttribute('data-markit-cursor', '');
      for (const record of entries()) {
        const at = nativeView.toLogical(record.runs, start);
        if (at === undefined) continue;
        const range = document.createRange(); range.setStart(record.node, at); range.collapse(true);
        const rect = range.getClientRects()[0];
        if (rect?.height) { caret.style.left = (rect.left + environment.scrollX) + 'px'; caret.style.top = (rect.top + environment.scrollY) + 'px'; caret.style.height = rect.height + 'px'; caret.hidden = false; }
        break;
      }
      return true;
    }
    function nativeRange() {
      const selection = environment.getSelection();
      if (!selection?.anchorNode || !article.contains(selection.anchorNode) || !article.contains(selection.focusNode)) return undefined;
      const range = selection.rangeCount ? selection.getRangeAt(0) : undefined;
      const forward = !range || selection.anchorNode === range.startContainer && selection.anchorOffset === range.startOffset;
      const anchorUtf16 = sourcePoint(selection.anchorNode, selection.anchorOffset, !forward && !selection.isCollapsed);
      const activeUtf16 = sourcePoint(selection.focusNode, selection.focusOffset, forward && !selection.isCollapsed);
      if (!Number.isFinite(anchorUtf16) || !Number.isFinite(activeUtf16)) return undefined;
      return { selection, anchorUtf16, activeUtf16 };
    }
    function publishSelection() {
      frame = undefined;
      if (suspended || pointerSelecting || !document.hasFocus()) return;
      const value = nativeRange(), click = pendingClick; pendingClick = undefined;
      if (!value) {
        // Read-only Chromium may discard its collapsed native Selection only
        // after pointerup's default action. Hit-test after that action, in the
        // same deferred selection publication used for real native ranges.
        if (click && same(click)) {
          const point = document.caretPositionFromPoint?.(click.x, click.y);
          const range = point ? undefined : document.caretRangeFromPoint?.(click.x, click.y);
          const node = point?.offsetNode ?? range?.startContainer, offset = point?.offset ?? range?.startOffset;
          if (node && article.contains(node)) {
            const physical = sourcePoint(node, offset);
            if (Number.isFinite(physical)) publishPoint(physical, physical);
          }
        }
        return;
      }
      const parent = value.selection.anchorNode.parentElement;
      if (parent?.closest('button,svg,.katex,.mermaid') || value.selection.isCollapsed && parent?.closest('a')) return;
      publishPoint(value.anchorUtf16, value.activeUtf16);
    }
    function publishPoint(anchorUtf16, activeUtf16) {
      emittedToken = 'preview-selection-' + (++serial);
      postMessage({ type: 'selection', ...current(), anchorUtf16, activeUtf16, echoToken: emittedToken });
    }
    function schedule() { if (frame === undefined) frame = environment.requestAnimationFrame(publishSelection); }
    function copy(mode = 'visible') {
      const element = document.activeElement;
      if (element?.closest('input,textarea,select,button,[contenteditable]')) return false;
      const native = environment.getSelection();
      if (native?.anchorNode?.parentElement?.closest('svg,math,.katex,.mermaid') && mode === 'visible') return false;
      if (mode === 'source') {
        const value = nativeRange();
        const anchor = value?.anchorUtf16 ?? lastSelection?.anchorUtf16, active = value?.activeUtf16 ?? lastSelection?.activeUtf16;
        if (!Number.isFinite(anchor) || !Number.isFinite(active) || anchor === active) return false;
        postMessage({ type: 'copy', ...current(), mode, startUtf16: Math.min(anchor, active), endUtf16: Math.max(anchor, active) }); return true;
      }
      const text = native?.anchorNode && !native.isCollapsed && article.contains(native.anchorNode) && article.contains(native.focusNode) ? native.toString() : mirroredText;
      if (!text) return false;
      postMessage({ type: 'copy', ...current(), mode: 'visible', text }); return true;
    }
    listen(document, 'selectionchange', schedule);
    listen(document, 'pointerdown', event => { if (article.contains(event.target)) { pointerSelecting = true; pointerStart = { x: event.clientX, y: event.clientY }; } }, true);
    listen(document, 'pointerup', event => {
      pointerSelecting = false;
      if (!suspended && pointerStart && Math.abs(pointerStart.x - event.clientX) + Math.abs(pointerStart.y - event.clientY) < 4 &&
          article.contains(event.target) && !event.target.closest?.('a,button,input,textarea,select,svg,math,.katex,.mermaid'))
        pendingClick = { x: event.clientX, y: event.clientY, ...current() };
      pointerStart = undefined; schedule();
    }, true);
    listen(document, 'pointercancel', () => { pointerSelecting = false; }, true);
    listen(environment, 'blur', () => { pointerSelecting = false; });
    listen(document, 'copy', event => {
      if (!document.hasFocus()) return;
      const native = environment.getSelection();
      if (native?.anchorNode && !native.isCollapsed && article.contains(native.anchorNode) && article.contains(native.focusNode)) return; // Preserve the browser's exact native copy.
      if (mirroredText && event.clipboardData) { event.clipboardData.setData('text/plain', mirroredText); event.preventDefault(); }
    });
    listen(document, 'keydown', event => {
      if (!(event.ctrlKey || event.metaKey) || event.altKey || event.key.toLowerCase() !== 'c') return;
      if (copy(event.shiftKey ? 'source' : 'visible')) event.preventDefault();
    }, true);
    const refreshLayout = () => { if (lastSelection && !caret.hidden) show(lastSelection, { layout: true }); };
    listen(environment, 'scroll', refreshLayout, { passive: true }); listen(environment, 'resize', refreshLayout);
    function captureNative() {
      const selection = environment.getSelection();
      if (!selection?.anchorNode || !article.contains(selection.anchorNode) || !article.contains(selection.focusNode)) return undefined;
      const capture = (node, offset) => ({ node, offset, text: node.nodeType === 3 ? node.data : undefined, before: node.childNodes[offset - 1], after: node.childNodes[offset] });
      return { view: environment.MarkitNativeView.identity(nativeView.view), anchor: capture(selection.anchorNode, selection.anchorOffset), active: capture(selection.focusNode, selection.focusOffset) };
    }
    function restoreNative(value) {
      if (!value || value.view !== environment.MarkitNativeView.identity(nativeView.view)) return false;
      const survives = point => article.contains(point.node) && (point.node.nodeType === 3 ? point.node.data === point.text && point.offset <= point.node.length : point.node.childNodes[point.offset - 1] === point.before && point.node.childNodes[point.offset] === point.after);
      if (!survives(value.anchor) || !survives(value.active)) return false;
      const selection = environment.getSelection();
      if (selection.anchorNode !== value.anchor.node || selection.anchorOffset !== value.anchor.offset || selection.focusNode !== value.active.node || selection.focusOffset !== value.active.offset)
        selection.setBaseAndExtent(value.anchor.node, value.anchor.offset, value.active.node, value.active.offset);
      return true;
    }
    return { show, copy, sourcePoint, captureNative, restoreNative,
      suspend() { suspended = true; clear(); }, refresh() { suspended = false; if (lastSelection) show(lastSelection, { layout: true }); },
      reset() { lastSelection = undefined; lastToken = undefined; emittedToken = undefined; pointerSelecting = false; pointerStart = undefined; pendingClick = undefined; clear(); },
      dispose() { for (const dispose of disposables) dispose(); if (frame !== undefined) environment.cancelAnimationFrame(frame); clear(); caret.remove(); style.remove(); }
    };
  }
};
if (typeof window !== 'undefined') window.MarkitSelection = MarkitSelection;
if (typeof module !== 'undefined') module.exports = MarkitSelection;
