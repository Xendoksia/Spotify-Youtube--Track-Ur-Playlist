/// The summary's summer theme, as the desktop app's (api/wrapped_summer.py, WrappedSummer.tsx), June's summary on the
/// first of July: a day at the sea in sunny yellow, coral and turquoise, glints twinkling on the water. The sun rises
/// from the sea on the month's minutes, the song is the pearl in a shell, the artist is the lighthouse, the top songs
/// are the scoops of an ice cream cone, the top artists glow as fireflies, the new artists swim as a school of fish,
/// the hours rise and fall as a tide with the sound of the waves, the music age is a message in a bottle, the genres
/// fill an ice cream stand and a holiday postcard closes the month. Each is drawn at one size and shrunk to the
/// slide's width, so both apps show one layout.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/mood.dart';
import 'wrapped_ends.dart' show EndRow;
import 'wrapped_newyear.dart' show SeasonClock, seasonRandom;
import 'wrapped_scene.dart';

typedef Picture = Widget Function(double size);

/// Each slide's sky and how many glints twinkle on it (as the desktop app's BACKDROPS): the sea, the sunset, the warm
/// night or the deep water
const summerBackdrops = {
  'intro': ('sunset', 0),
  'song': ('sea', 14),
  'artist': ('night', 20),
  'tracks': ('sunset', 14),
  'artists': ('night', 0),
  'discoveries': ('deep', 0),
  'rhythm': ('sea', 14),
  'identity': ('sea', 14),
  'genres': ('sunset', 14),
  'closing': ('sunset', 14),
  'months': ('sunset', 14),
};

/// How long the intro's other parts wait for the sun to rise, the fish named and swimming round them, the tubs
const sunriseMs = 2400;
const fishNamed = 7;
const fishSmall = 40;
const standTubs = 4;

/// The glints twinkling on a slide's water, the same as the desktop app's summerGlints
List<({double x, double y, double seconds, double start})> summerGlints(int count, int seed) {
  final draw = seasonRandom(seed);
  return [for (var i = 0; i < count; i++) (x: draw(), y: draw(), seconds: 2 + draw() * 2, start: draw())];
}

/// Where each scoop sits on the cone in the middle of the box, the first at the bottom (as the desktop app's
/// scoopSpots): left, top, width
List<(double, double, double)> scoopSpots(List<double> sizes) {
  var y = 330.0;
  return [
    for (final size in sizes)
      () {
        final width = 62 + 40 * size;
        y -= width * 0.74;
        return (179 - width / 2, y, width);
      }(),
  ];
}

/// Where the fireflies glow in their 358 by 450 box, and where the named fish swim in, as the desktop app's
const _fireflySpots = [(134.0, 90.0), (34.0, 200.0), (234.0, 215.0), (64.0, 340.0), (224.0, 350.0)];
const _fishSpots = [(25.0, 51.0), (225.0, 34.0), (135.0, 128.0), (5.0, 213.0), (235.0, 204.0), (115.0, 289.0), (130.0, 392.0)];

final suSun = oklchColor(0.9, 0.15, 90);
final suCoral = oklchColor(0.72, 0.16, 35);
final suTurq = oklchColor(0.78, 0.12, 195);
final _firefly = oklchColor(0.92, 0.18, 110);
final _flavours = [oklchColor(0.82, 0.1, 350), oklchColor(0.76, 0.14, 140), oklchColor(0.9, 0.09, 88), oklchColor(0.56, 0.09, 45), oklchColor(0.85, 0.06, 250)];
final _flavourLight = [oklchColor(0.9, 0.06, 350), oklchColor(0.86, 0.09, 140), oklchColor(0.95, 0.05, 88), oklchColor(0.68, 0.07, 45)];
const _white85 = Color(0xD9FFFFFF);

double _part(double ms, double delay, double length) => ((ms - delay) / length).clamp(0.0, 1.0);

/// Up and back over [period] ms, eased, as an alternating animation
double _swing(double ms, double period) {
  final t = (ms / period) % 2;
  return Curves.easeInOut.transform(t < 1 ? t : 2 - t);
}

({Color? glow, Alignment at, double reach, List<Color> sky}) _skyOf(String look) => switch (look) {
      'sunset' => (
          glow: oklchColor(0.75, 0.16, 60).withValues(alpha: 0.55),
          at: const Alignment(0, 1),
          reach: 0.55,
          sky: [oklchColor(0.38, 0.12, 330), oklchColor(0.5, 0.15, 30)],
        ),
      'night' => (
          glow: oklchColor(0.45, 0.08, 280).withValues(alpha: 0.5),
          at: const Alignment(0.4, -0.8),
          reach: 0.5,
          sky: [oklchColor(0.24, 0.06, 265), oklchColor(0.12, 0.04, 250)],
        ),
      'deep' => (glow: null, at: Alignment.center, reach: 0, sky: [oklchColor(0.45, 0.1, 210), oklchColor(0.2, 0.07, 240)]),
      _ => (
          glow: oklchColor(0.9, 0.12, 95).withValues(alpha: 0.5),
          at: const Alignment(0.6, -0.88),
          reach: 0.4,
          sky: [oklchColor(0.48, 0.11, 215), oklchColor(0.26, 0.08, 235)],
        ),
    };

final _skies = {for (final look in ['sea', 'sunset', 'night', 'deep']) look: _skyOf(look)};

