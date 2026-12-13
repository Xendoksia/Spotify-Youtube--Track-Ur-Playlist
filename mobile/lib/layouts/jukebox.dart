/// The Jukebox layout (canvas "düzen temaları", Jukebox), as the desktop app's layouts/jukebox.css and jukebox.tsx: a
/// fifties jukebox. Edges are chrome, the tiles lit glass in the page's color, titles in a script, the number one
/// song spins as a 45 in an arched window, the number one artist sits in a chrome porthole, the lists' rows are title
/// strips, the days lit tubes and the hours a sunburst round a chrome hub.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const scriptFont = 'Shrikhand';
const heavyFont = 'ArchivoBlack';
const narrowFont = 'ArchivoNarrow';

const _chromeLight = [Color(0xFFFFFFFF), Color(0xFFCFD4DB), Color(0xFF8A919C), Color(0xFFDFE3E8), Color(0xFFF4F5F7)];
const _chromeDark = [Color(0xFFEEF0F3), Color(0xFF9AA1AB), Color(0xFF474C55), Color(0xFF8F96A0), Color(0xFFD7DBE1)];
const _chromeStops = [0.0, 0.42, 0.5, 0.64, 1.0];

/// The layout's colors, given to the pages it dresses as a theme extension
class JukeboxColors extends ThemeExtension<JukeboxColors> {
  final bool dark;
  final Color ground;
  final Color glow;
  final Color surface;
  final Color text;
  final Color muted;
  final Color grid;
  final Color strip;
  final Color glassTop;
  final Color glassBottom;
  final Color added;
  final Color removed;

  /// The page's color and its second; the script titles take [titleInk]
  final Color mood;
  final Color mood2;

  const JukeboxColors({
    required this.dark,
    required this.ground,
    required this.glow,
    required this.surface,
    required this.text,
    required this.muted,
    required this.grid,
    required this.strip,
    required this.glassTop,
    required this.glassBottom,
    required this.added,
    required this.removed,
    required this.mood,
    required this.mood2,
  });

  List<Color> get chrome => dark ? _chromeDark : _chromeLight;

  Color get titleInk => dark ? mood2 : mood;

  /// The colors made so far, by the page's two colors in steps: a new period with a cover of nearly the same
  /// colors keeps the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, JukeboxColors>{};

  factory JukeboxColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final c = step(mood?.chroma ?? 0.08, 0.02);
    final h2 = step(mood?.hue2 ?? (h + 55) % 360, 10);
    final c2 = step(mood?.chroma2 ?? c, 0.02);
    final lift = step(mood?.lift ?? 0, 0.02);
    return _made.putIfAbsent(
        '$h $c $h2 $c2 $lift ${brightness.name}', () => JukeboxColors._make(h, c, h2, c2, lift, brightness));
  }

  factory JukeboxColors._make(double h, double c, double h2, double c2, double lift, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final light = (dark ? 0.66 : 0.56) + lift;
    final first = oklchColor(light, c, h);
    final second = oklchColor(light + 0.1, c2, h2);
    final ground = dark ? oklchColor(0.16, 0.045, h) : oklchColor(0.93, 0.035, h);
    return JukeboxColors(
      dark: dark,
      ground: ground,
      glow: Color.lerp(ground, first, 0.22)!,
      surface: dark ? oklchColor(0.22, 0.05, h) : oklchColor(0.985, 0.012, h),
      text: dark ? oklchColor(0.96, 0.02, h) : oklchColor(0.24, 0.05, h),
      muted: dark ? oklchColor(0.76, 0.05, h) : oklchColor(0.44, 0.05, h),
      grid: dark ? oklchColor(0.32, 0.05, h) : oklchColor(0.85, 0.03, h),
      strip: dark ? const Color(0xFFEFEEE9) : const Color(0xFFFBFBF8),
      glassTop: dark ? oklchColor(0.62, 0.16, h) : oklchColor(0.66, 0.15, h),
      glassBottom: dark ? oklchColor(0.32, 0.12, h) : oklchColor(0.44, 0.14, h),
      added: dark ? const Color(0xFF4FD27A) : const Color(0xFF12803A),
      removed: dark ? const Color(0xFFFF6F7D) : const Color(0xFFC32A3A),
      mood: first,
      mood2: second,
    );
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static JukeboxColors? of(BuildContext context) => Theme.of(context).extension<JukeboxColors>();

  @override
  JukeboxColors copyWith() => this;

  @override
  JukeboxColors lerp(JukeboxColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// A chrome edge [width] wide round a rounded box
class ChromeBorder extends ShapeBorder {
  final List<Color> chrome;
  final BorderRadius radius;
  final double width;

  const ChromeBorder({required this.chrome, this.radius = const BorderRadius.all(Radius.circular(22)), this.width = 3});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(radius.toRRect(rect).deflate(width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(radius.toRRect(rect));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final outer = radius.toRRect(rect);
    canvas.drawDRRect(
      outer,
      outer.deflate(width),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: chrome,
          stops: _chromeStops,
        ).createShader(rect),
    );
  }

  @override
  ShapeBorder scale(double t) => this;
}

/// The page's theme in the layout: chrome edged cards in narrow letters
ThemeData jukeboxTheme(ThemeData base, JukeboxColors j) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: narrowFont, bodyColor: j.text, displayColor: j.text),
    colorScheme: base.colorScheme.copyWith(onSurface: j.text, surfaceContainer: j.surface),
    cardTheme: base.cardTheme.copyWith(color: j.surface, elevation: 0, shape: ChromeBorder(chrome: j.chrome)),
    extensions: [
      Palette(
        muted: j.muted,
        border: j.grid,
        chart: j.mood,
        added: j.added,
        removed: j.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: j.muted,
      ),
      j,
    ],
  );
}

