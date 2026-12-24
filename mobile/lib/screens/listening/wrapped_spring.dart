/// The summary's spring theme, as the desktop app's (api/wrapped_spring.py, WrappedSpring.tsx), March's summary on the
/// first of April: a fresh morning after rain in blossom pink, leaf green and sunny yellow, with petals falling. A bud
/// opens on the month's minutes, the song of the month hatches from an egg, the artist blossoms as a cherry tree, the
/// top songs fill a honeycomb, the top artists fly as kites, the new artists come as butterflies, the hours fall on a
/// sundial, the music age is a seed packet, the genres make a bouquet and a pop-up card closes the month. Each is
/// drawn at one size and shrunk to the slide's width, so both apps show one layout.
library;

import 'dart:math' as math;
import 'dart:ui' show Tangent;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/mood.dart';
import 'wrapped_ends.dart' show EndRow;
import 'wrapped_newyear.dart' show SeasonClock, seasonRandom;
import 'wrapped_scene.dart';

typedef Picture = Widget Function(double size);

// The rules the slides are drawn by, the same as the desktop app's

/// Each slide's sky and how many petals fall on it, by the slide (as the desktop app's BACKDROPS): the blossom pink,
/// the meadow green or the morning blue
const springBackdrops = {
  'intro': ('blossom', 22),
  'song': ('meadow', 10),
  'artist': ('blossom', 22),
  'tracks': ('meadow', 0),
  'artists': ('morning', 0),
  'discoveries': ('blossom', 0),
  'rhythm': ('morning', 0),
  'identity': ('meadow', 22),
  'genres': ('blossom', 22),
  'closing': ('blossom', 22),
  'months': ('meadow', 0),
};

/// How long the intro's other parts wait for the bud to open, when its petals start opening and how far apart, and
/// when the number comes (the sound keeps to them)
const bloomMs = 1800;
const bloomOpenMs = 400;
const bloomStepMs = 80;
const bloomNumberMs = 1300;

/// The most blossoms on the cherry tree, butterflies named and fluttering round them, seeds in a packet's row and
/// stems in the bouquet
const cherryMost = 120;
const fliesNamed = 7;
const fliesSmall = 40;
const seedRow = 17;
const bouquetStemsMost = 24;

/// The petals falling over a slide: where across, how big, their color, how far they drift and how long they take to
/// fall, the same as the desktop app's springPetals
List<({double x, double size, int color, double o, double dx, double seconds, double start})> springPetals(int count, int seed) {
  final draw = seasonRandom(seed);
  return [
    for (var i = 0; i < count; i++)
      (
        x: draw(),
        size: const [7.0, 8.0, 10.0, 12.0][(draw() * 4).floor()],
        color: (draw() * 3).floor(),
        o: 0.5 + draw() * 0.4,
        dx: draw() * 160 - 80,
        seconds: 8 + draw() * 7,
        start: draw(),
      ),
  ];
}

/// Where each blossom of the cherry tree sits in its 300 by 330 crown, as the desktop app's cherryBlooms
List<(double, double)> cherryBlooms(int count) {
  final draw = seasonRandom(85);
  return [
    for (var i = 0; i < count; i++)
      () {
        final turn = draw() * 2 * math.pi;
        final across = math.sqrt(draw());
        final down = math.sqrt(draw());
        return (150 + 130 * across * math.cos(turn), 120 + 85 * down * math.sin(turn));
      }(),
  ];
}

/// Where the honeycomb's cells sit in its 358 by 290 box, the first in the middle and bigger
const honeyCells = [(179.0, 160.0, 118.0), (86.0, 106.0, 96.0), (272.0, 106.0, 96.0), (86.0, 214.0, 96.0), (272.0, 214.0, 96.0)];

/// Where each kite flies in its 358 by 470 box, as high as its plays
(double, double) kiteSpot(int i, int n, double height) => (n > 1 ? i * 288 / (n - 1) : 144, 30 + (1 - height) * 240);

/// Each stem of the bouquet: its genre, its turn and its length, fanned from the left
List<(int, double, double)> bouquetStems(List<int> stems) {
  final total = stems.fold<int>(0, (a, b) => a + b);
  final out = <(int, double, double)>[];
  for (final (genre, count) in stems.indexed) {
    for (var j = 0; j < count; j++) {
      out.add((genre, -40 + (total > 1 ? out.length * 80 / (total - 1) : 40), 160.0 + (j % 3) * 18));
    }
  }
  return out;
}

/// Where the named butterflies land in the box 358 wide, in the order the artists were met
const _flySpots = [(25.0, 51.0), (225.0, 34.0), (135.0, 128.0), (5.0, 213.0), (235.0, 204.0), (115.0, 289.0), (130.0, 392.0)];

/// The flowers popping up from the close's card: where, their color and size
const _popupFlowers = [(10.0, -40.0, 0, 70.0), (80.0, -60.0, 1, 56.0), (140.0, -70.0, 2, 66.0), (210.0, -55.0, 3, 58.0), (262.0, -42.0, 0, 64.0)];

// Drawing

final spPink = oklchColor(0.84, 0.1, 355);
final spLeaf = oklchColor(0.72, 0.17, 140);
final spSun = oklchColor(0.9, 0.14, 95);
final _lilac = oklchColor(0.75, 0.14, 300);
final _sky = oklchColor(0.7, 0.15, 230);
final _petalColors = [spPink, oklchColor(0.92, 0.05, 350), Colors.white];
final _bouquetColors = [spPink, spSun, _lilac, Colors.white];
const _white80 = Color(0xCCFFFFFF);

/// From 0 to 1 over [length] ms from [delay] ms, [ms] after the start
double _part(double ms, double delay, double length) => ((ms - delay) / length).clamp(0.0, 1.0);

