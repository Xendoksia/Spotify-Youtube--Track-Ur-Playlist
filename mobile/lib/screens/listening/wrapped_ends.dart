/// The first and the last slides of the summary in each theme, as the desktop app's (api/wrapped_ends.py,
/// WrappedEnds.tsx). The classic and the stage theme open on a stage whose curtain draws back under a lit sign, the
/// analog on a sheet coming out of a typewriter and the sky on clouds parting before the moon or a sunrise, in turn,
/// over its own night sky. Each theme closes on a card of its own: the classic on a record's back sleeve, the stage on a backstage pass, the
/// analog on a newspaper's front page and the sky on a star chart. Each is drawn at one size and shrunk to the
/// slide's width, so both apps show one layout. The record slides out of its sleeve, the pass swings on its
/// lanyard, the paper spins in and the constellation is drawn between the stars.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/mood.dart';
import 'wrapped_scene.dart';


/// A row of a card that opens its song or artist when tapped
typedef EndRow = ({String name, String artist, String plays, VoidCallback open});

/// The themes that open on the curtain
const curtainThemes = {'classic', 'stage'};

const _serif = 'Playfair Display';

TextStyle _serifStyle(double size, int weight, Color color, {double? height}) => TextStyle(
    fontFamily: _serif,
    fontSize: size,
    fontWeight: FontWeight.values[(weight ~/ 100) - 1],
    fontVariations: [FontVariation('wght', weight.toDouble())],
    color: color,
    height: height);

/// A barcode's bars, the same for the same text (as the desktop app's)
Widget _barcode(String text, Color ink, double height) => SizedBox(
      height: height,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 26; i++) ...[
          Container(width: (1 + (text.codeUnitAt(i % text.length) * (i + 7)) % 3).toDouble(), color: ink),
          if (i < 25) const SizedBox(width: 2),
        ],
      ]),
    );

/// Comes in [delay] ms after the card, rising a little
Widget _rise(int delay, Widget child) => ScenePlay(
      delay: delay,
      duration: 380,
      builder: (context, t) =>
          Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child)),
    );

Widget _tap(VoidCallback open, Widget child) =>
    GestureDetector(behavior: HitTestBehavior.opaque, onTap: open, child: child);

// The curtain

/// The stage behind the first slide: a spotlight on its boards, and the curtain drawing back from the middle,
/// moved as a picture so nothing is painted again while it opens
class StageCurtain extends StatelessWidget {
  const StageCurtain({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth;
        final floor = box.maxHeight * 0.18;
        final beam = math.min(760.0, width * 0.94);
        Widget panel(bool left) => RepaintBoundary(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: left
                      ? const BorderRadius.only(bottomRight: Radius.circular(40))
                      : const BorderRadius.only(bottomLeft: Radius.circular(40)),
                  boxShadow: [BoxShadow(color: const Color(0x80000000), blurRadius: 24, offset: Offset(left ? 8 : -8, 0))],
                ),
                child: ClipRRect(
                  borderRadius: left
                      ? const BorderRadius.only(bottomRight: Radius.circular(40))
                      : const BorderRadius.only(bottomLeft: Radius.circular(40)),
                  child: const CustomPaint(painter: _FoldsPainter(), size: Size.infinite),
                ),
              ),
            );
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              top: 40,
              bottom: floor,
              left: (width - beam) / 2,
              width: beam,
              child: ClipPath(
                clipper: _BeamClipper(),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        oklchColor(0.97, 0.05, 90).withValues(alpha: 0.3),
                        oklchColor(0.97, 0.05, 90).withValues(alpha: 0.04),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: floor,
              child: const RepaintBoundary(child: CustomPaint(painter: _FloorPainter())),
            ),
            ScenePlay(
              delay: 200,
              duration: 1600,
              curve: const Cubic(0.6, 0, 0.2, 1),
              builder: (context, t) => Stack(children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: width / 2,
                  child: Transform.translate(offset: Offset(-0.54 * width / 2 * t, 0), child: panel(true)),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: width / 2,
                  child: Transform.translate(offset: Offset(0.54 * width / 2 * t, 0), child: panel(false)),
                ),
              ]),
            ),
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 70,
              child: RepaintBoundary(child: CustomPaint(painter: _ValancePainter())),
            ),
          ],
        );
      });
}

class _BeamClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width * 0.44, 0)
    ..lineTo(size.width * 0.56, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// The curtain's folds: a light, a dark and a middle stripe, over and over
class _FoldsPainter extends CustomPainter {
  const _FoldsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final light = Paint()..color = oklchColor(0.46, 0.18, 25);
    final dark = Paint()..color = oklchColor(0.34, 0.15, 25);
    final middle = Paint()..color = oklchColor(0.4, 0.17, 25);
    for (var x = 0.0; x < size.width; x += 26) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 10, size.height), light);
      canvas.drawRect(Rect.fromLTWH(x + 10, 0, 10, size.height), dark);
      canvas.drawRect(Rect.fromLTWH(x + 20, 0, 6, size.height), middle);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The stage's boards, in shadow under the curtain's edge
class _FloorPainter extends CustomPainter {
  const _FloorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = oklchColor(0.36, 0.06, 55));
    final seam = Paint()..color = oklchColor(0.3, 0.05, 55);
    for (var y = 14.0; y < size.height; y += 16) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2), seam);
    }
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, 48),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x8C000000), Color(0x00000000)],
          ).createShader(Rect.fromLTWH(0, 0, size.width, 48)));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The curtain's top: a band with scallops under it
