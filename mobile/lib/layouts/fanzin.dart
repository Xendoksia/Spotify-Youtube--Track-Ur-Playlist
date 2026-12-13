/// The Zine layout (canvas "düzen temaları", Fanzin), as the desktop app's layouts/fanzin.css and fanzin.tsx: a
/// nineties photocopied zine. Cards are cut paper taped on at a slight tilt, titles pasted together from cut out
/// words, numbers big and condensed and underlined in marker, the number ones circled, the lists' bars highlighter
/// strokes behind the names and the hours drawn by hand with an arrow and a note at the busiest. The pictures stay as
/// they are in a photocopied frame.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const cutFont = 'Anton';
const markerFont = 'SedgwickAve';

/// The layout's colors, given to the pages it dresses as a theme extension
class FanzinColors extends ThemeExtension<FanzinColors> {
  final Color ground;
  final Color paper;
  final Color ink;
  final Color tape;
  final Color muted;
  final Color grid;
  final Color added;
  final Color removed;

  /// The page's color, the third kind of cut out word, the marker and the columns
  final Color mood;

  const FanzinColors({
    required this.ground,
    required this.paper,
    required this.ink,
    required this.tape,
    required this.muted,
    required this.grid,
    required this.added,
    required this.removed,
    required this.mood,
  });

  /// The colors made so far, by the page's color in steps: a new period with a cover of nearly the same color keeps
  /// the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, FanzinColors>{};

  factory FanzinColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final c = step(mood?.chroma ?? 0.08, 0.02);
    final lift = step(mood?.lift ?? 0, 0.02);
    return _made.putIfAbsent('$h $c $lift ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return FanzinColors(
        ground: dark ? const Color(0xFF050505) : const Color(0xFFD7D6D1),
        paper: dark ? const Color(0xFF161616) : const Color(0xFFF7F7F4),
        ink: dark ? const Color(0xFFF1F1EC) : const Color(0xFF121212),
        tape: dark ? const Color(0x38C8C8BE) : const Color(0xC7E8E2CD),
        muted: dark ? const Color(0xFFB7B7B1) : const Color(0xFF4A4A48),
        grid: dark ? const Color(0xFF3C3C3A) : const Color(0xFFA9A8A3),
        added: dark ? const Color(0xFF59D483) : const Color(0xFF127A35),
        removed: dark ? const Color(0xFFFF6A6A) : const Color(0xFFC4202E),
        mood: oklchColor((dark ? 0.6 : 0.66) + lift, c, h),
      );
    });
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static FanzinColors? of(BuildContext context) => Theme.of(context).extension<FanzinColors>();

  @override
  FanzinColors copyWith() => this;

  @override
  FanzinColors lerp(FanzinColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: square cut paper and inked letters
ThemeData fanzinTheme(ThemeData base, FanzinColors z) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: z.ink, displayColor: z.ink),
    colorScheme: base.colorScheme.copyWith(onSurface: z.ink, surfaceContainer: z.paper),
    cardTheme: base.cardTheme.copyWith(color: z.paper, elevation: 0, shape: const RoundedRectangleBorder()),
    extensions: [
      Palette(
        muted: z.muted,
        border: z.grid,
        chart: z.mood,
        added: z.added,
        removed: z.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: z.muted,
      ),
      z,
    ],
  );
}

/// The page in the layout on its ground, with the layout's theme for everything on it
class FanzinPage extends StatelessWidget {
  final FanzinColors colors;
  final Widget child;

  const FanzinPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : fanzinTheme(base, colors);
    _themes[colors] = (base, theme);
    return ColoredBox(
      color: colors.ground,
      child: Theme(data: theme, child: DefaultTextStyle.merge(style: TextStyle(color: colors.ink), child: child)),
    );
  }
}

/// Numbers from a seed, the same each time, so a drawing's wobble does not change between visits
math.Random wobble(int seed) => math.Random(seed);

/// A text's seed
int seedOf(String text) => text.codeUnits.fold(0, (hash, unit) => (hash * 31 + unit) & 0x7FFFFFFF);

/// The tilt of a piece of paper, from its text, one of a few small angles
double tiltOf(String text) => const [-0.8, 0.6, -0.4, 0.9, -0.6, 0.5][seedOf(text) % 6] * math.pi / 180;

/// A piece of cut paper taped on at a slight tilt, two strips of tape over its top edge
class TapedPaper extends StatelessWidget {
  final String seed;
  final Widget child;
  final bool tape;