/// Paints a summer sky still, also for a story picture
void paintSummerSky(Canvas canvas, Size size, String look) {
  final sky = _skies[look] ?? _skies['sea']!;
  final rect = Offset.zero & size;
  canvas.drawRect(
      rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky.sky).createShader(rect));
  final glow = sky.glow;
  if (glow == null) return;
  final center = sky.at.withinRect(rect);
  final far = math.max(center.dx, size.width - center.dx);
  final radius = sky.reach * math.sqrt(far * far + math.pow(math.max(center.dy, size.height - center.dy), 2));
  canvas.drawRect(rect,
      Paint()..shader = RadialGradient(colors: [glow, glow.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: center, radius: radius)));
}

class _SkyPainter extends CustomPainter {
  final String look;

  _SkyPainter(this.look);

  @override
  void paint(Canvas canvas, Size size) => paintSummerSky(canvas, size, look);

  @override
  bool shouldRepaint(_SkyPainter old) => old.look != look;
}

final _glints = summerGlints(20, 5);

class _GlintsPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final int count;

  _GlintsPainter(this.ms, this.count) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    for (final glint in _glints.take(count)) {
      final t = (ms.value / 1000 / glint.seconds + glint.start) % 1;
      final up = Curves.easeInOut.transform(t < 0.5 ? t * 2 : 2 - t * 2);
      canvas.save();
      canvas.translate(glint.x * size.width + 3, glint.y * size.height + 3);
      canvas.rotate(math.pi / 4);
      canvas.scale(0.3 + 0.7 * up);
      canvas.drawRect(const Rect.fromLTWH(-3, -3, 6, 6), Paint()..color = Colors.white.withValues(alpha: up));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GlintsPainter old) => old.count != count;
}

/// The summer sky behind every slide, the slide's own fading in over the one before, glints twinkling on it
class SummerBackdrop extends StatefulWidget {
  final String look;
  final int glints;

  const SummerBackdrop({super.key, required this.look, required this.glints});

  @override
  State<SummerBackdrop> createState() => _SummerBackdropState();
}

class _SummerBackdropState extends State<SummerBackdrop> {
  late String _below = widget.look;

  @override
  void didUpdateWidget(SummerBackdrop old) {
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
          SeasonClock(builder: (context, ms) => CustomPaint(painter: _GlintsPainter(ms, widget.glints))),
        ],
      );
}

/// Waves along the bottom of a box, swaying sideways, as the desktop app's: a path 800 wide whose 200 high fills the
/// box's height
class _WavesPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final Color color;
  final double amp;
  final double seconds;

  _WavesPainter(this.ms, this.color, this.amp, this.seconds) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.translate(-(ms.value % (seconds * 1000)) / (seconds * 1000) * 200, 0);
    canvas.scale(1, size.height / 200);
    final path = Path()..moveTo(0, 20);
    for (var i = 0; i < 8; i++) {
      path.quadraticBezierTo(i * 100.0 + 25, 20 - amp, i * 100.0 + 50, 20);
      path.quadraticBezierTo(i * 100.0 + 75, 20 + amp, i * 100.0 + 100, 20);
    }
    path
      ..lineTo(800, 200)
      ..lineTo(0, 200)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WavesPainter old) => false;
}

Widget _waves(Color color, double amp, double seconds) =>
    SeasonClock(builder: (context, ms) => CustomPaint(painter: _WavesPainter(ms, color, amp, seconds)));

/// The intro: the sun rising from the sea, the month's minutes on it
class SuSunrise extends StatelessWidget {
  final int value;
  final String unit;
  final String Function(int) number;

