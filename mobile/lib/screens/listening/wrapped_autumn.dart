/// The summary's autumn theme, as the desktop app's (api/wrapped_autumn.py, WrappedAutumn.tsx), September's summary
/// on the first of October: amber afternoons, rainy windows and forest dusk in maple red, gold and olive, leaves
/// falling. A maple leaf drifts down on the month's minutes, the song of the month is a drop on a leaf dripping into
/// a puddle, the artist is a maple tree turning red, the top songs are pumpkins in a field, the top artists are books
/// on a library shelf, the new artists are acorns a squirrel gathers, the hours run down a rainy window with the
/// sound of the rain, the music age is a library card, the genres are the stripes of a knitted scarf and a sealed
/// letter closes the month. Each is drawn at one size and shrunk to the slide's width, so both apps show one layout.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/mood.dart';
import 'wrapped_ends.dart' show EndRow;
import 'wrapped_newyear.dart' show SeasonClock, seasonRandom;
import 'wrapped_scene.dart';

typedef Picture = Widget Function(double size);

/// Each slide's sky and how many leaves fall on it (as the desktop app's BACKDROPS): the amber afternoon, the rain,
/// the forest or the dusk
const autumnBackdrops = {
  'intro': ('amber', 14),
  'song': ('rain', 0),
  'artist': ('amber', 10),
  'tracks': ('dusk', 12),
  'artists': ('forest', 4),
  'discoveries': ('forest', 6),
  'rhythm': ('rain', 0),
  'identity': ('forest', 8),
  'genres': ('rain', 4),
  'closing': ('rain', 6),
  'months': ('dusk', 12),
};

/// How long the intro's other parts wait for the leaf to land, the most leaves on the maple, the acorns named and
/// lying round them, the scarf's stripes and when the song's drop starts dripping
const leafMs = 3000;
const mapleMost = 120;
const acornsNamed = 7;
const acornsSmall = 40;
const scarfStripesMost = 4;
const dripMs = 2000;

final auMaple = oklchColor(0.64, 0.19, 38);
final auGold = oklchColor(0.8, 0.15, 75);
final auRust = oklchColor(0.52, 0.14, 35);
final auOlive = oklchColor(0.62, 0.12, 115);
final _orange = oklchColor(0.7, 0.17, 55);
final _plum = oklchColor(0.52, 0.11, 300);
final _cream = oklchColor(0.95, 0.03, 85);
final _ink = oklchColor(0.3, 0.05, 50);
final _acorn = oklchColor(0.62, 0.12, 55);
final _leafColors = [auMaple, auGold, auRust, auOlive];
const _white85 = Color(0xD9FFFFFF);

double _part(double ms, double delay, double length) => ((ms - delay) / length).clamp(0.0, 1.0);

/// Up and back over [period] ms, eased, as an alternating animation
double _swing(double ms, double period) {
  final t = (ms / period) % 2;
  return Curves.easeInOut.transform(t < 1 ? t : 2 - t);
}

/// A clock for a part's own widgets: rebuilt every frame with the ms since it showed
Widget _clocked(Widget Function(BuildContext context, double ms) build) => SeasonClock(
  builder: (context, ms) => ValueListenableBuilder<double>(valueListenable: ms, builder: (context, now, _) => build(context, now)),
);

/// A maple leaf in a 24 square, as the desktop app's LEAF_PATH
const _leafPoints = [
  (12.0, 0.0), (14.0, 6.0), (20.0, 4.0), (17.0, 10.0), (24.0, 11.0), (18.0, 15.0), (20.0, 21.0), (13.0, 18.0), //
  (12.0, 24.0), (11.0, 18.0), (4.0, 21.0), (6.0, 15.0), (0.0, 11.0), (7.0, 10.0), (4.0, 4.0), (10.0, 6.0),
];

Path _leafPath(double size) {
  final k = size / 24;
  final path = Path()..moveTo(_leafPoints[0].$1 * k, _leafPoints[0].$2 * k);
  for (final (x, y) in _leafPoints.skip(1)) {
    path.lineTo(x * k, y * k);
  }
  return path..close();
}

/// Paints a leaf of [size] at the canvas's origin, its stem down the middle
void _paintLeaf(Canvas canvas, double size, Color color, {bool stem = true}) {
  canvas.drawPath(_leafPath(size), Paint()..color = color);
  if (stem) {
    final k = size / 24;
    canvas.drawLine(
      Offset(12 * k, 24 * k),
      Offset(12 * k, 8 * k),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25 * color.a)
        ..strokeWidth = k,
    );
  }
}

class _LeafPainter extends CustomPainter {
  final Color color;

  _LeafPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) => _paintLeaf(canvas, size.width, color);

  @override
  bool shouldRepaint(_LeafPainter old) => old.color != color;
}

Widget _leaf(Color color, double size) => CustomPaint(size: Size.square(size), painter: _LeafPainter(color));

/// The leaves falling over a slide, the same as the desktop app's autumnLeaves
List<({double x, double size, int color, double o, double dx, double seconds, double start})> autumnLeaves(int count, int seed) {
  final draw = seasonRandom(seed);
  return [
    for (var i = 0; i < count; i++)
      (
        x: draw(),
        size: const [12.0, 14.0, 16.0, 18.0][(draw() * 4).floor()],
        color: (draw() * 4).floor(),
        o: 0.6 + draw() * 0.35,
        dx: draw() * 120 - 60,
        seconds: 9 + draw() * 7,
        start: draw(),
      ),
  ];
}

/// Where each leaf of the maple sits in its 300 by 340 box and how it is turned, as the desktop app's mapleLeaves
List<(double, double, double)> mapleLeaves(int count) {
  final draw = seasonRandom(85);
  return [
    for (var i = 0; i < count; i++)
      () {
        final turn = draw() * 2 * math.pi;
        final across = math.sqrt(draw());
        return (150 + 135 * across * math.cos(turn), 130 + 95 * across * math.sin(turn), draw() * 360);
      }(),
  ];
}

/// The pile of small acorns, as the desktop app's acornPile: where each lies, how it is turned and when it drops
List<({double x, double y, double turn, double start})> acornPile(int count) {
  final draw = seasonRandom(5);
  return [
    for (var i = 0; i < count; i++)
      () {
        final across = draw() * 200 - 100;
        return (x: 230 + across, y: 395 + draw() * 30 + across.abs() * 0.15, turn: draw() * 80 - 40, start: 300 + draw() * 2200);
      }(),
  ];
}