class _ValancePainter extends CustomPainter {
  const _ValancePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRect(Rect.fromLTWH(0, 0, size.width, 30));
    for (var x = 20.0; x < size.width + 40; x += 40) {
      path.addOval(Rect.fromCircle(center: Offset(x, -6), radius: 26));
    }
    canvas.drawShadow(path, Colors.black, 6, false);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 30), Paint()..color = oklchColor(0.36, 0.15, 25));
    final scallop = Paint()..color = oklchColor(0.42, 0.17, 25);
    for (var x = 20.0; x < size.width + 40; x += 40) {
      canvas.drawCircle(Offset(x, -6), 26, scallop);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The lit sign with the period's name, its bulbs running round, and the line under it
class EndMarquee extends StatelessWidget {
  final String sign;
  final String caption;

  const EndMarquee({super.key, required this.sign, required this.caption});

  @override
  Widget build(BuildContext context) {
    Widget bulbs(bool back) => SceneLoop(
          period: const Duration(milliseconds: 1260),
          builder: (context, t) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 14; i++) ...[
                Opacity(
                  // Each bulb dims and lights again, the next a little later, as the desktop app's
                  opacity: 1 - 0.65 * (0.5 - 0.5 * math.cos(2 * math.pi * ((t - (back ? 13 - i : i) * 90 / 1260) % 1))),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: oklchColor(0.95, 0.12, 90),
                      boxShadow: [BoxShadow(color: oklchColor(0.9, 0.15, 85), blurRadius: 6)],
                    ),
                  ),
                ),
                if (i < 13) const SizedBox(width: 8),
              ],
            ],
          ),
        );
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: oklchColor(0.2, 0.04, 300),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(color: oklchColor(0.8, 0.14, 85), spreadRadius: 2),
                  BoxShadow(color: oklchColor(0.8, 0.14, 85).withValues(alpha: 0.4), blurRadius: 24, spreadRadius: 2),
                ],
              ),
              child: Column(
                children: [
                  bulbs(false),
                  const SizedBox(height: 6),
                  Text(sign,
                      style: TextStyle(
                          color: oklchColor(0.95, 0.1, 90), fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 3.96)),
                  const SizedBox(height: 6),
                  bulbs(true),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(caption,
                style: TextStyle(color: oklchColor(0.92, 0.06, 90), fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.9)),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

// The analog intro

/// How long a letter takes to type, and when the first is typed (the sound, data/effects.dart, keeps to them)
const typeMs = 38;
const typeStartMs = 400;

/// A sheet typed out a letter at a time while it comes up out of a typewriter, a caret at the letter being typed:
/// the period's name, the big number and the lines under it (api/wrapped_ends.py typewriter)
class EndTypewriter extends StatelessWidget {
  final List<({String text, double size, bool bold, bool gap})> lines;

  const EndTypewriter({super.key, required this.lines});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.22, 0.02, 260);
    final total = lines.fold<int>(0, (n, line) => n + line.text.length);
    Widget key() => Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(center: const Alignment(-0.2, -0.3), colors: [oklchColor(0.95, 0.01, 90), oklchColor(0.75, 0.01, 90)]),
            boxShadow: [
              BoxShadow(color: oklchColor(0.25, 0.01, 260), spreadRadius: 2),
              BoxShadow(color: oklchColor(0.2, 0, 0), offset: const Offset(0, 2)),
            ],
          ),
        );
    Widget keys(int count) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < count; i++) ...[key(), if (i < count - 1) const SizedBox(width: 8)],
        ]);
    final machine = Container(
      width: 350,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20), bottom: Radius.circular(14)),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.3, 0.05, 160), oklchColor(0.2, 0.04, 160)]),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 22))],
      ),
      child: Column(children: [
        Container(
          width: 270,
          height: 18,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.25, 0, 0), oklchColor(0.12, 0, 0)]),
          ),
        ),
        keys(10),
        const SizedBox(height: 8),
        Padding(padding: const EdgeInsets.only(left: 14), child: keys(9)),
        const SizedBox(height: 10),
        Container(
          width: 170,
          height: 18,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            gradient: RadialGradient(center: const Alignment(0, -0.4), radius: 4, colors: [oklchColor(0.95, 0.01, 90), oklchColor(0.75, 0.01, 90)]),
            boxShadow: [BoxShadow(color: oklchColor(0.2, 0, 0), offset: const Offset(0, 2))],
          ),
        ),
      ]),
    );
    return SceneFit(
      width: 350,
      child: ScenePlay(
        delay: typeStartMs,
        duration: math.max(1, total) * typeMs,
        curve: Curves.linear,
        builder: (context, t) {
          final typed = (t * total).floor();
          var left = typed;
          final rows = <Widget>[];
          for (final line in lines) {
            final shown = left.clamp(0, line.text.length);
            final typing = left > 0 && left <= line.text.length && typed < total;
            left -= line.text.length;
            final style = TextStyle(
                fontFamily: 'Courier Prime',
                fontSize: line.size,
                fontWeight: line.bold ? FontWeight.w700 : FontWeight.w400,
                color: ink,
                height: 1.2);
            rows.add(Padding(
              padding: EdgeInsets.only(bottom: line.gap ? 14 : 4),
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: shown == 0 ? ' ' : line.text.substring(0, shown)),
                  if (typing)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: SceneLoop(
                        period: const Duration(milliseconds: 700),
                        builder: (context, blink) => Opacity(
                          opacity: blink < 0.5 ? 0.75 : 0,
                          child: Container(width: line.size * 0.55, height: line.size, margin: const EdgeInsets.only(left: 1), color: ink),
                        ),
                      ),
                    ),
                ]),
                style: style,
              ),
            ));
          }
          return Column(
            children: [
              Transform.translate(
                offset: Offset(0, 60 * (1 - t)),
                child: Container(
                  width: 300,
                  constraints: const BoxConstraints(minHeight: 270),
                  padding: const EdgeInsets.fromLTRB(40, 26, 22, 40),
                  decoration: BoxDecoration(
                    color: oklchColor(0.97, 0.012, 90),
                    boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 20, offset: Offset(0, 10))],
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // The margin's red line
                      Positioned(
                          left: -10, top: -26, bottom: -40, child: Container(width: 1, color: oklchColor(0.8, 0.08, 20).withValues(alpha: 0.5))),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
                    ],
                  ),
                ),
              ),
              Transform.translate(offset: const Offset(0, -30), child: machine),
            ],
          );
        },
      ),
    );
  }
}

