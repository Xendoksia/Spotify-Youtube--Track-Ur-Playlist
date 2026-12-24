/// The summary's New Year theme, as the desktop app's (api/wrapped_newyear.py, WrappedNewYear.tsx), the year's
/// summary on New Year's Day: a winter midnight in gold, berry red and pine with snow falling. A countdown opens it
/// and fireworks go up as it ends, the song of the year plays in a music box, the artist gets a greeting card, the
/// top songs wait behind an advent calendar's doors, the top artists light up on a string of lights, the new
/// artists fall as snowflakes, the hours burn in a fireplace, the music age comes as a postcard, the genres fill a
/// cookie jar and fireworks close the year. Each is drawn at one size and shrunk to the slide's width, so both apps
/// show one layout.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../data/mood.dart';
import 'wrapped_ends.dart' show EndRow;
import 'wrapped_scene.dart';

typedef Picture = Widget Function(double size);

// The rules the slides are drawn by, the same as the desktop app's

/// Each slide's sky and how many flakes fall on it, by the slide (as the desktop app's BACKDROPS): the night, the
/// pine forest or the berry red, the slides with snow of their own or a fire without it
const newYearBackdrops = {
  'intro': ('night', 40),
  'song': ('pine', 40),
  'artist': ('berry', 40),
  'tracks': ('night', 40),
  'artists': ('night', 40),
  'discoveries': ('night', 0),
  'rhythm': ('berry', 0),
  'identity': ('pine', 40),
  'genres': ('berry', 15),
  'closing': ('night', 0),
  'months': ('pine', 20),
};

/// How long the intro's other parts wait for its countdown, which runs down in three seconds
const countdownMs = 3400;

/// The most pins on the music box's cylinder, the snowflakes named and the small ones falling round them, and the
/// genres in the cookie jar
const musicboxPins = 60;
const snowNamed = 7;
const snowSmall = 100;
const cookieLayers = 4;

/// Numbers from 0 to 1, the same for the same seed (as the desktop app's seasonRandom)
double Function() seasonRandom(int seed) {
  var state = seed;
  double draw() => (state = (state * 48271) % 2147483647) / 2147483647;
  for (var i = 0; i < 3; i++) {
    draw();
  }
  return draw;
}

/// The flakes falling over a slide: where across, how big and bright, how far they drift and how long they take to
/// fall, the same as the desktop app's newYearSnow
List<({double x, double size, double o, double dx, double seconds, double start})> newYearSnow(int count, int seed) {
  final draw = seasonRandom(seed);
  return [
    for (var i = 0; i < count; i++)
      (
        x: draw(),
        size: const [2.0, 2.0, 3.0, 3.0, 4.0, 5.0][(draw() * 6).floor()],
        o: 0.35 + draw() * 0.55,
        dx: draw() * 80 - 40,
        seconds: 7 + draw() * 7,
        start: draw(),
      ),
  ];
}

/// Where a bulb hangs on the string of lights, by its place among [n], in the box 358 wide: the string sags in the
/// middle (as the desktop app's lightSpot)
(double, double) lightSpot(int i, int n) {
  final x = n > 1 ? 34 + i * 290 / (n - 1) : 179.0;
  return (x, 225 - 85 * math.pow((x - 179) / 145, 2).toDouble());
}

/// Where the music box's pins sit on its cylinder, 180 by 34, scattered the same way as the desktop app's
/// musicboxPinSpots
List<(double, double)> musicboxPinSpots(int count) {
  final draw = seasonRandom(46);
  return [for (var i = 0; i < count; i++) (8 + draw() * 164, 5 + draw() * 23)];
}

/// The comb's teeth under the cylinder, as the desktop app's: where each stands across the box's window
final combTeeth = [for (var k = 0; k < 22; k++) 20 + k * 8.2];

/// The fireworks going up when the countdown ends: where each bursts as shares of the screen, its color, when it is
/// launched (ms after the slide came) and how big it is (as the desktop app's NY_BURSTS)
const newYearBursts = [
  (0.5, 0.2, 0, 3000, 1.0), (0.2, 0.3, 1, 3200, 0.8), (0.8, 0.26, 2, 3350, 0.85), (0.34, 0.12, 3, 3700, 0.7),
  (0.68, 0.38, 4, 3900, 0.75), (0.12, 0.16, 0, 4300, 0.65), (0.88, 0.12, 1, 4500, 0.7), (0.5, 0.34, 2, 4900, 0.6),
];
const riseMs = 600.0;
const _sparks = 22;
const _sparkMs = 1500.0;

/// Where the named snowflakes settle in the box 358 wide, in the order the artists were met
const _flakeSpots = [(20.0, 51.0), (220.0, 34.0), (130.0, 128.0), (0.0, 213.0), (230.0, 204.0), (110.0, 289.0), (125.0, 392.0)];

/// The close's bursts going on and on behind the new year: where in the box 358 wide, their color and when they
/// start
const _finaleBursts = [(44.0, 50.0, 0, 0), (304.0, 30.0, 1, 600), (184.0, 0.0, 2, 1200), (314.0, 220.0, 3, 900), (24.0, 260.0, 4, 300)];

// Drawing

final nyGold = oklchColor(0.86, 0.13, 85);
final nyRed = oklchColor(0.58, 0.2, 25);
final _green = oklchColor(0.5, 0.12, 155);
final _colors = [nyGold, nyRed, oklchColor(0.75, 0.14, 200), _green, oklchColor(0.8, 0.14, 330)];
final _cream = oklchColor(0.97, 0.015, 85);
final _ink = oklchColor(0.3, 0.06, 25);
const _white70 = Color(0xB3FFFFFF);

/// From 0 to 1 over [length] ms from [delay] ms, [ms] after the start
double _part(double ms, double delay, double length) => ((ms - delay) / length).clamp(0.0, 1.0);

/// Milliseconds since it was first shown, for drawings that keep moving: their painters repaint on it without
/// anything being built again
class SeasonClock extends StatefulWidget {
  final Widget Function(BuildContext context, ValueListenable<double> ms) builder;

  const SeasonClock({super.key, required this.builder});

  @override
  State<SeasonClock> createState() => _SeasonClockState();
}