  const SuSunrise({super.key, required this.value, required this.unit, required this.number});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: SizedBox(
          height: 330,
          child: ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: 29,
                  top: 10,
                  width: 300,
                  height: 300,
                  child: ScenePlay(
                    delay: 200,
                    duration: 2400,
                    curve: const Cubic(0.3, 0.7, 0.3, 1),
                    builder: (context, t) => Transform.translate(
                      offset: Offset(0, 300 * (1 - t)),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: SceneLoop(
                              period: const Duration(seconds: 30),
                              builder: (context, turn) => Transform.rotate(angle: turn * 2 * math.pi, child: CustomPaint(painter: _RaysPainter())),
                            ),
                          ),
                          Positioned.fill(
                            left: 60,
                            top: 60,
                            right: 60,
                            bottom: 60,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(center: const Alignment(-0.2, -0.3), colors: [oklchColor(0.97, 0.08, 95), suSun]),
                                boxShadow: [BoxShadow(color: suSun.withValues(alpha: 0.8), blurRadius: 80)],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 118,
                            child: ScenePlay(
                              delay: 2000,
                              duration: 1100,
                              builder: (context, count) => Opacity(
                                opacity: (count * 3).clamp(0.0, 1.0),
                                child: Column(
                                  children: [
                                    Text(number((value * count).round()),
                                        style: TextStyle(color: oklchColor(0.45, 0.13, 50), fontSize: 46, fontWeight: FontWeight.w900, height: 1)),
                                    Text(unit, style: TextStyle(color: oklchColor(0.45, 0.13, 50), fontSize: 12, fontWeight: FontWeight.w800)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(left: 0, right: 0, top: 230, bottom: 0, child: _waves(oklchColor(0.5, 0.12, 220).withValues(alpha: 0.9), 12, 7)),
                Positioned(left: 0, right: 0, top: 262, bottom: 0, child: _waves(oklchColor(0.4, 0.1, 225), 8, 5)),
              ],
            ),
          ),
        ),
      );
}

class _RaysPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = suSun;
    for (var i = 0; i < 18; i++) {
      canvas.save();
      canvas.translate(150, 150);
      canvas.rotate(i * 20 * math.pi / 180);
      canvas.drawRRect(RRect.fromLTRBR(-3, -150, 3, -96, const Radius.circular(3)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => false;
}

Widget _titles(String name, String by, String line) => Column(
      children: [
        Text(name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
        if (by.isNotEmpty) Text(by, textAlign: TextAlign.center, style: const TextStyle(color: _white85, fontSize: 17)),
        const SizedBox(height: 4),
        Text(line, textAlign: TextAlign.center, style: TextStyle(color: suSun, fontSize: 18, fontWeight: FontWeight.w700)),
      ],
    );

/// The song of the month as the pearl in a shell that opens
class SuShell extends StatelessWidget {
  final Picture cover;
  final String name;
  final String artist;
  final String line;

  const SuShell({super.key, required this.cover, required this.name, required this.artist, required this.line});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 330,
        child: Column(
          children: [
            // Room above for the lid lifting open
            const SizedBox(height: 40),
            SizedBox(
              width: 300,
              height: 300,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(left: 0, top: 150, width: 300, height: 120, child: CustomPaint(painter: _BowlBackPainter())),
                  Positioned(
                    left: 90,
                    top: 96,
                    child: ScenePlay(
                      delay: 1200,
                      duration: 1000,
                      builder: (context, t) => Opacity(
                        opacity: t,
                        child: Transform.scale(
                          scale: 0.6 + 0.4 * t,
                          child: Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                              BoxShadow(color: oklchColor(0.96, 0.02, 300), spreadRadius: 4),
                              BoxShadow(color: oklchColor(0.95, 0.05, 300).withValues(alpha: 0.8), blurRadius: 40),
                            ]),
                            child: ClipOval(
                              child: Stack(
                                children: [
                                  cover(120),
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                        gradient: RadialGradient(
                                            center: Alignment(-0.36, -0.44), radius: 0.3, colors: [Color(0x99FFFFFF), Color(0x00FFFFFF)])),
                                    child: SizedBox.expand(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(left: 0, top: 160, width: 300, height: 140, child: CustomPaint(painter: _BowlPainter())),
                  Positioned(
                    left: 0,
                    top: 0,
                    width: 300,
                    height: 180,
                    child: ScenePlay(
                      delay: 500,
                      duration: 1400,
                      curve: const Cubic(0.3, 1.3, 0.5, 1),
                      builder: (context, t) => Transform(
                        // Lifting on its hinge at the right
                        transform: Matrix4.identity()
                          ..translateByDouble(290, 170, 0, 1)
                          ..rotateZ(24 * t * math.pi / 180)
                          ..translateByDouble(-290, -170 + 70 - 84 * t, 0, 1),
                        child: CustomPaint(painter: _LidPainter()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _titles(name, artist, line),
          ],
        ),
      );
}

Path _lidShape() => Path()
  ..moveTo(10, 170)
  ..quadraticBezierTo(20, 40, 150, 30)
  ..quadraticBezierTo(280, 40, 290, 170)
  ..quadraticBezierTo(150, 150, 10, 170)
  ..close();

class _LidPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final lid = _lidShape();
    canvas.drawPath(lid, Paint()..color = oklchColor(0.92, 0.05, 35));
    canvas.save();
    canvas.clipPath(lid);
    final ridge = Paint()
      ..strokeWidth = 3
      ..color = oklchColor(0.8, 0.07, 30);
    for (var k = 0; k <= 10; k++) {
      final a = (15 + k * 15) * math.pi / 180;
      canvas.drawLine(const Offset(150, 165), Offset(150 + 150 * math.cos(a), 165 - 150 * math.sin(a)), ridge);
    }
    canvas.restore();
    canvas.drawPath(
        Path()
          ..moveTo(10, 170)
          ..quadraticBezierTo(150, 150, 290, 170),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = oklchColor(0.75, 0.08, 30));
  }

  @override
  bool shouldRepaint(_LidPainter old) => false;
}

class _BowlBackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(10, 20)
        ..quadraticBezierTo(150, 0, 290, 20)
        ..quadraticBezierTo(150, 40, 10, 20)
        ..close(),
      Paint()..color = oklchColor(0.7, 0.07, 30));

  @override
  bool shouldRepaint(_BowlBackPainter old) => false;
}

class _BowlPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
        Path()
          ..moveTo(10, 10)
          ..quadraticBezierTo(150, 30, 290, 10)
          ..quadraticBezierTo(280, 120, 150, 130)
          ..quadraticBezierTo(20, 120, 10, 10)
          ..close(),
        Paint()..color = oklchColor(0.88, 0.06, 35));
    final ridge = Paint()
      ..strokeWidth = 2.5
      ..color = oklchColor(0.78, 0.07, 30);
    for (var k = 0; k < 11; k++) {
      final a = (195 + k * 15) * math.pi / 180;
      canvas.drawLine(const Offset(150, 128), Offset((150 + 140 * math.cos(a)).roundToDouble(), (20 + 10 * math.sin(a)).roundToDouble()), ridge);
    }
  }

  @override
  bool shouldRepaint(_BowlPainter old) => false;
}

/// The artist of the month as a lighthouse, its photo the lamp, the beam turning
class SuLighthouse extends StatelessWidget {
  final Picture photo;
  final String name;
  final String line;

  const SuLighthouse({super.key, required this.photo, required this.name, required this.line});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: Column(
          children: [
            SizedBox(
              width: 358,
              height: 400,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 179,
                    top: 105,
                    child: SceneLoop(
                      period: const Duration(seconds: 6),
                      builder: (context, turn) => Transform.rotate(
                        angle: turn * 2 * math.pi,
                        alignment: Alignment.topLeft,
                        child: CustomPaint(size: Size.zero, painter: _BeamPainter()),
                      ),
                    ),
                  ),
                  Positioned(left: 99, top: 40, width: 160, height: 360, child: CustomPaint(painter: _TowerPainter())),
                  Positioned(
                    left: 155,
                    top: 74,
                    child: Container(
                      width: 48,
                      height: 58,
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6), boxShadow: [BoxShadow(color: oklchColor(0.95, 0.1, 95), blurRadius: 24)]),
                      child: sceneCover(photo, 48, 58, 6),
                    ),
                  ),
                ],
              ),
            ),
            _titles(name, '', line),
          ],
        ),
      );
}

class _BeamPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final light = oklchColor(0.95, 0.1, 95);
    for (final side in [1.0, -1.0]) {
      final rect = Rect.fromLTWH(side > 0 ? 0 : -300, -40, 300, 80);
      final path = Path()
        ..moveTo(0, -4)
        ..lineTo(300 * side, -40)
        ..lineTo(300 * side, 40)
        ..lineTo(0, 4)
        ..close();
      canvas.drawPath(
          path,
          Paint()
            ..shader = LinearGradient(
              begin: side > 0 ? Alignment.centerLeft : Alignment.centerRight,
              end: side > 0 ? Alignment.centerRight : Alignment.centerLeft,
              colors: [light.withValues(alpha: 0.55), light.withValues(alpha: 0)],
            ).createShader(rect));
    }
  }

