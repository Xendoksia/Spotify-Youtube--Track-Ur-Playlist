/// The Teletext layout (canvas "düzen temaları", Teletekst), as the desktop app's layouts/tele.css and tele.tsx: an
/// eighties television's teletext page, the same by day and night. A black screen, eight colors, double height
/// titles in bands of the page's nearest teletext color, bars and columns of separated blocks, and the hours as 24
/// columns of blocks, as teletext cannot draw a circle. The pictures stay as they are.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const teleFont = 'VT323';

const teleRed = Color(0xFFFF3434);
const teleGreen = Color(0xFF38FF38);
const teleYellow = Color(0xFFFFFF38);
const teleBlue = Color(0xFF5A5AFF);
const teleMagenta = Color(0xFFFF38FF);
const teleCyan = Color(0xFF38FFFF);

/// The nearest of teletext's colors to a hue and chroma, white for a grey, as the desktop app's mood.ts
Color teletextColor(double hue, double chroma) {
  if (chroma < 0.035) return Colors.white;
  final h = ((hue % 360) + 360) % 360;
  return h < 45 || h >= 330
      ? teleRed
      : h < 110
      ? teleYellow
      : h < 165
      ? teleGreen
      : h < 250
      ? teleCyan
      : h < 290
      ? teleBlue
      : teleMagenta;
}

/// The nearest of teletext's colors to a color
Color nearestTeletext(Color color) {
  final hsl = HSLColor.fromColor(color);
  if (hsl.saturation < 0.2 || hsl.lightness < 0.12 || hsl.lightness > 0.92) return Colors.white;
  // HSL hues sit a little apart from OKLCH's, matched at the teletext colors' own
  final h = hsl.hue;
  return h < 20 || h >= 320
      ? teleRed
      : h < 75
      ? teleYellow
      : h < 160
      ? teleGreen
      : h < 215
      ? teleCyan
      : h < 270
      ? teleBlue
      : teleMagenta;
}

/// The layout's colors, given to the pages it dresses as a theme extension
class TeleColors extends ThemeExtension<TeleColors> {
  /// The page's nearest teletext color
  final Color tt;

  const TeleColors(this.tt);

  static final _made = <Color, TeleColors>{};

  factory TeleColors.from(Mood? mood) {
    final tt = mood == null ? teleCyan : teletextColor(mood.hue, mood.chroma);
    return _made.putIfAbsent(tt, () => TeleColors(tt));
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static TeleColors? of(BuildContext context) => Theme.of(context).extension<TeleColors>();

  @override
  TeleColors copyWith() => this;

  @override
  TeleColors lerp(TeleColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: teletext's letters on black
ThemeData teleTheme(ThemeData base, TeleColors t) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: teleFont, bodyColor: Colors.white, displayColor: Colors.white),
    colorScheme: base.colorScheme.copyWith(onSurface: Colors.white, surfaceContainer: Colors.black),
    cardTheme: base.cardTheme.copyWith(color: Colors.black, elevation: 0, shape: const RoundedRectangleBorder()),
    extensions: [
      Palette(
        muted: teleCyan,
        border: const Color(0xFF333333),
        chart: t.tt,
        added: teleGreen,
        removed: teleRed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: teleCyan,
      ),
      t,
    ],
  );
}

/// The page in the layout on its black screen, with the layout's theme for everything on it
class TelePage extends StatelessWidget {
  final TeleColors colors;
  final Widget child;

  const TelePage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : teleTheme(base, colors);
    _themes[colors] = (base, theme);
    return ColoredBox(
      color: Colors.black,
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontFamily: teleFont, color: Colors.white, fontSize: 19, height: 1.05),
          child: child,
        ),
      ),
    );
  }
}

/// Teletext letters in a color
TextStyle tele({double size = 19, Color color = Colors.white}) =>
    TextStyle(fontFamily: teleFont, fontSize: size, height: 1.05, color: color, fontWeight: FontWeight.w400);

/// Double height letters: the text stretched to twice its height
class DoubleHeight extends StatelessWidget {
  final String text;
  final TextStyle style;

  const DoubleHeight(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize ?? 19;
    return SizedBox(
      height: size * 1.9,
      child: Transform.scale(
        scaleY: 1.9,
        scaleX: 1,
        alignment: Alignment.topLeft,
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(height: 1)),
      ),
    );
  }
}

/// A title in a band of the page's teletext color
class TeleBand extends StatelessWidget {
  final String text;

  const TeleBand(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: TeleColors.of(context)!.tt,
        padding: const EdgeInsets.fromLTRB(8, 1, 8, 0),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: tele(color: Colors.black)),
      );
}

/// A card: its title in a band, no frame
class TeleSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const TeleSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [Expanded(child: TeleBand(title)), ?trailing]),
          const SizedBox(height: 10),
          child,
        ],
      );
}

/// A share as separated blocks 7 px wide, 2 apart, in [color]
class BlockBar extends StatelessWidget {
  final double share;
  final Color color;

  const BlockBar({super.key, required this.share, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 9,
        width: double.infinity,
        child: CustomPaint(painter: _BlocksPainter(share, color)),
      );
}

class _BlocksPainter extends CustomPainter {
  final double share;
  final Color color;

  _BlocksPainter(this.share, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * share.clamp(0.0, 1.0);
    final path = Path();
    for (var x = 0.0; x < width; x += 9) {
      path.addRect(Rect.fromLTWH(x, 0, math.min(7, width - x), size.height));
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BlocksPainter old) => old.share != share || old.color != color;
}

/// The hours as 24 columns of separated blocks, the shown one in the page's teletext color, a few hours named under
/// them and the shown one written out
class TeleHours extends StatelessWidget {
  final List<int> hours;
  final int shown;
  final String summary;
  final ValueChanged<int> onTouch;

  const TeleHours({super.key, required this.hours, required this.shown, required this.summary, required this.onTouch});

  @override
  Widget build(BuildContext context) {
    final t = TeleColors.of(context)!;
    final most = math.max(1, hours.fold(0, math.max));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (hour, value) in hours.indexed)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTouch(hour),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: SizedBox(
                          height: value == 0 ? 5 : math.max(7, (value / most * 140 / 7).round() * 7).toDouble(),
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: _ColumnBlocks(
                              value == 0 ? const Color(0xFF333333) : hour == shown ? t.tt : Colors.white,
                              solid: value == 0,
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
        const SizedBox(height: 3),
        SizedBox(
          height: 20,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              children: [
                for (final hour in const [0, 6, 12, 18, 23])
                  Positioned(
                    left: (hour + 0.5) / 24 * constraints.maxWidth - 8,
                    child: Text(hour.toString().padLeft(2, '0'), style: tele(size: 16)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(summary, style: tele()),
      ],
    );
  }
}

class _ColumnBlocks extends CustomPainter {
  final Color color;
  final bool solid;

  _ColumnBlocks(this.color, {this.solid = false});

  @override
  void paint(Canvas canvas, Size size) {
    if (solid) {
      canvas.drawRect(Offset.zero & size, Paint()..color = color);
      return;
    }
    final path = Path();
    for (var y = size.height; y > 0; y -= 7) {
      path.addRect(Rect.fromLTWH(0, math.max(0, y - 5), size.width, math.min(5, y)));
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ColumnBlocks old) => old.color != color || old.solid != solid;
}
