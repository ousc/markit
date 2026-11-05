'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { mapPoint, toLogical } = require('../media/native-view');

test('native UTF16 runs preserve emoji boundaries without a source UTF8 mirror', () => {
  const runs = [[0, 2, 5, 7], [2, 4, 7, 9], [4, 5, 9, 10]];
  for (const logical of [0, 2, 4, 5]) assert.equal(toLogical(runs, mapPoint(runs, logical)), logical);
  assert.equal(mapPoint(runs, 4), 9);
});
test('native contraction endpoints cover escaped punctuation while opaque entity/code have no fake runs', () => {
  const runs = [[0, 1, 10, 11], [1, 2, 11, 13], [2, 4, 13, 15]];
  assert.equal(mapPoint(runs, 1), 11); assert.equal(mapPoint(runs, 2), 13);
  assert.equal(toLogical(runs, 12), 1); assert.equal(toLogical(runs, 12, true), 2);
  assert.equal(mapPoint(undefined, 0), undefined);
});
test('language-native physical ranges do not interpolate hidden branch gaps or infer code entities', () => {
  const runs = [[0, 3, 30, 33], [3, 6, 50, 53]];
  assert.equal(toLogical(runs, 40), undefined); assert.equal(mapPoint(runs, 6), 53);
  assert.equal(mapPoint([[0, 5, 20, 25]], 3), 23, 'literal code &amp; remains its native literal, with no client decode');
});