/// The page in the layout on its ground lit from the top in the page's color, with the layout's theme
class JukeboxPage extends StatelessWidget {
  final JukeboxColors colors;
  final Widget child;

  const JukeboxPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : jukeboxTheme(base, colors);
    _themes[colors] = (base, theme);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.ground,
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 1.2,
          colors: [colors.glow, colors.ground],
          stops: const [0, 0.7],
        ),
      ),
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: narrowFont, color: colors.text), child: child),
      ),
    );
  }
}

/// A card's title in the script, in the page's color
class JukeboxSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const JukeboxSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final j = JukeboxColors.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: scriptFont, fontSize: 20, color: j.titleInk)),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// A box of lit glass in the page's color behind a chrome edge
class JukeboxGlass extends StatelessWidget {
  final Widget child;
  final BorderRadius radius;

  const JukeboxGlass({super.key, required this.child, this.radius = const BorderRadius.all(Radius.circular(22))});

  @override
  Widget build(BuildContext context) {
    final j = JukeboxColors.of(context)!;
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 1.3,
          colors: [j.glassTop, j.glassBottom],
        ),
        shape: ChromeBorder(chrome: j.chrome, radius: radius),
      ),
      child: child,
    );
  }
}

/// The number one song as a 45 spinning once into place in an arch of colored rings, its cover as the label
class SpinningDisc extends StatelessWidget {
  final Widget label;

  const SpinningDisc({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final j = JukeboxColors.of(context)!;
    BoxShadow ring(double spread, Color color) => BoxShadow(color: color, spreadRadius: spread);
    return Container(
      width: 168,
      height: 168,
      margin: const EdgeInsets.fromLTRB(0, 24, 0, 4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // Drawn outermost first, each over the last
        boxShadow: [
          ring(19, const Color(0xFF9AA1AB)),
          ring(16, j.mood2),
          ring(10, j.strip),
          ring(6, j.mood),
        ],
      ),
      alignment: Alignment.center,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: -3 * math.pi, end: 0),
        duration: const Duration(milliseconds: 1800),
        curve: const Cubic(0.2, 0.6, 0.3, 1),
        builder: (context, turn, child) => Transform.rotate(angle: turn, child: child),
        child: SizedBox.square(
          dimension: 160,
          child: CustomPaint(
            painter: const _DiscPainter(),
            child: Center(
              child: SizedBox.square(
                dimension: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ClipOval(child: SizedBox.square(dimension: 64, child: FittedBox(fit: BoxFit.cover, child: label))),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: Color(0xFFE9E9E9), shape: BoxShape.circle),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A record's grooves
class _DiscPainter extends CustomPainter {
  const _DiscPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(center, r, Paint()..color = const Color(0xFF141414));
    final groove = Paint()
      ..color = const Color(0xFF262626)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var at = r * 0.32; at < r; at += 2.6) {
      canvas.drawCircle(center, at, groove);
    }
  }

  @override
  bool shouldRepaint(_DiscPainter old) => false;
}

/// The number one artist in a chrome porthole
class ChromePorthole extends StatelessWidget {
  final Widget picture;

  const ChromePorthole({super.key, required this.picture});

  @override
  Widget build(BuildContext context) {
    final j = JukeboxColors.of(context)!;
    return Container(
      width: 150,
      height: 150,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: j.chrome, stops: _chromeStops),
      ),
      child: ClipOval(child: FittedBox(fit: BoxFit.cover, child: picture)),
    );
  }
}

/// A list's rank on a chrome key
class ChromeKey extends StatelessWidget {
  final int rank;

  const ChromeKey({super.key, required this.rank});

  @override
  Widget build(BuildContext context) {
    final j = JukeboxColors.of(context)!;
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: j.chrome, stops: _chromeStops),
        border: Border.all(color: const Color(0x99FFFFFF), width: 2),
        boxShadow: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 2))],
      ),
      child: Text('$rank', style: const TextStyle(fontFamily: heavyFont, fontSize: 13, color: Color(0xFF23262C))),
    );
  }
}