class _SeasonClockState extends State<SeasonClock> with SingleTickerProviderStateMixin {
  final _ms = ValueNotifier(0.0);
  late final Ticker _ticker = createTicker((elapsed) => _ms.value = elapsed.inMicroseconds / 1000)..start();

  @override
  void initState() {
    super.initState();
    _ticker;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _ms.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _ms);
}

/// The night, the pine forest and the berry red's colors: the glow at the top, where it is, and the sky top to bottom
({Color glow, Alignment at, List<Color> sky}) _skyOf(String look) => switch (look) {
      'pine' => (
          glow: oklchColor(0.42, 0.09, 160).withValues(alpha: 0.55),
          at: const Alignment(0, -0.8),
          sky: [oklchColor(0.24, 0.06, 165), oklchColor(0.13, 0.04, 200)],
        ),
      'berry' => (
          glow: oklchColor(0.5, 0.16, 20).withValues(alpha: 0.5),
          at: const Alignment(0, -1),
          sky: [oklchColor(0.27, 0.1, 15), oklchColor(0.14, 0.05, 350)],
        ),
      _ => (
          glow: oklchColor(0.36, 0.08, 255).withValues(alpha: 0.6),
          at: const Alignment(0, -1),
          sky: [oklchColor(0.22, 0.06, 255), oklchColor(0.12, 0.04, 265)],
        ),
    };

final _skies = {for (final look in ['night', 'pine', 'berry']) look: _skyOf(look)};

/// Paints a New Year's sky still, also for a story picture
void paintNewYearSky(Canvas canvas, Size size, String look) {
  final sky = _skies[look] ?? _skies['night']!;
  final rect = Offset.zero & size;
  canvas.drawRect(
      rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky.sky).createShader(rect));
  final center = sky.at.withinRect(rect);
  final radius = 0.6 * math.sqrt(math.pow(size.width / 2, 2) + math.pow(size.height - center.dy, 2));
  canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(colors: [sky.glow, sky.glow.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: center, radius: radius)));
}

class _SkyPainter extends CustomPainter {
  final String look;

  _SkyPainter(this.look);

  @override
  void paint(Canvas canvas, Size size) => paintNewYearSky(canvas, size, look);

  @override
  bool shouldRepaint(_SkyPainter old) => old.look != look;
}

final _snow = newYearSnow(40, 1);

class _SnowPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final int count;

  _SnowPainter(this.ms, this.count) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = ms.value / 1000;
    for (final flake in _snow.take(count)) {
      final along = (seconds / flake.seconds + flake.start) % 1;
      canvas.drawCircle(Offset(flake.x * size.width + flake.dx * along, -20 + along * (size.height + 60)), flake.size / 2,
          Paint()..color = Colors.white.withValues(alpha: flake.o));
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.count != count;
}

/// The New Year's sky behind every slide: the slide's own color fading in over the one before, and as much snow
/// falling as the slide has
class NewYearBackdrop extends StatefulWidget {
  final String look;
  final int snow;

  const NewYearBackdrop({super.key, required this.look, required this.snow});

  @override
  State<NewYearBackdrop> createState() => _NewYearBackdropState();
}

class _NewYearBackdropState extends State<NewYearBackdrop> {
  late String _below = widget.look;

  @override
  void didUpdateWidget(NewYearBackdrop old) {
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
          SeasonClock(builder: (context, ms) => CustomPaint(painter: _SnowPainter(ms, widget.snow))),
        ],
      );
}

/// A snowflake's six arms in a 100 square, scaled to [size]
void _paintFlake(Canvas canvas, Offset at, double size, Color color, {double width = 5}) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.scale(size / 100);
  for (var a = 0; a < 6; a++) {
    canvas.save();
    canvas.rotate(a * math.pi / 3);
    canvas.drawLine(Offset.zero, const Offset(0, -42), paint);
    canvas.drawLine(const Offset(0, -26), const Offset(-10, -36), paint);
    canvas.drawLine(const Offset(0, -26), const Offset(10, -36), paint);
    canvas.restore();
  }
  canvas.restore();
}

class _FlakePainter extends CustomPainter {
  final Color color;

  _FlakePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) => _paintFlake(canvas, size.center(Offset.zero), size.width, color);

  @override
  bool shouldRepaint(_FlakePainter old) => old.color != color;
}

/// The intro's fireworks over the whole screen, once: rockets go up from below and burst into sparks that fall as
/// they fade
class NewYearFireworks extends StatelessWidget {
  const NewYearFireworks({super.key});

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _FireworksPainter(ms))));
}

class _FireworksPainter extends CustomPainter {
  final ValueListenable<double> ms;

  _FireworksPainter(this.ms) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final now = ms.value;
    final reach = 0.3 * math.min(size.width, size.height);
    for (final (i, (x, y, color, launch, scale)) in newYearBursts.indexed) {
      final shade = _colors[color];
      final at = Offset(x * size.width, y * size.height);
      final rise = (now - launch) / riseMs;
      if (rise >= 0 && rise < 1) {
        // The rocket going up, its trail under it
        final eased = Curves.easeOut.transform(rise);
        final top = Offset(at.dx, at.dy + (size.height - at.dy) * (1 - eased));
        final trail = Rect.fromLTWH(top.dx - 1.5, top.dy, 3, 26);
        canvas.drawRRect(
            RRect.fromRectAndRadius(trail, const Radius.circular(2)),
            Paint()
              ..shader = LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [shade.withValues(alpha: rise > 0.85 ? (1 - rise) / 0.15 : 1), shade.withValues(alpha: 0)])
                  .createShader(trail));
      }
      final burst = now - launch - riseMs;
      if (burst < 0) continue;
      final flash = burst / 700;
      if (flash < 1) {
        final radius = 40 * (0.2 + 1.4 * flash);
        final light = flash < 0.15 ? flash / 0.15 * 0.9 : 0.9 * (1 - (flash - 0.15) / 0.85);
        canvas.drawCircle(
            at,
            radius,
            Paint()
              ..shader = RadialGradient(colors: [shade.withValues(alpha: light), shade.withValues(alpha: 0)], stops: const [0, 0.65])
                  .createShader(Rect.fromCircle(center: at, radius: radius)));
      }
      final spark = burst / _sparkMs;
      if (spark >= 1) continue;
      final out = Curves.easeOutCubic.transform(spark);
      final light = spark < 0.04 ? spark / 0.04 : spark < 0.7 ? 1 - 0.1 * (spark - 0.04) / 0.66 : 0.9 * (1 - (spark - 0.7) / 0.3);
      final drop = 0.07 * reach / 0.3 * spark * spark;
      for (var k = 0; k < _sparks; k++) {
        final angle = k / _sparks * 2 * math.pi + i;
        final far = reach * scale * (0.85 + 0.15 * ((k * 7) % 3));
        final p = at + Offset(math.cos(angle) * far * out, math.sin(angle) * far * out + drop);
        final r = 2.5 * (1 - 0.6 * spark);
        canvas.drawCircle(p, r * 2.4, Paint()..color = shade.withValues(alpha: light * 0.3));
        canvas.drawCircle(p, r, Paint()..color = shade.withValues(alpha: light));
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => false;
}

/// Comes in after [delay] ms, rising a little
Widget nyLater(int delay, Widget child) => ScenePlay(
      delay: delay,
      duration: 500,
      builder: (context, t) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child)),
    );

