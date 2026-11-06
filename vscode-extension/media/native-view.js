'use strict';

// Native records are the only grammar input. No Markdown, HTML-text matching,
// or whole-document source mirror participates in this reducer.
const MarkitNativeView = (() => {
  const integer = value => Number.isSafeInteger(value);
  const fail = code => { throw new Error(code); };
  const scalar = (text, at) => integer(at) && at >= 0 && at <= text.length &&
    !(at > 0 && at < text.length && /[\uD800-\uDBFF]/.test(text[at - 1]) && /[\uDC00-\uDFFF]/.test(text[at]));
  const identity = view => ['generation', 'workerEpoch', 'workspaceId', 'sessionId', 'documentId'].map(key => view?.[key]).join('\n');
  const copyRuns = runs => runs?.map(run => run.slice());
  const sameRender = (a, b) => a && b && a.type === b.type && a.hidden === b.hidden && a.text === b.text && a.htmlTemplate === b.htmlTemplate &&
    a.childStart === b.childStart && a.childEnd === b.childEnd && a.childIds.length === b.childIds.length && a.childIds.every((id, index) => id === b.childIds[index]);
  function runsValid(runs, length) {
    if (!Array.isArray(runs)) return false;
    let end = 0;
    return runs.every(run => Array.isArray(run) && run.length === 4 && run.every(integer) &&
      run[0] >= end && run[1] >= run[0] && run[1] <= length && run[2] >= 0 && run[3] >= run[2] && (end = run[1]) >= 0);
  }
  function pointAfter(value, start, end, inserted, after) {
    if (value < start || value === start && !after) return value;
    if (value > end || value === end && after) return value + inserted - (end - start);
    return after ? start + inserted : start;
  }
  function damageRuns(runs, damage) {
    let result = copyRuns(runs) || [];
    for (const [, , , start, end, , inserted] of damage.slice().reverse()) {
      const delta = inserted - (end - start), next = [];
      for (const [a, b, c, d] of result) {
        if (end <= c) { next.push([a, b, c + delta, d + delta]); continue; }
        if (start >= d) { next.push([a, b, c, d]); continue; }
        // Only equal-width native identity permits an interior cut. An escape
        // token is atomic: intersecting damage invalidates that token's proof.
        if (b - a !== d - c) continue;
        if (start > c) next.push([a, a + start - c, c, start]);
        if (end < d) next.push([a + end - c, b, end + delta, d + delta]);
      }
      result = next;
    }
    return result;
  }
  function sliceRuns(runs, first, last, shift = 0) {
    const output = [];
    for (const [a, b, c, d] of runs || []) {
      const left = Math.max(a, first), right = Math.min(b, last);
      if (left >= right) continue;
      if ((left !== a || right !== b) && b - a !== d - c) continue;
      output.push([left + shift, right + shift, c + left - a, d - (b - right)]);
    }
    return output;
  }
  function mapPoint(runs, offset, end = false) {
    for (const [a, b, c, d] of runs || []) {
      if (offset < a || offset > b) continue;
      if (offset === a) return c;
      if (offset === b) return d;
      if (b - a === d - c) return c + offset - a;
      return end ? d : c;
    }
    return undefined;
  }
  function toLogical(runs, physical, end = false) {
    for (const [a, b, c, d] of runs || []) {
      if (physical < c || physical > d) continue;
      if (physical === c) return a;
      if (physical === d) return b;
      if (b - a === d - c) return a + physical - c;
      return end ? b : a;
    }
    return undefined;
  }
  function mapFor(record, history, targetVersion) {
    let runs = copyRuns(record.sourceRuns);
    let range = record.sourceRange && [record.sourceRange.start.utf16Offset, record.sourceRange.end.utf16Offset];
    const born = record.mapVersion ?? record.sourceRange?.version ?? targetVersion;
    for (const batch of history) if (batch.beforeVersion >= born && batch.beforeVersion < targetVersion) {
      runs = runs && damageRuns(runs, batch.edits);
      if (range) for (const [, , , a, b, , length] of batch.edits.slice().reverse())
        range = [pointAfter(range[0], a, b, length, false), pointAfter(range[1], a, b, length, true)];
    }
    return { runs, range };
  }
  function stage(previous, transaction) {
    if (!transaction || transaction.coordinate !== 'logical-text-utf8' || !integer(transaction.targetVersion) || !Array.isArray(transaction.operations)) fail('E_TRANSACTION');
    const initialize = transaction.operations.some(op => op.op === 'initialize');
    if (!initialize && transaction.baseVersion !== previous.version) fail('E_SOURCE_BASE');
    const nodes = new Map(previous.nodes), dirty = new Set(), textEdits = new Map(), history = previous.history.slice();
    let root = previous.root;
    const groups = new Map();
    for (const delta of transaction.sourceDamage || []) {
      if (!Array.isArray(delta) || delta.length !== 7 || !delta.every(integer) || delta[0] < 0 || delta[1] < 0 || delta[2] < delta[1] || delta[3] < 0 || delta[4] < delta[3] || delta[5] < 0 || delta[6] < 0) fail('E_SOURCE_DAMAGE');
      if (!groups.has(delta[0])) groups.set(delta[0], []);
      const edits = groups.get(delta[0]);
      if (edits.length && edits.at(-1)[2] > delta[1]) fail('E_SOURCE_DAMAGE');
      edits.push(delta.slice());
    }
    let lastVersion = -1;
    for (const [beforeVersion, edits] of groups) {
      if (beforeVersion <= lastVersion || beforeVersion >= transaction.targetVersion) fail('E_SOURCE_DAMAGE');
      // A repeated same-source initialize may carry the same old damage.
      // Record each physical source batch once, independently of ACK events.
      if (!history.some(batch => batch.beforeVersion === beforeVersion)) history.push({ beforeVersion, edits });
      lastVersion = beforeVersion;
    }
    const install = record => {
      if (!record || !integer(record.nodeId)) fail('E_RECORD');
      const id = record.nodeId, old = nodes.get(id);
      if (record.retain) { if (!old) fail('E_RETAIN'); return id; }
      if (record.type !== 'text' && record.type !== 'element') fail('E_RECORD');
      const value = { ...record };
      if (value.type === 'text' && typeof value.text !== 'string' || value.type === 'element' && typeof value.htmlTemplate !== 'string') fail('E_RECORD');
      for (const child of record.children || []) install(child);
      delete value.children;
      value.childIds = record.preserveChildren ? old?.childIds?.slice() || [] : (record.childIds || []).slice();
      if (!value.childIds.every(integer)) fail('E_RECORD');
      if (old && !Object.hasOwn(record, 'hidden')) value.hidden = old.hidden;
      if (record.sourceRuns !== undefined) {
        if (!runsValid(record.sourceRuns, value.text?.length ?? 0)) fail('E_SOURCE_RUNS');
        value.sourceRuns = copyRuns(record.sourceRuns);
      }
      if (record.sourceRange !== undefined) {
        const range = record.sourceRange;
        if (!range || !integer(range.version) || range.version < 0 || range.version > transaction.targetVersion ||
            ![range.start, range.end].every(point => point && integer(point.byteOffset) && point.byteOffset >= 0 && integer(point.utf16Offset) && point.utf16Offset >= 0 && integer(point.line) && point.line >= -1 && integer(point.utf16Column) && point.utf16Column >= -1) ||
            range.start.byteOffset > range.end.byteOffset || range.start.utf16Offset > range.end.utf16Offset) fail('E_SOURCE_RANGE');
        value.sourceRange = { version: range.version, start: { ...range.start }, end: { ...range.end } };
      }
      value.mapVersion = transaction.targetVersion;
      nodes.set(id, value); dirty.add(id);
      return id;
    };
    for (const op of transaction.operations) {
      if (op.op === 'initialize') { root = install(op.root); continue; }
      if (op.op === 'nodeTemplate') { install(op.node); continue; }
      if (op.op === 'textSplice') {
        const old = nodes.get(op.nodeId);
        if (!old || old.type !== 'text' || op.field !== 'text' || typeof op.text !== 'string' ||
            !scalar(old.text, op.startUtf16) || !scalar(old.text, op.endUtf16) || op.endUtf16 < op.startUtf16 || op.insertedUtf16Length !== op.text.length) fail('E_TEXT_SPLICE');
        if (op.sourceRuns !== null && !runsValid(op.sourceRuns, op.text.length)) fail('E_SOURCE_RUNS');
        const current = mapFor(old, history, transaction.targetVersion), shift = op.text.length - (op.endUtf16 - op.startUtf16);
        const runs = [...sliceRuns(current.runs, 0, op.startUtf16), ...(op.sourceRuns || []).map(([a, b, c, d]) => [a + op.startUtf16, b + op.startUtf16, c, d]),
          ...sliceRuns(current.runs, op.endUtf16, old.text.length, shift)];
        nodes.set(op.nodeId, { ...old, text: old.text.slice(0, op.startUtf16) + op.text + old.text.slice(op.endUtf16), sourceRuns: runs,
          sourceRange: undefined, mapVersion: transaction.targetVersion });
        if (!textEdits.has(op.nodeId)) textEdits.set(op.nodeId, []);
        textEdits.get(op.nodeId).push(op); dirty.add(op.nodeId);
        continue;
      }
      const parent = nodes.get(op.parentId);
      if (!parent) fail('E_PARENT');
      if (op.op === 'spliceChildren') {
        if (!integer(op.start) || !integer(op.deleteCount) || op.start < 0 || op.deleteCount < 0 || op.start + op.deleteCount > parent.childIds.length || !Array.isArray(op.inserted)) fail('E_CHILD_SPLICE');
        const inserted = op.inserted.map(install), childIds = parent.childIds.slice(); childIds.splice(op.start, op.deleteCount, ...inserted);
        nodes.set(op.parentId, { ...parent, childIds }); dirty.add(op.parentId);
      } else if (op.op === 'visibilityRange') {
        // The original consumer intersects this native range with the current
        // display group (HTML extraction can have removed raw children).
        if (op.coordinate !== 'child-index' || !integer(op.start) || !integer(op.end) || op.start < 0 || op.end < op.start || typeof op.visible !== 'boolean') fail('E_VISIBILITY');
        for (const id of parent.childIds.slice(op.start, op.end)) { const child = nodes.get(id); if (!child) fail('E_CHILD'); nodes.set(id, { ...child, hidden: !op.visible }); dirty.add(id); }
      } else fail('E_OPERATION');
    }
    const reachable = new Set(), parents = new Map();
    const visit = (id, active) => {
      if (active.has(id)) fail('E_CYCLE');
      if (reachable.has(id)) fail('E_DUPLICATE_CHILD');
      const record = nodes.get(id); if (!record) fail('E_CHILD');
      reachable.add(id); const path = new Set(active); path.add(id);
      for (const child of record.childIds) { parents.set(child, id); visit(child, path); }
    };
    visit(root, new Set());
    // Prune only after all retain references and operations have resolved.
    for (const id of nodes.keys()) if (!reachable.has(id)) nodes.delete(id);
    return { nodes, root, parents, history, version: transaction.targetVersion, dirty, textEdits, initialize };
  }
  const slotPattern = /<markit-slot data-node-id="(-?\d+)"><\/markit-slot>|<markit-slot data-children-start="(\d+)" data-children-end="(\d+)"><\/markit-slot>|<markit-slot data-children="preserve"><\/markit-slot>/g;
  const marker = (side, id) => `<!--markit-native:${side}:${id}-->`;
  function skeleton(state, id, preserve = () => false) {
    const record = state.nodes.get(id); if (!record) fail('E_CHILD');
    if (preserve(id)) return marker('start', id) + marker('end', id);
    let html = '';
    if (!record.hidden) {
      if (record.type === 'text') html = marker('text', id);
      else html = record.htmlTemplate.replace(slotPattern, (_, one, first, last) => {
        const ids = one !== undefined ? [Number(one)] : record.childIds.slice(first === undefined ? record.childStart || 0 : Number(first), last === undefined ? record.childEnd : Number(last));
        return ids.map(child => skeleton(state, child, preserve)).join('');
      });
    }
    return marker('start', id) + html + marker('end', id);
  }
  function references(fragment, document) {
    const refs = new Map(), walker = document.createTreeWalker(fragment, 128);
    while (walker.nextNode()) {
      const match = /^markit-native:(start|end|text):(-?\d+)$/.exec(walker.currentNode.data);
      if (!match) continue;
      const id = Number(match[2]); if (!refs.has(id)) refs.set(id, {});
      if (refs.get(id)[match[1]]) fail('E_DOM_MARKER');
      refs.get(id)[match[1]] = walker.currentNode;
    }
    for (const ref of refs.values()) if (!ref.start || !ref.end) fail('E_DOM_MARKER');
    return refs;
  }
  function rangeNodes(ref) {
    if (!ref || ref.start.parentNode !== ref.end.parentNode) return undefined;
    const nodes = []; let cursor = ref.start;
    while (cursor) { nodes.push(cursor); if (cursor === ref.end) return nodes; cursor = cursor.nextSibling; }
    return undefined;
  }
  function rewriteResources(fragment, bases) {
    for (const node of fragment.querySelectorAll('[src],[poster],link[href]')) for (const attr of ['src', 'poster', ...(node.localName === 'link' ? ['href'] : [])]) {
      const value = node.getAttribute(attr);
      if (!value || value.startsWith('#') || /^(?:[a-z][a-z\d+.-]*:|\/\/)/i.test(value)) continue;
      const base = value.startsWith('assets/') ? bases?.assets : bases?.document;
      const relative = value.startsWith('assets/') ? value.slice(7) : value.startsWith('public/') ? value.slice(7) : value;
      if (base) { try { node.setAttribute(attr, new URL(relative, base).href); } catch { fail('E_RESOURCE_URL'); } }
    }
  }
  function create({ article, onApplied = () => {}, onResync = () => {}, settings = {} }) {
    const document = article.ownerDocument;
    const nativeNodes = new WeakSet(), nativeAttributes = new WeakMap();
    let view, state = { nodes: new Map(), root: undefined, parents: new Map(), history: [], version: -1 }, refs = new Map(), cursor = { renderRevision: -1, renderEpoch: -1, sourceVersion: -1, contextVersion: -1 };
    const clear = () => { article.replaceChildren(); refs.clear(); state = { nodes: new Map(), parents: new Map(), history: [], version: -1 }; cursor = { renderRevision: -1, renderEpoch: -1, sourceVersion: -1, contextVersion: -1 }; };
    function init(next, options = {}) { if (identity(next) !== identity(view)) clear(); view = { ...next }; settings = { ...options }; }
    function apply(message) {
      if (identity(message.view) !== identity(view)) return false;
      const { begin, transaction, commit } = message;
      try {
        if (!begin || !commit || begin.baseRenderRevision !== cursor.renderRevision || !integer(begin.targetRenderRevision) || begin.targetRenderRevision <= cursor.renderRevision || begin.renderEpoch < cursor.renderEpoch || begin.documentId !== view.documentId) fail('E_RENDER_BASE');
        if (transaction.documentId !== view.documentId || transaction.targetVersion !== begin.sourceVersion) fail('E_TRANSACTION');
        const next = stage(state, transaction), rebuild = new Set();
        for (const id of next.dirty) {
          const old = state.nodes.get(id), record = next.nodes.get(id);
          if (!record) continue;
          if (sameRender(old, record)) continue;
          if (old?.type === 'text' && record.type === 'text' && old.hidden === record.hidden && refs.get(id)?.text) continue;
          let owner = id;
          while (owner !== undefined && (!rangeNodes(refs.get(owner)) || !next.nodes.has(owner))) owner = next.parents.get(owner) ?? state.parents.get(owner);
          rebuild.add(owner ?? next.root);
        }
        if (next.initialize || !refs.size) { rebuild.clear(); rebuild.add(next.root); }
        const structuralUnder = new Set();
        for (const id of rebuild) { let at = id; while (at !== undefined) { structuralUnder.add(at); at = next.parents.get(at); } }
        for (const id of [...rebuild]) { let parent = next.parents.get(id); while (parent !== undefined) { if (rebuild.has(parent)) { rebuild.delete(id); break; } parent = next.parents.get(parent); } }
        const plans = [];
        for (const id of rebuild) {
          const template = document.createElement('template');
          // Only fixed native slot tokens were expanded to comments; the
          // browser parses the complete affected owner context exactly once.
          template.innerHTML = skeleton(next, id, child => {
            if (child === id || structuralUnder.has(child) || !sameRender(state.nodes.get(child), next.nodes.get(child))) return false;
            const ref = refs.get(child), element = ref?.start.nextSibling;
            // A proven closed native element can move into this fixed slot
            // without reading/reparsing its cold descendants. Unpaired HTML
            // ranges still expand in their complete owner parse context.
            return element?.nodeType === 1 && element.nextSibling === ref.end && ref.start.parentNode === ref.end.parentNode;
          });
          rewriteResources(template.content, settings.resourceBases);
          const owned = document.createTreeWalker(template.content, -1);
          while (owned.nextNode()) {
            const node = owned.currentNode; nativeNodes.add(node);
            if (node.nodeType === 1) nativeAttributes.set(node, new Map([...node.attributes].map(attribute => [attribute.name, attribute.value])));
          }
          const fresh = references(template.content, document);
          if (!rangeNodes(fresh.get(id))) fail('E_DOM_CONTEXT');
          plans.push({ id, fragment: template.content, fresh });
        }
        // Everything above is detached and may fail without touching the live
        // article. The following synchronous mutations keep an undo journal.
        const undo = [];
        const move = (node, parent, before = null) => {
          if (node.parentNode === parent && node.nextSibling === before) return;
          const oldParent = node.parentNode, oldNext = node.nextSibling;
          undo.push(() => { if (oldParent) oldParent.insertBefore(node, oldNext?.parentNode === oldParent ? oldNext : null); else node.remove(); });
          parent.insertBefore(node, before);
        };
        const remove = node => { const parent = node.parentNode, next = node.nextSibling; undo.push(() => parent.insertBefore(node, next?.parentNode === parent ? next : null)); node.remove(); };
        const nextRefs = new Map(refs);
        const recordElements = new WeakSet();
        for (const ref of refs.values()) if (ref.start.nextSibling?.nodeType === 1) recordElements.add(ref.start.nextSibling);
        for (const plan of plans) for (const ref of plan.fresh.values()) if (ref.start.nextSibling?.nodeType === 1) recordElements.add(ref.start.nextSibling);
        const morph = (oldElement, element) => {
          const attributes = [...oldElement.attributes].map(attribute => [attribute.name, attribute.value]);
          const previous = nativeAttributes.get(oldElement) || new Map(), incoming = nativeAttributes.get(element) || new Map();
          undo.push(() => { for (const attribute of [...oldElement.attributes]) oldElement.removeAttribute(attribute.name); for (const [name, value] of attributes) oldElement.setAttribute(name, value); nativeAttributes.set(oldElement, previous); });
          const addedClasses = [...oldElement.classList].filter(name => !(previous.get('class') || '').split(/\s+/).includes(name));
          const nativeStyle = document.createElement('i').style; nativeStyle.cssText = previous.get('style') || '';
          const addedStyles = [...oldElement.style].filter(name => !nativeStyle.getPropertyValue(name)).map(name => [name, oldElement.style.getPropertyValue(name), oldElement.style.getPropertyPriority(name)]);
          // Attributes/classes/styles added by the existing asset controls
          // are client-owned. A native metadata refresh updates only the
          // attributes owned by the old/new native template.
          for (const name of previous.keys()) if (!incoming.has(name)) oldElement.removeAttribute(name);
          for (const [name, value] of incoming) if (oldElement.getAttribute(name) !== value) oldElement.setAttribute(name, value);
          for (const name of addedClasses) oldElement.classList.add(name);
          for (const [name, value, priority] of addedStyles) oldElement.style.setProperty(name, value, priority);
          nativeAttributes.set(oldElement, incoming);
          const desired = [...element.childNodes], oldOwned = [...oldElement.childNodes].filter(node => nativeNodes.has(node));
          for (let index = 0; index < desired.length; index++) {
            const old = oldOwned[index], nextChild = desired[index];
            if (old && old !== nextChild && old.nodeType === 1 && nextChild.nodeType === 1 && old.tagName === nextChild.tagName && old.namespaceURI === nextChild.namespaceURI && !recordElements.has(old) && !recordElements.has(nextChild)) {
              morph(old, nextChild); desired[index] = old;
            }
          }
          const keep = new Set(desired);
          for (const node of [...oldElement.childNodes]) if (nativeNodes.has(node) && !keep.has(node)) remove(node);
          let before = oldElement.firstChild;
          for (const node of desired) { if (node === before) before = before.nextSibling; else move(node, oldElement, before); }
        };
        try {
          for (const plan of plans) {
            const reused = new Set();
            for (const [id, freshRef] of plan.fresh) {
              if (id === plan.id || structuralUnder.has(id) || !sameRender(state.nodes.get(id), next.nodes.get(id))) continue;
              let parent = next.parents.get(id), covered = false;
              while (parent !== undefined && parent !== plan.id) { if (reused.has(parent)) { covered = true; break; } parent = next.parents.get(parent); }
              if (covered) continue;
              const oldNodes = rangeNodes(refs.get(id)), newNodes = rangeNodes(freshRef);
              if (!oldNodes || !newNodes) continue;
              const host = freshRef.start.parentNode;
              for (const node of oldNodes) move(node, host, freshRef.start);
              for (const node of newNodes) remove(node);
              reused.add(id);
            }
            // Populate new Text slots only after unchanged ranges have moved.
            const actualRefs = references(plan.fragment, document);
            for (const [id, ref] of actualRefs) {
              const record = next.nodes.get(id);
              if (record?.type === 'text' && ref.text && ref.text.nodeType === 8) {
                const oldText = refs.get(id)?.text;
                const text = oldText?.nodeType === 3 ? oldText : document.createTextNode(record.text);
                nativeNodes.add(text);
                move(text, ref.text.parentNode, ref.text); ref.text = text;
              }
              nextRefs.set(id, ref);
            }
            // A native ID with a single, closed browser element keeps that
            // actual element even when its attributes/template change. This
            // is keyed reuse, never text/signature matching.
            for (const [id, ref] of [...actualRefs].reverse()) {
              const oldRef = refs.get(id), element = ref.start.nextSibling, oldElement = oldRef?.start.nextSibling;
              if (!oldElement || element === oldElement || element?.nodeType !== 1 || oldElement.nodeType !== 1 ||
                  element.nextSibling !== ref.end || oldElement.nextSibling !== oldRef.end || element.tagName !== oldElement.tagName) continue;
              morph(oldElement, element);
              move(oldElement, element.parentNode, element); remove(element);
            }
            const oldNodes = rangeNodes(refs.get(plan.id));
            const host = oldNodes?.[0].parentNode || article, before = oldNodes?.[0] || null;
            for (const node of [...plan.fragment.childNodes]) move(node, host, before);
            for (const node of oldNodes || []) remove(node);
          }
          for (const id of next.dirty) {
            const record = next.nodes.get(id), ref = nextRefs.get(id);
            if (record?.type !== 'text' || !ref?.text || ref.text.nodeType !== 3 || ref.text.data === record.text) continue;
            const old = ref.text.data; undo.push(() => { ref.text.data = old; });
            const edits = next.textEdits.get(id);
            if (edits && old === state.nodes.get(id)?.text) for (const op of edits) ref.text.replaceData(op.startUtf16, op.endUtf16 - op.startUtf16, op.text);
            else ref.text.replaceData(0, ref.text.length, record.text);
          }
        } catch (error) { for (const restore of undo.reverse()) restore(); throw error; }
        for (const id of nextRefs.keys()) if (!next.nodes.has(id)) nextRefs.delete(id);
        const touched = new Set();
        for (const id of next.dirty) {
          if (sameRender(state.nodes.get(id), next.nodes.get(id))) continue;
          const ref = nextRefs.get(id);
          for (const node of rangeNodes(ref) || []) {
            const element = node.nodeType === 1 ? node : node.nodeType === 3 ? node.parentElement : undefined;
            if (element) touched.add(element);
          }
        }
        state = next; refs = nextRefs;
        changedRoots = [...touched].filter(node => article.contains(node));
        cursor = { sourceVersion: begin.sourceVersion, parseVersion: begin.parseVersion, contextVersion: begin.contextVersion, renderEpoch: begin.renderEpoch, renderRevision: begin.targetRenderRevision };
        onApplied({ view, ...cursor }); return true;
      } catch (error) { onResync({ view, renderRevision: cursor.renderRevision, reason: error.message || 'E_DOM_APPLY' }); return false; }
    }
    function textEntries() {
      const entries = [];
      for (const [id, ref] of refs) { const record = state.nodes.get(id); if (record?.type === 'text' && !record.hidden && ref.text?.nodeType === 3 && article.contains(ref.text)) entries.push({ id, node: ref.text, ...mapFor(record, state.history, state.version) }); }
      return entries.sort((a, b) => a.node === b.node ? 0 : a.node.compareDocumentPosition(b.node) & 2 ? 1 : -1);
    }
    function blockEntries() {
      const entries = [];
      for (const [id, ref] of refs) { const record = state.nodes.get(id), range = record && mapFor(record, state.history, state.version).range;
        const element = ref.start.nextSibling;
        if (!record?.hidden && range && element?.nodeType === 1 && article.contains(element)) entries.push({ id, node: element, start: range[0], end: range[1] }); }
      return entries;
    }
    let changedRoots = [];
    return { init, apply, textEntries, blockEntries, get changedRoots() { return changedRoots.slice(); }, get cursor() { return { ...cursor }; }, get view() { return view && { ...view }; },
      get nodes() { return state.nodes; }, textNode: id => refs.get(id)?.text, mapPoint, toLogical };
  }
  return { stage, create, identity, damageRuns, sliceRuns, mapPoint, toLogical };
})();
if (typeof module !== 'undefined') module.exports = MarkitNativeView;
if (typeof window !== 'undefined') window.MarkitNativeView = MarkitNativeView;
