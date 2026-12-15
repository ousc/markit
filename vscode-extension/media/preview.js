'use strict';

if (typeof window !== 'undefined') (() => {
  const vscode = acquireVsCodeApi();
  const article = document.getElementById('markit-preview-article');
  const bootstrap = JSON.parse(document.getElementById('markit-preview-data')?.textContent || '{}');
  let settings = {}, applying = false, scrollTimer, programmaticTop, animationFrame, updatingTimer;
  const queuedTransactions = [];
  let lastUserScroll = -Infinity, transactionTimer;
  const scrollQuietMs = 120;
  const syncInterval = 32;
  const scrollInset = 24;
  const blockSelector = 'p,li,tr,pre,blockquote,h1,h2,h3,h4,h5,h6,table,figure,hr,.code-block-group,.mk-mermaid-container,.math-block';
  let latestStatus = { busy: false };
  const postMessage = message => vscode.postMessage(message);
  const nativeView = window.MarkitNativeView.create({ article,
    onApplied: result => postMessage({ type: 'applied', ...result }),
    onResync: result => postMessage({ type: 'resync-needed', ...result })
  });
  const selection = window.MarkitSelection.create({ article, nativeView, postMessage });
  const effects = window.MarkitEditEffects?.create({ article });
  const same = view => window.MarkitNativeView.identity(view) === window.MarkitNativeView.identity(nativeView.view);
  const current = message => same(message.view) && message.sourceVersion === nativeView.cursor.sourceVersion && message.renderRevision === nativeView.cursor.renderRevision;
  const context = () => ({ view: nativeView.view, sourceVersion: nativeView.cursor.sourceVersion, renderRevision: nativeView.cursor.renderRevision });
  function status(message) {
    if (!same(message.view)) return;
    latestStatus = { busy: Boolean(message.busy), error: message.error };
    const loading = document.getElementById('markit-preview-loading'), updating = document.getElementById('markit-preview-updating'), error = document.getElementById('markit-preview-error');
    article.setAttribute('aria-busy', String(message.busy));
    if (loading) { loading.hidden = !message.busy || nativeView.cursor.renderRevision >= 0; loading.textContent = 'Loading preview…'; }
    if (updating) {
      updating.textContent = 'Updating preview…';
      if (!message.busy || nativeView.cursor.renderRevision < 0) { clearTimeout(updatingTimer); updatingTimer = undefined; updating.hidden = true; }
      else if (updating.hidden && updatingTimer === undefined) {
        const view = nativeView.view;
        updatingTimer = setTimeout(() => { updatingTimer = undefined; if (same(view) && latestStatus.busy) updating.hidden = false; }, 200);
      }
    }
    if (error) { error.hidden = !message.error; error.textContent = message.error || ''; }
  }
  // Cache document coordinates, not viewport coordinates. A scroll alone
  // changes neither the source map nor the layout of the article.
  let layout;
  function invalidateLayout() { layout = undefined; }
  addEventListener('resize', invalidateLayout);
  document.addEventListener('load', invalidateLayout, true);
  if (window.ResizeObserver) new window.ResizeObserver(invalidateLayout).observe(article);
  function anchors() {
    if (layout) return layout;
    const entries = nativeView.blockEntries().map(item => {
      const row = item.node.closest('.codehl-line');
      return row ? { ...item, node: row } : item;
    });
    const blocks = entries.filter(item => item.node.matches(blockSelector + ',.codehl-line'));
    const y = scrollY;
    layout = (blocks.length ? blocks : entries).map(item => {
      const { top, bottom, height } = item.node.getBoundingClientRect();
      return { ...item, rect: { top: top + y, bottom: bottom + y, height } };
    }).filter(item => item.rect.height > 0);
    return layout;
  }
  function nearestAnchor() {
    const inset = scrollY + scrollInset;
    let containing, next, previous;
    for (const item of anchors()) {
      const { top, bottom, height } = item.rect;
      if (top <= inset && inset < bottom) {
        if (!containing || height < containing.rect.height) containing = item;
      } else if (top > inset) {
        if (!next || top < next.rect.top) next = item;
      } else if (!previous || bottom > previous.rect.bottom) previous = item;
    }
    return containing || next || previous;
  }
  function moveViewport(top) {
    const before = scrollY;
    window.scrollTo({ top: Math.max(0, top), behavior: 'instant' });
    if (scrollY !== before) programmaticTop = scrollY;
  }
  function stopFollowing() {
    if (animationFrame !== undefined) cancelAnimationFrame(animationFrame);
    animationFrame = undefined;
  }
  function followEditor(top) {
    stopFollowing();
    // Interpolate line-sized editor updates without animating large jumps.
    const start = scrollY, delta = top - start;
    if (Math.abs(delta) >= window.innerHeight || !window.matchMedia ||
        window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      moveViewport(top);
      return;
    }
    const began = performance.now();
    function step(now) {
      const fraction = Math.min(1, Math.max(0, (now - began) / 85));
      moveViewport(start + delta * (1 - (1 - fraction) ** 2));
      animationFrame = fraction < 1 ? requestAnimationFrame(step) : undefined;
    }
    animationFrame = requestAnimationFrame(step);
  }
  function scrollToSource(message) {
    if (!current(message) || !Number.isSafeInteger(message.offsetUtf16)) return;
    if (performance.now() - lastUserScroll < scrollQuietMs) return;
    const offset = message.offsetUtf16;
    if (offset === 0) { followEditor(0); return; }
    let point, distance = Infinity;
    for (const item of anchors()) {
      const gap = offset < item.start ? item.start - offset : offset >= item.end ? offset - item.end + 1 : 0;
      if (gap < distance || gap === distance && item.end - item.start < point.end - point.start) {
        point = item; distance = gap;
      }
    }
    if (!point) return;
    const ratio = Math.max(0, Math.min(1, (offset - point.start) / Math.max(1, point.end - point.start)));
    followEditor(point.rect.top + point.rect.height * ratio - scrollInset);
  }
  function apply(message) {
    if (!same(message.view)) return;
    const top = window.scrollY || 0;
    const viewport = top > 0 ? nearestAnchor() : undefined, nativeSelection = selection.captureNative();
    const changed = [];
    if (effects && settings.editEffects !== false) {
      for (const operation of message.transaction?.operations || []) if (operation.op === 'textSplice') {
        const parent = nativeView.textNode(operation.nodeId)?.parentElement;
        const previousText = effects.capture(parent);
        if (previousText !== undefined) changed.push({ node: parent, previousText });
      }
    }
    effects?.cancel(); selection.suspend(); applying = true;
    let accepted;
    try { accepted = nativeView.apply(message); }
    finally { invalidateLayout(); applying = false; selection.refresh(); }
    if (!accepted) return;
    status({ view: nativeView.view, ...latestStatus });
    const code = new Set(); let addedDiagram = false;
    for (const root of nativeView.changedRoots) {
      if (root.matches?.('pre code')) code.add(root);
      for (const node of root.querySelectorAll?.('pre code') || []) code.add(node);
      if (root.matches?.('.mk-mermaid-container[data-mermaid4cj="native"]:not([data-mermaid-viewer="ready"])') ||
          root.querySelector?.('.mk-mermaid-container[data-mermaid4cj="native"]:not([data-mermaid-viewer="ready"])')) addedDiagram = true;
    }
    for (const node of code) window.MarkitRenderer?.enhanceCodeBlock?.(node);
    if (addedDiagram) window.MarkitRenderer?.initializeMermaidViewer?.();
    selection.restoreNative(nativeSelection);
    if (viewport && article.contains(viewport.node)) {
      const delta = viewport.node.getBoundingClientRect().top + top - viewport.rect.top;
      if (delta) moveViewport(scrollY + delta);
    }
    if (window.scrollY !== top) programmaticTop = window.scrollY;
    // Existing bundle behavior stays available; code tabs use delegated native
    // DOM events below, without recreating a cold body or highlighting it here.
    effects?.run(changed, settings.editEffects !== false);
  }
  function resumeTransactions() {
    clearTimeout(transactionTimer);
    transactionTimer = setTimeout(() => {
      for (const message of queuedTransactions.splice(0)) apply(message);
    }, Math.max(0, lastUserScroll + scrollQuietMs - performance.now()));
  }
  addEventListener('message', event => {
    const message = event.data;
    if (message?.type === 'init') {
      const changed = !same(message.view);
      if (changed) {
        stopFollowing(); clearTimeout(scrollTimer); scrollTimer = undefined;
        invalidateLayout(); programmaticTop = undefined;
        clearTimeout(transactionTimer); queuedTransactions.length = 0; lastUserScroll = -Infinity;
        effects?.cancel(); selection.reset();
      }
      settings = message.settings || {};
      nativeView.init(message.view, settings);
      if (changed) status({ view: message.view, busy: false });
      document.documentElement.lang = settings.language || '';
      return;
    }
    if (message?.type === 'transaction' && same(message.view)) {
      const { sourceVersion, renderEpoch } = nativeView.cursor;
      const continuation = message.begin?.sourceVersion === sourceVersion && message.begin?.renderEpoch === renderEpoch;
      // Keep the native scrollbar's geometry steady while the reader scrolls
      // through a growing prefix. Later deltas still follow that prefix in order.
      if (queuedTransactions.length || (continuation && performance.now() - lastUserScroll < scrollQuietMs)) {
        queuedTransactions.push(message); resumeTransactions();
      } else apply(message);
    }
    else if (message?.type === 'status') status(message);
    else if (message?.type === 'select') selection.show(message);
    else if (message?.type === 'scroll') scrollToSource(message);
  });
  for (const event of ['wheel', 'touchstart', 'pointerdown', 'keydown']) {
    addEventListener(event, stopFollowing, { passive: true });
  }
  addEventListener('scroll', () => {
    const echo = programmaticTop !== undefined && Math.abs(scrollY - programmaticTop) < 1;
    programmaticTop = undefined;
    if (echo || applying || nativeView.cursor.renderRevision < 0) return;
    stopFollowing();
    lastUserScroll = performance.now();
    if (queuedTransactions.length) resumeTransactions();
    // Sample the latest position during the gesture. Later events must not
    // postpone an already scheduled update or drive the preview in reverse.
    if (scrollTimer !== undefined) return;
    scrollTimer = setTimeout(() => {
      scrollTimer = undefined;
      const point = nearestAnchor(); if (!point) return;
      const ratio = Math.max(0, Math.min(1, (scrollY + scrollInset - point.rect.top) / point.rect.height));
      const offsetUtf16 = Math.round(point.start + ratio * (point.end - point.start));
      postMessage({ type: 'scroll', ...context(), offsetUtf16, echoToken: 'preview-scroll-' + nativeView.cursor.renderRevision });
      vscode.setState({ documentId: nativeView.view?.documentId, offsetUtf16 });
    }, syncInterval);
  }, { passive: true });
  document.addEventListener('click', event => {
    const tab = event.target.closest?.('.code-tab');
    if (tab) {
      invalidateLayout();
      const group = tab.closest('.code-block-group');
      group?.querySelectorAll('.code-tab').forEach(node => node.classList.toggle('active', node === tab));
      group?.querySelectorAll('.code-panel').forEach(node => node.classList.toggle('active', node.dataset.panel === tab.dataset.tab));
    }
    const link = event.target.closest?.('a[href]'); if (!link || !article.contains(link)) return;
    event.preventDefault();
    const href = link.getAttribute('href');
    if (href?.startsWith('#')) { try { document.getElementById(decodeURIComponent(href.slice(1)))?.scrollIntoView(); } catch { /* A malformed hash does not become a path. */ } }
    else postMessage({ type: 'local-link', ...context(), href });
  });
  // Exposed only as browser integration objects, not a second data protocol.
  window.MarkitPreview = { nativeView, selection };
  postMessage({ type: 'ready', generation: bootstrap.generation ?? 0 });
})();