/// The morning, meadow and blossom skies: the glow, where it is and how far it reaches, and the sky top to bottom
({Color glow, Alignment at, double reach, List<Color> sky}) _skyOf(String look) => switch (look) {
      'morning' => (
          glow: oklchColor(0.8, 0.12, 90).withValues(alpha: 0.45),
          at: const Alignment(0.6, -0.84),
          reach: 0.45,
          sky: [oklchColor(0.42, 0.09, 225), oklchColor(0.26, 0.07, 200)],
        ),
      'meadow' => (
          glow: oklchColor(0.6, 0.12, 150).withValues(alpha: 0.45),
          at: const Alignment(0, -1),
          reach: 0.55,
          sky: [oklchColor(0.36, 0.09, 160), oklchColor(0.2, 0.06, 175)],
        ),
      _ => (
          glow: oklchColor(0.7, 0.12, 350).withValues(alpha: 0.45),
          at: const Alignment(0, -1),
          reach: 0.55,
          sky: [oklchColor(0.38, 0.1, 345), oklchColor(0.22, 0.07, 320)],
        ),
    };

final _skies = {for (final look in ['morning', 'meadow', 'blossom']) look: _skyOf(look)};

/// Paints a spring sky still, also for a story picture
void paintSpringSky(Canvas canvas, Size size, String look) {
  final sky = _skies[look] ?? _skies['morning']!;
  final rect = Offset.zero & size;
  canvas.drawRect(
      rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky.sky).createShader(rect));
  final center = sky.at.withinRect(rect);
  final far = math.max(math.max(center.dx, size.width - center.dx), 0.0);
  final radius = sky.reach * math.sqrt(far * far + math.pow(math.max(center.dy, size.height - center.dy), 2));
  canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(colors: [sky.glow, sky.glow.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: center, radius: radius)));
}

class _SkyPainter extends CustomPainter {
  final String look;

  _SkyPainter(this.look);

  @override
  void paint(Canvas canvas, Size size) => paintSpringSky(canvas, size, look);

  @override
  bool shouldRepaint(_SkyPainter old) => old.look != look;
}

final _petals = springPetals(22, 3);

class _PetalsPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final int count;

  _PetalsPainter(this.ms, this.count) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = ms.value / 1000;
    for (final petal in _petals.take(count)) {
      final along = (seconds / petal.seconds + petal.start) % 1;
      canvas.save();
      canvas.translate(petal.x * size.width + petal.dx * along, -20 + along * (size.height + 60));
      canvas.rotate(along * 3 * math.pi);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: petal.size, height: petal.size * 0.7),
          Paint()..color = _petalColors[petal.color].withValues(alpha: petal.o));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PetalsPainter old) => old.count != count;
}

/// The spring sky behind every slide: the slide's own color fading in over the one before, and as many petals
/// falling as the slide has
class SpringBackdrop extends StatefulWidget {
  final String look;
  final int petals;

  const SpringBackdrop({super.key, required this.look, required this.petals});

  @override
  State<SpringBackdrop> createState() => _SpringBackdropState();
}

class _SpringBackdropState extends State<SpringBackdrop> {
  late String _below = widget.look;

  @override
  void didUpdateWidget(SpringBackdrop old) {
    super.didUpdateWidget(old);
    if (old.look != widget.look) _below = old.look;
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _SkyPainter(_below)),
          TweenAnimationBuilder<double>(
            key: ValueKey(widget.look),
            tween: Tween(begin: _below == widget.look ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 600),
            builder: (context, t, child) => Opacity(opacity: t, child: child),
            child: CustomPaint(painter: _SkyPainter(widget.look)),
          ),
          SeasonClock(builder: (context, ms) => CustomPaint(painter: _PetalsPainter(ms, widget.petals))),
        ],
      );
}

/// A flower's petals round a sunny heart in a 100 square, drawn [size] wide centred on [at]
void _paintFlower(Canvas canvas, Offset at, double size, Color color, {Color? center, int petals = 6}) {
  canvas.save();
  canvas.translate(at.dx - size / 2, at.dy - size / 2);
  canvas.scale(size / 100);
  final paint = Paint()..color = color;
  for (var i = 0; i < petals; i++) {
    canvas.save();
    canvas.translate(50, 50);
    canvas.rotate(i * 2 * math.pi / petals);
    canvas.translate(-50, -50);
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 24), width: 30, height: 48), paint);
    canvas.restore();
  }
  canvas.drawCircle(const Offset(50, 50), 14, Paint()..color = center ?? spSun);
  canvas.restore();
}

class _FlowerPainter extends CustomPainter {
  final Color color;
  final Color? center;

  _FlowerPainter(this.color, {this.center});

  @override
  void paint(Canvas canvas, Size size) => _paintFlower(canvas, size.center(Offset.zero), size.width, color, center: center);

  @override
  bool shouldRepaint(_FlowerPainter old) => old.color != color;
}

/// The intro: a bud opening, the month's minutes in its heart counting up once it is open
class SpBloom extends StatelessWidget {
  final int value;
  final String unit;
  final String Function(int) number;