/// The intro's big number after a countdown from ten: the digits run down and go, sparks burst and the number comes
/// up counting
class NyCountdown extends StatelessWidget {
  final int value;
  final String Function(int) text;
  final TextStyle? style;

  const NyCountdown({super.key, required this.value, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    final digit = TextStyle(
        color: nyGold,
        fontSize: 132,
        fontWeight: FontWeight.w800,
        height: 150 / 132,
        shadows: [Shadow(color: oklchColor(0.85, 0.13, 85).withValues(alpha: 0.6), blurRadius: 30)]);
    return Center(
      child: SizedBox(
        width: 300,
        height: 150,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 30,
              top: 0,
              width: 240,
              height: 150,
              child: ScenePlay(
                delay: 3000,
                duration: 400,
                curve: Curves.easeIn,
                builder: (context, gone) => Opacity(
                  opacity: 1 - gone,
                  child: Transform.scale(
                    scale: 1 - 0.4 * gone,
                    child: ScenePlay(
                      delay: 0,
                      duration: 3000,
                      curve: Curves.linear,
                      builder: (context, t) =>
                          Center(child: Text('${10 - (t * 10).floor().clamp(0, 10)}', textAlign: TextAlign.center, style: digit)),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 150,
              top: 75,
              child: ScenePlay(
                delay: 3100,
                duration: 1200,
                curve: Curves.easeOut,
                builder: (context, t) => CustomPaint(painter: _RaysPainter(t)),
              ),
            ),
            Positioned(
              left: -60,
              right: -60,
              top: 40,
              child: ScenePlay(
                delay: 3200,
                duration: 600,
                curve: const Cubic(0.3, 1.5, 0.6, 1),
                builder: (context, t) => Opacity(
                  opacity: t.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 0.3 + 0.7 * t,
                    child: ScenePlay(
                      delay: 3200,
                      duration: 1100,
                      builder: (context, count) => FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(text((value * count).round()), textAlign: TextAlign.center, style: style),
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
}

class _RaysPainter extends CustomPainter {
  final double t;

  _RaysPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final light = t < 0.2 ? t / 0.2 : 1 - (t - 0.2) / 0.8;
    final colors = [Colors.white, nyGold, nyRed, oklchColor(0.75, 0.14, 200)];
    for (var i = 0; i < 16; i++) {
      canvas.save();
      canvas.rotate(i * 22.5 * math.pi / 180);
      canvas.translate(0, -10 - 50 * t);
      canvas.scale(1, 0.2 + 0.8 * t);
      final ray = const Rect.fromLTWH(-2, -70, 4, 70);
      canvas.drawRRect(
          RRect.fromRectAndRadius(ray, const Radius.circular(2)),
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [colors[i % 4].withValues(alpha: light), colors[i % 4].withValues(alpha: 0)])
                .createShader(ray));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.t != t;
}

/// The song of the year in a music box: the lid opens on its cover and the pinned cylinder turns, a pin for each play
class NyMusicBox extends StatelessWidget {
  final Picture cover;
  final int pins;
  final String label;

  const NyMusicBox({super.key, required this.cover, required this.pins, required this.label});

  @override
  Widget build(BuildContext context) {
    final wood = [oklchColor(0.42, 0.08, 40), oklchColor(0.32, 0.07, 35)];
    return SceneFit(
      width: 330,
      child: SizedBox(
        height: 326,
        child: SeasonClock(
          builder: (context, ms) => Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 15,
                top: 170,
                width: 300,
                height: 130,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4), bottom: Radius.circular(12)),
                    gradient: LinearGradient(
                        begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.38, 0.08, 40), oklchColor(0.26, 0.06, 35)]),
                    boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 22))],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 20,
                        top: 16,
                        width: 260,
                        height: 70,
                        child: Container(
                          decoration: BoxDecoration(
                            color: oklchColor(0.2, 0.05, 30),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: oklchColor(0.5, 0.08, 60), width: 2),
                          ),
                          child: Stack(
                            children: [
                              // The steel comb under the cylinder, its teeth reaching up to it, and the gear beside
                              // it (in the window's own 260 by 70, as the desktop app's)
                              Positioned(left: -2, top: -2, width: 260, height: 70, child: CustomPaint(painter: _CombPainter(ms))),
                              Positioned(
                                left: 16,
                                top: 2,
                                width: 180,
                                height: 34,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: CustomPaint(painter: _CylinderPainter(ms, pins)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 12,
                        child: Text(label,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: nyGold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 2.4)),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 15,
                top: 0,
                width: 300,
                height: 170,
                child: ScenePlay(
                  delay: 200,
                  duration: 1400,
                  curve: const Cubic(0.3, 1.2, 0.5, 1),
                  builder: (context, t) => Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 1 / 600)
                      ..rotateX((88 - 76 * t) * math.pi / 180),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(4)),
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: wood),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          sceneCover(cover, 276, 146, 4),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: nyGold, width: 3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // The winding key outside the box, turning on its stem
              Positioned(left: 314, top: 214, child: CustomPaint(size: const Size(34, 40), painter: _KeyPainter(ms))),
              for (var i = 0; i < 3; i++)
                Positioned(left: 150.0 + i * 30, top: 120, child: CustomPaint(size: const Size(20, 28), painter: _NotePainter(ms, 1200.0 + i * 700))),
            ],
          ),
        ),
      ),
    );
  }
}

class _CylinderPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final int pins;

  _CylinderPainter(this.ms, this.pins)
      : _spots = musicboxPinSpots(pins),
        super(repaint: ms);

  final List<(double, double)> _spots;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final brass = [oklchColor(0.62, 0.07, 80), oklchColor(0.85, 0.08, 88), oklchColor(0.55, 0.07, 75)];
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: brass, stops: const [0, 0.35, 1])
              .createShader(rect));
    // Turning once in six seconds, the pins coming round again on the right
    final shift = ms.value % 6000 / 6000 * 180;
    final paint = Paint()..color = nyGold;
    for (final (x, y) in _spots) {
      canvas.drawCircle(Offset((x - shift) % 180 + 1.5, y + 1.5), 1.5, paint);
    }
    // The caps at its ends
    final cap = Paint()..color = oklchColor(0.42, 0.05, 70);
    canvas.drawRect(Rect.fromLTWH(0, 0, 7, size.height), cap);
    canvas.drawRect(Rect.fromLTWH(size.width - 7, 0, 7, size.height), cap);
  }

  @override
  bool shouldRepaint(_CylinderPainter old) => old.pins != pins;
}

