/// The summary's sound effects, worked out here rather than recorded (as the desktop app's effects.ts, by the same
/// sums so both apps sound alike): a typewriter's keys and its bell on the analog theme's first slide, a heartbeat
/// on the stage theme's pulse, the New Year's fireworks and its fire crackling in the fireplace, the spring's
/// morning on its first slide, the summer's waves and the autumn's rain. One plays at a time, beside the songs'
/// previews (preview.dart)
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

const _rate = 22050;

/// Noise from -1 to 1, the same for the same seed
double Function() _noise(int seed) {
  var state = seed;
  return () => (state = (state * 48271) % 2147483647) / 2147483647 * 2 - 1;
}

/// A key struck: a short burst of noise and a low knock, a little louder or softer each time
void _addKey(Float64List out, double at, int index, bool soft) {
  final draw = _noise(1000 + index);
  final loud = (0.55 + 0.25 * (draw() * 0.5 + 0.5)) * (soft ? 0.5 : 1);
  final start = (at * _rate).round();
  for (var s = 0; s < 0.03 * _rate && start + s < out.length; s++) {
    final t = s / _rate;
    out[start + s] += loud * (0.6 * draw() * math.exp(-t / 0.004) + 0.5 * math.sin(2 * math.pi * 180 * t) * math.exp(-t / 0.012));
  }
}

/// The bell at the end of a line
void _addBell(Float64List out, double at) {
  final start = (at * _rate).round();
  for (var s = 0; s < 0.9 * _rate && start + s < out.length; s++) {
    final t = s / _rate;
    out[start + s] += 0.25 * math.exp(-t / 0.35) * (math.sin(2 * math.pi * 2093 * t) + 0.3 * math.sin(2 * math.pi * 4186 * t));
  }
}

/// The typewriter typing these lines, a letter every [stepMs] from [startMs], the bell after each line but the
/// last, spaces struck softer
Float64List typingSamples(List<String> lines, int stepMs, int startMs) {
  final total = lines.fold<int>(0, (n, line) => n + line.length);
  final out = Float64List(((startMs + total * stepMs + 1200) / 1000 * _rate).ceil());
  var index = 0;
  for (final (row, line) in lines.indexed) {
    for (final letter in line.split('')) {
      index++;
      _addKey(out, (startMs + index * stepMs) / 1000, index, letter == ' ');
    }
    if (row < lines.length - 1) _addBell(out, (startMs + index * stepMs + 60) / 1000);
  }
  return _clip(out);
}

/// One beat of a heart, lub and dub: a low thump falling in pitch with a soft knock at its start, loud enough on a
/// phone's small speaker
void _addThump(Float64List out, double at, double loud, int seed) {
  final draw = _noise(seed);
  final start = (at * _rate).round();
  var phase = 0.0;
  for (var s = 0; s < 0.2 * _rate && start + s < out.length; s++) {
    final t = s / _rate;
    phase += 2 * math.pi * (50 + 70 * math.exp(-t / 0.03)) / _rate;
    final swell = (1 - math.exp(-t / 0.008)) * math.exp(-t / 0.05);
    out[start + s] += loud * (swell * (math.sin(phase) + 0.4 * math.sin(2 * phase)) + 0.25 * draw() * math.exp(-t / 0.006));
  }
}

/// A heartbeat at about 65 a minute, one beat to play over and over
Float64List heartbeatSamples() {
  final out = Float64List((0.92 * _rate).round());
  _addThump(out, 0, 0.9, 7);
  _addThump(out, 0.28, 0.65, 11);
  return _clip(out);
}

/// A burst of crackle: a few sharp ticks a few ms apart, each a breath of noise with only its high end (each sample
/// less the one before)
void _addCrackle(Float64List out, double at, double loud, int ticks, int seed) {
  final draw = _noise(seed);
  var start = (at * _rate).round();
  for (var k = 0; k < ticks; k++) {
    final level = loud * (0.6 + 0.4 * (draw() * 0.5 + 0.5));
    var before = 0.0;
    for (var s = 0; s < 0.004 * _rate && start + s < out.length; s++) {
      final now = draw();
      out[start + s] += level * (now - before) * math.exp(-s / (0.0007 * _rate));
      before = now;
    }
    start += ((0.002 + 0.008 * (draw() * 0.5 + 0.5)) * _rate).round();
  }
}

