/** The summary's sound effects, worked out here rather than recorded (as the phone's data/effects.dart, by the same
 * sums so both apps sound alike): a typewriter's keys and its bell on the analog theme's first slide, a
 * heartbeat on the stage theme's pulse, and the New Year's fireworks and its fire crackling in the fireplace. One
 * plays at a time, beside the songs' previews (preview.ts) */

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

/** A burst of crackle: a few sharp ticks a few ms apart, each a breath of noise with only its high end (each
 * sample less the one before) */
function addCrackle(out: Float32Array, at: number, loud: number, ticks: number, seed: number) {
  const draw = noise(seed);
  let start = Math.round(at * RATE);
  for (let k = 0; k < ticks; k++) {
    const level = loud * (0.6 + 0.4 * (draw() * 0.5 + 0.5));
    let before = 0;
    for (let s = 0; s < 0.004 * RATE && start + s < out.length; s++) {
      const now = draw();
      out[start + s] += level * (now - before) * Math.exp(-s / (0.0007 * RATE));
      before = now;
    }
    start += Math.round((0.002 + 0.008 * (draw() * 0.5 + 0.5)) * RATE);
  }
}

/** A log giving way: a soft thud under a louder snap */
function addSnap(out: Float32Array, at: number, loud: number, seed: number) {
  const draw = noise(seed);
  const start = Math.round(at * RATE);
  for (let s = 0; s < 0.06 * RATE && start + s < out.length; s++) {
    const t = s / RATE;
    out[start + s] += loud * (0.9 * draw() * Math.exp(-t / 0.003) + 0.5 * Math.sin(2 * Math.PI * 140 * t) * Math.exp(-t / 0.015));
  }
}

/** Low noise: white noise smoothed twice, steady from its first sample */
function rumble(length: number, seed: number, smooth: number): Float32Array {
  const draw = noise(seed);
  const out = new Float32Array(length);
  let low = 0;
  let lower = 0;
  for (let s = -RATE; s < length; s++) {
    low += (draw() - low) * smooth;
    lower += (low - lower) * smooth;
    if (s >= 0) out[s] = lower;
  }
  return out;
}

/** Scaled so its loudest sample is at peak */
function loudest(out: Float32Array, peak: number): Float32Array {
  let most = 0;
  for (let i = 0; i < out.length; i++) most = Math.max(most, Math.abs(out[i]));
  if (most > 0) for (let i = 0; i < out.length; i++) out[i] *= peak / most;
  return out;
}

/** A fire in the grate for the New Year's fireplace, four seconds to play over and over: a low roar breathing
 * slowly (in whole turns of the loop, so it has no seam), a faint hiss, bursts of crackle at uneven times, mostly
 * small, and now and then a log snapping */
export function crackleSamples(): Float32Array {
  const length = 4 * RATE;
  const fade = Math.round(0.2 * RATE);
  const roar = rumble(length + fade, 31, 0.02);
  const hiss = noise(37);
  const out = new Float32Array(length);
  for (let s = 0; s < length; s++) {
    const low = s < fade ? roar[s] * (s / fade) + roar[length + s] * (1 - s / fade) : roar[s];
    const turn = s / length;
    const breath = 0.75 + 0.15 * Math.sin(2 * Math.PI * turn) + 0.1 * Math.sin(4 * Math.PI * turn + 1);
    out[s] = 6 * low * breath + 0.012 * hiss();
  }
  const pick = noise(57);
  let at = 0.03;
  let index = 0;
  while (at < 3.95) {
    const size = (pick() * 0.5 + 0.5) ** 3;
    addCrackle(out, at, 0.15 + 0.7 * size, 1 + Math.floor((pick() * 0.5 + 0.5) * 4), 300 + index++);
    at += 0.02 + 0.22 * (pick() * 0.5 + 0.5) ** 2;
  }
  for (const snap of [0.7, 2.25, 3.4]) addSnap(out, snap, 0.8, 900 + Math.round(snap * 10));
  return clip(loudest(out, 0.85));
}

/** A rocket going up: a hiss of noise rising in loudness for its climb, cut short when it bursts */
function addWhistle(out: Float32Array, at: number, length: number, seed: number) {
  const draw = noise(seed);
  const start = Math.round(at * RATE);
  let before = 0;
  for (let s = 0; s < length * RATE && start + s < out.length; s++) {
    const now = draw();
    const t = s / (length * RATE);
    out[start + s] += 0.12 * t * t * (now - before);
    before = now;
  }
}

/** A burst: a sharp crack, a deep boom rolling away and the sparks sizzling as they fall */
function addBoom(out: Float32Array, at: number, loud: number, seed: number) {
  const draw = noise(seed);
  const start = Math.round(at * RATE);
  const body = rumble(Math.round(1.2 * RATE), seed + 1, 0.06);
  for (let s = 0; s < body.length && start + s < out.length; s++) {
    const t = s / RATE;
    out[start + s] += loud * (0.7 * draw() * Math.exp(-t / 0.004) + 10 * body[s] * Math.exp(-t / 0.25)
      + 0.5 * Math.sin(2 * Math.PI * 48 * t) * Math.exp(-t / 0.3));
  }
  const pick = noise(seed + 2);
  for (let k = 0; k < 34; k++) {
    const when = 0.1 + 1.3 * (pick() * 0.5 + 0.5) ** 1.6;
    addCrackle(out, at + when, loud * 0.35 * Math.exp(-when / 0.7), 1 + (k % 3), seed + 10 + k);
  }
}

/** The New Year's fireworks after the countdown, from the slide's start: each rocket launched at its time (ms),
 * rising for riseMs and bursting */
export function fireworksSamples(launches: number[], riseMs: number): Float32Array {
  const out = new Float32Array(Math.ceil(((Math.max(...launches) + riseMs + 2000) / 1000) * RATE));
  launches.forEach((launch, i) => {
    addWhistle(out, launch / 1000, riseMs / 1000, 500 + i);
    addBoom(out, (launch + riseMs) / 1000, i % 3 === 0 ? 1 : 0.75, 600 + i * 50);
  });
  return clip(loudest(out, 0.9));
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
