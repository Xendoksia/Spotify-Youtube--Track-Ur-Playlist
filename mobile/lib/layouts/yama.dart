/// The Patch layout (canvas "düzen temaları", Yama), as the desktop app's layouts/yama.css and yama.tsx: a rock fan's
/// denim vest. Cards are embroidered patches with a looped edge in the page's colors and a stitch inside, changes are
/// enamel pins, the bars satin thread, names in collegiate letters and the number one song in a band's lettering. The
/// number one artist is a round patch sewn straight onto the denim, and the hours are embroidered on a round patch.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const varsityFont = 'Graduate';
const metalFont = 'NewRocker';

/// The layout's colors, given to the pages it dresses as a theme extension
class YamaColors extends ThemeExtension<YamaColors> {
  final bool dark;
  final Color denim;
  final Color denim2;
  final Color patch;
  final Color onDenim;
  final Color text;
  final Color muted;
  final Color grid;
  final Color added;
  final Color removed;

  /// The page's color and its second, the threads
  final Color mood;
  final Color mood2;

  const YamaColors({
    required this.dark,
    required this.denim,
    required this.denim2,
    required this.patch,
    required this.onDenim,
    required this.text,
    required this.muted,
    required this.grid,
    required this.added,
    required this.removed,
    required this.mood,
    required this.mood2,
  });

  /// A patch's thread by its place: the page's color, its second, or a darker first
  Color thread(int place) => switch (place % 3) {
        0 => mood,
        1 => mood2,
        _ => Color.lerp(mood, Colors.black, 0.45)!,
      };

  /// The colors made so far, by the page's colors in steps: a new period with a cover of nearly the same colors
  /// keeps the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, YamaColors>{};

  factory YamaColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final c = step(mood?.chroma ?? 0.08, 0.02);
    final h2 = step(mood?.hue2 ?? (h + 55) % 360, 10);
    final c2 = step(mood?.chroma2 ?? c, 0.02);
    final lift = step(mood?.lift ?? 0, 0.02);
    return _made.putIfAbsent('$h $c $h2 $c2 $lift ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      final light = (dark ? 0.66 : 0.55) + lift;
      return YamaColors(
        dark: dark,
        denim: dark ? oklchColor(0.28, 0.06, 256) : oklchColor(0.6, 0.07, 252),
        denim2: dark ? oklchColor(0.22, 0.05, 256) : oklchColor(0.53, 0.075, 252),
        patch: dark ? const Color(0xFF18181A) : const Color(0xFFEFEEE8),
        onDenim: dark ? const Color(0xFFE9EDF6) : const Color(0xFFF6F8FC),
        text: dark ? const Color(0xFFF1F0EA) : const Color(0xFF1B1B1E),
        muted: dark ? const Color(0xFFB3B2AC) : const Color(0xFF56565B),
        grid: dark ? const Color(0x1AFFFFFF) : const Color(0x24000000),
        added: dark ? const Color(0xFF5FD387) : const Color(0xFF1D7A3A),
        removed: dark ? const Color(0xFFFF7276) : const Color(0xFFB8262F),
        mood: oklchColor(light, c, h),
        mood2: oklchColor(light + 0.1, c2, h2),
      );
    });
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static YamaColors? of(BuildContext context) => Theme.of(context).extension<YamaColors>();

  @override
  YamaColors copyWith() => this;

  @override
  YamaColors lerp(YamaColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: patches in collegiate letters
ThemeData yamaTheme(ThemeData base, YamaColors y) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: y.text, displayColor: y.text),
    colorScheme: base.colorScheme.copyWith(onSurface: y.text, surfaceContainer: y.patch),
    cardTheme: base.cardTheme.copyWith(color: y.patch, elevation: 0),
    extensions: [
      Palette(
        muted: y.muted,
        border: y.grid,
        chart: y.mood,
        added: y.added,
        removed: y.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: y.muted,
      ),
      y,
    ],
  );
}

/// The page in the layout on its denim, with the layout's theme for everything on it
class YamaPage extends StatelessWidget {
  final YamaColors colors;
  final Widget child;

  const YamaPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : yamaTheme(base, colors);
    _themes[colors] = (base, theme);
    // The ground is the same frame after frame: kept as a picture the screen caches, so scrolling does not draw
    // its texture again on every frame
    return CustomPaint(
      painter: _DenimPainter(colors),
      isComplex: true,
      willChange: false,
      child: Theme(data: theme, child: DefaultTextStyle.merge(style: TextStyle(color: colors.text), child: child)),
    );
  }
}

/// Denim: its two blues from top to bottom and a twill of fine diagonal lines
class _DenimPainter extends CustomPainter {
  final YamaColors y;

