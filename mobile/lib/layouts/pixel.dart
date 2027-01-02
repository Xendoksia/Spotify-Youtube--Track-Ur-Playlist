/// The Pixel layout (canvas "düzen temaları", Piksel), as the desktop app's layouts/pixel.css and pixel.tsx: an
/// eight-bit game's dialog boxes on a four-tone ground made from the page's color, with a dithered band at the top,
/// health bars, the tiles' ten squares against the previous period and the hours
/// as rays of blocks round a pixel clock face.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';
import 'painted_once.dart';

const pixelFont = 'PixelifySans';

/// A pixel block: the dialog boxes' frame
const pixelBlock = 4.0;

/// The layout's colors, all from the page's color, given to the pages it dresses as a theme extension
class PixelColors extends ThemeExtension<PixelColors> {
  final Color ground;
  final Color band;
  final Color ink;
  final Color surface;
  final Color muted;
  final Color edge;
  final Color dim;
  final Color mid;
  final Color peak;

  const PixelColors({
    required this.ground,
    required this.band,
    required this.ink,
    required this.surface,
    required this.muted,
    required this.edge,
    required this.dim,
    required this.mid,
    required this.peak,
  });

  /// The colors made so far, by the page color's hue in steps of 10 degrees: a new period with a cover of nearly the
  /// same color keeps the same colors and theme, so the whole page is not rebuilt for it
  static final _made = <String, PixelColors>{};

  factory PixelColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 230) / 10).round() * 10.0;
    final c = ((mood?.chroma ?? 0.08) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () => PixelColors._make(h, c, brightness));
  }

  factory PixelColors._make(double h, double c, Brightness brightness) {
    final ink = oklchColor(brightness == Brightness.dark ? 0.95 : 0.28, brightness == Brightness.dark ? 0.03 : 0.07, h);
    return brightness == Brightness.dark
        ? PixelColors(
            ground: oklchColor(0.17, 0.04, h),
            band: oklchColor(0.32, 0.07, h),
            ink: ink,
            surface: oklchColor(0.22, 0.05, h),
            muted: oklchColor(0.76, 0.07, h),
            edge: oklchColor(0.9, 0.05, h),
            dim: oklchColor(0.27, 0.05, h),
            mid: oklchColor(0.5, c * 0.8, h),
            peak: oklchColor(0.7, c, h),
          )
        : PixelColors(
            ground: oklchColor(0.955, 0.03, h),
            band: oklchColor(0.84, 0.07, h),
            ink: ink,
            surface: oklchColor(0.985, 0.014, h),
            muted: oklchColor(0.44, 0.08, h),
            edge: ink,
            dim: oklchColor(0.91, 0.035, h),
            mid: oklchColor(0.72, c * 0.8, h),
            peak: oklchColor(0.58, c, h),
          );
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static PixelColors? of(BuildContext context) => Theme.of(context).extension<PixelColors>();

  @override
  PixelColors copyWith() => this;

  @override
  PixelColors lerp(PixelColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: its letters, its boxes and its colors
ThemeData pixelTheme(ThemeData base, PixelColors p) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: pixelFont, bodyColor: p.ink, displayColor: p.ink),
    colorScheme: base.colorScheme.copyWith(onSurface: p.ink, surfaceContainer: p.surface),
    cardTheme: base.cardTheme.copyWith(color: p.surface, shape: PixelBorder(color: p.edge, inner: p.band)),
    extensions: [
      Palette(
        muted: p.muted,
        border: p.band,
        chart: p.peak,
        added: base.brightness == Brightness.dark ? oklchColor(0.78, 0.16, 150) : oklchColor(0.52, 0.15, 150),
        removed: base.brightness == Brightness.dark ? oklchColor(0.72, 0.17, 25) : oklchColor(0.54, 0.19, 25),
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: p.muted,
      ),
      p,
    ],
  );
}