// The sky theme's night and first slide

/// A star field's stars as shares of its width and height, the same as the desktop app's for the same seed
/// (WrappedEnds.tsx skyStars): a radius, a light, and every tenth one twinkles
List<({double x, double y, double r, double o, bool twinkle})> skyStars(int count, int seed) {
  var state = seed;
  double draw() => (state = (state * 48271) % 2147483647) / 2147483647;
  // The first few draws of a small seed are small too
  for (var i = 0; i < 3; i++) {
    draw();
  }
  return [
    for (var i = 0; i < count; i++)
      (() {
        final x = draw(), y = draw();
        final r = const [0.6, 0.8, 1.0, 1.2, 1.6][(draw() * 5).floor()];
        return (x: x, y: y, r: r, o: 0.35 + draw() * 0.6, twinkle: i % 10 == 0);
      })(),
  ];
}

/// The stars that stay still, or (twinkling) only those that twinkle at the time [t] of their 2.6 s turn
class _StarsPainter extends CustomPainter {
  final List<({double x, double y, double r, double o, bool twinkle})> stars;
  final double height;
  final double? t;

  _StarsPainter(this.stars, this.height, [this.t]);

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, star) in stars.indexed) {
      if (star.twinkle != (t != null)) continue;
      var light = star.o;
      if (t != null) {
        // Dims to a quarter halfway through its turn, each a little later than the one before
        final phase = (t! - (i % 7) * 400 / 2600) % 1;
        light = star.o * (1 - 0.75 * (0.5 - 0.5 * math.cos(2 * math.pi * phase)));
      }
      canvas.drawCircle(Offset(star.x * size.width, star.y * height * size.height), star.r,
          Paint()..color = Colors.white.withValues(alpha: light));
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) => old.t != t;
}

Widget _starField(int count, int seed, {double height = 1}) {
  final stars = skyStars(count, seed);
  return Stack(fit: StackFit.expand, children: [
    RepaintBoundary(child: CustomPaint(painter: _StarsPainter(stars, height))),
    RepaintBoundary(
      child: SceneLoop(
        period: const Duration(milliseconds: 2600),
        builder: (context, t) => CustomPaint(painter: _StarsPainter(stars, height, t)),
      ),
    ),
  ]);
}

Widget _moonDisc(double size, {double glow = 40}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(center: const Alignment(-0.2, -0.24), colors: [oklchColor(0.98, 0.03, 95), oklchColor(0.86, 0.04, 90)]),
        boxShadow: [
          BoxShadow(color: oklchColor(0.9, 0.06, 95).withValues(alpha: 0.6), blurRadius: glow),
          BoxShadow(color: oklchColor(0.85, 0.06, 95).withValues(alpha: 0.35), blurRadius: glow * 3),
        ],
      ),
    );

/// The sky's colors in its two looks, top to bottom
List<Color> skyColors(String look) => look == 'dawn'
    ? [oklchColor(0.2, 0.06, 268), oklchColor(0.11, 0.04, 285)]
    : [oklchColor(0.24, 0.06, 262), oklchColor(0.13, 0.04, 280)];

/// The sky theme behind every slide in its look this time (skyLookOf): a moonlit night with clouds drifting by, or
/// the night with the milky way across it. The moon stays out of the first slide, which has its own. Only the
/// stars and the small clouds move, the sky itself stands still
class SkyBackdrop extends StatelessWidget {
  final String look;
  final bool moon;

  const SkyBackdrop({super.key, required this.look, required this.moon});