class _CombPainter extends CustomPainter {
  final ValueListenable<double> ms;

  _CombPainter(this.ms) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final tooth = Paint()..color = oklchColor(0.82, 0.01, 250);
    for (final x in combTeeth) {
      canvas.drawRRect(RRect.fromLTRBR(x, 38, x + 4, 56, const Radius.circular(1)), tooth);
    }
    canvas.drawRRect(RRect.fromLTRBR(14, 54, 206, 64, const Radius.circular(2)), Paint()..color = oklchColor(0.6, 0.015, 250));
    // The gear, turning once in six seconds
    canvas.save();
    canvas.translate(229, 21);
    canvas.rotate(-ms.value % 6000 / 6000 * 2 * math.pi);
    final brass = Paint()..color = oklchColor(0.72, 0.09, 80);
    for (var k = 0; k < 10; k++) {
      canvas.save();
      canvas.rotate(k * 36 * math.pi / 180);
      canvas.drawRect(const Rect.fromLTWH(-2.5, -16, 5, 6), brass);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 11, brass);
    canvas.drawCircle(Offset.zero, 3, Paint()..color = oklchColor(0.2, 0.05, 30));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CombPainter old) => false;
}

class _KeyPainter extends CustomPainter {
  final ValueListenable<double> ms;

  _KeyPainter(this.ms) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    // Turning on its stem, as the desktop app's: flat at the start of each turn, edge on halfway
    final t = Curves.easeInOut.transform(ms.value % 2400 / 2400 < 0.5 ? ms.value % 2400 / 1200 : 2 - ms.value % 2400 / 1200);
    final paint = Paint()..color = oklchColor(0.78, 0.1, 85);
    canvas.save();
    canvas.translate(0, 20);
    canvas.scale(1 - 0.65 * t, 1 - 2 * t);
    canvas.translate(0, -20);
    canvas.drawRect(const Rect.fromLTWH(0, 17, 12, 6), paint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(22, 10), width: 16, height: 18), paint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(22, 30), width: 16, height: 18), paint);
    canvas.drawRRect(RRect.fromLTRBR(10, 15, 24, 25, const Radius.circular(3)), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_KeyPainter old) => false;
}

final _note = Path()
  ..moveTo(8, 4)
  ..lineTo(18, 1)
  ..lineTo(18, 20)
  ..arcToPoint(const Offset(16, 16.6), radius: const Radius.circular(4), largeArc: true)
  ..lineTo(16, 7)
  ..lineTo(10, 9)
  ..lineTo(10, 23)
  ..arcToPoint(const Offset(8, 19.6), radius: const Radius.circular(4), largeArc: true)
  ..close();

class _NotePainter extends CustomPainter {
  final ValueListenable<double> ms;
  final double delay;

  _NotePainter(this.ms, this.delay) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final since = ms.value - delay;
    if (since < 0) return;
    final t = Curves.easeOut.transform(since % 3000 / 3000);
    final light = t < 0.2 ? t / 0.2 : 1 - (t - 0.2) / 0.8;
    canvas.save();
    canvas.translate(30 * t, -140 * t);
    canvas.rotate(20 * t * math.pi / 180);
    canvas.drawPath(_note, Paint()..color = nyGold.withValues(alpha: light));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NotePainter old) => false;
}

/// The artist of the year on a greeting card whose cover opens on a photo and a few handwritten lines
class NyGreeting extends StatelessWidget {
  final Picture photo;
  final String dear;
  final String body;
  final String foot;

  const NyGreeting({super.key, required this.photo, required this.dear, required this.body, required this.foot});