/// The drops on the window, five for each hour, as the desktop app's windowDrops
List<List<({double top, double seconds, double start})>> windowDrops() {
  final draw = seasonRandom(3);
  return [
    for (var h = 0; h < 24; h++) [for (var k = 0; k < 5; k++) (top: draw() * 60, seconds: 2.5 + draw() * 1.5, start: draw())],
  ];
}

/// The scarf's stripes, as the desktop app's scarfStripes: each one's top, height, when its knitting starts and how
/// long it takes, in seconds, each at least tall enough for its tag
const scarfHeight = 360.0;
List<({double top, double height, double start, double seconds})> scarfStripes(List<double> sizes) {
  final spare = scarfHeight - 34 * sizes.length;
  var top = 0.0;
  var start = 0.5;
  return [
    for (final size in sizes)
      () {
        final stripe = (top: top, height: 34 + spare * size, start: start, seconds: 0.35 + 0.9 * size);
        top += stripe.height;
        start += stripe.seconds;
        return stripe;
      }(),
  ];
}

/// Where the pumpkins stand in their field (the middle of each one's bottom) and where the named acorns land, as the
/// desktop app's PUMPKIN_SPOTS and ACORN_SPOTS
const _pumpkinSpots = [(179.0, 300.0), (80.0, 140.0), (278.0, 140.0), (62.0, 300.0), (296.0, 300.0)];
const _acornSpots = [(10.0, 10.0), (238.0, 0.0), (124.0, 80.0), (0.0, 170.0), (240.0, 160.0), (124.0, 250.0), (238.0, 300.0)];
const _stampTurns = [-6.0, 4.0, -3.0, 5.0, -4.0, 3.0];
final _bookColors = [auRust, auOlive, oklchColor(0.45, 0.1, 260), auMaple, _plum];
final _stripeColors = [auMaple, auOlive, auGold, _plum];

({Color glow, Alignment at, double reach, List<Color> sky}) _skyOf(String look) => switch (look) {
  'forest' => (
    glow: oklchColor(0.55, 0.1, 90).withValues(alpha: 0.4),
    at: const Alignment(0, -1),
    reach: 0.55,
    sky: [oklchColor(0.33, 0.06, 110), oklchColor(0.17, 0.04, 140)],
  ),
  'rain' => (
    glow: oklchColor(0.6, 0.04, 240).withValues(alpha: 0.4),
    at: const Alignment(-0.4, -1),
    reach: 0.55,
    sky: [oklchColor(0.38, 0.03, 240), oklchColor(0.19, 0.03, 250)],
  ),
  'dusk' => (
    glow: oklchColor(0.6, 0.15, 45).withValues(alpha: 0.45),
    at: const Alignment(0, 1),
    reach: 0.55,
    sky: [oklchColor(0.3, 0.07, 300), oklchColor(0.22, 0.08, 30)],
  ),
  _ => (
    glow: oklchColor(0.78, 0.14, 70).withValues(alpha: 0.45),
    at: const Alignment(0.5, -0.84),
    reach: 0.45,
    sky: [oklchColor(0.42, 0.11, 50), oklchColor(0.22, 0.07, 30)],
  ),
};

final _skies = {
  for (final look in ['amber', 'rain', 'forest', 'dusk']) look: _skyOf(look),
};

/// Paints an autumn sky still, also for a story picture
void paintAutumnSky(Canvas canvas, Size size, String look) {
  final sky = _skies[look] ?? _skies['amber']!;
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky.sky).createShader(rect),
  );
  final center = sky.at.withinRect(rect);
  final far = math.max(center.dx, size.width - center.dx);
  final radius = sky.reach * math.sqrt(far * far + math.pow(math.max(center.dy, size.height - center.dy), 2));
  canvas.drawRect(
    rect,
    Paint()..shader = RadialGradient(colors: [sky.glow, sky.glow.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: center, radius: radius)),
  );
}

class _SkyPainter extends CustomPainter {
  final String look;

  _SkyPainter(this.look);

  @override
  void paint(Canvas canvas, Size size) => paintAutumnSky(canvas, size, look);

  @override
  bool shouldRepaint(_SkyPainter old) => old.look != look;
}

final _falling = autumnLeaves(16, 9);

class _FallingPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final int count;

  _FallingPainter(this.ms, this.count) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = ms.value / 1000;
    for (final leaf in _falling.take(count)) {
      final along = (seconds / leaf.seconds + leaf.start) % 1;
      // Swaying out and back twice on the way down, as the desktop app's au-fall
      final quarter = (along * 4) % 2;
      final sway = quarter < 1 ? quarter : 2 - quarter;
      canvas.save();
      canvas.translate(leaf.x * size.width + leaf.dx * sway + leaf.size / 2, -30 + along * (size.height + 60) + leaf.size / 2);
      canvas.rotate(along * 400 * math.pi / 180);
      canvas.translate(-leaf.size / 2, -leaf.size / 2);
      _paintLeaf(canvas, leaf.size, _leafColors[leaf.color].withValues(alpha: leaf.o));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FallingPainter old) => old.count != count;
}

/// The autumn sky behind every slide: the slide's own color fading in over the one before, and as many leaves
/// falling as the slide has
class AutumnBackdrop extends StatefulWidget {
  final String look;
  final int leaves;

  const AutumnBackdrop({super.key, required this.look, required this.leaves});

  @override
  State<AutumnBackdrop> createState() => _AutumnBackdropState();
}

class _AutumnBackdropState extends State<AutumnBackdrop> {
  late String _below = widget.look;

  @override
  void didUpdateWidget(AutumnBackdrop old) {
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
      SeasonClock(builder: (context, ms) => CustomPaint(painter: _FallingPainter(ms, widget.leaves))),
    ],
  );
}

Widget _titles(String name, String by, String line, {String note = ''}) => Column(
  children: [
    Text(
      name,
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, height: 1.15),
    ),
    if (by.isNotEmpty)
      Text(
        by,
        textAlign: TextAlign.center,
        style: const TextStyle(color: _white85, fontSize: 17),
      ),
    const SizedBox(height: 4),
    Text(
      line,
      textAlign: TextAlign.center,
      style: TextStyle(color: auGold, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    if (note.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          note,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _white85, fontSize: 14),
        ),
      ),
  ],
);