  const TapedPaper({super.key, required this.seed, required this.child, this.tape = true});

  @override
  Widget build(BuildContext context) {
    final z = FanzinColors.of(context)!;
    Widget strip(double angle) =>
        Transform.rotate(angle: angle * math.pi / 180, child: Container(width: 58, height: 18, color: z.tape));
    return Transform.rotate(
      angle: tiltOf(seed),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: z.paper,
              boxShadow: const [BoxShadow(color: Color(0x2E000000), offset: Offset(0, 1))],
            ),
            child: child,
          ),
          if (tape) ...[
            Positioned(top: -8, left: 14, child: strip(-6)),
            Positioned(top: -8, right: 18, child: strip(5)),
          ],
        ],
      ),
    );
  }
}

/// A title as words cut out of different pages and pasted side by side
class CutWords extends StatelessWidget {
  final String text;
  final double size;

  const CutWords({super.key, required this.text, this.size = 15});

  @override
  Widget build(BuildContext context) {
    final z = FanzinColors.of(context)!;
    final words = text.split(' ').where((word) => word.isNotEmpty).toList();
    return Wrap(
      spacing: 3,
      runSpacing: 4,
      children: [
        for (final (index, word) in words.indexed)
          Transform.rotate(
            angle: const [-1.5, 1.2, -0.6][index % 3] * math.pi / 180,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 1, 6, 0),
              decoration: BoxDecoration(
                color: [z.ink, z.paper, z.mood][index % 3],
                border: index % 3 == 1 ? Border.all(color: z.ink, width: 1.5) : null,
              ),
              child: Text(
                word.toUpperCase(),
                style: TextStyle(
                  fontFamily: cutFont,
                  fontSize: size,
                  height: 1.25,
                  letterSpacing: size * 0.02,
                  color: [z.paper, z.ink, const Color(0xFF111111)][index % 3],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A card: cut paper with tape, its title pasted together from cut out words
class FanzinSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const FanzinSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) => TapedPaper(
        seed: title,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [Expanded(child: CutWords(text: title)), ?trailing]),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      );
}

/// A marker line, wobbling a little, in [color]
class MarkerLine extends CustomPainter {
  final Color color;
  final int seed;

  const MarkerLine(this.color, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final r = wobble(seed);
    final w = size.width / 100;
    final h = size.height / 10;
    final path = Path()
      ..moveTo(2 * w, (5 + r.nextDouble() * 2) * h)
      ..cubicTo(30 * w, (3 + r.nextDouble() * 3) * h, 60 * w, (6 + r.nextDouble() * 2) * h, 98 * w,
          (3 + r.nextDouble() * 3) * h);
    canvas.drawPath(path, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(MarkerLine old) => old.color != color || old.seed != seed;
}

/// "#1" circled in marker
class CircledOne extends StatelessWidget {
  const CircledOne({super.key});

  @override
  Widget build(BuildContext context) {
    final z = FanzinColors.of(context)!;
    return Transform.rotate(
      angle: 8 * math.pi / 180,
      child: SizedBox(
        width: 52,
        height: 46,
        child: CustomPaint(
          painter: _CirclePainter(z.mood),
          child: Center(child: Text('#1', style: TextStyle(fontFamily: cutFont, fontSize: 22, color: z.ink))),
        ),
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  final Color color;

  const _CirclePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // The desktop drawing's loop in 60×50 over the box and 4 px past it
    final sx = (size.width + 8) / 60;
    final sy = (size.height + 8) / 50;
    Offset at(double x, double y) => Offset(x * sx - 4, y * sy - 4);
    final a = at(30, 4);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(at(50, 2).dx, at(50, 2).dy, at(60, 18).dx, at(60, 18).dy, at(55, 32).dx, at(55, 32).dy)
      ..cubicTo(at(50, 46).dx, at(50, 46).dy, at(18, 50).dx, at(18, 50).dy, at(7, 38).dx, at(7, 38).dy)
      ..cubicTo(at(-2, 27).dx, at(-2, 27).dy, at(8, 6).dx, at(8, 6).dy, at(34, 5).dx, at(34, 5).dy)
      ..cubicTo(at(40, 5).dx, at(40, 5).dy, at(44, 6).dx, at(44, 6).dy, at(46, 8).dx, at(46, 8).dy);
    canvas.drawPath(path, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_CirclePainter old) => old.color != color;
}

/// A highlighter stroke as long as [share], in [color], behind [child]
class Highlighter extends StatelessWidget {
  final double share;
  final Color color;
  final int seed;
  final Widget child;

  const Highlighter({super.key, required this.share, required this.color, required this.seed, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _SwipePainter(share, color.withValues(alpha: 0.55), seed),
        child: child,
      );
}

class _SwipePainter extends CustomPainter {
  final double share;
  final Color color;
  final int seed;

  _SwipePainter(this.share, this.color, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final r = wobble(seed);
    final w = (size.width * math.max(0.08, share.clamp(0.0, 1.0)) + 4) / 100;
    final h = (size.height + 4) / 20;
    double x(double v) => v * w - 4;
    double y(double v) => v * h - 1;
    final path = Path()
      ..moveTo(x(1 + r.nextDouble() * 2), y(4 + r.nextDouble() * 3))
      ..cubicTo(x(30), y(2 + r.nextDouble() * 3), x(70), y(3 + r.nextDouble() * 3), x(99 - r.nextDouble() * 2),
          y(2 + r.nextDouble() * 3))
      ..lineTo(x(98 - r.nextDouble() * 3), y(16 + r.nextDouble() * 3))
      ..cubicTo(x(70), y(17 + r.nextDouble() * 2), x(30), y(15 + r.nextDouble() * 3), x(2 + r.nextDouble() * 2),
          y(17 + r.nextDouble() * 2))
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SwipePainter old) => old.share != share || old.color != color || old.seed != seed;
}

/// The hours drawn by hand: a wobbly rim, a wedge for each hour as far out as its plays, the shown one inked, and an
/// arrow from a [note] at the bottom to it
class ZineClockPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final FanzinColors z;
  final String note;

  ZineClockPainter({required this.hours, required this.shown, required this.z, required this.note});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // The desktop drawing's view, 292 across from -16
    canvas.scale(size.width / 292);
    canvas.translate(16, 16);
    const c = Offset(130, 130);
    final r = wobble(7);
    final step = 2 * math.pi / hours.length;
    Offset at(double radius, double angle) => Offset(
          c.dx + radius * math.sin(angle) + (r.nextDouble() - 0.5) * 2.2,
          c.dy - radius * math.cos(angle) + (r.nextDouble() - 0.5) * 2.2,
        );
    final rim = Path();
    for (var k = 0; k <= 48; k++) {
      final point = at(116, k / 48 * 2 * math.pi);
      k == 0 ? rim.moveTo(point.dx, point.dy) : rim.lineTo(point.dx, point.dy);
    }
    final ink = Paint()
      ..color = z.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(rim, ink);
    final most = math.max(1, hours.fold(0, math.max));
    for (final (hour, value) in hours.indexed) {
      if (value == 0) continue;
      final reach = 34 + 76 * value / most;
      final a0 = hour * step + 0.03;
      final a1 = (hour + 1) * step - 0.03;
      final points = [at(32, a0), at(reach, a0), at(reach + 1, (a0 + a1) / 2), at(reach, a1), at(32, a1)];
      final wedge = Path()..addPolygon(points, true);
      canvas.drawPath(wedge, Paint()..color = hour == shown ? z.ink : z.mood);
      canvas.drawPath(wedge, ink..strokeWidth = 1.3);
    }
    final pointer = (shown + 0.5) * step;
    final tip = Offset(c.dx + 116 * math.sin(pointer), c.dy - 116 * math.cos(pointer));
    final arrow = Path()
      ..moveTo(44, 238)
      ..cubicTo(24, 192, tip.dx - 30, tip.dy + 50, tip.dx, tip.dy + 6)
      ..moveTo(tip.dx - 7, tip.dy + 3)
      ..lineTo(tip.dx, tip.dy + 6)
      ..lineTo(tip.dx - 1, tip.dy + 13);
    canvas.drawPath(arrow, ink..strokeWidth = 1.8);
    final text = TextPainter(
      text: TextSpan(text: note, style: TextStyle(fontFamily: markerFont, fontSize: 15, color: z.ink)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 270);
    text.paint(canvas, Offset(4, 252 - text.height * 0.8));
    canvas.restore();
  }

  @override
  bool shouldRepaint(ZineClockPainter old) =>
      old.shown != shown || old.hours != hours || old.z != z || old.note != note;
}