  @override
  Widget build(BuildContext context) {
    final dawn = look == 'dawn';
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      Widget wisp(double top, double left, double width, double height, int seconds) => Positioned(
            top: h * top,
            left: w * left,
            width: width,
            height: height,
            child: SceneLoop(
              period: Duration(seconds: seconds * 2),
              builder: (context, t) => Transform.translate(
                offset: Offset(60 * (t < 0.5 ? t * 2 : 2 - t * 2), 0),
                // A round glow stretched to the wisp's width
                child: Transform.scale(
                  scaleX: width / height,
                  child: Center(
                    child: SizedBox(
                      width: height,
                      height: height,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [
                            oklchColor(0.75, 0.03, 270).withValues(alpha: 0.25),
                            oklchColor(0.75, 0.03, 270).withValues(alpha: 0),
                          ], stops: const [0, 0.7]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
      return DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: skyColors(look))),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            if (dawn)
              Positioned(
                top: h * 0.31,
                left: -w * 0.3,
                width: w * 1.65,
                height: h * 0.22,
                child: Transform.rotate(
                  angle: -28 * math.pi / 180,
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(colors: [oklchColor(0.7, 0.05, 270).withValues(alpha: 0.22), oklchColor(0.7, 0.05, 270).withValues(alpha: 0)]),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(child: _starField(dawn ? 140 : 60, dawn ? 21 : 41)),
            if (!dawn) ...[
              Positioned(
                top: 70,
                right: 34,
                child: AnimatedOpacity(opacity: moon ? 1 : 0, duration: const Duration(milliseconds: 600), child: _moonDisc(64)),
              ),
              wisp(0.12, -0.15, 300, 70, 44),
              wisp(0.39, 0.41, 320, 80, 55),
              wisp(0.73, -0.23, 360, 90, 48),
            ],
          ],
        ),
      );
    });
  }
}

/// Paints the sky theme's night still, for a story picture: its colors and its stars
void paintSky(Canvas canvas, Size size, String look) {
  final rect = Offset.zero & size;
  canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: skyColors(look)).createShader(rect));
  final dawn = look == 'dawn';
  for (final star in skyStars(dawn ? 140 : 60, dawn ? 21 : 41)) {
    canvas.drawCircle(Offset(star.x * size.width, star.y * size.height), star.r * size.width / 390,
        Paint()..color = Colors.white.withValues(alpha: star.o));
  }
}

/// Where a cloud bank's puffs sit, in its 320 by 200 box (as the desktop app's)
const _cloudPuffs = [
  (30.0, 119.0, 42.0), (67.0, 118.0, 45.0), (104.0, 119.0, 42.0), (141.0, 120.0, 40.0), (179.0, 120.0, 42.0),
  (216.0, 121.0, 36.0), (253.0, 119.0, 43.0), (290.0, 118.0, 48.0), (56.0, 82.0, 50.0), (112.0, 83.0, 47.0),
  (151.0, 83.0, 47.0), (210.0, 85.0, 37.0), (270.0, 82.0, 52.0),
];

/// A soft cloud bank lit from above by the moon, fading out at its foot
class _CloudPainter extends CustomPainter {
  final Color shade;

  const _CloudPainter(this.shade);

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.saveLayer(box.inflate(60), Paint());
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [oklchColor(0.9, 0.03, 270), shade],
        stops: const [0.15, 0.8],
      ).createShader(box);
    for (final (x, y, r) in _cloudPuffs) {
      canvas.drawCircle(Offset(x, y), r, fill);
    }
    canvas.drawRect(
        box.inflate(60),
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Colors.white, Color(0x00FFFFFF)],
            stops: [0, 0.55, 1],
          ).createShader(box));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The hills the sun comes up behind, the far ones lighter
class _HillsPainter extends CustomPainter {
  const _HillsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 390, sy = size.height / 230;
    Path hill(double start, List<(double, double, double, double)> curves) {
      final path = Path()..moveTo(0, start * sy);
      for (final (cx, cy, x, y) in curves) {
        path.quadraticBezierTo(cx * sx, cy * sy, x * sx, y * sy);
      }
      return path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
    }

    // The desktop app's "M0 90 Q70 50 140 80 T280 70 T390 60" and "M0 140 Q90 100 190 130 T390 115", with the
    // smooth curves' reflected control points written out
    canvas.drawPath(hill(90, [(70, 50, 140, 80), (210, 110, 280, 70), (350, 30, 390, 60)]), Paint()..color = oklchColor(0.22, 0.05, 300));
    canvas.drawPath(hill(140, [(90, 100, 190, 130), (290, 160, 390, 115)]), Paint()..color = oklchColor(0.15, 0.04, 290));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The sky theme's first slide: the clouds part before a full moon, or the sun comes up over the hills while the
/// stars fade
class SkyIntro extends StatelessWidget {
  final String look;

  const SkyIntro({super.key, required this.look});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        if (look == 'dawn') {
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  oklchColor(0.16, 0.05, 275),
                  oklchColor(0.24, 0.08, 290),
                  oklchColor(0.42, 0.12, 330),
                  oklchColor(0.68, 0.14, 45),
                  oklchColor(0.8, 0.12, 75),
                ],
                stops: const [0, 0.35, 0.58, 0.72, 0.8],
              ),
            ),
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned.fill(
                child: ScenePlay(
                  delay: 600,
                  duration: 2600,
                  curve: Curves.easeIn,
                  builder: (context, t) => Opacity(opacity: 1 - 0.75 * t, child: _starField(60, 9, height: 0.45)),
                ),
              ),
              Positioned(
                top: h * 0.68,
                left: w / 2 - 75,
                child: ScenePlay(
                  delay: 200,
                  duration: 2600,
                  curve: const Cubic(0.3, 0.7, 0.3, 1),
                  builder: (context, t) => Transform.translate(
                    offset: Offset(0, 200 * (1 - t)),
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [oklchColor(0.97, 0.08, 95), oklchColor(0.88, 0.15, 75)]),
                        boxShadow: [
                          BoxShadow(color: oklchColor(0.85, 0.16, 70).withValues(alpha: 0.8), blurRadius: 80),
                          BoxShadow(color: oklchColor(0.8, 0.15, 60).withValues(alpha: 0.5), blurRadius: 180),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(left: 0, right: 0, bottom: 0, height: h * 0.27, child: const CustomPaint(painter: _HillsPainter())),
            ]),
          );
        }
        // Each bank starts over the middle and draws back 160 px, stopping 20 px clear of the moon on any screen
        Widget bank(bool left, double top, Color shade, double opacity, int delay) => Positioned(
              top: h * top,
              left: left ? w / 2 - 240 : null,
              right: left ? null : w / 2 - 240,
              child: ScenePlay(
                delay: delay,
                duration: 2400,
                curve: const Cubic(0.5, 0, 0.2, 1),
                builder: (context, t) => Transform.translate(
                  offset: Offset((left ? -1 : 1) * 160 * t, 0),
                  child: Opacity(
                    opacity: opacity,
                    child: RepaintBoundary(child: CustomPaint(size: const Size(320, 200), painter: _CloudPainter(shade))),
                  ),
                ),
              ),
            );
        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(top: h * 0.12, left: w / 2 - 60, child: _moonDisc(120, glow: 60)),
          bank(true, 0.08, oklchColor(0.55, 0.05, 275), 1, 200),
          bank(false, 0.14, oklchColor(0.5, 0.05, 280), 1, 300),
          bank(true, 0.71, oklchColor(0.42, 0.05, 280), 0.85, 450),
          bank(false, 0.77, oklchColor(0.4, 0.05, 285), 0.8, 550),
        ]);
      });
}

