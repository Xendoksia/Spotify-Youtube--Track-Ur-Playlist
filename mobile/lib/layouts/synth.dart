/// The Synthwave layout (canvas "düzen temaları", Synthwave), as the desktop app's layouts/synth.css and synth.tsx: an
/// eighties sunset. A striped sun and a neon grid to the horizon at the page's top, panels with a neon top edge,
/// numbers in chrome, the number ones before a small striped sun, thin neon bars with a bright tip, glowing column
/// tops and the hours as neon slices on a polar grid, all from the page's color.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const wideFont = 'Audiowide';
const petchFont = 'ChakraPetch';

/// The layout's colors, given to the pages it dresses as a theme extension
class SynthColors extends ThemeExtension<SynthColors> {
  final bool dark;
  final Color glow;
  final Color ground;
  final Color surface;
  final Color text;
  final Color muted;
  final Color border;
  final Color grid;
  final Color added;
  final Color removed;
  final Color sunA;
  final Color sunB;

  /// The neon in the page's color, and a second neon for the peaks
  final Color neon;
  final Color neon2;

  const SynthColors({
    required this.dark,
    required this.glow,
    required this.ground,
    required this.surface,
    required this.text,
    required this.muted,
    required this.border,
    required this.grid,
    required this.added,
    required this.removed,
    required this.sunA,
    required this.sunB,
    required this.neon,
    required this.neon2,
  });

  /// The colors made so far, by the page's hue in steps: a new period with a cover of nearly the same color keeps
  /// the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, SynthColors>{};

  factory SynthColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 300) / 10).round() * 10.0;
    return _made.putIfAbsent('$h ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      final neon = dark ? oklchColor(0.8, 0.16, h) : oklchColor(0.56, 0.18, h);
      return SynthColors(
        dark: dark,
        glow: dark ? oklchColor(0.2, 0.09, h + 40) : oklchColor(0.86, 0.08, h + 60),
        ground: dark ? oklchColor(0.15, 0.06, h + 25) : oklchColor(0.92, 0.045, h + 50),
        surface: dark ? oklchColor(0.2, 0.065, h + 25) : oklchColor(0.975, 0.02, h + 40),
        text: dark ? const Color(0xFFF4EFFD) : oklchColor(0.25, 0.09, h + 25),
        muted: dark ? oklchColor(0.8, 0.06, h + 40) : oklchColor(0.45, 0.08, h + 25),
        border: neon.withValues(alpha: 0.35),
        grid: neon.withValues(alpha: 0.18),
        added: dark ? const Color(0xFF5DFFA0) : const Color(0xFF12803A),
        removed: dark ? const Color(0xFFFF6F91) : const Color(0xFFC8245A),
        sunA: oklchColor(0.88, 0.13, h + 70),
        sunB: oklchColor(0.62, 0.21, h - 25),
        neon: neon,
        neon2: dark ? oklchColor(0.74, 0.19, h + 110) : oklchColor(0.55, 0.2, h + 110),
      );
    });
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static SynthColors? of(BuildContext context) => Theme.of(context).extension<SynthColors>();

  @override
  SynthColors copyWith() => this;

  @override
  SynthColors lerp(SynthColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: panels edged in neon, the letters of a computer's screen
ThemeData synthTheme(ThemeData base, SynthColors s) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: petchFont, bodyColor: s.text, displayColor: s.text),
    colorScheme: base.colorScheme.copyWith(onSurface: s.text, surfaceContainer: s.surface),
    cardTheme: base.cardTheme.copyWith(
      color: s.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: s.border)),
    ),
    extensions: [
      Palette(
        muted: s.muted,
        border: s.grid,
        chart: s.neon,
        added: s.added,
        removed: s.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: s.muted,
      ),
      s,
    ],
  );
}

/// The page in the layout: its ground with the striped sun and the grid to the horizon at the top
class SynthPage extends StatelessWidget {
  final SynthColors colors;
  final Widget child;

  const SynthPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : synthTheme(base, colors);
    _themes[colors] = (base, theme);
    // The ground is the same frame after frame: kept as a picture the screen caches, so scrolling does not draw
    // its texture again on every frame
    return CustomPaint(
      painter: _SunsetPainter(colors),
      isComplex: true,
      willChange: false,
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: petchFont, color: colors.text), child: child),
      ),
    );
  }
}

/// A sun cut by bands of the sky from [from] of its height down, as the eighties drew it
void paintStripedSun(Canvas canvas, Rect box, Color top, Color bottom, {double from = 0.5}) {
  final sun = Path()..addOval(box);
  final bands = Path()..addRect(Rect.fromLTRB(box.left, box.top, box.right, box.top + box.height * from));
  var y = from;
  var gap = 0.04;
  var band = 0.08;
  while (y < 0.92) {
    final start = y + gap;
    bands.addRect(Rect.fromLTRB(box.left, box.top + box.height * start, box.right, box.top + box.height * math.min(start + band, 1)));
    y = start + band;
    gap += 0.012;
    band -= 0.014;
  }
  canvas.drawPath(
    Path.combine(PathOperation.intersect, sun, bands),
    Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom], stops: const [0, 0.78])
          .createShader(box),
  );
}

