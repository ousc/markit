'use strict';

const { TextDecoder } = require('node:util');

const LIMITS = Object.freeze({ headerBytes: 8192, bodyBytes: 16 * 1024 * 1024,
  pendingRequests: 16, pendingBytes: 32 * 1024 * 1024, chunkBytes: 65536 });

class ProtocolError extends Error {
  constructor(message, code = 'E_PROTOCOL') { super(message); this.name = 'ProtocolError'; this.code = code; }
}

function encodeFrame(value) {
  const body = Buffer.from(JSON.stringify(value), 'utf8');
  if (!body.length || body.length > LIMITS.bodyBytes) throw new ProtocolError('Worker request exceeds the frame limit.', 'E_BODY_LIMIT');
  return { bytes: Buffer.concat([Buffer.from(`Content-Length: ${body.length}\r\n\r\n`, 'ascii'), body]), bodyBytes: body.length };
}

class FrameDecoder {
  constructor(receive) {
    this.receive = receive;
    this.header = Buffer.allocUnsafe(LIMITS.headerBytes);
    this.used = 0;
    this.body = null;
    this.bodyUsed = 0;
    this.finished = false;
    this.utf8 = new TextDecoder('utf-8', { fatal: true });
  }

  accept(chunk) {
    if (this.finished) throw new ProtocolError('Data arrived after worker stream ended.');
    let offset = 0;
    while (offset < chunk.length) {
      if (!this.body) {
        const byte = chunk[offset++];
        if (byte > 127 || this.used === LIMITS.headerBytes) throw new ProtocolError('Invalid worker frame header.');
        this.header[this.used++] = byte;
        if (this.used < 4 || this.header[this.used - 4] !== 13 || this.header[this.used - 3] !== 10 ||
            this.header[this.used - 2] !== 13 || this.header[this.used - 1] !== 10) continue;
        const match = /^Content-Length: ([0-9]+)\r\n\r\n$/.exec(this.header.toString('ascii', 0, this.used));
        if (!match) throw new ProtocolError('Invalid worker Content-Length header.');
        const size = Number(match[1]);
        if (!Number.isSafeInteger(size) || size < 1 || size > LIMITS.bodyBytes) throw new ProtocolError('Invalid worker frame length.');
        this.body = Buffer.allocUnsafe(size); this.bodyUsed = 0; this.used = 0;
      } else {
        const count = Math.min(this.body.length - this.bodyUsed, chunk.length - offset);
        chunk.copy(this.body, this.bodyUsed, offset, offset + count);
        offset += count; this.bodyUsed += count;
        if (this.bodyUsed !== this.body.length) continue;
        const body = this.body;
        this.body = null; this.bodyUsed = 0;
        let value;
        try { value = JSON.parse(this.utf8.decode(body)); }
        catch { throw new ProtocolError('Worker returned invalid UTF-8 or JSON.'); }
        if (!value || Array.isArray(value) || typeof value !== 'object') throw new ProtocolError('Worker frame must contain a JSON object.');
        this.receive(value);
      }
    }
  }

  finish() {
    if (this.finished) return;
    this.finished = true;
    if (this.used || this.body) throw new ProtocolError('Worker stream ended in an incomplete frame.');
  }
}

module.exports = { LIMITS, ProtocolError, encodeFrame, FrameDecoder };