  @override
  bool shouldRepaint(_BeamPainter old) => false;
}

class _TowerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
        Path()
          ..moveTo(40, 360)
          ..lineTo(55, 110)
          ..lineTo(105, 110)
          ..lineTo(120, 360)
          ..close(),
        Paint()..color = Colors.white);
    for (final y in [150.0, 230.0, 310.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(40 + (y - 110) * 0.06, y)
            ..lineTo(120 - (y - 110) * 0.06, y)
            ..lineTo(120 - (y - 70) * 0.06, y + 40)
            ..lineTo(40 + (y - 70) * 0.06, y + 40)
            ..close(),
          Paint()..color = suCoral);
    }
    canvas.drawRect(const Rect.fromLTWH(45, 96, 70, 14), Paint()..color = oklchColor(0.3, 0.03, 260));
    canvas.drawRRect(RRect.fromLTRBR(52, 30, 108, 96, const Radius.circular(6)), Paint()..color = oklchColor(0.25, 0.03, 260));
    canvas.drawPath(
        Path()
          ..moveTo(46, 30)
          ..lineTo(80, 0)
          ..lineTo(114, 30)
          ..close(),
        Paint()..color = oklchColor(0.6, 0.16, 30));
  }

  @override
  bool shouldRepaint(_TowerPainter old) => false;
}

/// The top songs as the scoops of an ice cream cone, the first at the bottom, their names beside them
class SuCone extends StatelessWidget {
  final List<({int n, String title, String plays, Picture cover, double size})> scoops;

  const SuCone({super.key, required this.scoops});