class _SunsetPainter extends CustomPainter {
  final SynthColors s;

  _SunsetPainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [s.glow, s.ground],
          stops: [0, math.min(1, 300 / math.max(1, size.height))],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, 320));
    // The sun half under the top edge, at the right
    final sun = Rect.fromCircle(center: Offset(size.width * 0.94 - 115, 37), radius: 115);
    paintStripedSun(canvas, sun, s.sunA.withValues(alpha: 0.9), s.sunB.withValues(alpha: 0.9), from: 0.55);
    // The grid to the horizon: lines across closer and closer, and lines from the vanishing point, fading out
    const horizon = 74.0;
    const depth = 190.0;
    final line = Paint()..strokeWidth = 1.5;
    for (var k = 1; k < 14; k++) {
      final t = k / 14;
      final y = horizon + depth * t * t;
      line.color = s.neon.withValues(alpha: 0.55 * (1 - t));
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final middle = size.width / 2;
    for (var k = -12; k <= 12; k++) {
      final bottom = Offset(middle + k * 46 * 2.2, horizon + depth);
      final top = Offset(middle + k * 46 * 0.55, horizon);
      canvas.drawLine(
        top,
        bottom,
        Paint()
          ..strokeWidth = 1.5
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [s.neon.withValues(alpha: 0.55), s.neon.withValues(alpha: 0)],
          ).createShader(Rect.fromPoints(top, bottom)),
      );
    }
    canvas.drawRect(Rect.fromLTWH(0, horizon - 1, size.width, 2), Paint()..color = s.neon.withValues(alpha: 0.8));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SunsetPainter old) => old.s != s;
}

/// Wide letters for labels and titles
TextStyle wide({double size = 10, Color? color, double spacing = 0.13}) =>
    TextStyle(fontFamily: wideFont, fontSize: size, letterSpacing: size * spacing, color: color);

/// Letters in chrome: light above, the neon across the middle
TextStyle chrome(SynthColors s, double size) => TextStyle(
      fontFamily: wideFont,
      fontSize: size,
      height: 1.2,
      foreground: Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: s.dark
              ? [Colors.white, Colors.white, s.neon, Colors.white, Color.lerp(s.neon, Colors.white, 0.4)!]
              : [s.text, s.text, s.neon, s.text, Color.lerp(s.neon, s.text, 0.5)!],
          stops: const [0, 0.42, 0.5, 0.58, 1],
        ).createShader(Rect.fromLTWH(0, 0, 10, size * 1.2)),
    );

/// A card: a panel edged in neon, its title in wide letters
class SynthSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const SynthSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final s = SynthColors.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: wide(size: 12, color: s.text)),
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

/// A share as a thin neon line in [colors] with a bright dot at its tip
class NeonBar extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const NeonBar({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final s = SynthColors.of(context)!;
    return SizedBox(
      height: 7,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _NeonPainter(share, colors, s.grid)),
      ),
    );
  }
}

class _NeonPainter extends CustomPainter {
  final double share;
  final (Color, Color) colors;
  final Color track;

  _NeonPainter(this.share, this.colors, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    canvas.drawRect(Rect.fromLTWH(0, y - 1.5, size.width, 3), Paint()..color = track);
    final end = size.width * share.clamp(0.0, 1.0);
    // A glow as a wider faint line under it, no blur
    canvas.drawRect(Rect.fromLTWH(0, y - 3, end, 6), Paint()..color = colors.$1.withValues(alpha: 0.22));
    canvas.drawRect(Rect.fromLTWH(0, y - 1.5, end, 3), Paint()..color = colors.$1);
    canvas.drawCircle(Offset(end, y), 5.5, Paint()..color = colors.$1.withValues(alpha: 0.3));
    canvas.drawCircle(Offset(end, y), 3.5, Paint()..color = colors.$2);
  }

  @override
  bool shouldRepaint(_NeonPainter old) => old.share != share || old.colors != colors || old.track != track;
}

/// The hours as neon slices on a polar grid, the shown one in the second neon
class SynthClockPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final SynthColors s;

  SynthClockPainter({required this.hours, required this.shown, required this.s});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    final grid = Paint()
      ..color = s.grid
      ..style = PaintingStyle.stroke;
    for (final r in const [40.0, 66.0, 92.0, 116.0]) {
      canvas.drawCircle(c, r, grid);
    }
    for (var k = 0; k < 12; k++) {
      final a = k * math.pi / 6;
      canvas.drawLine(c + Offset(40 * math.sin(a), -40 * math.cos(a)), c + Offset(116 * math.sin(a), -116 * math.cos(a)), grid);
    }
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    for (final (hour, value) in hours.indexed) {
      if (value == 0) continue;
      final a0 = hour * step + 0.04 - math.pi / 2;
      final sweep = step - 0.08;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: c, radius: 42 + 72 * value / most), a0, sweep, true)
        ..arcTo(Rect.fromCircle(center: c, radius: 42), a0 + sweep, -sweep, false)
        ..close();
      final color = hour == shown ? s.neon2 : s.neon;
      canvas.drawPath(path, Paint()..color = hour == shown ? color : color.withValues(alpha: 0.22));
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SynthClockPainter old) => old.shown != shown || old.hours != hours || old.s != s;
}