/// The intro: a maple leaf drifting down, the month's minutes coming up on it once it lands
class AuLeaf extends StatelessWidget {
  final int value;
  final String unit;
  final String Function(int) number;

  const AuLeaf({super.key, required this.value, required this.unit, required this.number});

  /// The leaf's path down, as the desktop app's au-drift: where it is and how it is turned at each step, each step
  /// eased on its own
  static const _steps = [(-120.0, -420.0, -60.0), (90.0, -260.0, 30.0), (-50.0, -100.0, -20.0), (0.0, 0.0, -6.0)];
  static const _at = [0.0, 0.3, 0.6, 1.0];

  static (double, double, double) _drift(double t) {
    var i = 0;
    while (i < 2 && t > _at[i + 1]) {
      i++;
    }
    final u = const Cubic(0.4, 0.1, 0.3, 1).transform(((t - _at[i]) / (_at[i + 1] - _at[i])).clamp(0.0, 1.0));
    final (x0, y0, r0) = _steps[i];
    final (x1, y1, r1) = _steps[i + 1];
    return (x0 + (x1 - x0) * u, y0 + (y1 - y0) * u, r0 + (r1 - r0) * u);
  }

  @override
  Widget build(BuildContext context) {
    const shadow = [Shadow(color: Color(0x59000000), blurRadius: 8, offset: Offset(0, 2))];
    return SceneFit(
      width: 358,
      child: SizedBox(
        height: 290,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 49,
              top: 10,
              width: 260,
              height: 260,
              child: ScenePlay(
                delay: 200,
                duration: 3000,
                curve: Curves.linear,
                builder: (context, t) {
                  final (x, y, turn) = _drift(t);
                  return Transform.translate(
                    offset: Offset(x, y),
                    child: Transform.rotate(
                      angle: turn * math.pi / 180,
                      child: Stack(
                        children: [
                          Positioned.fill(child: CustomPaint(painter: _ShadowedLeafPainter(auMaple))),
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 100,
                            child: ScenePlay(
                              delay: 3000,
                              duration: 1100,
                              builder: (context, count) => Opacity(
                                opacity: (count * 3).clamp(0.0, 1.0),
                                child: Column(
                                  children: [
                                    Text(
                                      number((value * count).round()),
                                      style: TextStyle(
                                        color: oklchColor(0.98, 0.02, 85),
                                        fontSize: 44,
                                        fontWeight: FontWeight.w900,
                                        height: 1,
                                        shadows: shadow,
                                      ),
                                    ),
                                    Text(
                                      unit,
                                      style: TextStyle(color: oklchColor(0.98, 0.02, 85), fontSize: 13, fontWeight: FontWeight.w800, shadows: shadow),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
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

class _ShadowedLeafPainter extends CustomPainter {
  final Color color;

  _ShadowedLeafPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawShadow(_leafPath(size.width).shift(const Offset(0, 8)), Colors.black.withValues(alpha: 0.5), 10, false);
    _paintLeaf(canvas, size.width, color);
  }

  @override
  bool shouldRepaint(_ShadowedLeafPainter old) => false;
}

/// The song of the month as a drop hanging from a leaf, small drops dripping from it into the puddle below
class AuDrop extends StatelessWidget {
  final Picture cover;
  final String name;
  final String artist;
  final String line;

  const AuDrop({super.key, required this.cover, required this.name, required this.artist, required this.line});

  @override
  Widget build(BuildContext context) {
    const dropShape = BorderRadius.vertical(top: Radius.elliptical(60, 90), bottom: Radius.elliptical(60, 60));
    return SceneFit(
      width: 340,
      child: Column(
        children: [
          SizedBox(
            width: 340,
            height: 440,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(left: -10, top: 0, width: 360, height: 120, child: CustomPaint(painter: _BranchPainter())),
                // The puddle, the song's cover in it upside down once the drops land
                Positioned(
                  left: 30,
                  top: 370,
                  width: 280,
                  height: 64,
                  child: ClipOval(
                    child: ColoredBox(
                      color: oklchColor(0.5, 0.04, 240).withValues(alpha: 0.6),
                      child: ScenePlay(
                        delay: 3300,
                        duration: 1000,
                        builder: (context, t) => Opacity(
                          opacity: 0.8 * t,
                          child: Transform.flip(
                            flipY: true,
                            child: SizedBox.expand(
                              child: FittedBox(fit: BoxFit.cover, child: cover(280)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _DripPainter(ms))),
                ),
                Positioned(
                  left: 110,
                  top: 110,
                  width: 120,
                  height: 150,
                  child: ScenePlay(
                    delay: 300,
                    duration: 1600,
                    curve: Curves.easeIn,
                    builder: (context, t) => Transform.scale(
                      scale: 0.1 + 0.9 * t,
                      alignment: Alignment.topCenter,
                      child: Container(
                        decoration: const BoxDecoration(
                          borderRadius: dropShape,
                          boxShadow: [BoxShadow(color: Color(0x4D000000), blurRadius: 30, offset: Offset(0, 10))],
                        ),
                        foregroundDecoration: BoxDecoration(
                          borderRadius: dropShape,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 3),
                          gradient: const RadialGradient(center: Alignment(-0.4, -0.5), radius: 0.25, colors: [Color(0xB3FFFFFF), Color(0x00FFFFFF)]),
                        ),
                        child: ClipRRect(
                          borderRadius: dropShape,
                          child: Transform.scale(
                            scale: 1.3,
                            child: SizedBox.expand(
                              child: FittedBox(fit: BoxFit.cover, child: cover(150)),
                            ),
                          ),
                        ),
                      ),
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
}

class _BranchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 30)
        ..quadraticBezierTo(180, 60, 360, 20),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = oklchColor(0.35, 0.05, 50),
    );
    canvas.save();
    canvas.translate(135, 25);
    _paintLeaf(canvas, 90, auGold, stem: false);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BranchPainter old) => false;
}

/// A small drop every 2.2 seconds: gathering under the big one, falling and gone as it lands, the rings spreading
/// on the puddle (as the desktop app's au-drip and au-ripple)
class _DripPainter extends CustomPainter {
  final ValueListenable<double> ms;

  _DripPainter(this.ms) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final now = ms.value - dripMs;
    if (now < 0) return;
    final t = (now % 2200) / 2200;
    if (t < 0.6) {
      final scale = t < 0.15 ? Curves.ease.transform(t / 0.15) : 1.0;
      final fall = t < 0.15 ? 0.0 : 126 * const Cubic(0.5, 0, 1, 0.5).transform((t - 0.15) / 0.45);
      canvas.save();
      canvas.translate(170, 256 + 9 + fall);
      canvas.scale(scale);
      canvas.drawOval(const Rect.fromLTWH(-7, -9, 14, 18), Paint()..color = Colors.white.withValues(alpha: 0.7));
      canvas.restore();
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < 2; i++) {
      final r = ((now - i * 300) % 2200) / 2200;
      if (now - i * 300 < 0 || r <= 0.61) continue;
      final spread = Curves.easeOut.transform((r - 0.61) / 0.39);
      final scale = 0.05 + 0.95 * spread;
      ring.color = Colors.white.withValues(alpha: 0.6 * (1 - spread));
      canvas.drawOval(Rect.fromCenter(center: const Offset(170, 402), width: 240 * scale, height: 40 * scale), ring);
    }
  }

  @override
  bool shouldRepaint(_DripPainter old) => false;
}

/// The artist of the month as a maple tree, a leaf turning red for each play, the photo in its crown
class AuMaple extends StatelessWidget {
  final Picture photo;
  final String name;
  final int leaves;
  final String line;
  final String note;

  const AuMaple({super.key, required this.photo, required this.name, required this.leaves, required this.line, required this.note});

  @override
  Widget build(BuildContext context) => SceneFit(
    width: 340,
    child: Column(
      children: [
        SizedBox(
          width: 300,
          height: 340,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ScenePlay(
                  delay: 0,
                  duration: 3500,
                  curve: Curves.linear,
                  builder: (context, t) => CustomPaint(painter: _MaplePainter(mapleLeaves(leaves), t * 3500)),
                ),
              ),
              Positioned(
                left: 96,
                top: 76,
                child: ScenePlay(
                  delay: 200,
                  duration: 600,
                  curve: const Cubic(0.3, 1.5, 0.6, 1),
                  builder: (context, t) => Transform.scale(
                    scale: math.max(0, t),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: auGold),
                      child: ClipOval(child: SizedBox.square(dimension: 100, child: photo(100))),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        _titles(name, '', line, note: note),
      ],
    ),
  );
}

class _MaplePainter extends CustomPainter {
  final List<(double, double, double)> leaves;
  final double ms;

  _MaplePainter(this.leaves, this.ms);

  @override
  void paint(Canvas canvas, Size size) {
    final trunk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round
      ..color = oklchColor(0.33, 0.05, 40);
    canvas.drawPath(
      Path()
        ..moveTo(140, 340)
        ..cubicTo(140, 270, 120, 240, 95, 200)
        ..moveTo(152, 340)
        ..cubicTo(156, 260, 185, 230, 215, 190)
        ..moveTo(146, 280)
        ..cubicTo(130, 240, 160, 200, 150, 150),
      trunk,
    );
    final colors = [auMaple, auGold, auRust, _orange];
    for (final (i, (x, y, turn)) in leaves.indexed) {
      final shown = _part(ms, 500 + i * 2400 / math.max(1, leaves.length), 500);
      if (shown <= 0) continue;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(turn * math.pi / 180);
      canvas.translate(-9, -9);
      _paintLeaf(canvas, 18, colors[i % 4].withValues(alpha: shown), stem: false);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MaplePainter old) => old.ms != ms;
}

/// The top songs as pumpkins rolling into a field of two rows, each as big as its plays, the first in front
class AuPumpkins extends StatelessWidget {
  final List<({int n, String title, String plays, Picture cover, double size})> pumpkins;

  const AuPumpkins({super.key, required this.pumpkins});

  @override
  Widget build(BuildContext context) => SceneFit(
    width: 358,
    child: Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 350,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 10,
              right: 10,
              top: 122,
              height: 32,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.rectangle,
                  borderRadius: const BorderRadius.all(Radius.elliptical(169, 16)),
                  color: oklchColor(0.3, 0.06, 60).withValues(alpha: 0.6),
                ),
              ),
            ),
            Positioned(
              left: -16,
              right: -16,
              top: 280,
              height: 40,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.elliptical(195, 20)),
                  color: oklchColor(0.32, 0.06, 60).withValues(alpha: 0.8),
                ),
              ),
            ),
            for (final (i, pumpkin) in pumpkins.take(_pumpkinSpots.length).indexed) _pumpkin(i, pumpkin),
          ],
        ),
      ),
    ),
  );

  Widget _pumpkin(int i, ({int n, String title, String plays, Picture cover, double size}) pumpkin) {
    final width = 56 + 64 * pumpkin.size;
    final height = width * 0.8;
    final (x, bottom) = _pumpkinSpots[i];
    final cover = width * 0.46;
    return Positioned(
      left: x - 55,
      top: bottom - height,
      width: 110,
      child: ScenePlay(
        delay: 300 + i * 200,
        duration: 800,
        curve: const Cubic(0.3, 1.3, 0.5, 1),
        builder: (context, t) => Transform.translate(
          offset: Offset(-300 * (1 - t), 0),
          child: Column(
            children: [
              Transform.rotate(
                angle: -math.pi * (1 - t),
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(Radius.elliptical(width * 0.45, height * 0.45)),
                            gradient: RadialGradient(
                              center: const Alignment(0, -0.2),
                              radius: 0.7,
                              colors: [oklchColor(0.75, 0.16, 55), oklchColor(0.6, 0.17, 45)],
                            ),
                            boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 10, offset: Offset(0, 6))],
                          ),
                        ),
                      ),
                      Positioned(
                        top: -10,
                        child: Container(
                          width: 6,
                          height: 14,
                          decoration: BoxDecoration(color: oklchColor(0.45, 0.08, 120), borderRadius: BorderRadius.circular(3)),
                        ),
                      ),
                      Container(
                        width: cover,
                        height: cover,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: oklchColor(0.9, 0.15, 85), blurRadius: 14),
                            BoxShadow(color: oklchColor(0.9, 0.12, 85), spreadRadius: 3),
                          ],
                        ),
                        child: ClipOval(child: pumpkin.cover(cover)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${pumpkin.n}. ${pumpkin.title}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, height: 1.15),
              ),
              Text(
                pumpkin.plays,
                style: TextStyle(color: auGold, fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The top artists as books put on a library shelf, each as tall as its plays
class AuBooks extends StatelessWidget {
  final List<({String name, String plays, Picture photo, double height})> books;

  const AuBooks({super.key, required this.books});

  @override
  Widget build(BuildContext context) => SceneFit(
    width: 358,
    child: Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, book) in books.indexed) ...[if (i > 0) const SizedBox(width: 8), _book(i, book)],
            ],
          ),
          // The shelf reaching past the books on both sides
          SizedBox(
            height: 16,
            child: OverflowBox(
              maxWidth: 390,
              child: Container(
                width: 390,
                height: 16,
                decoration: BoxDecoration(
                  color: oklchColor(0.42, 0.07, 50),
                  boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 14, offset: Offset(0, 8))],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _book(int i, ({String name, String plays, Picture photo, double height}) book) {
    final height = 140 + 140 * book.height;
    final color = _bookColors[i % _bookColors.length];
    return ScenePlay(
      delay: 300 + i * 180,
      duration: 700,
      curve: const Cubic(0.3, 1.3, 0.5, 1),
      builder: (context, t) => Transform.translate(
        offset: Offset(0, -400 * (1 - t)),
        child: Transform.rotate(
          angle: -12 * (1 - t) * math.pi / 180,
          alignment: Alignment.bottomCenter,
          child: Container(
            width: 62,
            height: height,
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.2)!]),
              border: Border.all(color: Colors.black.withValues(alpha: 0.15), width: 2),
            ),
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: auGold),
                      child: ClipOval(child: SizedBox.square(dimension: 40, child: book.photo(40))),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: height - 90),
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Text(
                          book.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _cream, fontSize: 13, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  bottom: 6,
                  child: Text(
                    book.plays,
                    style: TextStyle(color: auGold, fontSize: 12, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An acorn facing up in a 30 by 36 box
void _paintAcorn(Canvas canvas, double size, Color color) {
  canvas.save();
  canvas.scale(size / 30);
  final cap = Paint()..color = oklchColor(0.42, 0.06, 50);
  canvas.drawPath(
    Path()
      ..moveTo(5, 16)
      ..quadraticBezierTo(5, 34, 15, 35)
      ..quadraticBezierTo(25, 34, 25, 16)
      ..close(),
    Paint()..color = color,
  );
  canvas.drawPath(
    Path()
      ..moveTo(4, 14)
      ..quadraticBezierTo(15, 4, 26, 14)
      ..close(),
    cap,
  );
  canvas.drawRRect(RRect.fromLTRBR(3, 10, 27, 16, const Radius.circular(3)), cap);
  canvas.drawRect(const Rect.fromLTWH(14, 2, 2, 8), Paint()..color = oklchColor(0.35, 0.05, 50));
  canvas.restore();
}

class _AcornPainter extends CustomPainter {
  final Color color;

  _AcornPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) => _paintAcorn(canvas, size.width, color);

  @override
  bool shouldRepaint(_AcornPainter old) => old.color != color;
}

/// The new artists as acorns a squirrel gathers for the winter, the find golden, small ones in a pile for the others
class AuAcorns extends StatelessWidget {
  final int small;
  final List<({String name, bool gold})> acorns;
  final String foot;

  const AuAcorns({super.key, required this.small, required this.acorns, required this.foot});

  @override
  Widget build(BuildContext context) => SceneFit(
    width: 358,
    child: Column(
      children: [
        SizedBox(
          height: 460,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ScenePlay(
                  delay: 0,
                  duration: 3000,
                  curve: Curves.linear,
                  builder: (context, t) => CustomPaint(painter: _PilePainter(acornPile(small), t * 3000)),
                ),
              ),
              for (final (i, acorn) in acorns.take(_acornSpots.length).indexed)
                Positioned(
                  left: _acornSpots[i].$1,
                  top: _acornSpots[i].$2,
                  width: 110,
                  child: ScenePlay(
                    delay: 500 + i * 300,
                    duration: 600,
                    curve: const Cubic(0.3, 1.5, 0.6, 1),
                    builder: (context, t) => Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -300 * (1 - t)),
                        child: Column(
                          children: [
                            CustomPaint(size: const Size(40, 48), painter: _AcornPainter(acorn.gold ? auGold : _acorn)),
                            Text(
                              acorn.name,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: acorn.gold ? auGold : Colors.white, fontSize: 12, fontWeight: FontWeight.w700, height: 1.15),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                top: 340,
                width: 110,
                height: 110,
                child: _clocked(
                  (context, ms) => Transform.translate(
                    offset: Offset(0, -14 * _swing(ms, 700)),
                    child: CustomPaint(painter: _SquirrelPainter()),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (foot.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              foot,
              textAlign: TextAlign.center,
              style: TextStyle(color: auGold, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    ),
  );
}

class _PilePainter extends CustomPainter {
  final List<({double x, double y, double turn, double start})> pile;
  final double ms;

  _PilePainter(this.pile, this.ms);

  @override
  void paint(Canvas canvas, Size size) {
    for (final acorn in pile) {
      final t = Curves.ease.transform(_part(ms, acorn.start, 400));
      if (t <= 0) continue;
      canvas.save();
      canvas.translate(acorn.x + 9, acorn.y + 10.8 - 300 * (1 - t));
      canvas.rotate(acorn.turn * math.pi / 180);
      canvas.translate(-9, -10.8);
      _paintAcorn(canvas, 18, _acorn.withValues(alpha: t));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PilePainter old) => old.ms != ms;
}

class _SquirrelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    final body = Paint()..color = oklchColor(0.6, 0.13, 45);
    canvas.drawPath(
      Path()
        ..moveTo(30, 110)
        ..cubicTo(10, 100, 0, 70, 20, 50)
        ..cubicTo(40, 30, 20, 10, 40, 5)
        ..cubicTo(60, 0, 70, 30, 50, 50)
        ..cubicTo(40, 60, 50, 80, 60, 85),
      Paint()..color = auRust,
    );
    canvas.drawOval(Rect.fromCenter(center: const Offset(75, 85), width: 56, height: 48), body);
    canvas.drawCircle(const Offset(92, 58), 16, body);
    canvas.drawCircle(const Offset(97, 54), 3, Paint()..color = oklchColor(0.15, 0.02, 260));
    canvas.drawPath(
      Path()
        ..moveTo(84, 44)
        ..lineTo(86, 34)
        ..lineTo(92, 44)
        ..close(),
      body,
    );
    canvas.drawOval(Rect.fromCenter(center: const Offset(100, 88), width: 14, height: 18), Paint()..color = _acorn);
  }

  @override
  bool shouldRepaint(_SquirrelPainter old) => false;
}

/// The hours as rain running down a window, a trail for each as long as its plays, the busiest hour's golden
class AuWindow extends StatelessWidget {
  final List<int> hours;
  final int peak;

  const AuWindow({super.key, required this.hours, required this.peak});

  @override
  Widget build(BuildContext context) {
    final wood = oklchColor(0.42, 0.06, 50);
    return SceneFit(
      width: 358,
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: wood,
              boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 30, offset: Offset(0, 16))],
            ),
            padding: const EdgeInsets.all(8),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [oklchColor(0.45, 0.04, 240), oklchColor(0.3, 0.04, 250)],
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: SizedBox(
                height: 300,
                child: Stack(
                  children: [
                    Positioned(
                      left: 12,
                      bottom: 16,
                      width: 120,
                      height: 90,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [oklchColor(0.85, 0.14, 80).withValues(alpha: 0.4), oklchColor(0.85, 0.14, 80).withValues(alpha: 0)],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: -6,
                      bottom: -6,
                      left: 0,
                      right: 0,
                      child: Center(child: Container(width: 8, color: wood)),
                    ),
                    Positioned.fill(
                      child: ClipRect(
                        child: SeasonClock(builder: (context, ms) => CustomPaint(painter: _RainPainter(ms, hours, peak))),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final hour in ['00', '06', '12', '18', '23']) Text(hour, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

final _drops = windowDrops();

class _RainPainter extends CustomPainter {
  final ValueListenable<double> ms;
  final List<int> hours;
  final int peak;

  _RainPainter(this.ms, this.hours, this.peak) : super(repaint: ms);

  @override
  void paint(Canvas canvas, Size size) {
    final now = ms.value;
    final most = math.max(1, hours.reduce(math.max));
    final step = (size.width - 11) / 23;
    final drop = Paint()..color = Colors.white.withValues(alpha: 0.55);
    for (var h = 0; h < 24; h++) {
      final x = h * step;
      final grow = Curves.ease.transform(_part(now, 400 + h * 40.0, 1500));
      final trail = (6 + 240 * hours[h] / most) * grow;
      if (trail > 0) {
        canvas.drawRRect(
          RRect.fromLTRBR(x + 3, size.height - trail, x + 8, size.height, const Radius.circular(3)),
          Paint()..color = h == peak ? auGold : Colors.white.withValues(alpha: 0.35),
        );
      }
      for (final one in _drops[h].take((5 * hours[h] / most).round())) {
        final along = Curves.easeIn.transform((now / 1000 / one.seconds + one.start) % 1);
        canvas.drawOval(Rect.fromLTWH(x + 2, one.top + 300 * along, 7, 10), drop);
      }
    }
  }

  @override
  bool shouldRepaint(_RainPainter old) => false;
}

/// The music age as a library card, the year borrowed most on it and a stamp for each decade's share
class AuLibrary extends StatelessWidget {
  final String heading;
  final int year;
  final String text;
  final List<String> columns;
  final List<({String label, String share, double value, bool top})> rows;

  const AuLibrary({super.key, required this.heading, required this.year, required this.text, required this.columns, required this.rows});

  @override
  Widget build(BuildContext context) {
    final line = BorderSide(color: _ink, width: 2);
    final stampInk = oklchColor(0.45, 0.12, 260);
    Widget row(List<Widget> cells, {required double? height, required BorderSide border}) => Container(
      height: height,
      padding: height == null ? const EdgeInsets.only(bottom: 4) : null,
      decoration: BoxDecoration(border: Border(bottom: border)),
      child: Row(
        children: [
          SizedBox(width: 80, child: cells[0]),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: cells[1]),
          ),
          SizedBox(
            width: 64,
            child: Align(alignment: Alignment.centerRight, child: cells[2]),
          ),
        ],
      ),
    );
    final card = Container(
      width: 320,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: oklchColor(0.93, 0.04, 85),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 20))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(border: Border(bottom: line)),
            child: Text(
              heading,
              style: TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1.9),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Text(
                  '$year',
                  style: TextStyle(color: _ink, fontSize: 44, fontWeight: FontWeight.w900, height: 1),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(fontFamily: sceneHand, color: _ink, fontSize: 21, fontWeight: FontWeight.w600, height: 1.1),
                  ),
                ),
              ],
            ),
          ),
          row(
            [
              for (final column in columns)
                Text(
                  column,
                  style: TextStyle(color: _ink, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1),
                ),
            ],
            height: null,
            border: line,
          ),
          for (final (i, one) in rows.indexed)
            row(
              [
                Text(one.label, style: TextStyle(color: _ink, fontSize: 12)),
                ScenePlay(
                  delay: 800 + i * 300,
                  duration: 600,
                  curve: Curves.ease,
                  builder: (context, t) => Transform.scale(
                    scaleX: t,
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 4 + one.value * 120,
                      height: 10,
                      decoration: BoxDecoration(color: one.top ? auRust : oklchColor(0.65, 0.06, 60), borderRadius: BorderRadius.circular(5)),
                    ),
                  ),
                ),
                ScenePlay(
                  delay: 1000 + i * 300,
                  duration: 300,
                  curve: const Cubic(0.3, 1.6, 0.6, 1),
                  builder: (context, t) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 2.4 - 1.4 * t,
                      child: Transform.rotate(
                        angle: _stampTurns[i % _stampTurns.length] * math.pi / 180,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(border: Border.all(color: stampInk.withValues(alpha: 0.7), width: 2)),
                          child: Text(
                            one.share,
                            style: TextStyle(color: stampInk.withValues(alpha: 0.85), fontSize: 12, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              height: 34,
              border: BorderSide(color: oklchColor(0.7, 0.05, 60)),
            ),
        ],
      ),
    );
    return SceneFit(
      width: 340,
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Center(
          child: ScenePlay(
            delay: 200,
            duration: 1000,
            curve: const Cubic(0.3, 1.2, 0.5, 1),
            builder: (context, t) => Transform.translate(
              offset: Offset(0, -500 * (1 - t)),
              child: Transform.rotate(angle: (-2 - 12 * (1 - t)) * math.pi / 180, child: card),
            ),
          ),
        ),
      ),
    );
  }
}

/// The genres as the stripes of a knitted scarf, knitted stripe by stripe from a ball of yarn, each as thick as its
/// share, a tag sewn on for each
class AuScarf extends StatelessWidget {
  final List<({String name, String share, double size})> stripes;

  const AuScarf({super.key, required this.stripes});

  @override
  Widget build(BuildContext context) {
    final rows = scarfStripes([for (final stripe in stripes) stripe.size]);
    final knitted = rows.isEmpty ? 0.5 : rows.last.start + rows.last.seconds;
    final height = rows.isEmpty ? 0.0 : rows.last.top + rows.last.height;
    final fringe = _stripeColors[(stripes.length - 1) % _stripeColors.length];
    return SceneFit(
      width: 358,
      child: SizedBox(
        height: 460,
        child: _clocked((context, ms) {
          final hang = ms < knitted * 1000 ? 0.0 : _swing(ms - knitted * 1000, 4000) * 1.5;
          final needles = _part(ms, 500, (knitted - 0.5) * 1000);
          final unwind = _part(ms, 0, knitted * 1000);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 10,
                top: 0,
                width: 200,
                height: 16,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [oklchColor(0.5, 0.07, 50), oklchColor(0.38, 0.06, 45)],
                    ),
                    boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 10, offset: Offset(0, 6))],
                  ),
                ),
              ),
              Positioned(
                left: 40,
                top: 26,
                width: 140,
                child: Transform.rotate(
                  angle: hang * math.pi / 180,
                  alignment: Alignment.topCenter,
                  child: Column(
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(4)),
                          boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 30, offset: Offset(0, 18))],
                        ),
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(4)),
                          child: SizedBox(
                            width: 140,
                            height: height,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (final (i, row) in rows.indexed)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    top: row.top,
                                    height: row.height,
                                    child: ClipRect(
                                      // Row by row, as the desktop app's steps(9)
                                      clipper: _KnittedClipper((_part(ms, row.start * 1000, row.seconds * 1000) * 9).floor() / 9),
                                      child: CustomPaint(painter: _KnitPainter(_stripeColors[i % _stripeColors.length])),
                                    ),
                                  ),
                                if (needles < 1)
                                  Positioned(
                                    left: -26,
                                    top: (height - 10) * needles,
                                    width: 200,
                                    height: 20,
                                    child: Opacity(
                                      opacity: 1 - needles,
                                      child: CustomPaint(painter: _NeedlesPainter()),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var k = 0; k < 12; k++)
                              Transform.rotate(
                                angle: (ms < knitted * 1000 ? 0.0 : _swing(ms - knitted * 1000, (1.6 + (k % 4) * 0.2) * 1000) * 8) * math.pi / 180,
                                alignment: Alignment.topCenter,
                                child: Container(
                                  width: 7,
                                  height: 30 + (k % 3) * 6.0,
                                  decoration: BoxDecoration(color: fringe, borderRadius: BorderRadius.circular(3)),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (final (i, row) in rows.indexed)
                Positioned(
                  left: 180,
                  top: 26 + row.top + row.height / 2 - 14,
                  child: Builder(
                    builder: (context) {
                      final t = const Cubic(0.3, 1.6, 0.6, 1).transform(_part(ms, (row.start + row.seconds) * 1000, 400));
                      return Opacity(
                        opacity: t.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: t,
                          child: Row(
                            children: [
                              CustomPaint(size: const Size(22, 2), painter: _DashPainter(_cream)),
                              const SizedBox(width: 6),
                              Container(
                                constraints: const BoxConstraints(maxWidth: 150),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _cream,
                                  borderRadius: BorderRadius.circular(4),
                                  boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 8, offset: Offset(0, 4))],
                                ),
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(text: '${stripes[i].name} '),
                                      TextSpan(
                                        text: stripes[i].share,
                                        style: TextStyle(color: _stripeColors[i % _stripeColors.length]),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: _ink, fontSize: 12.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Positioned(
                left: 200,
                top: 26 + height + 8,
                width: 64,
                height: 64,
                child: Transform.rotate(
                  angle: -720 * unwind * math.pi / 180,
                  child: Transform.scale(
                    scale: 1.5 - 0.5 * unwind,
                    child: CustomPaint(painter: _YarnPainter(fringe)),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

/// As much of a stripe as is knitted, from its top
class _KnittedClipper extends CustomClipper<Rect> {
  final double knitted;

  _KnittedClipper(this.knitted);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, size.height * knitted);

  @override
  bool shouldReclip(_KnittedClipper old) => old.knitted != knitted;
}

/// A stripe of the scarf: its color, rows of stitches over it and a little shade at its sides
class _KnitPainter extends CustomPainter {
  final Color color;

  _KnitPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = color);
    final stitch = Paint()..color = Colors.black.withValues(alpha: 0.14);
    for (var y = 0.0; y < size.height; y += 10) {
      for (var x = 0.0; x < size.width; x += 12) {
        canvas.drawPath(
          Path()
            ..moveTo(x + 6, y + 10)
            ..lineTo(x + 12, y)
            ..lineTo(x + 12, y + 10)
            ..close(),
          stitch,
        );
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..lineTo(x + 6, y + 10)
            ..lineTo(x, y + 10)
            ..close(),
          stitch,
        );
      }
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x14FFFFFF), Color(0x00FFFFFF), Color(0x00000000), Color(0x1F000000)],
          stops: [0, 0.3, 0.7, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_KnitPainter old) => old.color != color;
}

class _NeedlesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (final (top, turn, color) in [(8.0, -6.0, oklchColor(0.86, 0.02, 260)), (10.0, 5.0, oklchColor(0.74, 0.02, 260))]) {
      canvas.save();
      canvas.translate(100, top + 2.5);
      canvas.rotate(turn * math.pi / 180);
      canvas.drawRRect(RRect.fromLTRBR(-100, -2.5, 100, 2.5, const Radius.circular(3)), Paint()..color = color);
      canvas.restore();
    }
    canvas.drawCircle(const Offset(198, 6), 6, Paint()..color = auMaple);
  }

  @override
  bool shouldRepaint(_NeedlesPainter old) => false;
}

class _YarnPainter extends CustomPainter {
  final Color color;

  _YarnPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final ball = Offset.zero & size;
    canvas.drawShadow(Path()..addOval(ball.shift(const Offset(0, 4))), Colors.black, 8, false);
    canvas.save();
    canvas.clipPath(Path()..addOval(ball));
    canvas.drawRect(ball, Paint()..color = Color.lerp(color, Colors.white, 0.25)!);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(35 * math.pi / 180);
    final strand = Paint()..color = color;
    for (var x = -60.0; x < 60; x += 8) {
      canvas.drawRect(Rect.fromLTWH(x, -60, 5, 120), strand);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_YarnPainter old) => old.color != color;
}

class _DashPainter extends CustomPainter {
  final Color color;

  _DashPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(math.min(x + 3, size.width), size.height / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// The close: a letter sealed with wax, the seal breaking, the flap opening and the letter coming out with the
/// month's top artists and songs, minutes and genre, its foot left in the envelope
class AuLetter extends StatelessWidget {
  final String title;
  final String artistsTitle;
  final String songsTitle;
  final List<EndRow> artists;
  final List<EndRow> songs;
  final String minutesCaption;
  final String minutes;
  final String genreCaption;
  final String genre;
  final String line;

  const AuLetter({
    super.key,
    required this.title,
    required this.artistsTitle,
    required this.songsTitle,
    required this.artists,
    required this.songs,
    required this.minutesCaption,
    required this.minutes,
    required this.genreCaption,
    required this.genre,
    required this.line,
  });

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(color: _ink, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2);
    Widget list(String heading, List<EndRow> rows) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading, style: small),
          for (final (i, row) in rows.indexed)
            GestureDetector(
              onTap: row.open,
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '${i + 1}. ${row.name} ${row.plays}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _ink, fontSize: 12.5),
                ),
              ),
            ),
        ],
      ),
    );
    final paper = Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(fontFamily: sceneHand, color: auRust, fontSize: 30, fontWeight: FontWeight.w600, height: 1),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [list(artistsTitle, artists), const SizedBox(width: 10), list(songsTitle, songs)],
          ),
          const SizedBox(height: 10),
          CustomPaint(size: const Size(double.infinity, 1), painter: _DashPainter(oklchColor(0.6, 0.05, 60))),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(minutesCaption, style: small.copyWith(letterSpacing: 0)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        minutes,
                        style: TextStyle(color: auRust, fontSize: 24, fontWeight: FontWeight.w900, height: 1.2),
                      ),
                    ),
                  ],
                ),
              ),
              if (genre.isNotEmpty)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(genreCaption, textAlign: TextAlign.right, style: small.copyWith(letterSpacing: 0)),
                      Text(
                        genre,
                        textAlign: TextAlign.right,
                        style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return SceneFit(
      width: 340,
      child: Column(
        children: [
          SizedBox(
            height: 390,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 230,
                  height: 160,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: oklchColor(0.72, 0.06, 65), borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 120,
                  height: 110,
                  child: ScenePlay(
                    delay: 1100,
                    duration: 400,
                    curve: Curves.easeOut,
                    builder: (context, t) => Transform(
                      alignment: Alignment.bottomCenter,
                      transform: Matrix4.diagonal3Values(1, math.max(0.001, t), 1),
                      child: CustomPaint(painter: _FlapPainter(up: true)),
                    ),
                  ),
                ),
                // Down to the envelope's bottom, so the letter never shows below it
                Positioned(
                  left: 0,
                  right: 0,
                  top: -200,
                  bottom: 0,
                  child: ClipRect(
                    child: Stack(
                      children: [
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 144,
                          child: ScenePlay(
                            delay: 1500,
                            duration: 1100,
                            curve: const Cubic(0.3, 1.2, 0.5, 1),
                            builder: (context, t) => Transform.translate(offset: Offset(0, 300 * (1 - t)), child: paper),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(left: 0, right: 0, top: 230, height: 160, child: CustomPaint(painter: _PocketPainter())),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 230,
                  height: 110,
                  child: ScenePlay(
                    delay: 700,
                    duration: 400,
                    curve: Curves.easeIn,
                    builder: (context, t) => Transform(
                      alignment: Alignment.topCenter,
                      transform: Matrix4.diagonal3Values(1, math.max(0.001, 1 - t), 1),
                      child: CustomPaint(painter: _FlapPainter(up: false)),
                    ),
                  ),
                ),
                Positioned(
                  left: 140,
                  top: 306,
                  width: 60,
                  height: 60,
                  child: ScenePlay(
                    delay: 200,
                    duration: 500,
                    curve: Curves.linear,
                    builder: (context, t) {
                      // Swelling as it cracks, then gone (as the desktop app's au-crack)
                      final rise = Curves.ease.transform((t / 0.6).clamp(0.0, 1.0));
                      final go = Curves.ease.transform(((t - 0.6) / 0.4).clamp(0.0, 1.0));
                      final scale = t < 0.6 ? 1 + 0.15 * rise : 1.15 - 0.95 * go;
                      final turn = t < 0.6 ? 10 * rise : 10 * (1 - go);
                      return Opacity(
                        opacity: 1 - go,
                        child: Transform.rotate(
                          angle: turn * math.pi / 180,
                          child: Transform.scale(
                            scale: scale,
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  center: const Alignment(-0.2, -0.3),
                                  colors: [oklchColor(0.6, 0.18, 25), oklchColor(0.45, 0.16, 25)],
                                ),
                                boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 10, offset: Offset(0, 4))],
                              ),
                              child: _leaf(oklchColor(0.75, 0.15, 30), 30),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            line,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _white85, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _FlapPainter extends CustomPainter {
  final bool up;

  _FlapPainter({required this.up});

  @override
  void paint(Canvas canvas, Size size) {
    final path = up
        ? (Path()
            ..moveTo(0, size.height)
            ..lineTo(size.width / 2, 0)
            ..lineTo(size.width, size.height)
            ..close())
        : (Path()
            ..moveTo(0, 0)
            ..lineTo(size.width, 0)
            ..lineTo(size.width / 2, size.height)
            ..close());
    canvas.drawPath(path, Paint()..color = oklchColor(0.78, 0.06, 68));
  }

  @override
  bool shouldRepaint(_FlapPainter old) => old.up != up;
}

/// The envelope's front, cut in a V at its top
class _PocketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pocket = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height / 2)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 8)
      ..quadraticBezierTo(size.width, size.height, size.width - 8, size.height)
      ..lineTo(8, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - 8)
      ..close();
    canvas.drawShadow(pocket.shift(const Offset(0, 14)), Colors.black, 20, false);
    canvas.drawPath(pocket, Paint()..color = oklchColor(0.82, 0.06, 70));
  }

  @override
  bool shouldRepaint(_PocketPainter old) => false;
}
