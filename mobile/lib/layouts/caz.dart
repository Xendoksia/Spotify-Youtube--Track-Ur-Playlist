/// The Jazz layout (canvas "düzen temaları", Caz), as the desktop app's layouts/caz.css and caz.tsx: a sixties jazz
/// record's sleeve. Flat color blocks, tall condensed titles over small spaced lowercase labels, thick square bars and
/// columns, the number ones on blocks of the page's color with the month's catalog number and the hours as black
/// slices on a disc of the second color. The pictures stay as they are.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../data/stats.dart';
import '../theme/palette.dart';

const tallFont = 'LeagueGothic';
const geoFont = 'Jost';

/// The layout's colors, given to the pages it dresses as a theme extension
class CazColors extends ThemeExtension<CazColors> {
  final Color ground;
  final Color surface;
  final Color text;
  final Color muted;
  final Color grid;
  final Color added;
  final Color removed;

  /// The blocks: the page's color and its second, lighter
  final Color block;
  final Color block2;

  const CazColors({
    required this.ground,
    required this.surface,
    required this.text,
    required this.muted,
    required this.grid,
    required this.added,
    required this.removed,
    required this.block,
    required this.block2,
  });

  /// The colors made so far, by the page's colors in steps: a new period with a cover of nearly the same colors
  /// keeps the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, CazColors>{};

  factory CazColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final c = step(mood?.chroma ?? 0.08, 0.02);
    final h2 = step(mood?.hue2 ?? (h + 55) % 360, 10);
    final c2 = step(mood?.chroma2 ?? c, 0.02);
    return _made.putIfAbsent('$h $c $h2 $c2 ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return CazColors(
        ground: dark ? const Color(0xFF0C0C0C) : const Color(0xFFE6E6E2),
        surface: dark ? const Color(0xFF171717) : const Color(0xFFFAFAF7),
        text: dark ? const Color(0xFFF2F2EE) : const Color(0xFF111111),
        muted: dark ? const Color(0xFFB4B4AE) : const Color(0xFF4B4B48),
        grid: dark ? const Color(0xFF2D2D2B) : const Color(0xFFCFCFCA),
        added: dark ? const Color(0xFF59D483) : const Color(0xFF127A35),
        removed: dark ? const Color(0xFFFF6A6A) : const Color(0xFFC1202C),
        block: oklchColor(0.6, c + 0.05, h),
        block2: oklchColor(0.8, c2 + 0.04, h2),
      );
    });
  }

  /// A tile's block by its place: the page's color, black, the second color, or white in a frame
  (Color, Color, bool) tile(int place) => switch (place % 4) {
        0 => (block, Colors.white, false),
        1 => (text, surface, false),
        2 => (block2, const Color(0xFF111111), false),
        _ => (surface, text, true),
      };

  /// The layout's colors on a page it dresses, null elsewhere
  static CazColors? of(BuildContext context) => Theme.of(context).extension<CazColors>();

  @override
  CazColors copyWith() => this;

  @override
  CazColors lerp(CazColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: square blocks in geometric letters
ThemeData cazTheme(ThemeData base, CazColors z) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: geoFont, bodyColor: z.text, displayColor: z.text),
    colorScheme: base.colorScheme.copyWith(onSurface: z.text, surfaceContainer: z.surface),
    cardTheme: base.cardTheme.copyWith(color: z.surface, elevation: 0, shape: const RoundedRectangleBorder()),
    extensions: [
      Palette(
        muted: z.muted,
        border: z.grid,
        chart: z.block,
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
class CazPage extends StatelessWidget {
  final CazColors colors;
  final Widget child;

  const CazPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : cazTheme(base, colors);
    _themes[colors] = (base, theme);
    return ColoredBox(
      color: colors.ground,
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: geoFont, color: colors.text), child: child),
      ),
    );
  }
}

/// Small spaced lowercase letters: labels
TextStyle spaced({double size = 11, Color? color}) =>
    TextStyle(fontFamily: geoFont, fontWeight: FontWeight.w600, fontSize: size, letterSpacing: size * 0.2, color: color);

/// Tall condensed letters: numbers and titles
TextStyle tall(double size, {Color? color}) => TextStyle(fontFamily: tallFont, fontSize: size, height: 0.95, color: color);

/// A card as a sleeve's back: a thick rule over a lowercase title, no frame
class CazSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const CazSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final z = CazColors.of(context)!;
    return Container(
      padding: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: z.text, width: 6))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title.toLowerCase(),
                    style: TextStyle(fontFamily: geoFont, fontWeight: FontWeight.w600, fontSize: 19, color: z.text)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// The shown period's catalog number, as a record's: "SNG-1226" for December 2026
class CazCatalog extends InheritedWidget {
  final String number;

  const CazCatalog({super.key, required this.number, required super.child});

  static String of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CazCatalog>()?.number ?? '';

  @override
  bool updateShouldNotify(CazCatalog old) => old.number != number;
}

/// The catalog number of a period [offset] back, by the month it starts in, as the desktop app's catalogOf
String catalogOf(Period period, int offset, DateTime now) {
  if (period == Period.all) return 'SNG-0000';
  final start = periodRange(period, offset, now).start;
  final year = (start.year % 100).toString().padLeft(2, '0');
  return period == Period.year ? 'SNG-00$year' : 'SNG-${start.month.toString().padLeft(2, '0')}$year';
}

/// The hours as black slices on a disc of the second color, the shown one in the page's color, in a hole in the
/// middle its hour
class JazzClockPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final CazColors z;

  JazzClockPainter({required this.hours, required this.shown, required this.z});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    canvas.drawCircle(c, 114, Paint()..color = z.block2);
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    for (final (hour, value) in hours.indexed) {
      if (value == 0) continue;
      final a0 = hour * step + 0.02 - math.pi / 2;
      final sweep = step - 0.04;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: c, radius: 40 + 74 * value / most), a0, sweep, true)
        ..arcTo(Rect.fromCircle(center: c, radius: 40), a0 + sweep, -sweep, false)
        ..close();
      canvas.drawPath(path, Paint()..color = hour == shown ? z.block : z.text);
    }
    canvas.drawCircle(c, 36, Paint()..color = z.surface);
    canvas.restore();
  }

  @override
  bool shouldRepaint(JazzClockPainter old) => old.shown != shown || old.hours != hours || old.z != z;
}