  @override
  Widget build(BuildContext context) {
    const shadow = [BoxShadow(color: Color(0x80000000), blurRadius: 44, offset: Offset(0, 22))];
    return SceneFit(
      width: 320,
      child: SizedBox(
        height: 420,
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
                decoration: BoxDecoration(color: _cream, borderRadius: BorderRadius.circular(10), boxShadow: shadow),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: nyGold),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(shape: BoxShape.circle, color: nyRed),
                        child: ClipOval(child: SizedBox.square(dimension: 164, child: photo(164))),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(dear, textAlign: TextAlign.center, style: TextStyle(fontFamily: sceneHand, fontSize: 30, height: 1, color: _ink, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text(body,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: sceneHand, fontSize: 22, height: 1.15, color: _ink, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Text(foot,
                        textAlign: TextAlign.center, style: TextStyle(color: nyRed, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2.2)),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: ScenePlay(
                delay: 500,
                duration: 1600,
                curve: const Cubic(0.6, 0, 0.3, 1),
                builder: (context, t) {
                  final angle = 170 * t;
                  // Its back is not drawn once it has turned past the edge
                  if (angle > 90) return const SizedBox.shrink();
                  return Transform(
                    alignment: Alignment.centerLeft,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 1 / 1200)
                      ..rotateY(angle * math.pi / 180),
                    child: Container(
                      decoration: BoxDecoration(color: nyRed, borderRadius: BorderRadius.circular(10), boxShadow: shadow),
                      child: Center(child: CustomPaint(size: const Size(120, 120), painter: _FlakePainter(nyGold))),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The top songs behind an advent calendar's doors, the first one the big door, opening from the last to the first
class NyAdvent extends StatelessWidget {
  final List<({int n, String title, String plays, Picture cover})> rows;

  const NyAdvent({super.key, required this.rows});

  Widget _door(int i, double width, double height) {
    final row = rows[i];
    final big = i == 0;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ColoredBox(
                color: oklchColor(0.2, 0.04, 260),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(opacity: 0.9, child: sceneCover(row.cover, width, height, 0)),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
                        decoration: const BoxDecoration(
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)])),
                        // A long name is cut short, its plays always shown
                        child: DefaultTextStyle(
                          style: TextStyle(color: Colors.white, fontSize: big ? 16 : 13, fontWeight: FontWeight.w700),
                          child: Row(
                            children: [
                              Flexible(child: Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                              const SizedBox(width: 6),
                              Text(row.plays, style: TextStyle(color: nyGold)),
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
          Positioned.fill(
            child: ScenePlay(
              delay: 400 + (rows.length - 1 - i) * 450,
              duration: 1000,
              curve: const Cubic(0.6, 0, 0.3, 1),
              builder: (context, t) => Opacity(
                opacity: t < 0.7 ? 1 : (1 - (t - 0.7) / 0.3).clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.centerLeft,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 1 / 800)
                    ..rotateY(110 * t * math.pi / 180),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [nyRed, oklchColor(0.45, 0.18, 25)]),
                      border: Border.all(color: nyGold, width: 3),
                    ),
                    child: Text('${row.n}', style: TextStyle(color: nyGold, fontSize: big ? 54 : 40, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: Column(
          children: [
            _door(0, 358, 180),
            for (var i = 1; i < rows.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    _door(i, 174, 150),
                    const SizedBox(width: 10),
                    if (i + 1 < rows.length) _door(i + 1, 174, 150) else const SizedBox(width: 174),
                  ],
                ),
              ),
          ],
        ),
      );
}

/// The top artists as bulbs on a string of lights, lighting up one after another, each glowing as much as its plays
class NyLights extends StatelessWidget {
  final List<({String name, String plays, Picture photo, double glow})> bulbs;

  const NyLights({super.key, required this.bulbs});

  @override
  Widget build(BuildContext context) {
    final n = bulbs.length;
    const glass = BorderRadius.only(
      topLeft: Radius.elliptical(32, 32),
      topRight: Radius.elliptical(32, 32),
      bottomLeft: Radius.elliptical(29.4, 48),
      bottomRight: Radius.elliptical(29.4, 48),
    );
    return SceneFit(
      width: 358,
      child: SizedBox(
        height: 370,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _WirePainter(n))),
            for (final (i, bulb) in bulbs.indexed)
              Positioned(
                // Wider than its bulb, so a long name keeps its words whole
                left: lightSpot(i, n).$1 - 42,
                top: lightSpot(i, n).$2,
                width: 84,
                child: ScenePlay(
                  delay: 600 + i * 300,
                  duration: 500,
                  curve: Curves.linear,
                  builder: (context, t) {
                    final light = t < 0.6 ? 0.15 + 0.85 * t / 0.6 : 1.0;
                    final bright = t < 0.6 ? 0.3 + 1.3 * t / 0.6 : 1.6 - 0.6 * (t - 0.6) / 0.4;
                    final color = _colors[i % _colors.length];
                    final glow = 10 + 30 * bulb.glow;
                    return Opacity(
                      opacity: light,
                      child: ColorFiltered(
                        colorFilter: ColorFilter.matrix([
                          bright, 0, 0, 0, 0, //
                          0, bright, 0, 0, 0,
                          0, 0, bright, 0, 0,
                          0, 0, 0, 1, 0,
                        ]),
                        child: Column(
                          children: [
                            Container(
                              width: 18,
                              height: 14,
                              decoration: BoxDecoration(
                                  color: oklchColor(0.35, 0.02, 260), borderRadius: const BorderRadius.vertical(top: Radius.circular(3))),
                            ),
                            Container(
                              width: 64,
                              height: 80,
                              decoration: BoxDecoration(
                                borderRadius: glass,
                                boxShadow: [
                                  BoxShadow(color: color, blurRadius: glow, spreadRadius: glow / 4),
                                  BoxShadow(color: color, spreadRadius: 3),
                                ],
                              ),
                              child: ClipRRect(borderRadius: glass, child: sceneCover(bulb.photo, 64, 80, 0)),
                            ),
                            const SizedBox(height: 8),
                            Text(bulb.name,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, height: 1.1)),
                            Text(bulb.plays, style: TextStyle(color: color, fontSize: 11)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WirePainter extends CustomPainter {
  final int n;

  _WirePainter(this.n);

  @override
  void paint(Canvas canvas, Size size) {
    final points = [(-16.0, 110.0), for (var i = 0; i < n; i++) lightSpot(i, n), (374.0, 110.0)];
    final path = Path()..moveTo(points.first.$1, points.first.$2);
    for (var i = 1; i < points.length; i++) {
      final (px, py) = points[i - 1];
      final (x, y) = points[i];
      path.quadraticBezierTo((px + x) / 2, math.max(py, y) + 45, x, y);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = oklchColor(0.3, 0.02, 260));
  }

  @override
  bool shouldRepaint(_WirePainter old) => old.n != n;
}

/// The new artists as snowflakes, the ones played most named and settling in the order they were met, the one
/// behind the period's find golden, and a small flake falling for each of the others
class NySnowflakes extends StatelessWidget {
  final int small;
  final List<({String name, bool gold})> flakes;
  final String foot;

  const NySnowflakes({super.key, required this.small, required this.flakes, required this.foot});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 358,
        child: SizedBox(
          height: 500,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Over the box down to its foot, not over the title above it or the find under it
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 460,
                child: ClipRect(child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _SmallFlakesPainter(ms, small)))),
              ),
              for (final (i, flake) in flakes.take(_flakeSpots.length).indexed)
                Positioned(
                  left: _flakeSpots[i].$1,
                  top: _flakeSpots[i].$2,
                  width: 120,
                  child: ScenePlay(
                    delay: 400 + i * 300,
                    duration: 1400,
                    curve: const Cubic(0.3, 1.2, 0.5, 1),
                    builder: (context, t) => Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -500 * (1 - t)),
                        child: Transform.rotate(
                          angle: -math.pi / 2 * (1 - t),
                          child: Column(
                            children: [
                              SceneLoop(
                                period: const Duration(seconds: 12),
                                builder: (context, turn) => Transform.rotate(
                                  angle: turn * 2 * math.pi,
                                  child: CustomPaint(size: const Size(44, 44), painter: _FlakePainter(flake.gold ? nyGold : Colors.white)),
                                ),
                              ),
                              Text(flake.name,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: flake.gold ? nyGold : Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                            ],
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
                  child: Text(foot, textAlign: TextAlign.center, style: TextStyle(color: nyGold, fontSize: 14, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
        ),
      );
}

class _SmallFlakesPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final List<({double x, double size, double o, double dx, double seconds, double start})> flakes;

  _SmallFlakesPainter(this.ms, int count)
      : flakes = newYearSnow(count, 113),
        super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = ms.value / 1000;
    for (final flake in flakes) {
      final width = 8 + 2 * flake.size;
      final along = (seconds / (flake.seconds - 1) + flake.start) % 1;
      _paintFlake(canvas, Offset(flake.x * 340 + width / 2, -20 + along * 480 + width / 2), width,
          Colors.white.withValues(alpha: math.min(0.9, flake.o + 0.05)),
          width: 6);
    }
  }

  @override
  bool shouldRepaint(_SmallFlakesPainter old) => old.flakes.length != flakes.length;
}

/// The hours as the flames of a fire, each as tall as its plays, flickering in a brick fireplace
class NyFireplace extends StatelessWidget {
  final List<int> hours;

  const NyFireplace({super.key, required this.hours});

  @override
  Widget build(BuildContext context) => SceneFit(
        width: 340,
        child: Column(
          children: [
            const SizedBox(height: 18),
            SizedBox(
              height: 330,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.circular(10)),
                          boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 20))]),
                      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: CustomPaint(painter: _BricksPainter())),
                    ),
                  ),
                  Positioned(
                    left: -12,
                    right: -12,
                    top: -14,
                    height: 22,
                    child: DecoratedBox(
                        decoration: BoxDecoration(color: oklchColor(0.32, 0.05, 50), borderRadius: BorderRadius.circular(4))),
                  ),
                  Positioned(
                    left: 28,
                    right: 28,
                    top: 60,
                    bottom: 0,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(120)),
                      child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _FirePainter(ms, hours))),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: 260,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [for (final hour in ['00', '06', '12', '18', '23']) Text(hour, style: const TextStyle(color: _white70, fontSize: 11))],
              ),
            ),
          ],
        ),
      );
}

class _BricksPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = oklchColor(0.38, 0.1, 30));
    final mortar = Paint()..color = oklchColor(0.28, 0.06, 30);
    // From the bottom up, as the desktop app's stripes: a row of bricks 26 high, then 3 of mortar
    for (var y = size.height - 26; y > -3; y -= 29) {
      canvas.drawRect(Rect.fromLTWH(0, y - 3, size.width, 3), mortar);
    }
  }

  @override
  bool shouldRepaint(_BricksPainter old) => false;
}

class _FirePainter extends CustomPainter {
  final ValueListenable<double> ms;
  final List<int> hours;

  _FirePainter(this.ms, this.hours) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = oklchColor(0.12, 0.02, 30));
    final now = ms.value;
    final most = math.max(1, hours.reduce(math.max));
    // 24 flames across the grate, 10 wide, the first at its left and the last at its right
    final left = 12.0, right = size.width - 12, bottom = size.height - 26;
    final step = (right - left - 10) / 23;
    final top = oklchColor(0.95, 0.12, 95), low = oklchColor(0.55, 0.2, 30);
    final hot = oklchColor(0.75, 0.18, 60), warm = oklchColor(0.65, 0.2, 40);
    for (var h = 0; h < 24; h++) {
      final height = math.max(6.0, 160 * hours[h] / most);
      final kindle = Curves.easeOut.transform(_part(now, h * 60.0, 800));
      if (kindle <= 0) continue;
      final period = 700.0 + (h % 5) * 150;
      final turn = ((now - h * 50) / period).clamp(0.0, double.infinity);
      // Up and back, as an alternating animation
      final swing = Curves.easeInOut.transform(turn.floor().isEven ? turn % 1 : 1 - turn % 1);
      final scale = (0.88 + 0.18 * swing) * kindle;
      final skew = (-3 + 6 * swing) * math.pi / 180;
      final x = left + h * step;
      canvas.save();
      canvas.translate(x + 5, bottom);
      canvas.scale(1, scale);
      canvas.skew(-math.tan(skew), 0);
      final flame = Rect.fromLTWH(-5, -height, 10, height);
      canvas.drawRRect(
          RRect.fromRectAndCorners(flame,
              topLeft: Radius.elliptical(5, height * 0.7),
              topRight: Radius.elliptical(5, height * 0.7),
              bottomLeft: Radius.elliptical(3, height * 0.3),
              bottomRight: Radius.elliptical(3, height * 0.3)),
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [top, hours[h] > most * 0.4 ? hot : warm, low].map((c) => c.withValues(alpha: kindle)).toList())
                .createShader(flame));
      canvas.restore();
    }
    // The log under the flames and the fire's glow over all
    canvas.drawRRect(RRect.fromLTRBR(20, size.height - 28, size.width - 20, size.height - 8, const Radius.circular(10)),
        Paint()..color = oklchColor(0.35, 0.06, 50));
    final glow = Offset(size.width * 0.7, size.height);
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(colors: [oklchColor(0.75, 0.18, 60).withValues(alpha: 0.35), oklchColor(0.75, 0.18, 60).withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: glow, radius: size.height * 0.75)));
    // The dark round the edges of the opening
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: const [Color(0x00000000), Color(0x00000000), Color(0x99000000)],
            stops: const [0, 0.7, 1],
          ).createShader(Rect.fromCenter(center: rect.center, width: size.width * 1.2, height: size.height * 1.3)));
  }

