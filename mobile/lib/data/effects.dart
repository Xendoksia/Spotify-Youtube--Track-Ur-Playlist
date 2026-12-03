/// The summary's sound effects, worked out here rather than recorded (as the desktop app's effects.ts, by the same
/// sums so both apps sound alike): a typewriter's keys and its bell on the analog theme's first slide, a heartbeat
/// on the stage theme's pulse and a fire crackling in the New Year's fireplace. One plays at a time, beside the
/// songs' previews (preview.dart)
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

/// A log's snap: a sharp tick of noise with a little ring to it
void _addPop(Float64List out, double at, double loud, int seed) {
  final draw = _noise(seed);
  final start = (at * _rate).round();
  final tone = 900 + 1400 * (draw() * 0.5 + 0.5);
  for (var s = 0; s < 0.025 * _rate && start + s < out.length; s++) {
    final t = s / _rate;
    out[start + s] += loud * (0.8 * draw() * math.exp(-t / 0.002) + 0.25 * math.sin(2 * math.pi * tone * t) * math.exp(-t / 0.004));
  }
}

/// A fire in the grate for the New Year's fireplace: a soft roar under snaps at uneven times, three seconds to play
/// over and over, the roar's end running into its start so the loop has no seam
Float64List crackleSamples() {
  const length = 3 * _rate;
  final fade = (0.1 * _rate).round();
  final roar = Float64List(length + fade);
  final draw = _noise(31);
  var low = 0.0;
  for (var s = 0; s < roar.length; s++) {
    low += (draw() - low) * 0.03;
    roar[s] = low * 0.9;
  }
  final out = Float64List(length);
  for (var s = 0; s < length; s++) {
    out[s] = s < fade ? roar[s] * (s / fade) + roar[length + s] * (1 - s / fade) : roar[s];
  }
  final pick = _noise(57);
  var at = 0.04;
  var index = 0;
  while (at < 2.92) {
    _addPop(out, at, 0.25 + 0.6 * (pick() * 0.5 + 0.5), 300 + index++);
    at += 0.05 + 0.3 * math.pow(pick() * 0.5 + 0.5, 2);
  }
  return _clip(out);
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
    await player.play(BytesSource(wavOf(samples), mimeType: 'audio/wav'), position: Duration(milliseconds: at));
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
