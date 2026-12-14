// Downmixes to mono, resamples to 16 kHz, and posts 100 ms Int16 chunks.
class Pcm16k extends AudioWorkletProcessor {
  constructor() {
    super();
    this.ratio = sampleRate / 16000;
    this.pos = 0;            // fractional read position into the incoming stream
    this.out = new Int16Array(1600);
    this.n = 0;
    this.prev = 0;           // last sample of the previous block, for interpolation
  }

  process(inputs) {
    const chans = inputs[0];
    if (!chans || !chans.length) return true;
    const len = chans[0].length;
    const mono = new Float32Array(len);
    for (const ch of chans) for (let i = 0; i < len; i++) mono[i] += ch[i] / chans.length;

    while (this.pos < len) {
      const i = Math.floor(this.pos);
      const f = this.pos - i;
      const a = i === 0 ? this.prev : mono[i - 1];
      const b = mono[i];
      const s = Math.max(-1, Math.min(1, a + (b - a) * f));
      this.out[this.n++] = s < 0 ? s * 0x8000 : s * 0x7fff;
      if (this.n === this.out.length) {
        this.port.postMessage(this.out.buffer, [this.out.buffer]);
        this.out = new Int16Array(1600);
        this.n = 0;
      }
      this.pos += this.ratio;
    }
    this.pos -= len;
    this.prev = mono[len - 1];
    return true;
  }
}
registerProcessor("pcm-16k", Pcm16k);