  @override
  bool shouldRepaint(_FirePainter old) => old.hours != hours;
}

/// The music age as a postcard from the year the songs were born, flying in, the decades' shares written on it and
/// the age stamped on in its postmark
class NyPostcard extends StatelessWidget {
  final String hello;
  final List<({String label, String share, double value, bool top})> bars;
  final int year;
  final String stamp;
  final String ageLabel;
  final int age;

  const NyPostcard(
      {super.key, required this.hello, required this.bars, required this.year, required this.stamp, required this.ageLabel, required this.age});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.3, 0.05, 40);
    final card = Container(
      width: 340,
      // As high as its lines need, 240 at least
      constraints: const BoxConstraints(minHeight: 240),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: oklchColor(0.95, 0.025, 85),
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 20))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(border: Border(right: BorderSide(color: oklchColor(0.75, 0.03, 60)))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hello, style: TextStyle(fontFamily: sceneHand, fontSize: 22, height: 1.1, color: ink, fontWeight: FontWeight.w600)),
                  for (final (i, bar) in bars.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          SizedBox(width: 56, child: Text(bar.label, style: TextStyle(color: ink, fontSize: 12))),
                          const SizedBox(width: 8),
                          ScenePlay(
                            delay: 800 + i * 150,
                            duration: 800,
                            builder: (context, t) => Container(
                              width: (4 + bar.value * 60) * t,
                              height: 10,
                              decoration: BoxDecoration(
                                  color: bar.top ? nyRed : oklchColor(0.6, 0.05, 40), borderRadius: BorderRadius.circular(5)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(bar.share, style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 80,
                  height: 96,
                  padding: const EdgeInsets.all(4),
                  // The red edge outside it, as the desktop app's
                  decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: nyRed, spreadRadius: 2)]),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('$year', style: TextStyle(color: nyRed, fontSize: 28, fontWeight: FontWeight.w900, height: 1))),
                      Text(stamp,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: ink, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.9)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ScenePlay(
                  delay: 1400,
                  duration: 400,
                  curve: const Cubic(0.3, 1.6, 0.6, 1),
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.scale(scale: 2.4 - 1.4 * t, child: CustomPaint(size: const Size(120, 70), painter: _PostmarkPainter(ageLabel, age))),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return SceneFit(
      width: 360,
      child: Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Center(
          child: ScenePlay(
            delay: 200,
            duration: 1000,
            curve: const Cubic(0.3, 1.2, 0.5, 1),
            builder: (context, t) => Transform.translate(
              offset: Offset(0, -600 * (1 - t)),
              child: Transform.rotate(angle: (-3 + 23 * (1 - t)) * math.pi / 180, child: card),
            ),
          ),
        ),
      ),
    );
  }
}

