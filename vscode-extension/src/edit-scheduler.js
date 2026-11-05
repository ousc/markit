'use strict';

// Flush requests only. Source batches have a separate ordered ACK queue.
class EditScheduler {
  constructor({ run, onError = () => {}, debounceMs = 24, clock = globalThis }) {
    this.run = run;
    this.onError = onError;
    this.delay = Math.min(5000, Math.max(0, Number.isFinite(Number(debounceMs)) ? Number(debounceMs) : 24));
    this.interval = this.delay;
    this.maxWait = Math.max(this.delay, 120);
    this.clock = clock;
    this.pending = new Map();
    this.lastStart = -Infinity;
    this.running = false;
    this.disposed = false;
  }
  now() { return this.clock.now ? this.clock.now() : Date.now(); }
  schedule(key, value) {
    if (this.disposed) return;
    const now = this.now(), old = this.pending.get(key);
    this.pending.set(key, { value, first: old?.first ?? now, last: now });
    this.arm();
  }
  due(entry) {
    return Math.max(this.lastStart + this.interval,
      Math.min(entry.last + this.delay, entry.first + this.maxWait));
  }
  arm() {
    this.clearTimer();
    if (this.disposed || this.paused || this.running || !this.pending.size) return;
    const due = Math.min(...Array.from(this.pending.values(), entry => this.due(entry)));
    this.timer = this.clock.setTimeout(() => this.start(), Math.max(0, due - this.now()));
  }
  start() {
    this.timer = undefined;
    if (this.disposed || this.paused || this.running) return;
    const ready = [...this.pending].filter(([, entry]) => this.due(entry) <= this.now());
    if (!ready.length) { this.arm(); return; }
    const [key, entry] = ready.sort((a, b) => a[1].first - b[1].first)[0];
    this.pending.delete(key);
    this.active = [key, entry];
    this.running = true;
    this.lastStart = this.now();
    Promise.resolve().then(() => this.disposed ? undefined : this.run(key, entry.value))
      .catch(failure => { if (!this.disposed) this.onError(failure); })
      .finally(() => { this.active = undefined; this.running = false; this.arm(); });
  }
  clearTimer() {
    if (this.timer !== undefined) this.clock.clearTimeout(this.timer);
    this.timer = undefined;
  }
  pause() {
    this.paused = true;
    this.clearTimer();
    // Retain a canceled flush; never store or replace source edits here.
    if (this.active && !this.pending.has(this.active[0])) this.pending.set(...this.active);
  }
  resume() { this.paused = false; this.arm(); }
  cancel() { this.clearTimer(); this.pending.clear(); this.active = undefined; }
  dispose() { this.disposed = true; this.cancel(); }
}

module.exports = { EditScheduler };