/// A dialog box's edge: four bars a block thick with the corners left out, and a light line inside
class PixelBorder extends ShapeBorder {
  final Color color;
  final Color inner;
  final double block;

  const PixelBorder({required this.color, required this.inner, this.block = pixelBlock});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(block);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final b = block;
    return Path()
      ..moveTo(rect.left + b, rect.top)
      ..lineTo(rect.right - b, rect.top)
      ..lineTo(rect.right - b, rect.top + b)
      ..lineTo(rect.right, rect.top + b)
      ..lineTo(rect.right, rect.bottom - b)
      ..lineTo(rect.right - b, rect.bottom - b)
      ..lineTo(rect.right - b, rect.bottom)
      ..lineTo(rect.left + b, rect.bottom)
      ..lineTo(rect.left + b, rect.bottom - b)
      ..lineTo(rect.left, rect.bottom - b)
      ..lineTo(rect.left, rect.top + b)
      ..lineTo(rect.left + b, rect.top + b)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()..addRect(rect.deflate(block));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final b = block;
    final edge = Paint()..color = color;
    canvas.drawRect(Rect.fromLTWH(rect.left + b, rect.top, rect.width - 2 * b, b), edge);
    canvas.drawRect(Rect.fromLTWH(rect.left + b, rect.bottom - b, rect.width - 2 * b, b), edge);
    canvas.drawRect(Rect.fromLTWH(rect.left, rect.top + b, b, rect.height - 2 * b), edge);
    canvas.drawRect(Rect.fromLTWH(rect.right - b, rect.top + b, b, rect.height - 2 * b), edge);
    canvas.drawRect(
      rect.deflate(b + 1),
      Paint()
        ..color = inner
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  ShapeBorder scale(double t) => PixelBorder(color: color, inner: inner, block: block * t);
}

/// The page's ground: the light tone with a dithered band fading out from the top, square by square
class PixelGround extends CustomPainter {
  final PixelColors colors;

  const PixelGround(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.ground);
    final band = Paint()..color = colors.band;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 30), band);
    // Each step two rows of 4 px squares: every other one, then one in four, then one in eight
    void dither(double top, bool Function(int x, int y) on) {
      for (var row = 0; row < 4; row++) {
        for (var column = 0; column * 4 < size.width; column++) {
          if (on(column, row)) canvas.drawRect(Rect.fromLTWH(column * 4.0, top + row * 4, 4, 4), band);
        }
      }
    }

    dither(30, (x, y) => (x + y) % 2 == 0);
    dither(46, (x, y) => x % 2 == 0 && y % 2 == 0);
    dither(62, (x, y) => x % 4 == 0 && y % 2 == 0);
  }

  @override
  bool shouldRepaint(PixelGround old) => old.colors != colors;
}

/// The page in the layout over its ground, with the layout's theme for everything on it
class PixelPage extends StatelessWidget {
  final PixelColors colors;
  final Widget child;

  const PixelPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : pixelTheme(base, colors);
    _themes[colors] = (base, theme);
    // The ground is the same frame after frame: turned into an image once, as the phone's renderer keeps no pictures
    // and would draw its thousand squares again on every frame of a scroll
    return CustomPaint(
      painter: PaintedOnce(PixelGround(colors), key: colors, ratio: MediaQuery.devicePixelRatioOf(context)),
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: pixelFont, color: colors.ink), child: child),
      ),
    );
  }
}

/// A frame two pixels thick round a square, its corners left out
class PixelFrame extends StatelessWidget {
  final Widget child;
  final double width;

  /// The frame faded with a faded picture in it
  final double opacity;

  const PixelFrame({super.key, required this.child, this.width = 2, this.opacity = 1});

  @override
  Widget build(BuildContext context) {
    final colors = PixelColors.of(context);
    if (colors == null) return child;
    return CustomPaint(
      foregroundPainter: _FramePainter(opacity < 1 ? colors.edge.withValues(alpha: colors.edge.a * opacity) : colors.edge, width),
      child: Padding(padding: EdgeInsets.all(width), child: child),
    );
  }
}