/// A list's row as a title strip: the title, a band in the row's [colors] with its artist, and a line of its plays
class TitleStrip extends StatelessWidget {
  final String title;
  final String subtitle;
  final double share;
  final (Color, Color) colors;

  const TitleStrip({super.key, required this.title, required this.subtitle, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final j = JukeboxColors.of(context)!;
    return Container(
      padding: const EdgeInsets.only(top: 4, bottom: 5),
      decoration: BoxDecoration(
        color: j.strip,
        borderRadius: BorderRadius.circular(3),
        border: Border.symmetric(horizontal: BorderSide(color: colors.$1, width: 2)),
        boxShadow: const [BoxShadow(color: Color(0x2E000000), offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(title.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontFamily: narrowFont, fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: 0.6, color: Color(0xFF1E2024))),
          ),
          Container(
            margin: const EdgeInsets.only(top: 3, bottom: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(gradient: LinearGradient(colors: [colors.$2, colors.$1])),
            child: Text(subtitle.isEmpty ? ' ' : subtitle.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: narrowFont,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  letterSpacing: 1.5,
                  color: Colors.white,
                  shadows: [Shadow(color: Color(0x59000000), offset: Offset(0, 1))],
                )),
          ),
          Container(
            height: 3,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: colors.$1.withValues(alpha: 0.18),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(widthFactor: share.clamp(0.0, 1.0), heightFactor: 1, child: ColoredBox(color: colors.$1)),
          ),
        ],
      ),
    );
  }
}

/// The hours as a sunburst: faint rays behind, a slice for each hour as far out as its plays, the shown one
/// strongest, and a chrome hub for the hour's text over it
class SunPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final JukeboxColors j;

  SunPainter({required this.hours, required this.shown, required this.j});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    final step = 2 * math.pi / hours.length;
    Path slice(double r0, double r1, double a0, double a1) => Path()
      ..arcTo(Rect.fromCircle(center: c, radius: r1), a0 - math.pi / 2, a1 - a0, true)
      ..arcTo(Rect.fromCircle(center: c, radius: r0), a1 - math.pi / 2, a0 - a1, false)
      ..close();
    final ray = Paint()..color = j.text.withValues(alpha: 0.06);
    for (var hour = 0; hour < hours.length; hour += 2) {
      canvas.drawPath(slice(34, 120, hour * step, (hour + 1) * step), ray);
    }
    final most = math.max(1, hours.fold(0, math.max));
    for (final (hour, value) in hours.indexed) {
      final reach = value == 0 ? 41.5 : 40 + 72 * value / most;
      canvas.drawPath(
        slice(38, reach, hour * step + 0.035, (hour + 1) * step - 0.035),
        Paint()..color = j.mood.withValues(alpha: hour == shown ? 1 : 0.4 + 0.5 * value / most),
      );
    }
    final hub = Rect.fromCircle(center: c, radius: 34);
    canvas.drawCircle(c, 34, Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFFFF), Color(0xFFCFD4DB), Color(0xFF8A919C), Color(0xFFDFE3E8), Color(0xFFF4F5F7)],
        stops: [0, 0.45, 0.5, 0.65, 1],
      ).createShader(hub));
    canvas.drawCircle(c, 34, Paint()
      ..color = const Color(0xFF8A919C)
      ..style = PaintingStyle.stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(SunPainter old) => old.shown != shown || old.hours != hours || old.j != j;
}