/// A log giving way: a soft thud under a louder snap
void _addSnap(Float64List out, double at, double loud, int seed) {
  final draw = _noise(seed);
  final start = (at * _rate).round();
  for (var s = 0; s < 0.06 * _rate && start + s < out.length; s++) {
    final t = s / _rate;
    out[start + s] += loud * (0.9 * draw() * math.exp(-t / 0.003) + 0.5 * math.sin(2 * math.pi * 140 * t) * math.exp(-t / 0.015));
  }
}

/// Low noise: white noise smoothed twice, steady from its first sample
Float64List _rumble(int length, int seed, double smooth) {
  final draw = _noise(seed);
  final out = Float64List(length);
  var low = 0.0, lower = 0.0;
  for (var s = -_rate; s < length; s++) {
    low += (draw() - low) * smooth;
    lower += (low - lower) * smooth;
    if (s >= 0) out[s] = lower;
  }
  return out;
}

/// Scaled so its loudest sample is at [peak]
Float64List _loudest(Float64List out, double peak) {
  var most = 0.0;
  for (final v in out) {
    most = math.max(most, v.abs());
  }
  if (most > 0) {
    for (var i = 0; i < out.length; i++) {
      out[i] *= peak / most;
    }
  }
  return out;
}

/// A fire in the grate for the New Year's fireplace, four seconds to play over and over: a low roar breathing slowly
/// (in whole turns of the loop, so it has no seam), a faint hiss, bursts of crackle at uneven times, mostly small,
/// and now and then a log snapping
Float64List crackleSamples() {
  const length = 4 * _rate;
  final fade = (0.2 * _rate).round();
  final roar = _rumble(length + fade, 31, 0.02);
  final hiss = _noise(37);
  final out = Float64List(length);
  for (var s = 0; s < length; s++) {
    final low = s < fade ? roar[s] * (s / fade) + roar[length + s] * (1 - s / fade) : roar[s];
    final turn = s / length;
    final breath = 0.75 + 0.15 * math.sin(2 * math.pi * turn) + 0.1 * math.sin(4 * math.pi * turn + 1);
    out[s] = 6 * low * breath + 0.012 * hiss();
  }
  final pick = _noise(57);
  var at = 0.03;
  var index = 0;
  while (at < 3.95) {
    final size = math.pow(pick() * 0.5 + 0.5, 3);
    _addCrackle(out, at, 0.15 + 0.7 * size, 1 + ((pick() * 0.5 + 0.5) * 4).floor(), 300 + index++);
    at += 0.02 + 0.22 * math.pow(pick() * 0.5 + 0.5, 2);
  }
  for (final snap in [0.7, 2.25, 3.4]) {
    _addSnap(out, snap, 0.8, 900 + (snap * 10).round());
  }
  return _clip(_loudest(out, 0.85));
}

/// A rocket going up: a hiss of noise rising in loudness for its climb, cut short when it bursts
void _addWhistle(Float64List out, double at, double length, int seed) {
  final draw = _noise(seed);
  final start = (at * _rate).round();
  var before = 0.0;
  for (var s = 0; s < length * _rate && start + s < out.length; s++) {
    final now = draw();
    final t = s / (length * _rate);
    out[start + s] += 0.12 * t * t * (now - before);
    before = now;
  }
}

/// A burst: a sharp crack, a deep boom rolling away and the sparks sizzling as they fall
void _addBoom(Float64List out, double at, double loud, int seed) {
  final draw = _noise(seed);
  final start = (at * _rate).round();
  final body = _rumble((1.2 * _rate).round(), seed + 1, 0.06);
  for (var s = 0; s < body.length && start + s < out.length; s++) {
    final t = s / _rate;
    out[start + s] +=
        loud *
        (0.7 * draw() * math.exp(-t / 0.004) +
            10 * body[s] * math.exp(-t / 0.25) +
            0.5 * math.sin(2 * math.pi * 48 * t) * math.exp(-t / 0.3));
  }
  final pick = _noise(seed + 2);
  for (var k = 0; k < 34; k++) {
    final when = 0.1 + 1.3 * math.pow(pick() * 0.5 + 0.5, 1.6);
    _addCrackle(out, at + when, loud * 0.35 * math.exp(-when / 0.7), 1 + k % 3, seed + 10 + k);
  }
}