  const SpBloom({super.key, required this.value, required this.unit, required this.number});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 300,
        child: SizedBox(
          height: 308,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ScenePlay(
                  delay: 0,
                  duration: 1900,
                  curve: Curves.linear,
                  builder: (context, t) => CustomPaint(painter: _BudPainter(t * 1900)),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 118,
                child: ScenePlay(
                  delay: bloomNumberMs,
                  duration: 600,
                  builder: (context, t) => Opacity(
                    opacity: t,
                    child: Transform.scale(
                      scale: 0.4 + 0.6 * t,
                      child: ScenePlay(
                        delay: bloomNumberMs,
                        duration: 1100,
                        builder: (context, count) => Column(
                          children: [
                            Text(number((value * count).round()),
                                style: TextStyle(color: oklchColor(0.32, 0.08, 350), fontSize: 42, fontWeight: FontWeight.w900, height: 1)),
                            Text(unit, style: TextStyle(color: oklchColor(0.32, 0.08, 350), fontSize: 12, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _BudPainter extends CustomPainter {
  final double ms;

  _BudPainter(this.ms);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
        Path()
          ..moveTo(150, 300)
          ..cubicTo(150, 250, 140, 230, 150, 190),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..color = oklchColor(0.45, 0.1, 140));
    final petal = Rect.fromCenter(center: const Offset(150, 76), width: 100, height: 148);
    final shade = RadialGradient(
      center: const Alignment(0, 0.8),
      radius: 0.9,
      colors: [oklchColor(0.7, 0.16, 355), oklchColor(0.94, 0.05, 350)],
    ).createShader(petal);
    for (var i = 0; i < 5; i++) {
      final open = const Cubic(0.3, 1.3, 0.5, 1).transform(_part(ms, bloomOpenMs + i * bloomStepMs.toDouble(), 1400));
      if (open <= 0) continue;
      canvas.save();
      canvas.translate(150, 150);
      canvas.rotate(i * 72 * math.pi / 180);
      canvas.scale(0.05 + 0.95 * open);
      canvas.translate(-150, -150);
      canvas.drawOval(petal, Paint()..shader = shade);
      canvas.restore();
    }
    final heart = Curves.easeOutCubic.transform(_part(ms, 1000, 600));
    if (heart > 0) {
      canvas.drawCircle(const Offset(150, 150), 70 * (0.4 + 0.6 * heart), Paint()..color = oklchColor(0.96, 0.04, 95).withValues(alpha: heart));
    }
  }

  @override
  bool shouldRepaint(_BudPainter old) => old.ms != ms;
}

/// The song of the month hatching from an egg in its nest
class SpEgg extends StatelessWidget {
  final Picture cover;
  final String name;
  final String artist;
  final String line;

  const SpEgg({super.key, required this.cover, required this.name, required this.artist, required this.line});

  static const _shape = BorderRadius.only(
    topLeft: Radius.elliptical(70, 108),
    topRight: Radius.elliptical(70, 108),
    bottomLeft: Radius.elliptical(64.4, 72),
    bottomRight: Radius.elliptical(64.4, 72),
  );

  @override
  Widget build(BuildContext context) {
    final shell = oklchColor(0.9, 0.04, 200);
    // Rocking twice to each side before it breaks
    Widget wobble(Widget child) => ScenePlay(
          delay: 300,
          duration: 1200,
          curve: Curves.linear,
          builder: (context, t) => Transform.rotate(angle: 6 * math.pi / 180 * math.sin(math.pi * (t * 2 % 1)).abs(), child: child),
        );
    return SceneFit(
      width: 330,
      child: Column(
        children: [
          SizedBox(
            width: 300,
            height: 260,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 80,
                  top: 20,
                  width: 140,
                  height: 180,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                            borderRadius: _shape, boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 24, offset: Offset(0, 10))]),
                        child: ClipRRect(
                          borderRadius: _shape,
                          child: ScenePlay(
                            delay: 1600,
                            duration: 600,
                            builder: (context, t) => Stack(
                              children: [
                                sceneCover(cover, 140, 180, 0),
                                Container(width: 140, height: 180, color: Colors.black.withValues(alpha: 0.6 * (1 - t))),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        width: 140,
                        height: 95,
                        child: ScenePlay(
                          delay: 1500,
                          duration: 1000,
                          curve: const Cubic(0.5, -0.3, 0.6, 1),
                          builder: (context, t) => Opacity(
                            opacity: (1 - t).clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(40 * t, -160 * t),
                              child: Transform.rotate(
                                angle: 40 * t * math.pi / 180,
                                child: wobble(ClipPath(clipper: _ShellClipper(top: true), child: ColoredBox(color: shell))),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        bottom: 0,
                        width: 140,
                        height: 100,
                        child: ScenePlay(
                          delay: 1500,
                          duration: 800,
                          curve: Curves.easeIn,
                          builder: (context, t) => Opacity(
                            opacity: 1 - t,
                            child: Transform.translate(
                              offset: Offset(0, 60 * t),
                              child: wobble(ClipPath(clipper: _ShellClipper(top: false), child: ColoredBox(color: shell))),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(left: 0, bottom: 0, width: 300, height: 110, child: CustomPaint(painter: _NestPainter())),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
          Text(artist, textAlign: TextAlign.center, style: const TextStyle(color: _white80, fontSize: 17)),
          const SizedBox(height: 8),
          Text(line, textAlign: TextAlign.center, style: TextStyle(color: spSun, fontSize: 18, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// The egg's shell halves: rounded where the egg is, broken in a zigzag where they meet (as the desktop app's)
class _ShellClipper extends CustomClipper<Path> {
  final bool top;

  _ShellClipper({required this.top});

  @override
  Path getClip(Size size) {
    final w = size.width, h = size.height;
    final round = Path()
      ..addRRect(top
          ? RRect.fromRectAndCorners(Offset.zero & size, topLeft: Radius.elliptical(w / 2, h), topRight: Radius.elliptical(w / 2, h))
          : RRect.fromRectAndCorners(Offset.zero & size,
              bottomLeft: Radius.elliptical(w / 2, h * 0.8), bottomRight: Radius.elliptical(w / 2, h * 0.8)));
    final points = top
        ? [(0.0, 0.0), (1.0, 0.0), (1.0, 0.85), (0.85, 1.0), (0.7, 0.82), (0.55, 1.0), (0.4, 0.82), (0.25, 1.0), (0.1, 0.82), (0.0, 0.95)]
        : [(0.0, 0.15), (0.1, 0.0), (0.25, 0.18), (0.4, 0.0), (0.55, 0.18), (0.7, 0.0), (0.85, 0.18), (1.0, 0.05), (1.0, 1.0), (0.0, 1.0)];
    final zigzag = Path()..addPolygon([for (final (x, y) in points) Offset(x * w, y * h)], true);
    return Path.combine(PathOperation.intersect, round, zigzag);
  }

  @override
  bool shouldReclip(_ShellClipper old) => old.top != top;
}

class _NestPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 14; i++) {
      canvas.drawPath(
          Path()
            ..moveTo(10.0 + i * 7, 40.0 + (i % 3) * 8)
            ..quadraticBezierTo(150, 130.0 + (i % 4) * 6, 290.0 - i * 7, 42.0 + (i % 2) * 10),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = oklchColor(0.45 + (i % 3) * 0.06, 0.06, 60));
    }
  }

  @override
  bool shouldRepaint(_NestPainter old) => false;
}

/// The artist of the month as a cherry tree in blossom, a blossom for each play, its photo in the crown
class SpCherry extends StatelessWidget {
  final Picture photo;
  final String name;
  final int blooms;
  final String line;
  final String note;

  const SpCherry({super.key, required this.photo, required this.name, required this.blooms, required this.line, required this.note});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 330,
        child: Column(
          children: [
            SizedBox(
              width: 300,
              height: 330,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ScenePlay(
                      delay: 0,
                      duration: 3700,
                      curve: Curves.linear,
                      builder: (context, t) => CustomPaint(painter: _TreePainter(cherryBlooms(blooms), t * 3700)),
                    ),
                  ),
                  Positioned(
                    left: 98,
                    top: 68,
                    child: ScenePlay(
                      delay: 300,
                      duration: 600,
                      curve: const Cubic(0.3, 1.5, 0.6, 1),
                      builder: (context, t) => Transform.scale(
                        scale: math.max(0, t),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: spPink),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                            child: ClipOval(child: SizedBox.square(dimension: 90, child: photo(90))),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Text(name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
            Text(line, textAlign: TextAlign.center, style: TextStyle(color: spPink, fontSize: 17, fontWeight: FontWeight.w700)),
            if (note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(note, textAlign: TextAlign.center, style: const TextStyle(color: _white80, fontSize: 14)),
              ),
          ],
        ),
      );
}

class _TreePainter extends CustomPainter {
  final List<(double, double)> blooms;
  final double ms;

  _TreePainter(this.blooms, this.ms);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
        Path()
          ..moveTo(140, 330)
          ..cubicTo(140, 260, 120, 230, 100, 190)
          ..moveTo(150, 330)
          ..cubicTo(155, 250, 180, 220, 210, 180)
          ..moveTo(145, 270)
          ..cubicTo(130, 230, 160, 200, 150, 150),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round
          ..color = oklchColor(0.35, 0.05, 40));
    canvas.drawOval(Rect.fromCenter(center: const Offset(150, 120), width: 280, height: 192),
        Paint()..color = oklchColor(0.55, 0.08, 350).withValues(alpha: 0.25));
    final white = Paint()..color = Colors.white;
    final pink = Paint()..color = spPink;
    final heart = Paint()..color = spSun;
    for (final (i, (x, y)) in blooms.indexed) {
      final pop = const Cubic(0.3, 1.7, 0.6, 1).transform(_part(ms, 800 + i * 2400 / math.max(1, blooms.length), 400));
      if (pop <= 0) continue;
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(pop);
      for (var a = 0; a < 5; a++) {
        final turn = a * 72 * math.pi / 180;
        canvas.drawCircle(Offset(5 * math.cos(turn), 5 * math.sin(turn)), 4, i % 4 == 0 ? white : pink);
      }
      canvas.drawCircle(Offset.zero, 2, heart);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_TreePainter old) => old.ms != ms || old.blooms.length != blooms.length;
}

/// The hexagon of a honeycomb's cell, as the desktop app's clip
Path _hexagon(Size size) => Path()
  ..addPolygon([
    Offset(size.width * 0.25, size.height * 0.03),
    Offset(size.width * 0.75, size.height * 0.03),
    Offset(size.width, size.height * 0.5),
    Offset(size.width * 0.75, size.height * 0.97),
    Offset(size.width * 0.25, size.height * 0.97),
    Offset(0, size.height * 0.5),
  ], true);

class _HexClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => _hexagon(size);

  @override
  bool shouldReclip(_HexClipper old) => false;
}

/// The bees' flights round the comb, as the desktop app's BEE_PATHS
Path _beePath(int i) => Path()
  ..moveTo(30.0 + i * 90, 40)
  ..cubicTo(110.0 + i * 40, -30, 300.0 - i * 60, 100, 200.0 - i * 30, 300)
  ..cubicTo(100, 500, 30, 280, 30.0 + i * 90, 40);

/// The top songs in the cells of a honeycomb, the first in the middle, bees flying round, their names listed under it
class SpHoneycomb extends StatelessWidget {
  final List<({int n, String title, String plays, Picture cover})> cells;

  const SpHoneycomb({super.key, required this.cells});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.3, 0.06, 60);
    return SceneFit(
      width: 358,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 290,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // The first over the others round it
                for (final (i, cell) in [...cells.take(honeyCells.length).indexed.skip(1), ...cells.take(1).indexed])
                  Positioned(
                    left: honeyCells[i].$1 - honeyCells[i].$3 / 2,
                    top: honeyCells[i].$2 - honeyCells[i].$3 / 2,
                    width: honeyCells[i].$3,
                    height: honeyCells[i].$3,
                    child: ScenePlay(
                      delay: 400 + i * 250,
                      duration: 600,
                      curve: const Cubic(0.3, 1.5, 0.6, 1),
                      builder: (context, t) => Transform.rotate(
                        angle: -60 * (1 - t) * math.pi / 180,
                        child: Transform.scale(
                          scale: math.max(0, t),
                          child: Stack(
                            children: [
                              ClipPath(
                                clipper: _HexClipper(),
                                child: Container(
                                  color: spSun,
                                  padding: const EdgeInsets.all(5),
                                  child: ClipPath(
                                    clipper: _HexClipper(),
                                    child: sceneCover(cell.cover, honeyCells[i].$3 - 10, honeyCells[i].$3 - 10, 0),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: honeyCells[i].$3 * 0.1,
                                child: Center(
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: spSun),
                                    child: Text('${cell.n}', style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(child: IgnorePointer(child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _BeesPainter(ms))))),
              ],
            ),
          ),
          const SizedBox(height: 8),
          for (final cell in cells)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(width: 24, child: Text('${cell.n}', style: TextStyle(color: spSun, fontSize: 14, fontWeight: FontWeight.w700))),
                  Expanded(child: Text(cell.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14))),
                  Text(cell.plays, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BeesPainter extends CustomPainter {
  final ValueListenable<double> ms;

  _BeesPainter(this.ms) : super(repaint: ms);

  static final _metrics = [for (var i = 0; i < 3; i++) _beePath(i).computeMetrics().toList()];

  @override
  void paint(Canvas canvas, Size size) {
    final body = Paint()..color = spSun;
    final stripe = Paint()
      ..color = oklchColor(0.25, 0.03, 60)
      ..strokeWidth = 3;
    final wing = Paint()..color = Colors.white.withValues(alpha: 0.7);
    final flap = 0.4 + 0.6 * ((ms.value % 160) / 160 < 0.5 ? 1 - (ms.value % 160) / 80 : (ms.value % 160) / 80 - 1);
    for (var i = 0; i < 3; i++) {
      final since = ms.value - i * 800;
      final length = _metrics[i].fold<double>(0, (a, m) => a + m.length);
      final along = since < 0 ? 0.0 : since % ((5 + i) * 1000) / ((5 + i) * 1000) * length;
      var left = along;
      Tangent? spot;
      for (final metric in _metrics[i]) {
        if (left <= metric.length) {
          spot = metric.getTangentForOffset(left);
          break;
        }
        left -= metric.length;
      }
      if (spot == null) continue;
      canvas.save();
      canvas.translate(spot.position.dx, spot.position.dy);
      // Turned along its flight, as the desktop app's offset path turns it
      canvas.rotate(-spot.angle);
      canvas.translate(-15, -10);
      canvas.drawOval(Rect.fromCenter(center: const Offset(15, 12), width: 20, height: 14), body);
      canvas.drawLine(const Offset(11, 6), const Offset(11, 18), stripe);
      canvas.drawLine(const Offset(17, 6), const Offset(17, 18), stripe);
      for (final x in [12.0, 19.0]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(x, 4), width: 12, height: 8 * flap), wing);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BeesPainter old) => false;
}

/// The top artists as kites, each as high as its plays, their strings meeting below
class SpKites extends StatelessWidget {
  final List<({String name, String plays, Picture photo, double height})> kites;

  const SpKites({super.key, required this.kites});

  @override
  Widget build(BuildContext context) {
    final colors = [spPink, spSun, spLeaf, _sky, oklchColor(0.7, 0.2, 25)];
    final n = kites.length;
    return SceneFit(
      width: 358,
      child: SizedBox(
        height: 470,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _StringsPainter([for (final (i, kite) in kites.indexed) kiteSpot(i, n, kite.height)]))),
            for (final (i, kite) in kites.indexed)
              Positioned(
                left: kiteSpot(i, n, kite.height).$1,
                top: kiteSpot(i, n, kite.height).$2,
                width: 70,
                child: ScenePlay(
                  delay: 300 + i * 250,
                  duration: 1600,
                  curve: const Cubic(0.3, 1.1, 0.5, 1),
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, 500 * (1 - t)),
                      child: SceneLoop(
                        period: Duration(milliseconds: (2600 + i * 300) * 2),
                        builder: (context, loop) {
                          final bob = Curves.easeInOut.transform(loop < 0.5 ? loop * 2 : 2 - loop * 2);
                          return Transform.translate(
                            offset: Offset(0, -10 * bob),
                            child: Transform.rotate(
                              angle: 3 * bob * math.pi / 180,
                              child: Column(
                                children: [
                                  Transform.rotate(
                                    angle: math.pi / 4,
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(4), boxShadow: [BoxShadow(color: colors[i % colors.length], spreadRadius: 3)]),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: OverflowBox(
                                          maxWidth: 68,
                                          maxHeight: 68,
                                          child: Transform.rotate(angle: -math.pi / 4, child: sceneCover(kite.photo, 68, 68, 0)),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(kite.name,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, height: 1.1)),
                                  Text(kite.plays, style: TextStyle(color: colors[i % colors.length], fontSize: 12, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StringsPainter extends CustomPainter {
  final List<(double, double)> spots;

  _StringsPainter(this.spots);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: 0.4);
    for (final (x, y) in spots) {
      canvas.drawPath(
          Path()
            ..moveTo(x + 35, y + 58)
            ..quadraticBezierTo(x + 10, y + 260, 179, 470),
          paint);
    }
  }

  @override
  bool shouldRepaint(_StringsPainter old) => false;
}

/// A butterfly in a 40 by 30 box, its wings [open] (1 spread, 0.45 beating closed)
void _paintButterfly(Canvas canvas, Offset at, double size, Color color, double open) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.scale(size / 40);
  final paint = Paint()..color = color;
  canvas.save();
  canvas.translate(20, 15);
  canvas.scale(open, 1);
  canvas.translate(-20, -15);
  canvas.drawPath(
      Path()
        ..moveTo(20, 15)
        ..cubicTo(10, 0, 0, 4, 4, 14)
        ..cubicTo(0, 24, 12, 28, 20, 15)
        ..close()
        ..moveTo(20, 15)
        ..cubicTo(30, 0, 40, 4, 36, 14)
        ..cubicTo(40, 24, 28, 28, 20, 15)
        ..close(),
      paint);
  canvas.restore();
  canvas.drawRRect(RRect.fromLTRBR(19, 6, 21, 24, const Radius.circular(1)), Paint()..color = oklchColor(0.25, 0.03, 260));
  canvas.restore();
}

/// How open a butterfly's wings are [ms] in, beating every 250 ms from [beat] of a beat on
double _wingsAt(double ms, double beat) {
  final t = (ms / 250 + beat) % 2;
  final swing = Curves.easeInOut.transform(t < 1 ? t : 2 - t);
  return 1 - 0.55 * swing;
}

/// The new artists as butterflies, the ones played most named and landing in the order they were met, the one behind
/// the period's find golden, and small ones fluttering round them
class SpButterflies extends StatelessWidget {
  final int small;
  final List<({String name, bool gold})> flies;
  final String foot;

  const SpButterflies({super.key, required this.small, required this.flies, required this.foot});

  @override
  Widget build(BuildContext context) {
    final colors = [spPink, _lilac, _sky];
    return SceneFit(
      width: 358,
      child: SizedBox(
        height: 500,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: IgnorePointer(child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _SmallFliesPainter(ms, small))))),
            for (final (i, fly) in flies.take(_flySpots.length).indexed)
              Positioned(
                left: _flySpots[i].$1,
                top: _flySpots[i].$2,
                width: 110,
                child: ScenePlay(
                  delay: 300 + i * 250,
                  duration: 1600,
                  curve: const Cubic(0.3, 1.1, 0.5, 1),
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(-300 * (1 - t), 300 * (1 - t)),
                      child: Transform.scale(
                        scale: 0.3 + 0.7 * t,
                        child: SeasonClock(
                          builder: (context, ms) => ValueListenableBuilder(
                            valueListenable: ms,
                            builder: (context, now, _) {
                              // Flitting back and forth, each in its own time
                              final period = 4000.0 + (i % 3) * 1000;
                              final loop = ((now + i * 500) / period) % 2;
                              final flit = Curves.easeInOut.transform(loop < 1 ? loop : 2 - loop);
                              return Transform.translate(
                                offset: Offset(14 * flit, -18 * flit),
                                child: Column(
                                  children: [
                                    CustomPaint(
                                      size: const Size(54, 40.5),
                                      painter: _ButterflyPainter(fly.gold ? spSun : colors[i % 3], _wingsAt(now, i * 0.37 % 1)),
                                    ),
                                    Text(fly.name,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: fly.gold ? spSun : Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (foot.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Text(foot, textAlign: TextAlign.center, style: TextStyle(color: spSun, fontSize: 14, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }
}

class _ButterflyPainter extends CustomPainter {
  final Color color;
  final double open;

  _ButterflyPainter(this.color, this.open);

  @override
  void paint(Canvas canvas, Size size) => _paintButterfly(canvas, Offset.zero, size.width, color, open);

  @override
  bool shouldRepaint(_ButterflyPainter old) => old.open != open || old.color != color;
}

class _SmallFliesPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final List<({double x, double y, Color color, double seconds, double start})> flies;

  _SmallFliesPainter(this.ms, int count)
      : flies = _smallFlies(count),
        super(repaint: ms);

  /// Where each flutters and how, drawn from the same numbers in the same order as the desktop app's
  static List<({double x, double y, Color color, double seconds, double start})> _smallFlies(int count) {
    final draw = seasonRandom(9);
    final colors = [spPink, spSun, Colors.white, _lilac];
    return [
      for (var i = 0; i < count; i++)
        (x: draw() * 340, y: draw() * 440, color: colors[(draw() * 4).floor()], seconds: 4 + draw() * 4, start: draw()),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final now = ms.value;
    for (final fly in flies) {
      final loop = (now / 1000 / fly.seconds + fly.start) % 2;
      final flit = Curves.easeInOut.transform(loop < 1 ? loop : 2 - loop);
      _paintButterfly(canvas, Offset(fly.x + 14 * flit, fly.y - 18 * flit), 16, fly.color.withValues(alpha: 0.7), _wingsAt(now, fly.start));
    }
  }

  @override
  bool shouldRepaint(_SmallFliesPainter old) => old.flies.length != flies.length;
}

/// The hours on a sundial, each mark as strong as its plays, the shadow turning to the hour played most while the
/// sun goes over
class SpSundial extends StatelessWidget {
  final List<int> hours;
  final int peak;

  const SpSundial({super.key, required this.hours, required this.peak});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 340,
        child: SizedBox(
          height: 264,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 10,
                top: 50,
                width: 320,
                height: 214,
                child: ScenePlay(
                  delay: 0,
                  duration: 3200,
                  curve: Curves.linear,
                  builder: (context, t) => CustomPaint(painter: _DialPainter(hours, peak, t * 3200)),
                ),
              ),
              Positioned(
                right: 10,
                top: 0,
                child: ScenePlay(
                  delay: 600,
                  duration: 2600,
                  curve: const Cubic(0.4, 0, 0.2, 1),
                  builder: (context, t) => Transform.translate(
                    offset: Offset(-260 * (1 - t), 120 * (1 - t)),
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: spSun, boxShadow: [BoxShadow(color: spSun, blurRadius: 50)]),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _DialPainter extends CustomPainter {
  final List<int> hours;
  final int peak;
  final double ms;

  _DialPainter(this.hours, this.peak, this.ms);

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn in the desktop app's 300 by 200 and scaled to the box
    canvas.scale(size.width / 300);
    final disc = Path()
      ..moveTo(10, 160)
      ..arcToPoint(const Offset(290, 160), radius: const Radius.circular(140))
      ..close();
    canvas.drawPath(disc, Paint()..color = oklchColor(0.85, 0.04, 90).withValues(alpha: 0.15));
    canvas.drawPath(
        disc,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = oklchColor(0.9, 0.04, 90).withValues(alpha: 0.5));
    final most = math.max(1, hours.reduce(math.max));
    for (var h = 0; h < 24; h++) {
      final light = _part(ms, 400 + h * 50.0, 400);
      if (light <= 0) continue;
      final a = (180 + (h + 0.5) * 7.5) * math.pi / 180;
      canvas.drawLine(
          const Offset(150, 160),
          Offset(150 + 130 * math.cos(a), 160 + 130 * math.sin(a)),
          Paint()
            ..strokeWidth = 2 + 6 * hours[h] / most
            ..color = Colors.white.withValues(alpha: (0.15 + 0.6 * hours[h] / most) * light));
    }
    void label(String text, Offset at, TextAlign align) {
      final painter = TextPainter(
          text: TextSpan(text: text, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 11)), textDirection: TextDirection.ltr)
        ..layout();
      final dx = align == TextAlign.center ? painter.width / 2 : align == TextAlign.right ? painter.width : 0;
      painter.paint(canvas, Offset(at.dx - dx, at.dy - painter.height * 0.8));
    }

    label('00', const Offset(16, 182), TextAlign.left);
    label('12', const Offset(150, 16), TextAlign.center);
    label('24', const Offset(284, 182), TextAlign.right);
    // The shadow turning from early morning to the hour played most
    final turn = const Cubic(0.4, 0, 0.2, 1).transform(_part(ms, 600, 2600));
    final angle = (-80 + ((peak + 0.5) * 7.5 - 90 + 80) * turn) * math.pi / 180;
    canvas.save();
    canvas.translate(150, 160);
    canvas.rotate(angle);
    canvas.translate(-150, -160);
    canvas.drawPath(
        Path()
          ..moveTo(150, 160)
          ..lineTo(150, 40)
          ..lineTo(158, 40)
          ..close(),
        Paint()..color = oklchColor(0.15, 0.02, 260).withValues(alpha: 0.75));
    canvas.restore();
    canvas.drawPath(
        Path()
          ..moveTo(150, 160)
          ..lineTo(150, 70)
          ..lineTo(178, 160)
          ..close(),
        Paint()..color = spSun);
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.ms != ms;
}

/// The music age as a packet of seeds of its year, a row of seeds for each decade as long as its share
class SpSeeds extends StatelessWidget {
  final String brand;
  final String label;
  final int year;
  final String harvest;
  final List<({String label, String share, int seeds, bool top})> rows;
  final String foot;

  const SpSeeds(
      {super.key, required this.brand, required this.label, required this.year, required this.harvest, required this.rows, required this.foot});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.3, 0.06, 60);
    final paper = oklchColor(0.95, 0.03, 95);
    final packet = Container(
      width: 290,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8), bottom: Radius.circular(4)),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 40, offset: Offset(0, 20))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(brand, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2.2)),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(shape: BoxShape.circle, color: spSun),
                child: Center(child: CustomPaint(size: const Size(70, 70), painter: _FlowerPainter(spPink, center: oklchColor(0.55, 0.15, 40)))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700)),
                    Text('$year', style: TextStyle(color: ink, fontSize: 44, fontWeight: FontWeight.w900, height: 1)),
                    Text(harvest, style: TextStyle(color: ink, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: oklchColor(0.6, 0.05, 60), width: 1.5))),
            child: Column(
              children: [
                for (final (i, row) in rows.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        SizedBox(width: 56, child: Text(row.label, style: TextStyle(color: ink, fontSize: 12))),
                        const SizedBox(width: 8),
                        ScenePlay(
                          delay: 800 + i * 200,
                          duration: 300 + row.seeds * 30,
                          curve: Curves.linear,
                          builder: (context, t) => Row(
                            children: [
                              for (var k = 0; k < row.seeds; k++)
                                () {
                                  final plant = Curves.easeOut.transform(_part(t * (300 + row.seeds * 30), k * 30.0, 300));
                                  return Opacity(
                                    opacity: plant,
                                    child: Transform.translate(
                                      offset: Offset(0, -20 * (1 - plant)),
                                      child: Container(
                                        width: 7,
                                        height: 10,
                                        margin: const EdgeInsets.only(right: 2),
                                        decoration: BoxDecoration(
                                          borderRadius: const BorderRadius.all(Radius.elliptical(3.5, 5)),
                                          color: row.top ? oklchColor(0.55, 0.15, 40) : oklchColor(0.45, 0.1, 60),
                                        ),
                                      ),
                                    ),
                                  );
                                }(),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Text(row.share, style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(foot, style: TextStyle(color: ink, fontSize: 11)),
        ],
      ),
    );
    return SceneFit(
      width: 330,
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Center(
          child: ScenePlay(
            delay: 200,
            duration: 1000,
            curve: Curves.linear,
            builder: (context, t) => Transform.rotate(
              // Shaken twice, as the desktop app's
              angle: -4 * math.pi / 180 * math.sin(math.pi * (t * 2 % 1)),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  packet,
                  // The packet's torn top edge
                  Positioned(
                    left: 0,
                    right: 0,
                    top: -10,
                    height: 14,
                    child: Row(
                      children: [for (var k = 0; k < 24; k++) Container(width: 8, height: 14, margin: const EdgeInsets.only(right: 4), color: paper)],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The biggest genres as a bouquet, a stem for each share of it in the genre's color
class SpBouquet extends StatelessWidget {
  final List<({String name, String share, int stems})> genres;

  const SpBouquet({super.key, required this.genres});

  @override
  Widget build(BuildContext context) {
    final stems = bouquetStems([for (final genre in genres) genre.stems]);
    return SceneFit(
      width: 300,
      child: Column(
        children: [
          SizedBox(
            width: 300,
            height: 340,
            child: ScenePlay(
              delay: 0,
              duration: 900 + stems.length * 40,
              curve: Curves.linear,
              builder: (context, t) => CustomPaint(painter: _BouquetPainter(stems, t * (900 + stems.length * 40))),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 260,
            child: Column(
              children: [
                for (final (i, genre) in genres.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        CustomPaint(size: const Size(18, 18), painter: _FlowerPainter(_bouquetColors[i % 4])),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(genre.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13))),
                        Text(genre.share, style: TextStyle(color: spSun, fontSize: 13, fontWeight: FontWeight.w700)),
                      ],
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

class _BouquetPainter extends CustomPainter {
  final List<(int, double, double)> stems;
  final double ms;

  _BouquetPainter(this.stems, this.ms);

  @override
  void paint(Canvas canvas, Size size) {
    final stem = Paint()
      ..strokeWidth = 2
      ..color = oklchColor(0.5, 0.12, 145);
    for (final (k, (genre, turn, length)) in stems.indexed) {
      final grow = _part(ms, 300 + k * 40.0, 600);
      if (grow <= 0) continue;
      canvas.save();
      canvas.translate(150, 300);
      canvas.rotate(turn * math.pi / 180);
      canvas.scale(0.2 + 0.8 * grow);
      canvas.translate(-150, -300);
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, grow));
      canvas.drawLine(const Offset(150, 300), Offset(150, 300 - length), stem);
      _paintFlower(canvas, Offset(150, 300 - length), 22, _bouquetColors[genre % 4]);
      canvas.restore();
      canvas.restore();
    }
    canvas.drawPath(
        Path()
          ..moveTo(100, 250)
          ..lineTo(150, 330)
          ..lineTo(200, 250)
          ..close(),
        Paint()..color = oklchColor(0.92, 0.04, 85));
    canvas.drawPath(
        Path()
          ..moveTo(120, 280)
          ..quadraticBezierTo(150, 300, 180, 280),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = spPink);
  }

  @override
  bool shouldRepaint(_BouquetPainter old) => old.ms != ms;
}

/// The close: a card opening, flowers popping up from its top edge, the month's top artists and songs, its minutes
/// and its genre
class SpPopup extends StatelessWidget {
  final String title;
  final String period;
  final String artistsTitle;
  final String songsTitle;
  final List<EndRow> artists;
  final List<EndRow> songs;
  final String minutesCaption;
  final String minutes;
  final String genreCaption;
  final String genre;
  final String line;

  const SpPopup(
      {super.key,
      required this.title,
      required this.period,
      required this.artistsTitle,
      required this.songsTitle,
      required this.artists,
      required this.songs,
      required this.minutesCaption,
      required this.minutes,
      required this.genreCaption,
      required this.genre,
      required this.line});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.3, 0.06, 150);
    final rose = oklchColor(0.5, 0.15, 350);
    Widget column(String heading, List<EndRow> rows) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(heading, style: TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
              for (final (i, row) in rows.indexed)
                GestureDetector(
                  onTap: row.open,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text('${i + 1}. ${row.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: 13)),
                  ),
                ),
            ],
          ),
        );
    final small = TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800);
    final card = Container(
      width: 330,
      padding: const EdgeInsets.fromLTRB(18, 26, 18, 16),
      decoration: BoxDecoration(
        color: oklchColor(0.97, 0.02, 95),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 44, offset: Offset(0, 22))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, textAlign: TextAlign.center, style: TextStyle(fontFamily: sceneHand, fontSize: 32, color: rose, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Text(period, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.8)),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [column(artistsTitle, artists), const SizedBox(width: 14), column(songsTitle, songs)]),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: oklchColor(0.7, 0.1, 140), width: 2))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(minutesCaption, style: small), Text(minutes, style: TextStyle(color: rose, fontSize: 26, fontWeight: FontWeight.w900))],
                ),
                if (genre.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [Text(genreCaption, style: small), Text(genre, style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w800))],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(line, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 11)),
        ],
      ),
    );
    return SceneFit(
      width: 330,
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: ScenePlay(
          delay: 200,
          duration: 1000,
          curve: const Cubic(0.3, 1.2, 0.5, 1),
          builder: (context, t) => Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 1 / 800)
                ..rotateX(-70 * (1 - t) * math.pi / 180),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  card,
                  for (final (i, (x, y, color, size)) in _popupFlowers.indexed)
                    Positioned(
                      left: x,
                      top: y,
                      child: ScenePlay(
                        delay: 800 + i * 120,
                        duration: 800,
                        curve: const Cubic(0.3, 1.5, 0.5, 1),
                        builder: (context, grow) => Transform(
                          alignment: Alignment.bottomCenter,
                          transform: Matrix4.diagonal3Values(1, math.max(0, grow), 1),
                          child: CustomPaint(size: Size(size, size), painter: _FlowerPainter(_bouquetColors[color])),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