  @override
  Widget build(BuildContext context) {
    final spots = scoopSpots([for (final scoop in scoops) scoop.size]);
    return SceneFit(
      width: 358,
      child: SizedBox(
        height: 500,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(left: 124, top: 330, width: 110, height: 170, child: ClipPath(clipper: _ConeClipper(), child: CustomPaint(painter: _WaferPainter()))),
            for (final (i, scoop) in scoops.indexed)
              Positioned.fill(
                child: ScenePlay(
                  delay: 300 + i * 300,
                  duration: 600,
                  curve: const Cubic(0.3, 1.6, 0.6, 1),
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, -500 * (1 - t)),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: spots[i].$1,
                            top: spots[i].$2,
                            child: Container(
                              width: spots[i].$3,
                              height: spots[i].$3 * 0.86,
                              decoration: BoxDecoration(
                                borderRadius: _scoopShape(spots[i].$3),
                                boxShadow: [BoxShadow(color: _flavours[i % _flavours.length], spreadRadius: 4)],
                              ),
                              child: ClipRRect(borderRadius: _scoopShape(spots[i].$3), child: sceneCover(scoop.cover, spots[i].$3, spots[i].$3 * 0.86, 0)),
                            ),
                          ),
                          // The names on either side in turn, so the cone stands in the middle
                          Positioned(
                            left: i.isOdd ? spots[i].$1 - 130 : spots[i].$1 + spots[i].$3 + 10,
                            top: spots[i].$2 + spots[i].$3 * 0.3,
                            width: 120,
                            // The name on up to two lines, its plays always under it
                            child: Column(
                              crossAxisAlignment: i.isOdd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                              children: [
                                Text('${scoop.n}. ${scoop.title}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: i.isOdd ? TextAlign.right : TextAlign.left,
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, height: 1.2)),
                                Text(scoop.plays, style: TextStyle(color: suSun, fontSize: 12, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ],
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

BorderRadius _scoopShape(double width) => BorderRadius.only(
      topLeft: Radius.elliptical(width / 2, width * 0.43),
      topRight: Radius.elliptical(width / 2, width * 0.43),
      bottomLeft: Radius.elliptical(width * 0.44, width * 0.378),
      bottomRight: Radius.elliptical(width * 0.44, width * 0.378),
    );

class _ConeClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width / 2, size.height)
    ..close();

  @override
  bool shouldReclip(_ConeClipper old) => false;
}

class _WaferPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = oklchColor(0.72, 0.11, 70));
    final line = Paint()
      ..strokeWidth = 3
      ..color = oklchColor(0.62, 0.1, 65);
    for (var d = -size.height; d < size.width + size.height; d += 17 * math.sqrt2) {
      canvas.drawLine(Offset(d, 0), Offset(d + size.height, size.height), line);
      canvas.drawLine(Offset(d, size.height), Offset(d + size.height, 0), line);
    }
  }

  @override
  bool shouldRepaint(_WaferPainter old) => false;
}

/// The top artists as fireflies on a summer night, each glowing as much as its plays, small ones blinking round them
class SuFireflies extends StatelessWidget {
  final List<({String name, String plays, Picture photo, double glow})> flies;

  const SuFireflies({super.key, required this.flies});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: SizedBox(
          height: 450,
          child: SeasonClock(
            builder: (context, ms) => Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: CustomPaint(painter: _SmallFirefliesPainter(ms))),
                for (final (i, fly) in flies.take(_fireflySpots.length).indexed)
                  Positioned(
                    left: _fireflySpots[i].$1,
                    top: _fireflySpots[i].$2,
                    width: 90,
                    child: ValueListenableBuilder(
                      valueListenable: ms,
                      builder: (context, now, child) {
                        final wander = _swing(now, (5 + i) * 1000.0);
                        return Opacity(
                          opacity: Curves.easeOut.transform(_part(now, 500 + i * 400.0, 1000)),
                          child: Transform.translate(offset: Offset(12 * wander, -14 * wander), child: child),
                        );
                      },
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                              BoxShadow(color: _firefly, spreadRadius: 3),
                              BoxShadow(
                                  color: oklchColor(0.9, 0.2, 110).withValues(alpha: 0.7),
                                  blurRadius: 20 + 40 * fly.glow,
                                  spreadRadius: (20 + 40 * fly.glow) / 2),
                            ]),
                            child: ClipOval(child: fly.photo(64)),
                          ),
                          const SizedBox(height: 8),
                          Text(fly.name,
                              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                          Text(fly.plays, style: TextStyle(color: _firefly, fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                Positioned(left: 0, right: 0, bottom: -10, height: 60, child: CustomPaint(painter: _GrassPainter())),
              ],
            ),
          ),
        ),
      );
}

class _SmallFirefliesPainter extends CustomPainter {
  final ValueListenable<double> ms;

  _SmallFirefliesPainter(this.ms) : super(repaint: ms);

  /// As the desktop app's: drawn from the same numbers in the same order
  static final _flies = () {
    final draw = seasonRandom(4);
    return [for (var i = 0; i < 30; i++) (x: draw() * 340, y: draw() * 430, blink: 1.5 + draw() * 1.5, wander: 4 + draw() * 4, start: draw())];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final now = ms.value;
    for (final fly in _flies) {
      final blink = (now / 1000 / fly.blink + fly.start) % 1;
      final light = 1 - 0.85 * Curves.easeInOut.transform(blink < 0.5 ? blink * 2 : 2 - blink * 2);
      final wander = _swing(now + fly.start * fly.wander * 1000, fly.wander * 1000);
      final at = Offset(fly.x + 2.5 + 12 * wander, fly.y + 2.5 - 14 * wander);
      canvas.drawCircle(at, 7, Paint()..color = _firefly.withValues(alpha: 0.25 * light));
      canvas.drawCircle(at, 2.5, Paint()..color = _firefly.withValues(alpha: light));
    }
  }

  @override
  bool shouldRepaint(_SmallFirefliesPainter old) => false;
}

class _GrassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final blade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = oklchColor(0.3, 0.06, 150);
    for (var k = 0; k < 60; k++) {
      final x = k * 6.0;
      canvas.drawPath(
          Path()
            ..moveTo(x, 60)
            ..quadraticBezierTo(x + 4, 30, x + (k % 3 != 0 ? 8 : -6), 15.0 + (x * 7) % 25),
          blade);
    }
  }

  @override
  bool shouldRepaint(_GrassPainter old) => false;
}

/// A fish facing left in a 40 by 24 box, drawn [size] wide at [at]
void _paintFish(Canvas canvas, Offset at, double size, Color color) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.scale(size / 40);
  final paint = Paint()..color = color;
  canvas.drawOval(Rect.fromCenter(center: const Offset(16, 12), width: 28, height: 18), paint);
  canvas.drawPath(
      Path()
        ..moveTo(28, 12)
        ..lineTo(40, 2)
        ..lineTo(40, 22)
        ..close(),
      paint);
  canvas.drawCircle(const Offset(9, 10), 2, Paint()..color = oklchColor(0.2, 0.02, 260));
  canvas.restore();
}

class _FishPainter extends CustomPainter {
  final Color color;

  _FishPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) => _paintFish(canvas, Offset.zero, size.width, color);

  @override
  bool shouldRepaint(_FishPainter old) => old.color != color;
}