/// The New Year's fireworks after the countdown, from the slide's start: each rocket launched at its time (ms),
/// rising for [riseMs] and bursting
Float64List fireworksSamples(List<int> launches, double riseMs) {
  final out = Float64List(((launches.reduce(math.max) + riseMs + 2000) / 1000 * _rate).ceil());
  for (final (i, launch) in launches.indexed) {
    _addWhistle(out, launch / 1000, riseMs / 1000, 500 + i);
    _addBoom(out, (launch + riseMs) / 1000, i % 3 == 0 ? 1 : 0.75, 600 + i * 50);
  }
  return _clip(_loudest(out, 0.9));
}

/// A small bell's note: its tone and an octave over it, fading
void _addChime(Float64List out, double at, double freq, double loud) {
  final start = (at * _rate).round();
  for (var s = 0; s < 1.6 * _rate && start + s < out.length; s++) {
    final t = s / _rate;
    final attack = math.min(1.0, t / 0.004);
    out[start + s] += loud *
        attack *
        (math.sin(2 * math.pi * freq * t) * math.exp(-t / 0.6) + 0.3 * math.sin(4 * math.pi * freq * t) * math.exp(-t / 0.25));
  }
}

/// A bird's chirp: a quick whistle falling from high to low, swelling and fading
void _addChirp(Float64List out, double at, double high, double low, double length, double loud) {
  final start = (at * _rate).round();
  var phase = 0.0;
  for (var s = 0; s < length * _rate && start + s < out.length; s++) {
    final t = s / (length * _rate);
    phase += 2 * math.pi * (high + (low - high) * t) / _rate;
    out[start + s] += loud * math.sin(math.pi * t) * math.sin(phase);
  }
}

/// A bird's trill: a whistle wavering fast round its tone
void _addTrill(Float64List out, double at, double freq, double length, double loud) {
  final start = (at * _rate).round();
  var phase = 0.0;
  for (var s = 0; s < length * _rate && start + s < out.length; s++) {
    final t = s / _rate;
    phase += 2 * math.pi * (freq + 350 * math.sin(2 * math.pi * 28 * t)) / _rate;
    out[start + s] += loud * math.sin(math.pi * t / length) * math.sin(phase);
  }
}

/// The spring intro's morning: a bell for each petal of the bud as it opens (from [openMs], [stepMs] apart), a
/// softer one as the number comes at [numberMs], two birds calling over a breath of wind
Float64List springSamples(int openMs, int stepMs, int numberMs) {
  final out = Float64List((5 * _rate).round());
  final wind = _rumble(out.length, 71, 0.01);
  for (var s = 0; s < out.length; s++) {
    final t = s / out.length;
    out[s] += 3 * wind[s] * math.sin(math.pi * t);
  }
  for (final (i, freq) in [1047.0, 1175.0, 1319.0, 1568.0, 1760.0].indexed) {
    _addChime(out, (openMs + i * stepMs) / 1000, freq, 0.22);
  }
  _addChime(out, numberMs / 1000, 2093, 0.16);
  // The first bird: three falling chirps, now and again
  for (final at in [0.15, 1.9, 3.5]) {
    for (var k = 0; k < 3; k++) {
      _addChirp(out, at + k * 0.11, 4600, 2600, 0.06, 0.12);
    }
  }
  // The second bird answering with a trill and a rising call
  for (final at in [1.0, 2.7, 4.1]) {
    _addTrill(out, at, 3300, 0.32, 0.08);
    _addChirp(out, at + 0.4, 2400, 3800, 0.12, 0.09);
  }
  return _clip(_loudest(out, 0.8));
}

