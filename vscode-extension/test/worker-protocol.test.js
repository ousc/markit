'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { FrameDecoder, encodeFrame, LIMITS } = require('../src/worker-protocol');

test('worker framing accepts every split and sticky UTF-8 frames', () => {
  const values = [{ type: 'response', text: '中😀\r\n' }, { next: true }];
  const frame = encodeFrame(values[0]).bytes;
  for (let at = 0; at <= frame.length; at++) {
    const got = [], decoder = new FrameDecoder(value => got.push(value));
    decoder.accept(frame.subarray(0, at)); decoder.accept(frame.subarray(at)); decoder.finish();
    assert.deepEqual(got, [values[0]]);
  }
  const got = [], decoder = new FrameDecoder(value => got.push(value));
  for (const byte of Buffer.concat(values.map(value => encodeFrame(value).bytes))) decoder.accept(Buffer.from([byte]));
  decoder.finish(); assert.deepEqual(got, values);
});

test('worker framing rejects malformed lengths, extra headers and truncated EOF', () => {
  for (const header of ['Content-Length: -1\r\n\r\n', 'Content-Length: 0\r\n\r\n',
    `Content-Length: ${LIMITS.bodyBytes + 1}\r\n\r\n`, 'Content-Length: 1\r\nExtra: x\r\n\r\n',
    'Content-Length: 1\r\nContent-Length: 1\r\n\r\n', 'Content-Length: 999999999999999999999\r\n\r\n']) {
    assert.throws(() => new FrameDecoder(() => {}).accept(Buffer.from(header)));
  }
  for (const partial of ['Content-', 'Content-Length: 2\r\n\r\n{']) {
    const decoder = new FrameDecoder(() => {}); decoder.accept(Buffer.from(partial)); assert.throws(() => decoder.finish());
  }
  assert.throws(() => new FrameDecoder(() => {}).accept(Buffer.alloc(LIMITS.headerBytes + 1, 65)));
});

test('worker framing validates complete UTF-8 and JSON without replacement decoding', () => {
  const invalid = [Buffer.from([0xc3, 0x28]), Buffer.from('{'), Buffer.from('[]'), Buffer.from('null')];
  for (const body of invalid) {
    const decoder = new FrameDecoder(() => assert.fail('invalid frame was delivered'));
    assert.throws(() => decoder.accept(Buffer.concat([Buffer.from(`Content-Length: ${body.length}\r\n\r\n`), body])));
  }
  const encoded = encodeFrame({ text: '😀' });
  assert.equal(encoded.bodyBytes, Buffer.byteLength(JSON.stringify({ text: '😀' })));
});
