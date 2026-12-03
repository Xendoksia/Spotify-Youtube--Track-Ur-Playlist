/** The summary's sound effects, worked out here rather than recorded (as the phone's data/effects.dart, by the same
 * sums so both apps sound alike): a typewriter's keys and its bell on the analog theme's first slide, a
 * heartbeat on the stage theme's pulse and a fire crackling in the New Year's fireplace. One plays at a time,
 * beside the songs' previews (preview.ts) */

const RATE = 22050;

/** Noise from -1 to 1, the same for the same seed */
function noise(seed: number): () => number {
  let state = seed;
  return () => ((state = (state * 48271) % 2147483647) / 2147483647) * 2 - 1;
}

/** A key struck: a short burst of noise and a low knock, a little louder or softer each time */
function addKey(out: Float32Array, at: number, index: number, soft: boolean) {
  const draw = noise(1000 + index);
  const loud = (0.55 + 0.25 * (draw() * 0.5 + 0.5)) * (soft ? 0.5 : 1);
  const start = Math.round(at * RATE);
  for (let s = 0; s < 0.03 * RATE && start + s < out.length; s++) {
    const t = s / RATE;
    out[start + s] += loud * (0.6 * draw() * Math.exp(-t / 0.004) + 0.5 * Math.sin(2 * Math.PI * 180 * t) * Math.exp(-t / 0.012));
  }
}

/** The bell at the end of a line */
function addBell(out: Float32Array, at: number) {
  const start = Math.round(at * RATE);
  for (let s = 0; s < 0.9 * RATE && start + s < out.length; s++) {
    const t = s / RATE;
    out[start + s] += 0.25 * Math.exp(-t / 0.35) * (Math.sin(2 * Math.PI * 2093 * t) + 0.3 * Math.sin(2 * Math.PI * 4186 * t));
  }
}

/** The typewriter typing lines of these lengths, a letter every stepMs from startMs, the bell after each line but
 * the last; spaces struck softer */
export function typingSamples(lines: string[], stepMs: number, startMs: number): Float32Array {
  const total = lines.reduce((n, line) => n + line.length, 0);
  const out = new Float32Array(Math.ceil(((startMs + total * stepMs + 1200) / 1000) * RATE));
  let index = 0;
  lines.forEach((line, row) => {
    for (const letter of line) {
      index++;
      addKey(out, (startMs + index * stepMs) / 1000, index, letter === " ");
    }
    if (row < lines.length - 1) addBell(out, (startMs + index * stepMs + 60) / 1000);
  });
  return clip(out);
}

/** One beat of a heart, lub and dub: a low thump falling in pitch with a soft knock at its start, loud enough on a
 * phone's small speaker */
function addThump(out: Float32Array, at: number, loud: number, seed: number) {
  const draw = noise(seed);
  const start = Math.round(at * RATE);
  let phase = 0;
  for (let s = 0; s < 0.2 * RATE && start + s < out.length; s++) {
    const t = s / RATE;
    phase += (2 * Math.PI * (50 + 70 * Math.exp(-t / 0.03))) / RATE;
    const swell = (1 - Math.exp(-t / 0.008)) * Math.exp(-t / 0.05);
    out[start + s] += loud * (swell * (Math.sin(phase) + 0.4 * Math.sin(2 * phase)) + 0.25 * draw() * Math.exp(-t / 0.006));
  }
}

/** A heartbeat at about 65 a minute, one beat to play over and over */
export function heartbeatSamples(): Float32Array {
  const out = new Float32Array(Math.round(0.92 * RATE));
  addThump(out, 0, 0.9, 7);
  addThump(out, 0.28, 0.65, 11);
  return clip(out);
}

/** A log's snap: a sharp tick of noise with a little ring to it */
function addPop(out: Float32Array, at: number, loud: number, seed: number) {
  const draw = noise(seed);
  const start = Math.round(at * RATE);
  const tone = 900 + 1400 * (draw() * 0.5 + 0.5);
  for (let s = 0; s < 0.025 * RATE && start + s < out.length; s++) {
    const t = s / RATE;
    out[start + s] += loud * (0.8 * draw() * Math.exp(-t / 0.002) + 0.25 * Math.sin(2 * Math.PI * tone * t) * Math.exp(-t / 0.004));
  }
}

/** A fire in the grate for the New Year's fireplace: a soft roar under snaps at uneven times, three seconds to play
 * over and over, the roar's end running into its start so the loop has no seam */
export function crackleSamples(): Float32Array {
  const length = 3 * RATE;
  const fade = Math.round(0.1 * RATE);
  const roar = new Float32Array(length + fade);
  const draw = noise(31);
  let low = 0;
  for (let s = 0; s < roar.length; s++) {
    low += (draw() - low) * 0.03;
    roar[s] = low * 0.9;
  }
  const out = new Float32Array(length);
  for (let s = 0; s < length; s++) out[s] = s < fade ? roar[s] * (s / fade) + roar[length + s] * (1 - s / fade) : roar[s];
  const pick = noise(57);
  let at = 0.04;
  let index = 0;
  while (at < 2.92) {
    addPop(out, at, 0.25 + 0.6 * (pick() * 0.5 + 0.5), 300 + index++);
    at += 0.05 + 0.3 * (pick() * 0.5 + 0.5) ** 2;
  }
  return clip(out);
}

function clip(out: Float32Array): Float32Array {
  for (let i = 0; i < out.length; i++) out[i] = Math.max(-1, Math.min(1, out[i]));
  return out;
}

let context: AudioContext | null = null;
let playing: AudioBufferSourceNode | null = null;

/** Plays the sound from offset seconds into it (the slide may have been showing a while when the sound comes on),
 * over and over when loop */
export function playEffect(samples: Float32Array, loop: boolean, offset = 0) {
  stopEffect();
  context ??= new AudioContext();
  const buffer = context.createBuffer(1, samples.length, RATE);
  buffer.getChannelData(0).set(samples);
  const source = context.createBufferSource();
  source.buffer = buffer;
  source.loop = loop;
  const gain = context.createGain();
  gain.gain.value = 0.5;
  source.connect(gain).connect(context.destination);
  const at = loop ? offset % buffer.duration : offset;
  if (at < buffer.duration) source.start(0, at);
  playing = source;
  void context.resume();
}

export function stopEffect() {
  try {
    playing?.stop();
  } catch {
    // Never started: its offset was past its end
  }
  playing = null;
}

/** Held, the sound waits with the slide */
export function holdEffect(hold: boolean) {
  if (!context) return;
  void (hold ? context.suspend() : context.resume());
}