  _DenimPainter(this.y);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [y.denim, y.denim2])
            .createShader(rect),
    );
    final light = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    final dark = Paint()
      ..color = const Color(0x12000000)
      ..strokeWidth = 1;
    // Lines at -62° every 4 px and at 28° every 5 px, across the whole page
    final a = math.tan(62 * math.pi / 180);
    for (var x = -size.height / a; x < size.width; x += 4 / math.sin(62 * math.pi / 180)) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height / a, 0), light);
    }
    final b = math.tan(28 * math.pi / 180);
    for (var y0 = -size.width * b; y0 < size.height; y0 += 5 / math.cos(28 * math.pi / 180)) {
      canvas.drawLine(Offset(0, y0), Offset(size.width, y0 + size.width * b), dark);
    }
  }

  @override
  bool shouldRepaint(_DenimPainter old) => old.y != y;
}

/// A dashed line round a rounded box [inset] inside it: a patch's stitch
class _StitchPainter extends CustomPainter {
  final Color color;

  const _StitchPainter(this.color);

  static const inset = 8.0;
  static const radius = 10.0;

  /// The stitches made so far, by the patch's size: every dash of one patch in one path, worked out once, so a patch
  /// is drawn with a single stroke instead of measuring its outline again on every frame
  static final _made = <Size, Path>{};

  static Path _stitches(Size size) => _made.putIfAbsent(size, () {
        final outline = Path()
          ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(inset), const Radius.circular(radius)));
        final dashes = Path();
        for (final metric in outline.computeMetrics()) {
          for (var at = 0.0; at < metric.length; at += 7) {
            dashes.addPath(metric.extractPath(at, math.min(at + 4, metric.length)), Offset.zero);
          }
        }
        if (_made.length > 64) _made.clear();
        return dashes;
      });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _stitches(size),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(_StitchPainter old) => old.color != color;
}

/// An embroidered patch: a looped edge 5 px wide in [thread], the patch's cloth and a dashed stitch inside
class Patch extends StatelessWidget {
  final Color thread;
  final Widget child;

  const Patch({super.key, required this.thread, required this.child});

  @override
  Widget build(BuildContext context) {
    final y = YamaColors.of(context)!;
    return Container(
      margin: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: y.patch,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: thread, spreadRadius: 5),
          const BoxShadow(color: Color(0x33000000), offset: Offset(0, 7), spreadRadius: 4),
        ],
      ),
      // The stitch in a layer of its own, so what moves on the patch does not draw it again
      child: Stack(
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(child: CustomPaint(painter: _StitchPainter(y.text.withValues(alpha: 0.42)))),
            ),
          ),
        ],
      ),
    );
  }
}

/// Collegiate capitals
TextStyle varsity(BuildContext context, {double size = 14, Color? color}) =>
    TextStyle(fontFamily: varsityFont, fontSize: size, letterSpacing: size * 0.05, color: color ?? YamaColors.of(context)?.text);

/// A card: a patch with its title in collegiate letters
class YamaSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const YamaSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final y = YamaColors.of(context)!;
    return Patch(
      thread: y.mood,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: varsity(context)),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// A share as satin thread: diagonal stripes in [color] and a lighter thread, rounded
class SatinBar extends StatelessWidget {
  final double share;
  final Color color;

  const SatinBar({super.key, required this.share, required this.color});

  @override
  Widget build(BuildContext context) {
    final y = YamaColors.of(context)!;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: share),
      duration: changeDuration,
      curve: changeCurve,
      builder: (context, share, _) => Container(
        height: 9,
        decoration: BoxDecoration(color: y.grid, borderRadius: BorderRadius.circular(5)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: share.clamp(0.0, 1.0),
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              gradient: satin(color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Satin thread as a repeated gradient: 2 px of [color] and 1 px of a lighter thread, slanted
LinearGradient satin(Color color) => LinearGradient(
      begin: Alignment.topLeft,
      end: const Alignment(-0.92, -0.6),
      tileMode: TileMode.repeated,
      colors: [color, color, Color.lerp(color, Colors.white, 0.38)!, Color.lerp(color, Colors.white, 0.38)!],
      stops: const [0, 0.66, 0.66, 1],
    );

/// A change as an enamel pin with a gold rim
class EnamelPin extends StatelessWidget {
  final Color color;
  final Widget child;

  const EnamelPin({super.key, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        height: 22,
        constraints: const BoxConstraints(minWidth: 30),
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          gradient: RadialGradient(
            center: const Alignment(-0.4, -0.6),
            radius: 1.2,
            colors: [Color.lerp(color, Colors.white, 0.45)!, color],
            stops: const [0, 0.45],
          ),
          boxShadow: const [
            BoxShadow(color: Color(0xFF7D6420), spreadRadius: 3),
            BoxShadow(color: Color(0xFFC9A64A), spreadRadius: 2),
          ],
        ),
        child: Center(
          widthFactor: 1,
          child: IconTheme(
            data: const IconThemeData(color: Colors.white),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11.5),
              child: child,
            ),
          ),
        ),
      );
}

/// The number one artist as a round patch: its edge in [thread], stitched rims, [ring] round it and the photo in the
/// middle
class RoundPatch extends StatelessWidget {
  final Widget picture;
  final String ring;
  final Color thread;

  const RoundPatch({super.key, required this.picture, required this.ring, required this.thread});

  @override
  Widget build(BuildContext context) {
    final y = YamaColors.of(context)!;
    return SizedBox.square(
      dimension: 176,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _RoundPatchPainter(y, thread, ring))),
          Positioned.fill(
            child: Center(
              child: ClipOval(
                child: SizedBox.square(dimension: 88, child: FittedBox(fit: BoxFit.cover, child: picture)),
              ),
            ),
          ),
          Positioned.fill(child: CustomPaint(painter: _RoundStitch(y.text.withValues(alpha: 0.45), 54))),
        ],
      ),
    );
  }
}