// The classic close

/// A record's back sleeve with the period on it, the top songs on side A and the top artists on side B, the record
/// sliding up out of it
class EndSleeve extends StatelessWidget {
  final String label;
  final String code;
  final List<String> title;
  final String line;
  final String aTitle;
  final String bTitle;
  final List<EndRow> a;
  final List<EndRow> b;
  final List<(String, String)> notes;

  const EndSleeve(
      {super.key,
      required this.label,
      required this.code,
      required this.title,
      required this.line,
      required this.aTitle,
      required this.bTitle,
      required this.a,
      required this.b,
      required this.notes});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.28, 0.05, 40);
    final small = TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.6);
    Widget side(String title, List<EndRow> rows, String letter, int start) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.only(bottom: 3),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ink, width: 1.5))),
              child: Text(title, style: small),
            ),
            for (final (i, row) in rows.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: _rise(
                  start + i * 90,
                  _tap(
                    row.open,
                    Row(children: [
                      SizedBox(width: 28, child: Text('$letter${i + 1}', style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w800, height: 1.25))),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: row.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            if (row.artist.isNotEmpty) TextSpan(text: '  ·  ${row.artist}'),
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: ink, fontSize: 13, height: 1.25),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(row.plays, style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700, height: 1.25)),
                    ]),
                  ),
                ),
              ),
          ],
        );
    final card = Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        color: oklchColor(0.93, 0.035, 80),
        borderRadius: BorderRadius.circular(6),
        boxShadow: sceneShadow,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The ring a record wears into its sleeve
          Positioned.fill(
            child: Center(
              child: Container(
                width: 290,
                height: 290,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: oklchColor(0.85, 0.04, 75).withValues(alpha: 0.5), width: 10),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text(label, style: small), Text('$code · STEREO', style: small)],
              ),
              const SizedBox(height: 12),
              for (final word in title)
                Text(word, style: TextStyle(color: ink, fontSize: 40, fontWeight: FontWeight.w900, height: 0.95)),
              const SizedBox(height: 6),
              Text(line, style: TextStyle(color: ink, fontSize: 13)),
              const SizedBox(height: 12),
              side(aTitle, a, 'A', 700),
              const SizedBox(height: 12),
              side(bTitle, b, 'B', 1200),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.only(top: 10),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: ink, width: 1.5))),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (name, value) in notes)
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                TextSpan(text: ' $value'),
                              ]),
                              style: TextStyle(color: ink, fontSize: 12, height: 1.35),
                            ),
                        ],
                      ),
                    ),
                    _barcode(code, ink, 34),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return SceneFit(
      width: 350,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 25,
            child: ScenePlay(
              delay: 300,
              duration: 1200,
              curve: const Cubic(0.3, 0.8, 0.3, 1),
              builder: (context, t) => Transform.translate(
                offset: Offset(0, 110 * (1 - t)),
                child: const RepaintBoundary(child: CustomPaint(size: Size(300, 300), painter: _DiscPainter())),
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.only(top: 70), child: card),
        ],
      ),
    );
  }
}

/// The record: its grooves and its label
class _DiscPainter extends CustomPainter {
  const _DiscPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    canvas.drawCircle(middle, size.width / 2, Paint()..color = oklchColor(0.14, 0, 0));
    final groove = Paint()
      ..color = oklchColor(0.2, 0, 0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var r = 46.0; r < size.width / 2; r += 3) {
      canvas.drawCircle(middle, r, groove);
    }
    canvas.drawCircle(middle, 44, Paint()..color = oklchColor(0.15, 0, 0));
    canvas.drawCircle(middle, 40, Paint()..color = oklchColor(0.62, 0.17, 30));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// The stage close

/// A backstage pass swinging on its lanyard, a sheen running over its laminate: the top artist as the headliner,
/// the others in the lineup and the top songs as the setlist
class EndPass extends StatelessWidget {
  final String head;
  final String tour;
  final String badge;
  final String starLabel;
  final Widget Function(double size) starPhoto;
  final String starName;
  final String starPlays;
  final VoidCallback openStar;
  final String lineupLabel;
  final List<(Widget Function(double size), EndRow)> lineup;
  final String setlistLabel;
  final List<EndRow> setlist;
  final String minutesLabel;
  final String minutes;
  final String genre;
  final String line;

