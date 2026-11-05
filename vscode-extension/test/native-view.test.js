'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { stage, mapPoint, toLogical, damageRuns, sliceRuns } = require('../media/native-view');
const empty = () => ({ nodes: new Map(), root: undefined, version: -1, history: [] });
const text = (nodeId, value, sourceRuns) => ({ nodeId, type: 'text', text: value, sourceRuns });
const element = (nodeId, children) => ({ nodeId, type: 'element', htmlTemplate: '<p><markit-slot data-children="preserve"></markit-slot></p>', childIds: children.map(child => child.nodeId), children });
const transaction = (baseVersion, targetVersion, operations, sourceDamage = []) => ({ documentId: 'doc', coordinate: 'logical-text-utf8', baseVersion, targetVersion, operations, sourceDamage });

test('native UTF16 splice preserves source and old state without decoding a source mirror', () => {
  const old = stage(empty(), transaction(-1, 0, [{ op: 'initialize', root: element(0, [text(1, 'a😀b', [[0, 4, 10, 14]])]) }]));
  const next = stage(old, transaction(0, 1, [{ op: 'textSplice', nodeId: 1, field: 'text', startByte: 1, endByte: 5,
    startUtf16: 1, endUtf16: 3, insertedUtf16Length: 1, text: '中', sourceRuns: [[0, 1, 11, 12]] }], [[0, 11, 15, 11, 13, 3, 1]]));
  assert.equal(next.nodes.get(1).text, 'a中b'); assert.equal(old.nodes.get(1).text, 'a😀b');
  assert.deepEqual(next.nodes.get(1).sourceRuns, [[0, 1, 10, 11], [1, 2, 11, 12], [2, 3, 12, 13]]);
  assert.deepEqual(old.nodes.get(1).sourceRuns, [[0, 4, 10, 14]]);
});
test('same-source initialize resolves retain before pruning and unknown retain fails atomically', () => {
  const old = stage(empty(), transaction(-1, 0, [{ op: 'initialize', root: element(0, [text(1, 'cold', [[0, 4, 0, 4]])]) }]));
  const next = stage(old, transaction(0, 0, [{ op: 'initialize', root: { ...element(0, []), childIds: [1], children: [{ nodeId: 1, retain: true }] } }]));
  assert.equal(next.nodes.get(1), old.nodes.get(1));
  assert.throws(() => stage(next, transaction(0, 0, [{ op: 'initialize', root: { nodeId: 99, retain: true } }])), /E_RETAIN/);
  assert.equal(old.nodes.get(1).text, 'cold');
});
test('cuts inside a surrogate and duplicate child topology reject before state mutation', () => {
  const old = stage(empty(), transaction(-1, 0, [{ op: 'initialize', root: element(0, [text(1, '😀', [[0, 2, 0, 2]])]) }]));
  assert.throws(() => stage(old, transaction(0, 1, [{ op: 'textSplice', nodeId: 1, field: 'text', startUtf16: 1, endUtf16: 2, text: '', insertedUtf16Length: 0, sourceRuns: [] }])), /E_TEXT_SPLICE/);
  assert.throws(() => stage(old, transaction(0, 1, [{ op: 'spliceChildren', parentId: 0, start: 1, deleteCount: 0, inserted: [{ nodeId: 1, retain: true }] }])), /E_DUPLICATE_CHILD/);
  assert.equal(old.nodes.get(1).text, '😀');
});
test('escape proof is atomic, quote gap is not interpolated, and physical damage is separate', () => {
  const runs = [[0, 1, 0, 1], [1, 2, 1, 3], [2, 3, 7, 8]];
  assert.equal(mapPoint(runs, 2), 3); assert.equal(toLogical(runs, 5), undefined);
  assert.equal(toLogical(runs, 2), 1); assert.equal(toLogical(runs, 2, true), 2);
  assert.deepEqual(sliceRuns(runs, 1, 2), [[1, 2, 1, 3]]);
  assert.deepEqual(damageRuns(runs, [[0, 1, 2, 1, 2, 0, 0]]), [[0, 1, 0, 1], [2, 3, 6, 7]]);
});
test('actual deletion uses an empty proof and updated Text replaces maps without a splice', () => {
  const old = stage(empty(), transaction(-1, 0, [{ op: 'initialize', root: element(0, [text(1, 'abc', [[0, 3, 0, 3]])]) }]));
  const one = stage(old, transaction(0, 1, [{ op: 'textSplice', nodeId: 1, field: 'text', startUtf16: 1, endUtf16: 2, text: '', insertedUtf16Length: 0, sourceRuns: [] }], [[0, 1, 2, 1, 2, 0, 0]]));
  assert.equal(one.nodes.get(1).text, 'ac');
  const two = stage(one, transaction(1, 2, [{ op: 'nodeTemplate', node: text(1, '*', [[0, 1, 0, 2]]) }]));
  assert.deepEqual(two.nodes.get(1).sourceRuns, [[0, 1, 0, 2]]); assert.equal(one.nodes.get(1).text, 'ac');
});