/// The sea for the summer's tide, eight seconds to play over and over: a calm wash with two waves rolling in, each
/// swelling, breaking with a hiss of foam and drawing back. The water is noise that grows brighter and louder as a
/// wave rises, so it carries on small speakers, and the swells repeat with the loop so it has no seam
Float64List waveSamples() {
  const length = 8 * _rate;
  final fade = (0.3 * _rate).round();
  final draw = _noise(81);
  final foam = _noise(83);
  final wash = Float64List(length + fade);
  var low = 0.0, before = 0.0;
  for (var s = 0; s < wash.length; s++) {
    final t = (s % length) / _rate;
    var swell = 0.0;
    for (final at in [0.6, 4.4, 8.6, -3.6]) {
      final d = t - at;
      if (d > -1.6 && d < 0) {
        swell += math.pow(1 + d / 1.6, 2);
      } else if (d >= 0 && d < 6) {
        swell += math.exp(-d / 0.9);
      }
    }
    swell = math.min(1, swell);
    low += (draw() - low) * (0.06 + 0.4 * swell);
    final now = foam();
    wash[s] = low * (0.35 + swell) + 0.35 * (now - before) * swell * swell;
    before = now;
  }
  final out = Float64List(length);
  for (var s = 0; s < length; s++) {
    out[s] = s < fade ? wash[s] * (s / fade) + wash[length + s] * (1 - s / fade) : wash[s];
  }
  return _clip(_loudest(out, 0.85));
}

/// The rain on the autumn's window, six seconds to play over and over: a soft patter of noise, brighter than a
/// rumble so small speakers carry it, and drops ticking on the glass at uneven times, each a short high note dying
/// away. The patter's end fades into its start and the drops wrap round, so the loop has no seam
Float64List rainSamples() {
  const length = 6 * _rate;
  final fade = (0.3 * _rate).round();
  final draw = _noise(91);
  final patter = Float64List(length + fade);
  var low = 0.0, before = 0.0;
  for (var s = 0; s < patter.length; s++) {
    low += (draw() - low) * 0.5;
    patter[s] = low - before;
    before = low;
  }
  final out = Float64List(length);
  for (var s = 0; s < length; s++) {
    out[s] = s < fade ? patter[s] * (s / fade) + patter[length + s] * (1 - s / fade) : patter[s];
  }
  final pick = _noise(93);
  for (var k = 0; k < 90; k++) {
    final at = ((pick() * 0.5 + 0.5) * length).floor();
    final freq = 1800 + 1800 * (pick() * 0.5 + 0.5);
    final loud = 0.6 + 1.4 * (pick() * 0.5 + 0.5);
    for (var s = 0; s < 0.05 * _rate; s++) {
      final t = s / _rate;
      out[(at + s) % length] += loud * math.sin(2 * math.pi * freq * t) * math.exp(-t / 0.01);
    }
  }
  return _clip(_loudest(out, 0.8));
}

Float64List _clip(Float64List out) {
  for (var i = 0; i < out.length; i++) {
    out[i] = out[i].clamp(-1.0, 1.0);
  }
  return out;
}

/// The samples as a 16 bit mono WAV file for the player
Uint8List wavOf(Float64List samples) {
  final data = ByteData(44 + samples.length * 2);
  void text(int at, String value) {
    for (var i = 0; i < value.length; i++) {
      data.setUint8(at + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, _rate, Endian.little);
  data.setUint32(28, _rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(44 + i * 2, (samples[i] * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

/// Plays one effect at a time on a player of its own
class Effects {
  static final instance = Effects();

  AudioPlayer? _player;

  AudioPlayer get _audio => _player ??= AudioPlayer()..setVolume(0.5);

  /// From [offset] into it (the slide may have been showing a while when the sound comes on), over and over when
  /// [loop]
  Future<void> play(Float64List samples, {required bool loop, Duration offset = Duration.zero}) async {
    final player = _audio;
    await player.stop();
    final length = samples.length * 1000 ~/ _rate;
    final at = loop ? offset.inMilliseconds % length : offset.inMilliseconds;
    if (at >= length) return;
    await player.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
    await player.play(
      BytesSource(wavOf(samples), mimeType: 'audio/wav'),
      position: Duration(milliseconds: at),
    );
  }

  void stop() => _player?.stop();

  /// Held, the sound waits with the slide
  void hold(bool hold) {
    final player = _player;
    if (player == null) return;
    if (hold && player.state == PlayerState.playing) {
      player.pause();
    } else if (!hold && player.state == PlayerState.paused) {
      player.resume();
    }
  }
}
