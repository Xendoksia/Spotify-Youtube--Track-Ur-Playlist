/// The summary's "sky" theme, as the desktop app's (api/wrapped_sky.py, WrappedSky.tsx): the song of the month as
/// the moon's phases over its days, the artist as a flower of its songs, the top songs as cover bubbles, the top
/// artists in orbit round the first, the new songs as a night garden, the hours on a day and night clock, the music
/// age as a birthday cake and the genres as a weather report. Each comes in its own way: the moons wax, the petals
/// open, the bubbles pop and float, the planets fly out to their rings, the flowers grow and sway, the sun goes
/// round to the busiest hour, the tiers stack up under flickering candles and the weather moves.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../data/mood.dart';
import 'wrapped_scene.dart';

typedef Picture = Widget Function(double size);

// The rules the slides are drawn by, the same as the desktop app's

/// The most songs a flower has petals for, the albums with a color of their own and the songs numbered on it
const flowerPetals = 24;
const flowerAlbums = 4;
const flowerNamed = 5;

/// Where the bubbles sit for two to five songs, in a box 358 wide and 390 high, and the widest one
const bubbleSpots = {
  2: [(115.0, 180.0), (255.0, 200.0)],
  3: [(120.0, 130.0), (250.0, 150.0), (180.0, 290.0)],
  4: [(115.0, 120.0), (260.0, 100.0), (110.0, 290.0), (255.0, 280.0)],
  5: [(125.0, 110.0), (285.0, 82.0), (95.0, 300.0), (205.0, 306.0), (300.0, 226.0)],
};
const _bubbleMost = 170.0;

/// The orbit's centre in a box 358 wide and 440 high and the turn of each artist after the first round it
const orbitCenter = (179.0, 205.0);

/// The orbit's turn, as the desktop app's (WrappedSky.tsx): once the planets are out on their rings they all go
/// round the first together, so they keep their places to each other, one turn in this long, setting off after the
/// last one is out and coming up to speed smoothly
const orbitTurnMs = 48000;
const orbitStartMs = 2000;
const orbitRampMs = 2000;

/// How far round the planets have turned this long after the slide came, in radians
double orbitTurn(double ms) {
  final going = math.max(0.0, ms - orbitStartMs);
  final along = going < orbitRampMs ? going * going / (2 * orbitRampMs) : going - orbitRampMs / 2;
  return along / orbitTurnMs * 2 * math.pi;
}
const orbitAngles = [-15.0, 165.0, -95.0, 95.0];

/// The most new songs in the garden and the most decades the cake has tiers for
const gardenFlowers = 5;
const cakeTiers = 5;

/// The weathers of each genre family (genreFamily), the first its own and the others for a second genre of the same
/// family
const _weathers = {
  'metal': ['storm', 'rain', 'fog', 'lightning', 'snow'],
  'rock': ['wind', 'cloud', 'rain', 'storm'],
  'hiphop': ['rain', 'fog', 'cloud'],
  'electronic': ['clear', 'lightning', 'wind'],
  'pop': ['sun', 'mild', 'clear'],
  'jazz': ['drizzle', 'fog', 'cloud'],
  'calm': ['fog', 'snow', 'drizzle'],
  'folk': ['cloud', 'mild', 'drizzle'],
  'turkish': ['mild', 'sun', 'hot'],
  'latin': ['hot', 'sun'],
  'other': ['change', 'cloud'],
};

double _tenth(double value) => (value * 10).round() / 10;

/// The bubbles' widths for two to five songs: each one's area as its plays, as wide as they can be without two of
/// them covering each other much (as the desktop app's bubble_sizes)
List<double> bubbleSizes(List<int> plays) {
  final spots = bubbleSpots[plays.length]!;
  final scales = [for (final p in plays) math.sqrt(p / plays.first)];
  var widest = _bubbleMost;
  for (var i = 0; i < plays.length; i++) {
    for (var j = i + 1; j < plays.length; j++) {
      final apart = math.sqrt(math.pow(spots[i].$1 - spots[j].$1, 2) + math.pow(spots[i].$2 - spots[j].$2, 2));
      widest = math.min(widest, 2 * apart / (scales[i] + scales[j]) * 1.04);
    }
  }
  return [for (final s in scales) _tenth(widest * s)];
}

/// How far from the first an artist circles: the fewer plays behind, the nearer
double orbitRadius(int behind) => _tenth(92 + math.min(math.sqrt(behind) * 16, 84));

/// Where an artist circles, by its place after the first and the plays it is behind
(double, double) orbitSpot(int index, int behind) {
  final radius = orbitRadius(behind);
  final angle = orbitAngles[index] * math.pi / 180;
  return (_tenth(orbitCenter.$1 + math.cos(angle) * radius), _tenth(orbitCenter.$2 + math.sin(angle) * radius));
}

/// The weather of each genre by its family, the first of its family's not given to a genre before it
List<String> weathersOf(List<String> families) {
  final given = <String>[];
  for (final family in families) {
    final choices = _weathers[family] ?? _weathers['other']!;
    given.add(choices.firstWhere((kind) => !given.contains(kind), orElse: () => choices.first));
  }
  return given;
}

final _albumExtras = [
  RegExp(r'\s*[(\[][^)\]]*[)\]]'),
  RegExp(r'\s+-\s+.*$'),
  RegExp(r'\s+(\d+(st|nd|rd|th)\s+)?(anniversary|deluxe|expanded|remastered|remaster|special|bonus)(\s+(edition|version))?\s*$',
      caseSensitive: false),
];

/// An album's name without its edition, so the versions of one album count as one
String albumTitle(String album) {
  var title = album.trim();
  for (final extra in _albumExtras) {
    title = title.replaceAll(extra, '').trim();
  }
  return title.isEmpty ? album.trim() : title;
}