class _FramePainter extends CustomPainter {
  final Color color;
  final double width;

  _FramePainter(this.color, this.width);

  @override
  void paint(Canvas canvas, Size size) {
    final w = width;
    final paint = Paint()..color = color;
    canvas.drawRect(Rect.fromLTWH(w, 0, size.width - 2 * w, w), paint);
    canvas.drawRect(Rect.fromLTWH(w, size.height - w, size.width - 2 * w, w), paint);
    canvas.drawRect(Rect.fromLTWH(0, w, w, size.height - 2 * w), paint);
    canvas.drawRect(Rect.fromLTWH(size.width - w, w, w, size.height - 2 * w), paint);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.color != color || old.width != width;
}

/// A share as a health bar: a dark frame, a light inside and the fill cut every eight pixels
class PixelBar extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const PixelBar({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final p = PixelColors.of(context)!;
    return PixelFrame(
      child: SizedBox(
        height: 10,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: share),
          duration: changeDuration,
          curve: changeCurve,
          builder: (context, share, _) => CustomPaint(painter: _BarPainter(share, colors, p.ground)),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final double share;
  final (Color, Color) colors;
  final Color ground;

  _BarPainter(this.share, this.colors, this.ground);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final width = size.width * share.clamp(0.0, 1.0);
    final fill = Rect.fromLTWH(0, 0, width, size.height);
    canvas.drawRect(fill, Paint()..shader = LinearGradient(colors: [colors.$2, colors.$1]).createShader(fill));
    final gap = Paint()..color = ground;
    for (var x = 6.0; x < width; x += 8) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 2, size.height), gap);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.share != share || old.colors != colors || old.ground != ground;
}

/// A tile's change against the previous period ("▼ %3" or "▲ 12%") as how full the period is of the previous one
double? previousShare(String note) {
  final found = RegExp(r'(\d+(?:[.,]\d+)?)\s*%|%\s*(\d+(?:[.,]\d+)?)').firstMatch(note);
  if (found == null) return note.contains('=') ? 1 : null;
  final percent = double.parse((found.group(1) ?? found.group(2))!.replaceAll(',', '.')) / 100;
  return note.contains('▼') ? 1 - percent : 1 + percent;
}

/// Ten squares, as many lit as the period reaches of the previous one
class PixelMeter extends StatelessWidget {
  final double share;

  const PixelMeter({super.key, required this.share});

  @override
  Widget build(BuildContext context) {
    final p = PixelColors.of(context)!;
    final lit = (share * 10).round().clamp(0, 10);
    final mood = MoodColor.of(context) ?? p.peak;
    return Container(
      height: 14,
      margin: const EdgeInsets.only(top: 6, bottom: 4),
      padding: const EdgeInsets.all(2),
      color: p.edge,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var k = 0; k < 10; k++) ...[
            if (k > 0) const SizedBox(width: 2),
            Expanded(child: ColoredBox(color: k < lit ? mood : p.ground)),
          ],
        ],
      ),
    );
  }
}