/// The new artists as a school of fish swimming in, small ones and bubbles round them, the find golden
class SuSchool extends StatelessWidget {
  final int small;
  final List<({String name, bool gold})> fish;
  final String foot;

  const SuSchool({super.key, required this.small, required this.fish, required this.foot});

  @override
  Widget build(BuildContext context) {
    final colors = [suCoral, suTurq, oklchColor(0.8, 0.12, 330)];
    return SceneFit(
      width: 358,
      child: SizedBox(
        height: 500,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 40,
              child: ClipRect(child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _SeaLifePainter(ms, small)))),
            ),
            for (final (i, one) in fish.take(_fishSpots.length).indexed)
              Positioned(
                left: _fishSpots[i].$1,
                top: _fishSpots[i].$2,
                width: 110,
                child: ScenePlay(
                  delay: 300 + i * 250,
                  duration: 1400,
                  curve: const Cubic(0.3, 1.1, 0.5, 1),
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(400 * (1 - t), 0),
                      child: SceneLoop(
                        period: Duration(milliseconds: (4000 + (i % 3) * 1000) * 2),
                        builder: (context, loop) {
                          final drift = Curves.easeInOut.transform(loop < 0.5 ? loop * 2 : 2 - loop * 2);
                          return Transform.translate(
                            offset: Offset(-12 * drift, 8 * drift),
                            child: Column(
                              children: [
                                CustomPaint(size: const Size(60, 36), painter: _FishPainter(one.gold ? suSun : colors[i % 3])),
                                Text(one.name,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: one.gold ? suSun : Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          );
                        },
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
                child: Text(foot, textAlign: TextAlign.center, style: TextStyle(color: suSun, fontSize: 14, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }
}

class _SeaLifePainter extends CustomPainter {
  final ValueListenable<double> ms;
  final List<({double x, double y, int color, double seconds, double start})> fish;
  final List<({double x, double size, double seconds, double start})> bubbles;

  _SeaLifePainter(this.ms, int count)
      : fish = _fishOf(count),
        bubbles = _bubblesOf(count),
        super(repaint: ms);

  /// As the desktop app's: the small fish, then the bubbles, from the same numbers in the same order
  static List<({double x, double y, int color, double seconds, double start})> _fishOf(int count) {
    final draw = seasonRandom(7);
    return [for (var i = 0; i < count; i++) (x: draw() * 420 - 40, y: draw() * 440, color: (draw() * 3).floor(), seconds: 8 + draw() * 6, start: draw())];
  }

  static List<({double x, double size, double seconds, double start})> _bubblesOf(int count) {
    final draw = seasonRandom(7);
    for (var i = 0; i < count * 5; i++) {
      draw();
    }
    return [for (var i = 0; i < 20; i++) (x: draw() * 358, size: const [4.0, 6.0, 8.0][(draw() * 3).floor()], seconds: 5 + draw() * 4, start: draw())];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = ms.value / 1000;
    final colors = [suTurq, suSun, oklchColor(0.8, 0.08, 250)];
    for (final one in fish) {
      final along = (seconds / one.seconds + one.start) % 1;
      _paintFish(canvas, Offset(one.x - 480 * along, one.y), 18, colors[one.color].withValues(alpha: 0.55));
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: 0.6);
    for (final bubble in bubbles) {
      final along = (seconds / bubble.seconds + bubble.start) % 1;
      canvas.drawCircle(Offset(bubble.x + bubble.size / 2, size.height + 10 - bubble.size / 2 - 480 * along), bubble.size / 2, ring);
    }
  }

  @override
  bool shouldRepaint(_SeaLifePainter old) => old.fish.length != fish.length;
}

/// The hours as the tide, a column of water for each as high as its plays, lapping
class SuTide extends StatelessWidget {
  final List<int> hours;

  const SuTide({super.key, required this.hours});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: Column(
          children: [
            SizedBox(height: 260, child: SeasonClock(builder: (context, ms) => CustomPaint(size: const Size(358, 260), painter: _TidePainter(ms, hours)))),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [for (final hour in ['00', '06', '12', '18', '23']) Text(hour, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 11))],
            ),
          ],
        ),
      );
}

class _TidePainter extends CustomPainter {
  final ValueListenable<double> ms;
  final List<int> hours;

  _TidePainter(this.ms, this.hours) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final now = ms.value;
    final most = math.max(1, hours.reduce(math.max));
    final step = (size.width - 12) / 23;
    final water = [suTurq, oklchColor(0.5, 0.11, 220)];
    for (var h = 0; h < 24; h++) {
      final column = RRect.fromLTRBR(h * step, 0, h * step + 12, size.height, const Radius.circular(6));
      canvas.drawRRect(column, Paint()..color = Colors.white.withValues(alpha: 0.06));
      final rise = const Cubic(0.3, 1.2, 0.5, 1).transform(_part(now, 300 + h * 50.0, 1400));
      final lap = now < 1800 + h * 50 ? 0.0 : _swing(now - 1800 - h * 50, 2000 + (h % 4) * 300.0);
      final height = (6 + 240 * hours[h] / most) * rise * (1 - 0.05 * lap);
      if (height <= 0) continue;
      canvas.save();
      canvas.clipRRect(column);
      final rect = Rect.fromLTWH(h * step, size.height - height, 12, height);
      canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: water).createShader(rect));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_TidePainter old) => false;
}

/// The music age as a letter in a bottle sent from the year the songs were born, unrolling
class SuBottle extends StatelessWidget {
  final String dear;
  final String text;
  final int year;
  final List<({String label, String share, double value, bool top})> bars;

  const SuBottle({super.key, required this.dear, required this.text, required this.year, required this.bars});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.32, 0.06, 50);
    final hand = TextStyle(fontFamily: sceneHand, color: ink, fontWeight: FontWeight.w600, height: 1.15);
    final letter = Container(
      width: 320,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
      decoration: BoxDecoration(
        color: oklchColor(0.94, 0.04, 85),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 20))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),
          Text(dear, style: hand.copyWith(fontSize: 26)),
          const SizedBox(height: 6),
          Text(text, style: hand.copyWith(fontSize: 24)),
          const SizedBox(height: 12),
          for (final (i, bar) in bars.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(width: 56, child: Text(bar.label, style: TextStyle(color: ink, fontSize: 12))),
                  const SizedBox(width: 8),
                  ScenePlay(
                    delay: 1200 + i * 150,
                    duration: 800,
                    builder: (context, t) => Container(
                      width: (4 + bar.value * 110) * t,
                      height: 8,
                      decoration: BoxDecoration(
                          color: bar.top ? oklchColor(0.6, 0.15, 35) : oklchColor(0.65, 0.06, 60), borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(bar.share, style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Align(alignment: Alignment.centerRight, child: Text('$year', style: hand.copyWith(fontSize: 22))),
        ],
      ),
    );
    return SceneFit(
      width: 340,
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Center(
          child: ScenePlay(
            delay: 400,
            duration: 1200,
            curve: const Cubic(0.3, 1.1, 0.5, 1),
            builder: (context, t) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.rotate(
                angle: -2 * math.pi / 180,
                child: Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.diagonal3Values(1, math.max(0.001, t), 1),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      letter,
                      Positioned(
                        left: -10,
                        right: -10,
                        top: -12,
                        height: 24,
                        child: DecoratedBox(
                            decoration: BoxDecoration(color: oklchColor(0.88, 0.05, 80), borderRadius: BorderRadius.circular(12))),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The biggest genres as the tubs of an ice cream stand, each as big as its share, the first on the board
class SuStand extends StatelessWidget {
  final String board;
  final String genre;
  final String share;
  final List<({String name, String share, double size})> tubs;

  const SuStand({super.key, required this.board, required this.genre, required this.share, required this.tubs});

  @override
  Widget build(BuildContext context) {
    final hand = TextStyle(fontFamily: sceneHand, color: Colors.white, fontWeight: FontWeight.w600, height: 1.05);
    Widget tub(int i) {
      final width = 70 + 60 * tubs[i].size;
      return ScenePlay(
        delay: 600 + i * 200,
        duration: 600,
        curve: const Cubic(0.3, 1.5, 0.6, 1),
        builder: (context, t) => Transform.translate(
          offset: Offset(0, 30 * (1 - t)),
          child: Transform.scale(
            scale: math.max(0, t),
            child: Column(
              children: [
                Container(
                  width: width,
                  height: width * 0.5,
                  decoration: BoxDecoration(
                    color: oklchColor(0.92, 0.01, 90),
                    borderRadius: BorderRadius.all(Radius.elliptical(width / 2, width / 4)),
                    boxShadow: [BoxShadow(color: oklchColor(0.78, 0.02, 90), offset: const Offset(0, 6))],
                  ),
                  padding: const EdgeInsets.all(6),
                  child: CustomPaint(painter: _CreamPainter(_flavours[i % 4], _flavourLight[i % 4])),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                  child: Text('${tubs[i].name} ${tubs[i].share}',
                      style: TextStyle(color: oklchColor(0.3, 0.05, 40), fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SceneFit(
      width: 358,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 40, child: ClipPath(clipper: _AwningClipper(), child: CustomPaint(painter: _AwningPainter()))),
          SizedBox(
            height: 130,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 10,
                  top: 14,
                  child: SceneLoop(
                    period: const Duration(milliseconds: 5000),
                    builder: (context, loop) => Transform.rotate(
                      angle: (-3 + 8 * Curves.easeInOut.transform(loop < 0.5 ? loop * 2 : 2 - loop * 2)) * math.pi / 180,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: oklchColor(0.25, 0.02, 150),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(color: oklchColor(0.55, 0.08, 55), spreadRadius: 5),
                            const BoxShadow(color: Color(0x59000000), blurRadius: 18, offset: Offset(0, 10)),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(board, style: hand.copyWith(fontSize: 22)),
                            Text(genre, style: hand.copyWith(fontSize: 34, color: _flavours[0])),
                            Text(share, style: hand.copyWith(fontSize: 20)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 14,
                  top: 4,
                  width: 80,
                  height: 120,
                  child: ScenePlay(
                    delay: 1600,
                    duration: 1000,
                    curve: const Cubic(0.3, 1.4, 0.5, 1),
                    builder: (context, t) => Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(160 * (1 - t), 0),
                        child: Transform.rotate(
                          angle: 20 * (1 - t) * math.pi / 180,
                          child: Stack(
                            children: [
                              Positioned(left: 10, top: 48, width: 60, height: 72, child: ClipPath(clipper: _ConeClipper(), child: CustomPaint(painter: _WaferPainter()))),
                              Positioned(
                                left: 6,
                                top: 0,
                                width: 68,
                                height: 62,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: _scoopShape(68),
                                    gradient: RadialGradient(
                                      center: const Alignment(-0.3, -0.4),
                                      radius: 0.6,
                                      colors: [Color.lerp(_flavours[0], Colors.white, 0.5)!, _flavours[0]],
                                    ),
                                  ),
                                ),
                              ),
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
          Container(
            padding: const EdgeInsets.fromLTRB(12, 26, 12, 18),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16), bottom: Radius.circular(8)),
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [oklchColor(0.75, 0.06, 210).withValues(alpha: 0.35), oklchColor(0.6, 0.06, 210).withValues(alpha: 0.25)]),
              border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 3),
            ),
            child: Column(
              children: [
                for (var row = 0; row < tubs.length; row += 2)
                  Padding(
                    padding: EdgeInsets.only(top: row == 0 ? 0 : 18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: Center(child: tub(row))),
                        const SizedBox(width: 8),
                        Expanded(child: row + 1 < tubs.length ? Center(child: tub(row + 1)) : const SizedBox()),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            height: 46,
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.92, 0.03, 85), oklchColor(0.82, 0.04, 80)])),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (var i = 0; i < tubs.length; i++)
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, color: _flavours[i], boxShadow: [BoxShadow(color: oklchColor(0.95, 0.01, 90), spreadRadius: 3)]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CreamPainter extends CustomPainter {
  final Color color;
  final Color light;

  _CreamPainter(this.color, this.light);

  @override
  void paint(Canvas canvas, Size size) {
    final oval = Offset.zero & size;
    canvas.clipPath(Path()..addOval(oval));
    canvas.drawRect(oval, Paint()..color = color);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = light;
    final center = Offset(size.width * 0.4, size.height * 0.45);
    for (var r = 9.5; r < size.width; r += 11) {
      canvas.drawOval(Rect.fromCenter(center: center, width: r * 2, height: r * 2 * size.height / size.width), ring);
    }
  }

  @override
  bool shouldRepaint(_CreamPainter old) => old.color != color;
}

class _AwningClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0);
    for (var k = 20; k >= 0; k--) {
      path.lineTo(size.width * k / 20, size.height * (k.isOdd ? 1 : 0.7));
    }
    return path..close();
  }

  @override
  bool shouldReclip(_AwningClipper old) => false;
}

class _AwningPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    for (var x = 0.0; x < size.width; x += 60) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 30, size.height), Paint()..color = suCoral);
    }
  }

  @override
  bool shouldRepaint(_AwningPainter old) => false;
}

/// The close: a holiday postcard from the month flying in, its sunset on the front and the month on the back
class SuVacation extends StatelessWidget {
  final String from;
  final String love;
  final String artistsTitle;
  final String songsTitle;
  final List<EndRow> artists;
  final List<EndRow> songs;
  final String minutesCaption;
  final String minutes;
  final String genreCaption;
  final String genre;
  final String line;

  const SuVacation(
      {super.key,
      required this.from,
      required this.love,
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
    final ink = oklchColor(0.3, 0.05, 50);
    const shadow = [Shadow(color: Color(0x59000000), blurRadius: 8, offset: Offset(0, 2))];
    final small = TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2);
    List<Widget> rows(String title, List<EndRow> list) => [
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(title, style: small)),
          for (final (i, row) in list.indexed)
            GestureDetector(
              onTap: row.open,
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('${i + 1}. ${row.name} ${row.plays}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: 12.5)),
              ),
            ),
        ];
    final card = Container(
      width: 340,
      decoration: BoxDecoration(
        color: oklchColor(0.96, 0.025, 85),
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 44, offset: Offset(0, 22))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            child: SizedBox(
              height: 170,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [oklchColor(0.75, 0.12, 60), oklchColor(0.6, 0.12, 215)],
                            stops: const [0, 0.6]),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 125,
                    top: 40,
                    child: Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: suSun, boxShadow: [BoxShadow(color: suSun, blurRadius: 40)])),
                  ),
                  Positioned(left: 0, right: 0, top: 110, bottom: 0, child: _waves(oklchColor(0.5, 0.11, 220), 8, 6)),
                  Positioned(
                      left: 14,
                      top: 12,
                      child: Text(from, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, shadows: shadow))),
                  Positioned(
                    left: 16,
                    top: 48,
                    child: Text(love, style: const TextStyle(fontFamily: sceneHand, color: Colors.white, fontSize: 26, fontWeight: FontWeight.w600, shadows: shadow)),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(border: Border(right: BorderSide(color: oklchColor(0.75, 0.03, 60)))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [...rows(artistsTitle, artists), ...rows(songsTitle, songs)]),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 104,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        width: 72,
                        height: 86,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: suCoral, spreadRadius: 2)]),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(minutes, style: TextStyle(color: suCoral, fontSize: 20, fontWeight: FontWeight.w900, height: 1))),
                            Text(minutesCaption, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 9, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (genre.isNotEmpty) ...[
                        Text(genreCaption, textAlign: TextAlign.right, style: small),
                        Text(genre, textAlign: TextAlign.right, style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: Text(line, style: TextStyle(color: oklchColor(0.4, 0.04, 60), fontSize: 11))),
        ],
      ),
    );
    return SceneFit(
      width: 340,
      child: ScenePlay(
        delay: 200,
        duration: 1100,
        curve: const Cubic(0.3, 1.2, 0.5, 1),
        builder: (context, t) => Transform.translate(
          offset: Offset(0, -700 * (1 - t)),
          child: Transform.rotate(angle: (-2 + 27 * (1 - t)) * math.pi / 180, child: card),
        ),
      ),
    );
  }
}