  const EndPass(
      {super.key,
      required this.head,
      required this.tour,
      required this.badge,
      required this.starLabel,
      required this.starPhoto,
      required this.starName,
      required this.starPlays,
      required this.openStar,
      required this.lineupLabel,
      required this.lineup,
      required this.setlistLabel,
      required this.setlist,
      required this.minutesLabel,
      required this.minutes,
      required this.genre,
      required this.line});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.25, 0.04, 290);
    final accent = oklchColor(0.55, 0.2, 340);
    final faint = oklchColor(0.45, 0.03, 290);
    final label = TextStyle(color: oklchColor(0.5, 0.03, 290), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.4);
    final body = TextStyle(color: ink, fontSize: 13);
    final card = Container(
      width: 330,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: oklchColor(0.97, 0.01, 300),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 48, offset: Offset(0, 24))],
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
                color: oklchColor(0.32, 0.12, 295),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(head,
                              style: TextStyle(color: oklchColor(0.85, 0.1, 340), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.76)),
                          Text(tour,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: oklchColor(0.62, 0.2, 340), borderRadius: BorderRadius.circular(4)),
                      child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
              _tap(
                openStar,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      sceneCover(starPhoto, 84, 100, 8),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(starLabel, style: label.copyWith(color: accent, fontSize: 11)),
                            const SizedBox(height: 2),
                            Text(starName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: ink, fontSize: 24, fontWeight: FontWeight.w800, height: 1.05)),
                            const SizedBox(height: 2),
                            Text(starPlays, style: body),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (lineup.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(lineupLabel, style: label),
                      for (final (photo, row) in lineup)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: _tap(
                            row.open,
                            Row(children: [
                              sceneCover(photo, 26, 26, 4),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(row.name,
                                    maxLines: 1, overflow: TextOverflow.ellipsis, style: body.copyWith(fontWeight: FontWeight.w600)),
                              ),
                              Text(row.plays, style: body.copyWith(fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ),
                    ],
                  ),
                ),
              // The setlist under a dashed line
              Row(children: [
                for (var i = 0; i < 40; i++)
                  Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 1.5), color: oklchColor(0.8, 0.02, 290))),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(setlistLabel, style: label),
                    for (final (i, row) in setlist.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: _tap(
                          row.open,
                          Row(children: [
                            SizedBox(width: 18, child: Text('${i + 1}', style: body.copyWith(color: accent, fontWeight: FontWeight.w800))),
                            Expanded(
                              child: Text.rich(
                                TextSpan(children: [
                                  TextSpan(text: row.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  TextSpan(text: ' ${row.artist}', style: TextStyle(color: faint)),
                                ]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: body,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(row.plays, style: body.copyWith(fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(minutesLabel, style: label),
                        Text(minutes, style: TextStyle(color: ink, fontSize: 22, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const Spacer(),
                    if (genre.isNotEmpty)
                      sceneTurned(
                        -8,
                        Container(
                          constraints: const BoxConstraints(maxWidth: 110),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(border: Border.all(color: accent, width: 2), borderRadius: BorderRadius.circular(6)),
                          child: Text(genre,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    const SizedBox(width: 8),
                    _barcode(tour, ink, 30),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            top: 8,
            left: 143,
            child: Container(
              width: 44,
              height: 8,
              decoration: BoxDecoration(color: oklchColor(0.3, 0.03, 290).withValues(alpha: 0.35), borderRadius: BorderRadius.circular(4)),
            ),
          ),
          // The laminate's sheen going over now and then
          Positioned.fill(
            child: IgnorePointer(
              child: SceneLoop(
                period: const Duration(milliseconds: 4000),
                builder: (context, t) => FractionalTranslation(
                  translation: Offset(-1.05 + 2.1 * t, 0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: const Alignment(-1, -0.6),
                        end: const Alignment(1, 0.6),
                        colors: [
                          Colors.transparent,
                          Colors.white.withValues(alpha: 0.35),
                          oklchColor(0.85, 0.1, 200).withValues(alpha: 0.25),
                          Colors.transparent,
                        ],
                        stops: const [0.38, 0.47, 0.5, 0.6],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return SceneFit(
      width: 330,
      child: Column(
        children: [
          SizedBox(
            height: 70,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  width: 46,
                  height: 82,
                  color: oklchColor(0.62, 0.2, 340),
                  alignment: const Alignment(0, -0.4),
                  child: const RotatedBox(
                    quarterTurns: 1,
                    child: Text('SONGLOG',
                        style: TextStyle(color: Color(0xD9FFFFFF), fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
                  ),
                ),
              ],
            ),
          ),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // Swinging from the clip above it
              SceneLoop(
                period: const Duration(milliseconds: 4800),
                builder: (context, t) {
                  final swing = Curves.easeInOut.transform(t < 0.5 ? t * 2 : 2 - t * 2);
                  return Transform(
                    alignment: Alignment.topCenter,
                    origin: const Offset(0, -70),
                    transform: Matrix4.rotationZ((-1.5 + 3 * swing) * math.pi / 180),
                    child: card,
                  );
                },
              ),
              Positioned(
                top: -10,
                child: Container(
                  width: 30,
                  height: 26,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(
                        begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oklchColor(0.85, 0, 0), oklchColor(0.6, 0, 0)]),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(line, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xBFFFFFFF), fontSize: 13)),
        ],
      ),
    );
  }
}

// The analog close

/// A newspaper's front page spinning in: the top artist's race as the headline over its photo, the top songs and
/// artists in two columns and the period's number in a box
class EndNewspaper extends StatelessWidget {
  final String name;
  final String date;
  final String issue;
  final String price;
  final String headline;
  final Widget Function(double size) photo;
  final VoidCallback openPhoto;
  final String caption;
  final String songsTitle;
  final String artistsTitle;
  final List<EndRow> songs;
  final List<EndRow> artists;
  final String numberTitle;
  final String number;
  final String weatherTitle;
  final String weather;
  final String weatherText;
  final String line;

  const EndNewspaper(
      {super.key,
      required this.name,
      required this.date,
      required this.issue,
      required this.price,
      required this.headline,
      required this.photo,
      required this.openPhoto,
      required this.caption,
      required this.songsTitle,
      required this.artistsTitle,
      required this.songs,
      required this.artists,
      required this.numberTitle,
      required this.number,
      required this.weatherTitle,
      required this.weather,
      required this.weatherText,
      required this.line});

  @override
  Widget build(BuildContext context) {
    final ink = oklchColor(0.2, 0.01, 60);
    final faint = oklchColor(0.45, 0.01, 60);
    final small = TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.4);
    Widget column(String title, List<EndRow> rows) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.only(bottom: 2),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ink))),
                child: Text(title, style: small),
              ),
              for (final (i, row) in rows.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: _tap(
                    row.open,
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: ' ${row.name} '),
                        TextSpan(text: row.plays, style: TextStyle(color: faint)),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: ink, fontSize: 12.5, height: 1.3),
                    ),
                  ),
                ),
            ],
          ),
        );
    final paper = Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(color: oklchColor(0.94, 0.015, 90), boxShadow: sceneShadow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ink))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final text in [date, issue, if (price.isNotEmpty) price])
                  Flexible(
                    child: Text(text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: ink, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.76)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Text(name, textAlign: TextAlign.center, maxLines: 1, style: _serifStyle(33, 900, ink, height: 1)),
          const SizedBox(height: 9),
          Container(height: 1, color: ink),
          const SizedBox(height: 1),
          Container(height: 1, color: ink),
          const SizedBox(height: 9),
          Text(headline, style: _serifStyle(26, 700, ink, height: 1.08)),
          const SizedBox(height: 9),
          _tap(
            openPhoto,
            ColorFiltered(
              // Grey and a little harder, as newsprint
              colorFilter: const ColorFilter.matrix([
                0.2465, 0.8303, 0.0837, 0, -19.1, //
                0.2465, 0.8303, 0.0837, 0, -19.1,
                0.2465, 0.8303, 0.0837, 0, -19.1,
                0, 0, 0, 1, 0,
              ]),
              child: sceneCover(photo, 330, 150, 0),
            ),
          ),
          const SizedBox(height: 4),
          Text(caption, style: TextStyle(color: ink, fontSize: 11, fontStyle: FontStyle.italic)),
          const SizedBox(height: 9),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [column(songsTitle, songs), const SizedBox(width: 12), column(artistsTitle, artists)],
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(border: Border.all(color: ink, width: 1.5)),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(numberTitle, style: small),
                        FittedBox(fit: BoxFit.scaleDown, child: Text(number, style: _serifStyle(26, 900, ink))),
                      ],
                    ),
                  ),
                  if (weather.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Container(width: 1, color: ink),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(weatherTitle, style: small),
                          Text(weather,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w700)),
                          Text(weatherText, style: TextStyle(color: ink, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.only(top: 5),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: ink))),
            child: Text(line, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 11)),
          ),
        ],
      ),
    );
    return SceneFit(
      width: 358,
      child: ScenePlay(
        delay: 100,
        duration: 900,
        curve: const Cubic(0.2, 0.9, 0.3, 1.1),
        builder: (context, t) => Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: (-200 + 198.8 * t) * math.pi / 180,
            child: Transform.scale(scale: 0.2 + 0.8 * t, child: paper),
          ),
        ),
      ),
    );
  }
}