/// The hours as a pixel clock face: a clean rim and hub, and for each hour a ray of five 2×2 blocks from the hub,
/// lit as far as its plays reach, the shown hour in the page's color
class PixelClockPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final Color peak;
  final Color mid;
  final Color dim;
  final Color rim;

  PixelClockPainter({
    required this.hours,
    required this.shown,
    required this.peak,
    required this.mid,
    required this.dim,
    required this.rim,
  });

  static const grid = 64;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / grid;
    const middle = grid / 2;
    final most = hours.fold(0, math.max);
    void dot(int x, int y, int span, Color color) =>
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, span * cell + 0.3, span * cell + 0.3), Paint()..color = color);
    for (var y = 0; y < grid; y++) {
      for (var x = 0; x < grid; x++) {
        final distance = math.sqrt(math.pow(x + 0.5 - middle, 2) + math.pow(y + 0.5 - middle, 2));
        if ((distance - 30).abs() < 0.5 || (distance - 9).abs() < 0.5) dot(x, y, 1, rim);
      }
    }
    final step = 2 * math.pi / hours.length;
    for (var hour = 0; hour < hours.length; hour += 6) {
      for (final r in [27.5, 28.5]) {
        dot((middle + r * math.sin(hour * step)).floor(), (middle - r * math.cos(hour * step)).floor(), 1, rim);
      }
    }
    for (final (hour, value) in hours.indexed) {
      final angle = (hour + 0.5) * step;
      final on = value > 0 && most > 0 ? math.max(1, (5 * value / most).ceil()) : 0;
      for (var k = 0; k < 5; k++) {
        final r = 12.2 + k * 3.3;
        dot((middle + r * math.sin(angle) - 1).round(), (middle - r * math.cos(angle) - 1).round(), 2,
            k < on ? (hour == shown ? peak : mid) : dim);
      }
    }
  }

  @override
  bool shouldRepaint(PixelClockPainter old) =>
      old.shown != shown || old.hours != hours || old.peak != peak || old.mid != mid || old.dim != dim;
}

/// A card's title as a dark tab over its box's top edge, the card's content under it
class PixelSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const PixelSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = PixelColors.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 26, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (trailing != null) Align(alignment: Alignment.centerRight, child: trailing),
                  child,
                ],
              ),
            ),
          ),
          Positioned(
            top: -13,
            left: 12,
            right: 12,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                color: p.ink,
                padding: const EdgeInsets.fromLTRB(10, 5, 10, 4),
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: pixelFont,
                    color: p.ground,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The navigation's icons drawn on a 12×12 grid ("#" a lit pixel), the same as the desktop app's (pixel.tsx)
const pixelIcons = {
  'stats': ['............', '..........##', '..........##', '......##..##', '......##..##', '..##..##..##',
      '..##..##..##', '..##..##..##', '..##..##..##', '..##..##..##', '############', '............'],
  'disc': ['....####....', '..##....##..', '.#........#.', '.#..####..#.', '#..#....#..#', '#..#.##.#..#',
      '#..#.##.#..#', '#..#....#..#', '.#..####..#.', '.#........#.', '..##....##..', '....####....'],
  'discover': ['.....##.....', '.....##.....', '.....##.....', '....####....', '..########..', '############',
      '############', '..########..', '....####....', '.....##.....', '.....##.....', '.....##.....'],
  'friends': ['............', '..##.....##.', '.####...####', '.####...####', '..##.....##.', '............',
      '.####...####', '######.#####', '######.#####', '######.#####', '............', '............'],
  'account': ['....####....', '...######...', '...######...', '...######...', '....####....', '............',
      '..########..', '.##########.', '############', '############', '############', '............'],
};

/// A navigation icon as pixels
class PixelIcon extends StatelessWidget {
  final String name;
  final Color color;
  final double size;

  const PixelIcon({super.key, required this.name, required this.color, this.size = 20});

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: _IconPainter(pixelIcons[name] ?? const [], color)));
}

class _IconPainter extends CustomPainter {
  final List<String> rows;
  final Color color;

  _IconPainter(this.rows, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 12;
    // All the squares in one path, drawn at once: the bar is drawn again on every frame of a scroll, a draw for each
    // of its some 250 squares cost the Pixel layout's pages their frames
    final squares = Path();
    for (final (y, row) in rows.indexed) {
      for (var x = 0; x < row.length; x++) {
        if (row[x] == '#') squares.addRect(Rect.fromLTWH(x * cell, y * cell, cell + 0.2, cell + 0.2));
      }
    }
    canvas.drawPath(squares, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.rows != rows || old.color != color;
}