// Drawing

/// The colors of the flower's albums, the garden's flowers and the cake's tiers, as on the desktop app
final skyTones = [
  oklchColor(0.72, 0.16, 25),
  oklchColor(0.82, 0.13, 85),
  oklchColor(0.7, 0.13, 250),
  oklchColor(0.72, 0.12, 160),
  oklchColor(0.78, 0.12, 320),
];
final _otherTone = oklchColor(0.7, 0.04, 260);
final _gold = oklchColor(0.88, 0.15, 85);
const _white80 = Color(0xCCFFFFFF);

/// A point [radius] from the centre at [degrees] clockwise from the top
Offset _polar(double radius, double degrees) {
  final a = degrees * math.pi / 180;
  return Offset(math.sin(a) * radius, -math.cos(a) * radius);
}

/// How far a part that starts at [delay] ms and lasts [length] ms is, [ms] after the start
double _part(double ms, double delay, double length) => ((ms - delay) / length).clamp(0.0, 1.0);

/// From 0 to 1 and back over a loop, eased, as a CSS animation that alternates or peaks halfway
double _wave(double t) => 0.5 - 0.5 * math.cos(2 * math.pi * t);

Widget _round(Picture picture, double size, {Color? border, double width = 0, List<BoxShadow>? shadow}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          shape: BoxShape.circle, border: border == null ? null : Border.all(color: border, width: width), boxShadow: shadow),
      child: ClipOval(child: SizedBox.square(dimension: size - 2 * width, child: picture(size - 2 * width))),
    );

void _text(Canvas canvas, String text, Offset at, TextStyle style, {TextAlign align = TextAlign.left, double angle = 0}) {
  final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(angle * math.pi / 180);
  final dx = switch (align) {
    TextAlign.right => -painter.width,
    TextAlign.center => -painter.width / 2,
    _ => 0.0,
  };
  painter.paint(canvas, Offset(dx, -painter.height / 2));
  canvas.restore();
}

/// The song of the month over its days (a year's months) as moons, each as full as the plays that day
class SkyMoons extends StatelessWidget {
  final Picture cover;
  final String name;
  final String by;
  final String title;
  final String text;
  final int columns;
  final int blank;
  final List<String> headers;
  final List<({String label, int count, double value})> cells;

  /// The full moon's place, which shows its plays
  final int full;