// The sky close

/// Where the chart's bright stars shine, the first at the top, in its 340 px square (as the desktop app's)
const chartStars = [Offset(170, 90), Offset(252, 158), Offset(208, 252), Offset(100, 222), Offset(88, 128)];
const _chart = 340.0;
const _chartReach = 148.0;
const chartDim = 140;

/// The chart's dim stars, one per artist after the top five (at most chartDim), spread over its circle the same
/// way every time by the generator the desktop app's api/wrapped_ends.py dim_stars runs: x, y, radius and light
List<(double, double, double, double)> dimStars(int count) {
  var state = 12345;
  double draw() {
    state = (state * 1103515245 + 12345) % 2147483648;
    return state / 2147483648;
  }

  double tenth(double v, int places) {
    final scale = math.pow(10, places);
    return (v * scale).round() / scale;
  }

  final stars = <(double, double, double, double)>[];
  const middle = _chart / 2;
  while (stars.length < math.min(count, chartDim)) {
    final x = draw() * 2 - 1, y = draw() * 2 - 1;
    final size = draw(), light = draw();
    if (x * x + y * y > 1) continue;
    stars.add((tenth(middle + x * _chartReach, 1), tenth(middle + y * _chartReach, 1), tenth(0.7 + size * 0.6, 2), tenth(0.3 + light * 0.45, 2)));
  }
  return stars;
}

/// The top artists as the bright stars of a chart, as bright as their plays and joined into a constellation, the
/// period's other artists as the dim ones, and the top songs under it
class EndStarMap extends StatelessWidget {
  final String title;
  final String text;

  /// The top artists' names, plays and the radius of their star
  final List<({String name, String plays, double size, VoidCallback open})> stars;
  final int dim;
  final String songsTitle;
  final List<EndRow> songs;
  final String minutesCaption;
  final int minutes;
  final String Function(int) number;
  final String genreCaption;
  final String genre;