class _RoundStitch extends CustomPainter {
  final Color color;
  final double radius;

  const _RoundStitch(this.color, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 200;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final center = size.center(Offset.zero);
    final r = radius * s;
    final dashes = (2 * math.pi * r / 7).floor();
    final path = Path();
    for (var k = 0; k < dashes; k++) {
      path.addArc(Rect.fromCircle(center: center, radius: r), k / dashes * 2 * math.pi, 4 / r);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_RoundStitch old) => old.color != color || old.radius != radius;
}

class _RoundPatchPainter extends CustomPainter {
  final YamaColors y;
  final Color thread;
  final String ring;

  _RoundPatchPainter(this.y, this.thread, this.ring);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 200;
    final c = size.center(Offset.zero);
    canvas.drawCircle(c.translate(0, 6 * s), 96 * s, Paint()..color = const Color(0x33000000));
    canvas.drawCircle(c, 96 * s, Paint()..color = thread);
    canvas.drawCircle(c, 88 * s, Paint()..color = y.patch);
    _RoundStitch(y.text.withValues(alpha: 0.45), 83).paint(canvas, size);
    // The ring's letters one by one round a circle of 71
    final style = TextStyle(fontFamily: varsityFont, fontSize: 12.5 * s, color: y.text);
    final letters = [
      for (final char in ring.characters)
        TextPainter(text: TextSpan(text: char, style: style), textDirection: TextDirection.ltr)..layout(),
    ];
    final r = 71 * s;
    final natural = letters.fold(0.0, (sum, letter) => sum + letter.width);
    final gap = math.max(0.0, (2 * math.pi * r - natural) / math.max(1, letters.length));
    var along = 0.0;
    for (final letter in letters) {
      final angle = -math.pi / 2 + (along + letter.width / 2) / r - math.pi / 2;
      canvas.save();
      canvas.translate(c.dx + r * math.cos(angle), c.dy + r * math.sin(angle));
      canvas.rotate(angle + math.pi / 2);
      letter.paint(canvas, Offset(-letter.width / 2, -letter.height / 2));
      canvas.restore();
      along += letter.width + gap;
    }
  }

  @override
  bool shouldRepaint(_RoundPatchPainter old) => old.y != y || old.thread != thread || old.ring != ring;
}

/// The hours embroidered on a round patch: a slice of satin thread for each hour as far out as its plays, the shown
/// one strongest, inside stitched rims
class PatchClockPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final YamaColors y;

  PatchClockPainter({required this.hours, required this.shown, required this.y});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    canvas.drawCircle(c, 124, Paint()..color = Color.lerp(y.patch, y.mood, 0.1)!);
    final stitch = Paint()
      ..color = y.text.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    void dashed(double r) {
      final dashes = (2 * math.pi * r / 7).floor();
      final path = Path();
      for (var k = 0; k < dashes; k++) {
        path.addArc(Rect.fromCircle(center: c, radius: r), k / dashes * 2 * math.pi, 4 / r);
      }
      canvas.drawPath(path, stitch);
    }

    dashed(118);
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    final light = Color.lerp(y.mood, Colors.white, 0.4)!;
    for (final (hour, value) in hours.indexed) {
      final reach = value == 0 ? 47.5 : 46 + 64 * value / most;
      final a0 = hour * step + 0.035 - math.pi / 2;
      final sweep = step - 0.07;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: c, radius: reach), a0, sweep, true)
        ..arcTo(Rect.fromCircle(center: c, radius: 44), a0 + sweep, -sweep, false)
        ..close();
      final opacity = hour == shown ? 1.0 : 0.5 + 0.45 * value / most;
      // Satin thread as one repeated gradient over the patch, 4 px a stripe slanted at 70°, no clipping
      final across = Offset(4 * math.cos(70 * math.pi / 180), 4 * math.sin(70 * math.pi / 180));
      final thread = y.mood.withValues(alpha: opacity);
      final sheen = light.withValues(alpha: opacity);
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(c, c + across, [thread, thread, sheen, sheen], [0, 0.65, 0.65, 1], TileMode.repeated),
      );
    }
    dashed(40);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PatchClockPainter old) => old.shown != shown || old.hours != hours || old.y != y;
}