  const SkyMoons(
      {super.key,
      required this.cover,
      required this.name,
      required this.by,
      required this.title,
      required this.text,
      required this.columns,
      required this.blank,
      required this.headers,
      required this.cells,
      required this.full});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      for (final header in headers)
        Text(header, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 11)),
      for (var i = 0; i < blank; i++) const SizedBox(),
      for (final (i, cell) in cells.indexed)
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScenePlay(
              delay: 300 + i * 35,
              duration: 900,
              curve: const Cubic(0.3, 0.7, 0.4, 1),
              builder: (context, t) => Opacity(
                opacity: (t * 2).clamp(0.0, 1.0),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: cell.value > 0
                        ? [BoxShadow(color: oklchColor(0.9, 0.08, 95).withValues(alpha: 0.3 + cell.value * 0.5), blurRadius: cell.value * 16)]
                        : null,
                  ),
                  child: CustomPaint(
                    painter: _MoonPainter(1 - cell.value * t, cell.value == 0),
                    child: i == full
                        ? Center(
                            child: Text('${cell.count}',
                                style: TextStyle(color: oklchColor(0.35, 0.08, 60), fontSize: 13, fontWeight: FontWeight.w800)))
                        : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(cell.label, style: const TextStyle(color: Color(0xA6FFFFFF), fontSize: 10)),
          ],
        ),
    ];
    return SceneFit(
      width: 358,
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _round(cover, 64, shadow: [
                BoxShadow(color: oklchColor(0.94, 0.04, 95).withValues(alpha: 0.6), spreadRadius: 3),
                BoxShadow(color: oklchColor(0.9, 0.08, 95).withValues(alpha: 0.5), blurRadius: 24),
              ]),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                    Text(by, style: const TextStyle(color: _white80, fontSize: 14)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: _white80, fontSize: 14)),
          const SizedBox(height: 16),
          for (var row = 0; row * columns < items.length; row++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  for (var column = 0; column < columns; column++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: row * columns + column < items.length ? items[row * columns + column] : const SizedBox(),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MoonPainter extends CustomPainter {
  /// How much of the moon is dark, from the right
  final double shade;
  final bool dark;

  _MoonPainter(this.shade, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Offset.zero & size;
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    canvas.drawRect(circle, Paint()..color = oklchColor(0.94, 0.04, 95));
    final width = size.width * shade;
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(size.width - width, 0, size.width, size.height,
          topLeft: Radius.elliptical(width / 2, size.height / 2), bottomLeft: Radius.elliptical(width / 2, size.height / 2)),
      Paint()..color = oklchColor(0.3, 0.03, 270),
    );
    canvas.restore();
    if (dark) {
      canvas.drawOval(circle.deflate(0.5), Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x1FFFFFFF));
    }
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.shade != shade;
}

/// The artist of the month as a flower, a petal for each song as long as its plays, colored by its album, its five
/// most played numbered and listed under it
class SkyFlower extends StatelessWidget {
  final Picture photo;
  final String name;
  final String title;

  /// rank: the song's place among the five most played, 0 for the others
  final List<({double value, int tone, int rank})> petals;
  final List<({int n, String title, String plays})> songs;
  final List<(String, int)> albums;

  const SkyFlower(
      {super.key, required this.photo, required this.name, required this.title, required this.petals, required this.songs, required this.albums});

  @override
  Widget build(BuildContext context) {
    final length = 900 + petals.length * 50 + 400;
    return SceneFit(
      width: 358,
      child: Column(
        children: [
          Text(name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700)),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(color: _white80, fontSize: 14)),
          const SizedBox(height: 8),
          SizedBox(
            width: 358,
            height: 358,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: ScenePlay(
                    delay: 0,
                    duration: length,
                    curve: Curves.linear,
                    builder: (context, t) => CustomPaint(painter: _FlowerPainter(petals, t * length)),
                  ),
                ),
                ScenePlay(
                  delay: 0,
                  duration: 600,
                  curve: Curves.easeOutBack,
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.3 + 0.7 * t,
                      child: _round(photo, 120,
                          border: Colors.white,
                          width: 4,
                          shadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))]),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final song in songs)
                SizedBox(
                  width: (358 - 14) / 2,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${song.n} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: '${song.title} '),
                      TextSpan(text: song.plays, style: const TextStyle(color: Color(0xB8FFFFFF))),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final (album, tone) in albums)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: tone >= 0 ? skyTones[tone] : _otherTone)),
                    const SizedBox(width: 6),
                    Text(album,
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: tone == 0 ? FontWeight.w700 : FontWeight.w500)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FlowerPainter extends CustomPainter {
  final List<({double value, int tone, int rank})> petals;

  /// Milliseconds since the flower started opening
  final double ms;

  _FlowerPainter(this.petals, this.ms);

  /// A petal from the ring round the photo out to its tip, as the desktop app's petal
  static Path _petal(double angle, double half, double inner, double outer) {
    final shoulder = inner + (outer - inner) * 0.72;
    final start = _polar(inner, angle - half);
    final shoulderLeft = _polar(shoulder, angle - half * 1.1);
    final tipLeft = _polar(outer + 4, angle - half * 0.9);
    final tip = _polar(outer, angle);
    final tipRight = _polar(outer + 4, angle + half * 0.9);
    final shoulderRight = _polar(shoulder, angle + half * 1.1);
    final end = _polar(inner, angle + half);
    return Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(shoulderLeft.dx, shoulderLeft.dy)
      ..quadraticBezierTo(tipLeft.dx, tipLeft.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(tipRight.dx, tipRight.dy, shoulderRight.dx, shoulderRight.dy)
      ..lineTo(end.dx, end.dy)
      ..arcToPoint(start, radius: Radius.circular(inner), clockwise: false)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawCircle(Offset.zero, 70, Paint()..color = const Color(0x1FFFFFFF));
    final step = 360 / petals.length;
    final half = math.min(step * 0.42, 40.0);
    for (final (i, petal) in petals.indexed) {
      final t = _part(ms, 200 + i * 50.0, 900);
      if (t == 0) continue;
      canvas.save();
      canvas.scale(0.4 + 0.6 * Curves.easeOutBack.transform(t));
      final color = petal.tone >= 0 ? skyTones[petal.tone] : _otherTone;
      canvas.drawPath(_petal(i * step, half, 72, 92 + petal.value * 62), Paint()..color = color.withValues(alpha: t));
      canvas.restore();
    }
    // The five most played numbered at their tips
    for (final (i, petal) in petals.indexed) {
      final t = _part(ms, 900 + i * 50.0, 400);
      if (petal.rank == 0 || t == 0) continue;
      final at = _polar(92 + petal.value * 62 + 13, i * step);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(0.3 + 0.7 * t);
      canvas.drawCircle(Offset.zero, 11, Paint()..color = Colors.white.withValues(alpha: t));
      _text(canvas, '${petal.rank}', Offset.zero,
          TextStyle(color: oklchColor(0.3, 0.08, 280).withValues(alpha: t), fontSize: 12, fontWeight: FontWeight.w800),
          align: TextAlign.center);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlowerPainter old) => old.ms != ms;
}

/// The top songs as cover bubbles that pop and float, each one's area as its plays
class SkyBubbles extends StatelessWidget {
  final List<({int n, String title, String artist, String plays, Picture cover, double size, double x, double y})> bubbles;

  /// Where the equals signs between two songs that tie sit
  final List<(double, double)> ties;

  const SkyBubbles({super.key, required this.bubbles, required this.ties});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.25, 0.1, 310);
    return SceneFit(
      width: 358,
      child: Column(
        children: [
          SizedBox(
            height: 390,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, b) in bubbles.indexed)
                  Positioned(
                    left: b.x - b.size / 2,
                    top: b.y - b.size / 2,
                    width: b.size,
                    height: b.size,
                    child: ScenePlay(
                      delay: 200 + i * 180,
                      duration: 700,
                      curve: const Cubic(0.34, 1.5, 0.64, 1),
                      builder: (context, t) => Opacity(
                        opacity: t.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 0.3 + 0.7 * t,
                          child: SceneLoop(
                            period: const Duration(seconds: 4),
                            builder: (context, loop) => Transform.translate(
                              offset: Offset(0, -5 * _wave(loop + i * 0.7 / 4)),
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.center,
                                children: [
                                  _round(b.cover, b.size,
                                      border: const Color(0xD9FFFFFF),
                                      width: 3,
                                      shadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))]),
                                  Positioned(
                                    bottom: -8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                                      child: Text('${b.n} · ${b.plays}', style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                for (final (x, y) in ties)
                  Positioned(
                    left: x - 14,
                    top: y - 14,
                    child: ScenePlay(
                      delay: 1200,
                      duration: 500,
                      curve: const Cubic(0.34, 1.5, 0.64, 1),
                      builder: (context, t) => Opacity(
                        opacity: t.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 0.3 + 0.7 * t,
                          child: Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: oklchColor(0.86, 0.15, 85)),
                            child: Text('=', style: TextStyle(color: oklchColor(0.3, 0.08, 75), fontSize: 18, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final b in bubbles)
                SizedBox(
                  width: (358 - 14) / 2,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${b.n} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: '${b.title} '),
                      TextSpan(text: b.artist, style: const TextStyle(color: Color(0xB8FFFFFF))),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The top artists in orbit round the first, each as far out as it is behind
class SkyOrbit extends StatelessWidget {
  final Picture photo;
  final List<({Picture photo, String name, double radius, double x, double y, String gap})> planets;

  const SkyOrbit({super.key, required this.photo, required this.planets});

  @override
  Widget build(BuildContext context) {
    final (cx, cy) = orbitCenter;
    return SceneFit(
      width: 358,
      child: SizedBox(
        height: 440,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (i, p) in planets.indexed)
              Positioned(
                left: cx - p.radius,
                top: cy - p.radius,
                width: p.radius * 2,
                height: p.radius * 2,
                child: ScenePlay(
                  delay: i * 120,
                  duration: 700,
                  builder: (context, t) => Opacity(
                    opacity: t,
                    child: Transform.scale(scale: 0.3 + 0.7 * t, child: const CustomPaint(painter: _DashedRing())),
                  ),
                ),
              ),
            Positioned(
              left: cx - 50,
              top: cy - 50,
              width: 100,
              height: 100,
              child: SceneLoop(
                period: const Duration(milliseconds: 2600),
                builder: (context, t) => Opacity(
                  opacity: 1 - Curves.easeOut.transform(t),
                  child: Transform.scale(
                    scale: 1 + 0.5 * Curves.easeOut.transform(t),
                    child: const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0x24FFFFFF))),
                  ),
                ),
              ),
            ),
            Positioned(
              left: cx - 50,
              top: cy - 50,
              child: _round(photo, 100,
                  border: Colors.white, width: 4, shadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 30, offset: Offset(0, 14))]),
            ),
            for (final (i, p) in planets.indexed)
              _Revolving(
                x: p.x,
                y: p.y,
                radius: p.radius,
                builder: (x, y) {
                // The label stays inside the slide, the photo on its ring
                final left = (x - 60).clamp(0.0, 358.0 - 120);
                return Positioned(
                  left: left,
                  top: y - 23,
                  width: 120,
                  child: ScenePlay(
                    delay: 500 + i * 180,
                    duration: 900,
                    curve: const Cubic(0.3, 1.2, 0.5, 1),
                    builder: (context, t) => Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset((cx - p.x) * (1 - t), (cy - p.y) * (1 - t)),
                        child: Transform.scale(
                          scale: 0.3 + 0.7 * t,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Moved rather than padded: near the edge the photo sits left of its label
                              Transform.translate(
                                offset: Offset(x - left - 23, 0),
                                child: RepaintBoundary(child: _round(p.photo, 46, border: const Color(0xBFFFFFFF), width: 2)),
                              ),
                              const SizedBox(height: 2),
                              SizedBox(
                                width: 120,
                                child: Text(p.name,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                              ),
                              SizedBox(
                                width: 120,
                                child: Text(p.gap,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: oklchColor(0.88, 0.12, 80), fontSize: 11, fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

/// A planet going round the orbit's centre from where it came out ([x], [y]), at the turn every planet shares
/// (orbitTurn); [builder] places it where it is now
class _Revolving extends StatefulWidget {
  final double x;
  final double y;
  final double radius;
  final Widget Function(double x, double y) builder;

  const _Revolving({required this.x, required this.y, required this.radius, required this.builder});

  @override
  State<_Revolving> createState() => _RevolvingState();
}

class _RevolvingState extends State<_Revolving> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  var _turn = 0.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final turn = orbitTurn(elapsed.inMicroseconds / 1000);
      if (turn != _turn) setState(() => _turn = turn);
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (cx, cy) = orbitCenter;
    final angle = math.atan2(widget.y - cy, widget.x - cx) + _turn;
    return widget.builder(cx + math.cos(angle) * widget.radius, cy + math.sin(angle) * widget.radius);
  }
}

class _DashedRing extends CustomPainter {
  const _DashedRing();

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2 - 0.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x4DFFFFFF);
    final dashes = (2 * math.pi * radius / 6).floor();
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: radius);
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * 2 * math.pi / dashes, math.pi / dashes, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => false;
}

/// The new songs as a night garden: planted left to right on the day they were first played and as tall as their
/// plays, the find of the period bright
class SkyGarden extends StatelessWidget {
  final List<({Picture cover, String plays, String date, double height, bool bright})> flowers;

  const SkyGarden({super.key, required this.flowers});

  static const _stars = [
    (8.0, 8.0, 1.0), (81.0, 49.0, 1.6), (154.0, 90.0, 1.0), (227.0, 41.0, 1.6), (300.0, 92.0, 1.0), (33.0, 33.0, 1.6),
    (106.0, 74.0, 1.0), (179.0, 25.0, 1.6), (252.0, 66.0, 1.0), (58.0, 58.0, 1.0), (131.0, 9.0, 1.6), (204.0, 50.0, 1.0),
    (277.0, 18.0, 1.6), (340.0, 110.0, 1.0),
  ];

  double _x(int i) => flowers.length > 1 ? 40 + i * 278 / (flowers.length - 1) : 179;

  @override
  Widget build(BuildContext context) {
    final tag = oklchColor(0.95, 0.02, 90);
    return SceneFit(
      width: 358,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 380,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [oklchColor(0.25, 0.06, 270), oklchColor(0.36, 0.08, 300), oklchColor(0.32, 0.06, 40)],
              stops: const [0, 0.7, 0.87],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: SceneLoop(
                  period: const Duration(seconds: 2),
                  builder: (context, t) => CustomPaint(painter: _GardenSkyPainter(t)),
                ),
              ),
              for (final (i, f) in flowers.indexed)
                Positioned.fill(
                  child: ScenePlay(
                    delay: 200 + i * 200,
                    duration: 1100,
                    curve: const Cubic(0.3, 1.1, 0.5, 1),
                    builder: (context, grow) => SceneLoop(
                      period: const Duration(seconds: 5),
                      builder: (context, loop) {
                        final x = _x(i);
                        final head = 330 - (90 + 180 * f.height);
                        final sway = -2 * math.cos(2 * math.pi * (loop + i * 0.8 / 5)) * math.pi / 180;
                        return Transform(
                          origin: Offset(x, 330),
                          transform: Matrix4.diagonal3Values(1, grow, 1)..rotateZ(sway),
                          child: Stack(
                            children: [
                              Positioned.fill(child: CustomPaint(painter: _FlowerStemPainter(x, head, i))),
                              Positioned(
                                left: x - 22,
                                top: head - 22,
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: oklchColor(0.3, 0.05, 280),
                                    border: Border.all(color: f.bright ? Colors.white : const Color(0xB3FFFFFF), width: f.bright ? 3 : 2),
                                    boxShadow: f.bright ? [BoxShadow(color: oklchColor(0.9, 0.1, 95), blurRadius: 8)] : null,
                                  ),
                                  alignment: Alignment.center,
                                  child: ClipOval(child: SizedBox.square(dimension: 40, child: f.cover(40))),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              for (final (i, f) in flowers.indexed)
                Positioned(
                  left: _x(i) - 40,
                  bottom: 4,
                  width: 80,
                  child: Column(
                    children: [
                      Text(f.plays,
                          style: TextStyle(color: f.bright ? oklchColor(0.9, 0.12, 90) : tag, fontSize: 11, height: 1.3, fontWeight: FontWeight.w700)),
                      Text(f.date, style: TextStyle(color: tag, fontSize: 11, height: 1.3)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GardenSkyPainter extends CustomPainter {
  final double t;

  _GardenSkyPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, (x, y, r)) in SkyGarden._stars.indexed) {
      final twinkle = _wave(t - (i % 5) * 0.2);
      canvas.drawCircle(Offset(x, y), r, Paint()..color = Colors.white.withValues(alpha: 0.7 - 0.55 * twinkle));
    }
    final moon = Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: const Offset(318, 56), radius: 26)),
        Path()..addOval(Rect.fromCircle(center: const Offset(306, 48), radius: 24)));
    canvas.drawPath(moon, Paint()..color = oklchColor(0.92, 0.06, 95));
    canvas.drawRect(const Rect.fromLTWH(0, 330, 358, 50), Paint()..color = oklchColor(0.3, 0.06, 45));
    final grass = Paint()
      ..color = oklchColor(0.55, 0.12, 145)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 40; i++) {
      final x = 4.0 + i * 9;
      canvas.drawLine(Offset(x, 330), Offset(x + (i.isOdd ? -3 : 3), 330 - (8 + (i * 7) % 7)), grass);
    }
  }

  @override
  bool shouldRepaint(_GardenSkyPainter old) => old.t != t;
}

class _FlowerStemPainter extends CustomPainter {
  final double x;
  final double head;
  final int index;

  _FlowerStemPainter(this.x, this.head, this.index);

  @override
  void paint(Canvas canvas, Size size) {
    final bend = index.isOdd ? -14.0 : 14.0;
    canvas.drawPath(
      Path()
        ..moveTo(x, 330)
        ..quadraticBezierTo(x + bend, (330 + head) / 2, x, head),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = oklchColor(0.62, 0.13, 145),
    );
    canvas.drawPath(
      Path()
        ..moveTo(x + bend / 2, head + (330 - head) * 0.6)
        ..relativeQuadraticBezierTo(18, -14, 30, -4)
        ..relativeQuadraticBezierTo(-14, 10, -30, 4)
        ..close(),
      Paint()..color = oklchColor(0.66, 0.15, 145),
    );
    final petal = Paint()..color = skyTones[index % skyTones.length];
    for (var k = 0; k < 8; k++) {
      final at = Offset(x, head) + _polar(30, k * 45.0) * 0.75;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate((k * 45 + 90) * math.pi / 180);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 26, height: 18), petal);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FlowerStemPainter old) => old.head != head || old.x != x;
}

/// The hours on a day and night clock, the sun going round to the busiest hour, and the days (a year's months) as
/// dots, the busiest one ringed
class SkyClock extends StatelessWidget {
  final List<int> hours;
  final int peak;
  final List<int> counts;
  final int columns;
  final int blank;
  final int busiest;

  const SkyClock(
      {super.key, required this.hours, required this.peak, required this.counts, required this.columns, required this.blank, required this.busiest});

  @override
  Widget build(BuildContext context) {
    final days = math.max(1, counts.reduce(math.max));
    final cells = <Widget>[
      for (var i = 0; i < blank; i++) const SizedBox(width: 30, height: 30),
      for (final (i, n) in counts.indexed)
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: i == busiest ? Border.all(color: Colors.white, width: 2) : null),
          child: ScenePlay(
            delay: 900 + i * 25,
            duration: 400,
            builder: (context, t) {
              final size = n > 0 ? 6 + math.sqrt(n / days) * 16 : 4.0;
              return Opacity(
                opacity: t * (n > 0 ? 0.4 + 0.6 * n / days : 0.25),
                child: Container(
                  width: size * (0.3 + 0.7 * t),
                  height: size * (0.3 + 0.7 * t),
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                ),
              );
            },
          ),
        ),
    ];
    return SceneFit(
      width: 358,
      child: Column(
        children: [
          SizedBox.square(
            dimension: 280,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 82,
                  top: 82,
                  width: 116,
                  height: 116,
                  child: ScenePlay(
                    delay: 0,
                    duration: 700,
                    builder: (context, t) => Opacity(
                      opacity: t,
                      child: Transform.scale(
                        scale: 0.3 + 0.7 * t,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0x40FFFFFF)),
                            gradient: SweepGradient(
                              transform: const GradientRotation(-math.pi / 2),
                              colors: [
                                oklchColor(0.25, 0.06, 270),
                                oklchColor(0.7, 0.13, 60),
                                oklchColor(0.88, 0.08, 220),
                                oklchColor(0.68, 0.15, 20),
                                oklchColor(0.25, 0.06, 270),
                              ],
                              stops: const [0, 0.25, 0.5, 0.75, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ScenePlay(
                    delay: 0,
                    duration: 2100,
                    curve: Curves.linear,
                    builder: (context, t) => CustomPaint(painter: _SkyClockPainter(hours, peak, t * 2100)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (var row = 0; row * columns < cells.length; row++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var column = 0; column < columns; column++)
                    Padding(
                      padding: EdgeInsets.only(left: column == 0 ? 0 : 4),
                      child: row * columns + column < cells.length ? cells[row * columns + column] : const SizedBox(width: 30, height: 30),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SkyClockPainter extends CustomPainter {
  final List<int> hours;
  final int peak;
  final double ms;

  _SkyClockPainter(this.hours, this.peak, this.ms);

  static double _angle(int hour) => hour / 24 * 360 + 7.5;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    final most = math.max(1, hours.reduce(math.max));
    for (var h = 0; h < 24; h++) {
      final t = Curves.easeOut.transform(_part(ms, 200 + h * 30.0, 700));
      if (t == 0) continue;
      final outer = 68 + hours[h] / most * 50;
      canvas.drawLine(
        _polar(64, _angle(h)),
        _polar(64 + (outer - 64) * t, _angle(h)),
        Paint()
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..color = h == peak ? _gold : const Color(0xD1FFFFFF),
      );
    }
    final travel = const Cubic(0.4, 0, 0.2, 1).transform(_part(ms, 300, 1800));
    final sun = _polar(130, _angle(peak) * travel);
    canvas.drawCircle(sun, 12, Paint()
      ..color = _gold.withValues(alpha: 0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawCircle(sun, 9, Paint()..color = _gold);
    const light = TextStyle(color: Color(0xD9FFFFFF), fontSize: 10);
    const dark = TextStyle(color: Color(0x99000000), fontSize: 10);
    // As the desktop app's SVG text, whose y is its baseline
    _text(canvas, '00', const Offset(0, -44), light, align: TextAlign.center);
    _text(canvas, '06', const Offset(46, 0), dark, align: TextAlign.center);
    _text(canvas, '12', const Offset(0, 44), dark, align: TextAlign.center);
    _text(canvas, '18', const Offset(-46, 0), light, align: TextAlign.center);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyClockPainter old) => old.ms != ms;
}

/// The music age as a birthday cake: a tier for each decade played most, from the oldest at the bottom, as thick as
/// its share, and a candle for each digit of the age
class SkyCake extends StatelessWidget {
  final int age;
  final List<({String label, String share, double value, bool top})> tiers;

  const SkyCake({super.key, required this.age, required this.tiers});

  @override
  Widget build(BuildContext context) {
    final length = 200 + tiers.length * 220 + '$age'.length * 150 + 500;
    return SceneFit(
      width: 358,
      child: AspectRatio(
        aspectRatio: 400 / 470,
        child: ScenePlay(
          delay: 0,
          duration: length,
          curve: Curves.linear,
          builder: (context, t) => SceneLoop(
            period: const Duration(milliseconds: 4800),
            builder: (context, loop) => CustomPaint(painter: _CakePainter(age, tiers, t * length, loop * 4800)),
          ),
        ),
      ),
    );
  }
}

class _CakePainter extends CustomPainter {
  static const _cx = 140.0;
  static const _widths = [280.0, 236.0, 192.0, 148.0, 110.0];

  final int age;
  final List<({String label, String share, double value, bool top})> tiers;
  final double ms;

  /// Milliseconds into the flames' and the sparkles' loop
  final double loop;

  _CakePainter(this.age, this.tiers, this.ms, this.loop);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 400);
    canvas.translate(0, 80);
    final spark = oklchColor(0.9, 0.12, 85);
    for (final (i, (x, y)) in const [(30.0, 40.0), (300.0, 20.0), (20.0, 160.0), (340.0, 120.0), (90.0, -20.0)].indexed) {
      final twinkle = _wave((loop / 1600 - i * 300 / 1600) % 1);
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..relativeLineTo(2, 6)
          ..relativeLineTo(6, 2)
          ..relativeLineTo(-6, 2)
          ..relativeLineTo(-2, 6)
          ..relativeLineTo(-2, -6)
          ..relativeLineTo(-6, -2)
          ..relativeLineTo(6, -2)
          ..close(),
        Paint()..color = spark.withValues(alpha: 1 - 0.85 * twinkle),
      );
    }
    canvas.drawOval(Rect.fromCenter(center: const Offset(_cx, 372), width: 320, height: 36), Paint()..color = oklchColor(0.95, 0.01, 260));
    var bottom = 362.0;
    var crown = bottom;
    for (final (i, tier) in tiers.indexed) {
      final height = 18 + tier.value * 220;
      final y = bottom - height;
      bottom = y;
      crown = y;
      final t = _part(ms, 200 + i * 220.0, 600);
      if (t == 0) continue;
      final drop = Curves.easeOutBack.transform(t);
      canvas.save();
      canvas.translate(0, -40 * (1 - drop));
      final width = _widths[i];
      final left = _cx - width / 2;
      final body = Paint()
        ..color = oklchColor(0.5 + i * 0.08, 0.09 + (i % 2) * 0.06, const [40.0, 60.0, 10.0, 90.0, 300.0][i]).withValues(alpha: t);
      final cream = Paint()..color = oklchColor(0.86 + i * 0.02, 0.05, const [50.0, 70.0, 10.0, 90.0, 300.0][i]).withValues(alpha: t);
      canvas.drawRect(Rect.fromLTWH(left, y, width, height), body);
      canvas.drawOval(Rect.fromCenter(center: Offset(_cx, y + height), width: width, height: 24), body);
      canvas.drawOval(Rect.fromCenter(center: Offset(_cx, y), width: width, height: 24), cream);
      for (var k = 0; k < (width / 26).floor(); k++) {
        final x = left + 10 + k * 26;
        final long = k.isOdd ? 16.0 : 9.0;
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..lineTo(x, y + long)
            ..arcToPoint(Offset(x + 10, y + long), radius: const Radius.circular(5), clockwise: false)
            ..lineTo(x + 10, y)
            ..close(),
          cream,
        );
      }
      final edge = _cx + width / 2;
      final middle = y + height / 2;
      canvas.drawLine(Offset(edge, middle), Offset(edge + 24, middle - 10), Paint()
        ..color = oklchColor(0.85, 0.03, 80).withValues(alpha: t)
        ..strokeWidth = 2);
      canvas.drawRRect(RRect.fromLTRBR(edge + 22, middle - 22, edge + 118, middle, const Radius.circular(4)),
          Paint()..color = Colors.white.withValues(alpha: t));
      _text(canvas, '${tier.label} ${tier.share}', Offset(edge + 30, middle - 11),
          TextStyle(color: oklchColor(0.3, 0.05, 30).withValues(alpha: t), fontSize: 12, fontWeight: tier.top ? FontWeight.w800 : FontWeight.w500));
      canvas.restore();
    }
    final digits = '$age'.split('');
    for (final (i, digit) in digits.indexed) {
      final t = _part(ms, 200 + tiers.length * 220.0 + i * 150, 500);
      if (t == 0) continue;
      final x = _cx + (i - (digits.length - 1) / 2) * 40;
      canvas.save();
      canvas.translate(0, -40 * (1 - Curves.easeOut.transform(t)));
      canvas.drawRRect(RRect.fromLTRBR(x - 9, crown - 70, x + 9, crown - 6, const Radius.circular(4)),
          Paint()..color = (i.isOdd ? oklchColor(0.8, 0.13, 340) : oklchColor(0.75, 0.13, 250)).withValues(alpha: t));
      // As the desktop app's SVG text, whose y is its baseline
      _text(canvas, digit, Offset(x, crown - 36),
          TextStyle(color: Colors.white.withValues(alpha: t), fontSize: 34, fontWeight: FontWeight.w900), align: TextAlign.center);
      final flicker = _wave((loop / 1000 + i * 0.4) % 1);
      canvas.save();
      canvas.translate(x, crown - 76);
      canvas.scale(1 - 0.2 * flicker, 1 + 0.12 * flicker);
      canvas.drawPath(
        Path()
          ..moveTo(0, -22)
          ..relativeQuadraticBezierTo(9, 14, 0, 22)
          ..relativeQuadraticBezierTo(-9, -8, 0, -22)
          ..close(),
        Paint()..color = oklchColor(0.88, 0.17, 85).withValues(alpha: t),
      );
      canvas.restore();
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CakePainter old) => old.ms != ms || old.loop != loop;
}

typedef WeatherReport = ({String icon, String name, String share, String word});

/// The biggest genres as a weather report: the first big, the next four in a row
class SkyWeather extends StatelessWidget {
  final WeatherReport main;
  final String say;
  final List<WeatherReport> others;

  const SkyWeather({super.key, required this.main, required this.say, required this.others});

  Widget _reveal(int delay, Widget child) => ScenePlay(
        delay: delay,
        duration: 500,
        builder: (context, t) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child)),
      );

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: Column(
          children: [
            _reveal(
              0,
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: const Color(0x29FFFFFF), borderRadius: BorderRadius.circular(20)),
                child: Row(
                  children: [
                    WeatherIcon(kind: main.icon, size: 92),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(main.share, style: const TextStyle(color: Colors.white, fontSize: 52, height: 1, fontWeight: FontWeight.w700)),
                          Text(main.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                          Text(say, style: const TextStyle(color: _white80, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, other) in others.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _reveal(
                      500 + i * 150,
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                        decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(14)),
                        child: Column(
                          children: [
                            WeatherIcon(kind: other.icon, size: 40),
                            const SizedBox(height: 4),
                            Text(other.share, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(other.name,
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.25, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(other.word, textAlign: TextAlign.center, style: const TextStyle(color: _white80, fontSize: 11)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
}

/// A weather on a 54 square, drawn alike on the desktop app (WrappedSky.tsx WeatherIcon), always moving a little
class WeatherIcon extends StatelessWidget {
  final String kind;
  final double size;

  const WeatherIcon({super.key, required this.kind, required this.size});

  @override
  Widget build(BuildContext context) => SceneLoop(
        period: const Duration(seconds: 24),
        builder: (context, t) => CustomPaint(size: Size.square(size), painter: _WeatherPainter(kind, t * 24)),
      );
}

class _WeatherPainter extends CustomPainter {
  final String kind;

  /// Seconds into the loop
  final double seconds;

  _WeatherPainter(this.kind, this.seconds);

  /// Back and forth over [period] seconds each way, eased, as a CSS animation that alternates
  double _swing(double period, [double delay = 0]) {
    final u = ((seconds - delay) % (2 * period)) / period;
    final p = u < 1 ? u : 2 - u;
    return 0.5 - 0.5 * math.cos(math.pi * p);
  }

  void _cloud(Canvas canvas, Offset at, double alpha) {
    final paint = Paint()..color = Colors.white.withValues(alpha: alpha);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.drawCircle(const Offset(18, 31), 8, paint);
    canvas.drawCircle(const Offset(28, 25), 11, paint);
    canvas.drawCircle(const Offset(38, 31), 8, paint);
    canvas.drawRect(const Rect.fromLTWH(18, 29, 20, 10), paint);
    canvas.restore();
  }

  void _drifting(Canvas canvas, {double dx = 0, double dy = 0, double alpha = 1, double delay = 0}) =>
      _cloud(canvas, Offset(dx + 3 * _swing(4, delay), dy), alpha);

  void _bolt(Canvas canvas, List<Offset> points) {
    final f = (seconds % 2.4) / 2.4;
    final flash = switch (f) {
      < 0.4 => 1.0,
      < 0.48 => 1 - 0.8 * (f - 0.4) / 0.08,
      < 0.52 => 0.2 + 0.8 * (f - 0.48) / 0.04,
      < 0.56 => 1 - 0.7 * (f - 0.52) / 0.04,
      < 0.6 => 0.3 + 0.7 * (f - 0.56) / 0.04,
      _ => 1.0,
    };
    canvas.drawPath(Path()..addPolygon(points, true), Paint()..color = oklchColor(0.88, 0.16, 85).withValues(alpha: flash));
  }

  void _sun(Canvas canvas, Offset center, double radius, (double, double) ray, int rays, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, paint);
    final turn = (seconds % 12) / 12 * 360;
    for (var i = 0; i < rays; i++) {
      final a = i * 360 / rays + turn;
      canvas.drawLine(center + _polar(ray.$1, a), center + _polar(ray.$2, a), paint);
    }
  }

  void _drops(Canvas canvas, List<(double, double, double, double)> lines) {
    final f = seconds % 1;
    canvas.save();
    canvas.translate(0, -3 + 8 * f);
    final paint = Paint()
      ..color = oklchColor(0.8, 0.1, 240).withValues(alpha: 1 - 0.8 * f)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final (x1, y1, x2, y2) in lines) {
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    }
    canvas.restore();
  }

  void _lines(Canvas canvas, List<(double, double, double)> lines, double dx) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    for (final (x1, x2, y) in lines) {
      canvas.drawLine(Offset(x1 + dx, y), Offset(x2 + dx, y), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 54);
    final gold = oklchColor(0.88, 0.16, 85);
    switch (kind) {
      case 'storm':
        _drifting(canvas);
        _bolt(canvas, const [Offset(27, 36), Offset(21, 46), Offset(28, 46), Offset(24, 54), Offset(35, 41), Offset(28, 41), Offset(32, 36)]);
      case 'lightning':
        _bolt(canvas, const [Offset(30, 4), Offset(16, 30), Offset(26, 30), Offset(20, 50), Offset(40, 22), Offset(29, 22), Offset(36, 4)]);
      case 'rain':
        _drifting(canvas);
        _drops(canvas, const [(18, 43, 15, 50), (28, 43, 25, 50), (38, 43, 35, 50)]);
      case 'drizzle':
        _drifting(canvas);
        _drops(canvas, const [(21, 43, 19, 48), (33, 43, 31, 48)]);
      case 'snow':
        _drifting(canvas);
        final f = seconds % 1;
        final flake = Paint()..color = Colors.white.withValues(alpha: 1 - 0.8 * f);
        for (final (x, y) in const [(18.0, 45.0), (28.0, 48.0), (38.0, 45.0)]) {
          canvas.drawCircle(Offset(x, y - 3 + 8 * f), 2.4, flake);
        }
      case 'wind':
        final dx = 4 * _swing(2);
        _lines(canvas, const [(6, 36, 18), (6, 46, 28), (6, 28, 38)], dx);
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = Colors.white;
        canvas.drawCircle(Offset(40 + dx, 14), 4, ring);
        canvas.drawCircle(Offset(44 + dx, 40), 4, ring);
      case 'fog':
        _lines(canvas, const [(8, 46, 16), (4, 50, 25), (10, 44, 34), (16, 38, 43)], 3 * _swing(3));
      case 'sun':
        _sun(canvas, const Offset(27, 27), 10, (15, 21), 8, gold);
      case 'hot':
        _sun(canvas, const Offset(27, 27), 12, (16, 25), 12, oklchColor(0.78, 0.17, 55));
      case 'mild' || 'change':
        _sun(canvas, Offset(kind == 'mild' ? 36 : 17, 17), 7, (10, 14), 8, gold);
        _drifting(canvas, dy: 4);
      case 'clear':
        final moon = Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: const Offset(25, 28), radius: 14)),
            Path()..addOval(Rect.fromCircle(center: const Offset(33, 21), radius: 11)));
        canvas.drawPath(moon, Paint()..color = gold);
        for (final (i, (x, y)) in const [(44.0, 12.0), (47.0, 34.0), (36.0, 46.0)].indexed) {
          final twinkle = _wave(((seconds - i * 0.5) % 1.6) / 1.6);
          canvas.drawCircle(Offset(x, y), 1.8, Paint()..color = Colors.white.withValues(alpha: 1 - 0.85 * twinkle));
        }
      default:
        _drifting(canvas, dx: 6, dy: -8, alpha: 0.55, delay: -2);
        _drifting(canvas);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WeatherPainter old) => old.seconds != seconds || old.kind != kind;
}