class _PostmarkPainter extends CustomPainter {
  final String label;
  final int age;

  _PostmarkPainter(this.label, this.age);

  @override
  void paint(Canvas canvas, Size size) {
    final ink = oklchColor(0.45, 0.1, 260);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = ink.withValues(alpha: 0.65);
    canvas.drawCircle(const Offset(45, 35), 30, line);
    for (final y in [20.0, 35.0, 50.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(80, y)
            ..relativeQuadraticBezierTo(10, -6, 20, 0)
            ..relativeQuadraticBezierTo(10, 6, 20, 0),
          line);
    }
    void text(String value, double y, double size, FontWeight weight) {
      final painter = TextPainter(
          text: TextSpan(text: value, style: TextStyle(color: ink.withValues(alpha: 0.8), fontSize: size, fontWeight: weight)),
          textDirection: TextDirection.ltr)
        ..layout();
      painter.paint(canvas, Offset(45 - painter.width / 2, y - painter.height * 0.78));
    }

    text(label, 32, 9, FontWeight.w800);
    text('$age', 48, 18, FontWeight.w900);
  }

  @override
  bool shouldRepaint(_PostmarkPainter old) => old.age != age || old.label != label;
}

/// The cookies' shapes in a 40 square, one for each genre (as the desktop app's): a star, a little man, a tree and a
/// round one
final _cookieShapes = [
  Path()
    ..moveTo(20, 0)
    ..lineTo(26, 14)
    ..lineTo(40, 14)
    ..lineTo(29, 23)
    ..lineTo(33, 38)
    ..lineTo(20, 29)
    ..lineTo(7, 38)
    ..lineTo(11, 23)
    ..lineTo(0, 14)
    ..lineTo(14, 14)
    ..close(),
  Path()
    ..addOval(Rect.fromCircle(center: const Offset(20, 11), radius: 9))
    ..addRect(const Rect.fromLTWH(8, 22, 24, 16)),
  Path()
    ..moveTo(20, 0)
    ..lineTo(36, 38)
    ..lineTo(4, 38)
    ..close(),
  Path()
    ..moveTo(20, 0)
    ..cubicTo(34, 0, 40, 14, 40, 22)
    ..cubicTo(40, 32, 30, 40, 20, 40)
    ..cubicTo(10, 40, 0, 32, 0, 22)
    ..cubicTo(0, 14, 6, 0, 20, 0)
    ..close(),
];
/// How many rows of cookies each genre's layer has, as its share of eight, one at least and eight in all at most (as
/// the desktop app's cookieRows): full rows, so none is cut at the top
List<int> cookieRows(List<double> values) {
  final rows = [for (final value in values) math.max(1, (value * 7).round())];
  while (rows.fold<int>(0, (a, b) => a + b) > 8) {
    rows[rows.indexOf(rows.reduce(math.max))]--;
  }
  return rows;
}

final _cookieColors = [oklchColor(0.72, 0.11, 70), oklchColor(0.62, 0.12, 45), oklchColor(0.78, 0.08, 85), oklchColor(0.55, 0.1, 40)];

class _CookiePainter extends CustomPainter {
  final int shape;