  const EndStarMap(
      {super.key,
      required this.title,
      required this.text,
      required this.stars,
      required this.dim,
      required this.songsTitle,
      required this.songs,
      required this.minutesCaption,
      required this.minutes,
      required this.number,
      required this.genreCaption,
      required this.genre});

  @override
  Widget build(BuildContext context) {
    final shown = stars.take(chartStars.length).toList();
    final small = TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.w600);
    return SceneFit(
      width: _chart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(color: oklchColor(0.9, 0.08, 275), fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.9)),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13)),
          const SizedBox(height: 12),
          SizedBox(
            width: _chart,
            height: _chart,
            child: ScenePlay(
              delay: 0,
              duration: 3700,
              curve: Curves.linear,
              builder: (context, t) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _ChartPainter(dimStars(dim), [for (final s in shown) s.size], t * 3700)),
                  ),
                  for (final (i, star) in shown.indexed)
                    Positioned(
                      left: chartStars[i].dx - 80,
                      top: chartStars[i].dy + star.size + 2,
                      width: 160,
                      child: Opacity(
                        opacity: ((t * 3700 - 400 - i * 180) / 500).clamp(0.0, 1.0),
                        child: _tap(
                          star.open,
                          Column(
                            children: [
                              Text(star.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                              Text(star.plays, style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 10.5)),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(songsTitle, style: small.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.1)),
          for (final row in songs)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _tap(
                row.open,
                Row(children: [
                  const CustomPaint(size: Size(12, 12), painter: _SparklePainter()),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: row.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: ' ${row.artist}', style: TextStyle(color: Colors.white.withValues(alpha: 0.65))),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(row.plays, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.14)))),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(minutesCaption, style: small),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: minutes.toDouble()),
                      duration: const Duration(milliseconds: 1800),
                      curve: const Interval(0.5, 1, curve: Curves.easeOutCubic),
                      builder: (context, value, _) => Text(number(value.round()),
                          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                if (genre.isNotEmpty)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(genreCaption, style: small),
                        Text(genre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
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

/// A small four pointed star before each of the chart's songs
class _SparklePainter extends CustomPainter {
  const _SparklePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(6, 0)
      ..quadraticBezierTo(7, 5, 12, 6)
      ..quadraticBezierTo(7, 7, 6, 12)
      ..quadraticBezierTo(5, 7, 0, 6)
      ..quadraticBezierTo(5, 5, 6, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = oklchColor(0.92, 0.1, 95));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The chart: its sky, rings and ticks, the dim stars coming out, the constellation drawn from star to star and the
/// bright stars, by the time [ms] since it began
class _ChartPainter extends CustomPainter {
  final List<(double, double, double, double)> dim;
  final List<double> sizes;
  final double ms;

  _ChartPainter(this.dim, this.sizes, this.ms);

  @override
  void paint(Canvas canvas, Size size) {
    const middle = Offset(_chart / 2, _chart / 2);
    canvas.drawCircle(middle, 160, Paint()..color = oklchColor(0.18, 0.05, 270));
    final faint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..style = PaintingStyle.stroke;
    for (final r in [40.0, 80.0, 120.0, 160.0]) {
      canvas.drawCircle(middle, r, faint);
    }
    for (var i = 0; i < 12; i++) {
      final a = i * 30 * math.pi / 180;
      canvas.drawLine(middle, middle + Offset(160 * math.cos(a), 160 * math.sin(a)), faint);
    }
    final tick = Paint()..color = Colors.white.withValues(alpha: 0.35);
    for (var i = 0; i < 60; i++) {
      final a = i * 6 * math.pi / 180;
      final inner = i % 5 == 0 ? 146.0 : 152.0;
      canvas.drawLine(middle + Offset(160 * math.cos(a), 160 * math.sin(a)), middle + Offset(inner * math.cos(a), inner * math.sin(a)), tick);
    }
    for (final (i, (x, y, r, o)) in dim.indexed) {
      final shown = ((ms - 200 - (i % 20) * 40) / 600).clamp(0.0, 1.0);
      if (shown > 0) canvas.drawCircle(Offset(x, y), r, Paint()..color = Colors.white.withValues(alpha: o * shown));
    }
    final points = [for (var i = 0; i < sizes.length; i++) chartStars[i]];
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      if (points.length > 2) path.close();
      final drawn = Curves.easeOut.transform(((ms - 1300) / 2400).clamp(0.0, 1.0));
      if (drawn > 0) {
        final line = Paint()
          ..color = oklchColor(0.85, 0.08, 95).withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        final metrics = path.computeMetrics().toList();
        final total = metrics.fold<double>(0, (n, m) => n + m.length);
        var left = total * drawn;
        for (final metric in metrics) {
          canvas.drawPath(metric.extractPath(0, math.min(left, metric.length)), line);
          left -= metric.length;
          if (left <= 0) break;
        }
      }
    }
    for (final (i, r) in sizes.indexed) {
      final shown = ((ms - 400 - i * 180) / 500).clamp(0.0, 1.0);
      if (shown == 0) continue;
      canvas.drawCircle(chartStars[i], r * 2.6, Paint()..color = oklchColor(0.92, 0.1, 95).withValues(alpha: 0.18 * shown));
      canvas.drawCircle(chartStars[i], r, Paint()..color = oklchColor(0.97, 0.06, 95).withValues(alpha: shown));
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.ms != ms;
}