  /// How many cookies in the layer, packed from its bottom row up, seven to a row; 1 for the legend's one
  final int count;

  _CookiePainter(this.shape, this.count);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _cookieColors[shape];
    if (count == 1) {
      canvas.scale(size.width / 40);
      canvas.drawPath(_cookieShapes[shape], paint);
      return;
    }
    canvas.clipRect(Offset.zero & size);
    for (var k = 0; k < count; k++) {
      final row = k ~/ 7, column = k % 7;
      canvas.save();
      canvas.translate(column * 28 + 13, size.height - row * 28 - 13);
      canvas.rotate(((k * 37) % 60 - 30) * math.pi / 180);
      canvas.scale(26 / 40);
      canvas.translate(-20, -20);
      canvas.drawPath(_cookieShapes[shape], paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CookiePainter old) => old.count != count || old.shape != shape;
}

/// The biggest genres as layers of cookies in a jar, each as thick as its share, falling in from the bottom one up
class NyCookies extends StatelessWidget {
  final List<({String name, String share, double value})> layers;

  const NyCookies({super.key, required this.layers});

  @override
  Widget build(BuildContext context) {
    final rows = cookieRows([for (final layer in layers) layer.value]);
    return SceneFit(
        width: 280,
        child: Column(
          children: [
            SizedBox(
              width: 230,
              height: 300,
              child: Stack(
                children: [
                  Positioned(
                    left: 40,
                    top: 0,
                    width: 150,
                    height: 30,
                    child: DecoratedBox(decoration: BoxDecoration(color: oklchColor(0.55, 0.15, 25), borderRadius: BorderRadius.circular(8))),
                  ),
                  Positioned(
                    left: 0,
                    top: 26,
                    width: 230,
                    height: 274,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(30), bottom: Radius.circular(40)),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 3),
                      ),
                      child: ClipRect(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            for (var i = layers.length - 1; i >= 0; i--)
                              ScenePlay(
                                delay: 300 + i * 350,
                                duration: 600,
                                builder: (context, t) => Opacity(
                                  opacity: t,
                                  child: Transform.translate(
                                    offset: Offset(0, -300 * (1 - t)),
                                    // Seven to a row, 26 high and 2 apart
                                    child: SizedBox(
                                      width: double.infinity,
                                      height: rows[i] * 28.0,
                                      child: CustomPaint(painter: _CookiePainter(i, rows[i] * 7)),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: 260,
              child: Column(
                children: [
                  for (final (i, layer) in layers.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          CustomPaint(size: const Size(18, 18), painter: _CookiePainter(i, 1)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(layer.name,
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13))),
                          Text(layer.share, style: TextStyle(color: nyGold, fontSize: 13, fontWeight: FontWeight.w700)),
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

/// The close: the new year's number in fireworks, the year's top artists and songs, its minutes and its genre
class NyFinale extends StatelessWidget {
  final String year;
  final String text;
  final String artistsTitle;
  final String songsTitle;
  final List<EndRow> artists;
  final List<EndRow> songs;
  final String minutesCaption;
  final String minutes;
  final String genreCaption;
  final String genre;
  final String line;

  const NyFinale(
      {super.key,
      required this.year,
      required this.text,
      required this.artistsTitle,
      required this.songsTitle,
      required this.artists,
      required this.songs,
      required this.minutesCaption,
      required this.minutes,
      required this.genreCaption,
      required this.genre,
      required this.line});

  Widget _column(String title, List<EndRow> rows) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: nyGold, fontSize: 11, fontWeight: FontWeight.w700)),
            for (final (i, row) in rows.indexed)
              GestureDetector(
                onTap: row.open,
                child: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Row(
                    children: [
                      SizedBox(width: 16, child: Text('${i + 1}', style: TextStyle(color: nyGold, fontSize: 14, fontWeight: FontWeight.w700))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14))),
                      const SizedBox(width: 8),
                      Text(row.plays, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final faint = TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 11);
    final digits = TextStyle(
        color: nyGold, fontSize: 96, fontWeight: FontWeight.w900, height: 1, shadows: [Shadow(color: nyGold.withValues(alpha: 0.6), blurRadius: 30)]);
    return SceneFit(
      width: 358,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _FinaleBurstsPainter(ms)))),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (i, digit) in year.split('').indexed)
                    ScenePlay(
                      delay: 500 + i * 250,
                      duration: 600,
                      curve: const Cubic(0.3, 1.6, 0.6, 1),
                      builder: (context, t) => Opacity(
                        opacity: t.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: math.max(0, t),
                          child: Transform.translate(offset: Offset(0, 40 * (1 - t)), child: Text(digit, style: digits)),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [_column(artistsTitle, artists), const SizedBox(width: 14), _column(songsTitle, songs)],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(minutesCaption, style: faint),
                      Text(minutes, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  if (genre.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(genreCaption, style: faint),
                        Text(genre, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(line, textAlign: TextAlign.center, style: const TextStyle(color: _white70, fontSize: 13)),
            ],
          ),
        ],
      ),
    );
  }
}

class _FinaleBurstsPainter extends CustomPainter {
  final ValueListenable<double> ms;

  _FinaleBurstsPainter(this.ms) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final now = ms.value;
    for (final (x, y, color, delay) in _finaleBursts) {
      final shade = _colors[color];
      for (var k = 0; k < 15; k++) {
        final since = now - delay - (k % 3) * 50;
        if (since < 0) continue;
        final t = Curves.easeOut.transform(since % 1600 / 1600);
        final light = t < 0.15 ? t / 0.15 : t < 0.6 ? 1 - (t - 0.15) / 0.45 : 0.0;
        if (light <= 0) continue;
        final out = math.min(1.0, t / 0.6);
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(k * 24 * math.pi / 180);
        canvas.translate(0, 46 * out);
        canvas.scale(1, 0.1 + 0.9 * out);
        const ray = Rect.fromLTWH(-1.5, 0, 3, 40);
        canvas.drawRRect(
            RRect.fromRectAndRadius(ray, const Radius.circular(2)),
            Paint()
              ..shader = LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [shade.withValues(alpha: light), shade.withValues(alpha: 0)])
                  .createShader(ray));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_FinaleBurstsPainter old) => false;
}
