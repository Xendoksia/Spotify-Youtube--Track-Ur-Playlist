/// The Ticket layout (canvas "düzen temaları", Bilet), as the desktop app's layouts/bilet.css and bilet.tsx: concert
/// tickets printed on stock in the page's color. Tiles are small tickets with a serial number on their stub, the
/// number ones whole tickets with their fields, a punched hole and a barcode made from their name, cards notched at
/// their sides, the lists separated by perforated lines, the days a roll of tickets and the hours a rubber stamp.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const slabFont = 'AlfaSlabOne';
const condFont = 'BarlowCondensed';
const serialFont = 'MartianMono';

/// The layout's colors, given to the pages it dresses as a theme extension
class BiletColors extends ThemeExtension<BiletColors> {
  final Color ground;
  final Color stock;
  final Color stock2;
  final Color ink;
  final Color ink2;
  final Color perf;
  final Color muted;
  final Color added;
  final Color removed;

  /// The page's color and its second, the bars and the roll
  final Color mood;
  final Color mood2;

  const BiletColors({
    required this.ground,
    required this.stock,
    required this.stock2,
    required this.ink,
    required this.ink2,
    required this.perf,
    required this.muted,
    required this.added,
    required this.removed,
    required this.mood,
    required this.mood2,
  });

  /// The colors made so far, by the page's two colors in steps: a new period with a cover of nearly the same
  /// colors keeps the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, BiletColors>{};

  factory BiletColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final c = step(mood?.chroma ?? 0.08, 0.02);
    final h2 = step(mood?.hue2 ?? (h + 55) % 360, 10);
    final c2 = step(mood?.chroma2 ?? c, 0.02);
    final lift = step(mood?.lift ?? 0, 0.02);
    return _made.putIfAbsent(
        '$h $c $h2 $c2 $lift ${brightness.name}', () => BiletColors._make(h, c, h2, c2, lift, brightness));
  }

  factory BiletColors._make(double h, double c, double h2, double c2, double lift, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final light = (dark ? 0.66 : 0.52) + lift;
    final first = oklchColor(light, c, h);
    final second = oklchColor(light + 0.1, c2, h2);
    return dark
        ? BiletColors(
            ground: const Color(0xFF121316),
            stock: oklchColor(0.31, 0.075, h),
            stock2: oklchColor(0.26, 0.065, h),
            ink: oklchColor(0.95, 0.03, h),
            ink2: oklchColor(0.82, 0.12, h),
            perf: oklchColor(0.45, 0.07, h),
            muted: oklchColor(0.8, 0.05, h),
            added: oklchColor(0.8, 0.15, 150),
            removed: oklchColor(0.75, 0.16, 25),
            mood: first,
            mood2: second,
          )
        : BiletColors(
            ground: oklchColor(0.85, 0.02, h),
            stock: oklchColor(0.955, 0.035, h),
            stock2: oklchColor(0.9, 0.055, h),
            ink: oklchColor(0.27, 0.08, h),
            ink2: oklchColor(0.48, 0.14, h),
            perf: oklchColor(0.72, 0.05, h),
            muted: oklchColor(0.44, 0.06, h),
            added: oklchColor(0.5, 0.15, 150),
            removed: oklchColor(0.52, 0.19, 25),
            mood: first,
            mood2: second,
          );
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static BiletColors? of(BuildContext context) => Theme.of(context).extension<BiletColors>();

  @override
  BiletColors copyWith() => this;

  @override
  BiletColors lerp(BiletColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: condensed print on ticket stock
ThemeData biletTheme(ThemeData base, BiletColors b) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: condFont, bodyColor: b.ink, displayColor: b.ink),
    colorScheme: base.colorScheme.copyWith(onSurface: b.ink, surfaceContainer: b.stock),
    cardTheme: base.cardTheme.copyWith(
      color: b.stock,
      // Flat: a shadow along every ticket's notched outline held up the scrolling
      elevation: 0,
      shape: const SideNotchBorder(),
    ),
    extensions: [
      Palette(
        muted: b.muted,
        border: b.perf,
        chart: b.mood,
        added: b.added,
        removed: b.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: b.muted,
      ),
      b,
    ],
  );
}

/// The page in the layout on its ground, with the layout's theme for everything on it
class BiletPage extends StatelessWidget {
  final BiletColors colors;
  final Widget child;

  const BiletPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : biletTheme(base, colors);
    _themes[colors] = (base, theme);
    return ColoredBox(
      color: colors.ground,
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: condFont, color: colors.ink), child: child),
      ),
    );
  }
}

/// Condensed print in capitals: labels and headings
TextStyle printed(BuildContext context, {double size = 12, Color? color, FontWeight weight = FontWeight.w700}) =>
    TextStyle(
      fontFamily: condFont,
      fontWeight: weight,
      fontSize: size,
      letterSpacing: size * 0.1,
      color: color ?? BiletColors.of(context)?.muted,
    );

/// A rounded ticket with round notches cut out of it at [notches] (from its rect)
abstract class _NotchedBorder extends ShapeBorder {
  final double notch;

  const _NotchedBorder({required this.notch});

  static const radius = 7.0;

  List<Offset> notches(Rect rect);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final card = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final holes = Path();
    for (final at in notches(rect)) {
      holes.addOval(Rect.fromCircle(center: at, radius: notch));
    }
    return Path.combine(PathOperation.difference, card, holes);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
}

/// A card notched at both sides at the line under its title
class SideNotchBorder extends _NotchedBorder {
  final double at;

  const SideNotchBorder({this.at = 46}) : super(notch: 9);

  @override
  List<Offset> notches(Rect rect) => [Offset(rect.left, rect.top + at), Offset(rect.right, rect.top + at)];

  @override
  ShapeBorder scale(double t) => this;
}

/// A ticket notched at the top and bottom of its stub's tear line, [stub] from its right
class StubNotchBorder extends _NotchedBorder {
  final double stub;

  const StubNotchBorder({required this.stub, super.notch = 7});

  @override
  List<Offset> notches(Rect rect) => [Offset(rect.right - stub, rect.top), Offset(rect.right - stub, rect.bottom)];

  @override
  ShapeBorder scale(double t) => this;
}

/// A perforation: a row (or column) of small holes in [color], the ground showing through
class PerforationPainter extends CustomPainter {
  final Color color;
  final double every;
  final double size;
  final bool down;

  const PerforationPainter(this.color, {this.every = 8, this.size = 1.6, this.down = false});

  @override
  void paint(Canvas canvas, Size area) {
    final paint = Paint()..color = color;
    final length = down ? area.height : area.width;
    for (var at = every / 2; at < length; at += every) {
      canvas.drawCircle(down ? Offset(area.width / 2, at) : Offset(at, area.height / 2), size, paint);
    }
  }

  @override
  bool shouldRepaint(PerforationPainter old) => old.color != color || old.every != every || old.size != size;
}

/// A row's perforated bottom edge
class BottomPerforation extends CustomPainter {
  final Color color;

  const BottomPerforation(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 3.0; x < size.width; x += 6) {
      canvas.drawCircle(Offset(x, size.height - 1), 1, paint);
    }
  }

  @override
  bool shouldRepaint(BottomPerforation old) => old.color != color;
}

/// A card's title in condensed capitals, torn off along a perforation, with the numbers a list runs through
class BiletSection extends StatelessWidget {
  final String title;
  final String? meta;
  final Widget child;
  final Widget? trailing;

  const BiletSection({super.key, required this.title, required this.child, this.meta, this.trailing});

  @override
  Widget build(BuildContext context) {
    final b = BiletColors.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 26,
              child: Row(
                children: [
                  Expanded(
                    child: Text(title.toUpperCase(),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: printed(context, size: 13.5, color: b.ink)),
                  ),
                  if (meta != null) Text(meta!, style: TextStyle(fontFamily: serialFont, fontSize: 9.5, color: b.muted)),
                  ?trailing,
                ],
              ),
            ),
            SizedBox(height: 4, child: CustomPaint(painter: PerforationPainter(b.ground))),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// A small ticket: [child] beside a stub with [serial] down it
class SmallTicket extends StatelessWidget {
  final Widget child;
  final String serial;

  const SmallTicket({super.key, required this.child, required this.serial});

  @override
  Widget build(BuildContext context) {
    final b = BiletColors.of(context)!;
    return Card(
      shape: const StubNotchBorder(stub: 40),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: child),
            _Stub(width: 40, color: b, child: RotatedBox(
              quarterTurns: 3,
              child: Text(serial, maxLines: 1, style: TextStyle(fontFamily: serialFont, fontSize: 10, letterSpacing: 0.6, color: b.ink2)),
            )),
          ],
        ),
      ),
    );
  }
}

/// A ticket's stub: a darker strip behind a perforation
class _Stub extends StatelessWidget {
  final double width;
  final BiletColors color;
  final Widget child;

  const _Stub({required this.width, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        color: color.stock2,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: -1,
              top: 8,
              bottom: 8,
              width: 3,
              child: CustomPaint(painter: PerforationPainter(color.ground, every: 7, size: 1.4, down: true)),
            ),
            child,
          ],
        ),
      );
}

/// The bars of a barcode made from a name, the same each time: (top, height) over 90 units
List<(double, double)> barcodeBars(String name) {
  var state = 2166136261;
  for (final unit in name.codeUnits) {
    state = ((state ^ unit) * 16777619) & 0xFFFFFFFF;
  }
  final random = math.Random(state);
  final bars = <(double, double)>[];
  for (var y = 0.0; y < 90;) {
    final width = 1 + random.nextInt(3).toDouble();
    bars.add((y, width));
    y += width + 1 + (random.nextDouble() * 2.4).floorToDouble();
  }
  return bars;
}

class _BarcodePainter extends CustomPainter {
  final String name;
  final Color color;

  _BarcodePainter(this.name, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / 92;
    final paint = Paint()..color = color;
    for (final (y, height) in barcodeBars(name)) {
      canvas.drawRect(Rect.fromLTWH(0, y * s, size.width, height * s), paint);
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => old.name != name || old.color != color;
}

/// The shown period's name, printed on the number ones' tickets
class BiletPeriod extends InheritedWidget {
  final String title;

  const BiletPeriod({super.key, required this.title, required super.child});

  static String of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<BiletPeriod>()?.title ?? '';

  @override
  bool updateShouldNotify(BiletPeriod old) => old.title != title;
}

/// A number one as a whole ticket: the caption and the period across its top, the picture and names, the fields of
/// plays, time and rank, and on its stub a big 1, a punched hole and a barcode made from its name
class Ticket extends StatelessWidget {
  final String caption;
  final String title;
  final String subtitle;
  final Widget picture;
  final List<(String, Widget)> fields;
  final String rankLabel;

  const Ticket({
    super.key,
    required this.caption,
    required this.title,
    required this.subtitle,
    required this.picture,
    required this.fields,
    required this.rankLabel,
  });

  @override
  Widget build(BuildContext context) {
    final b = BiletColors.of(context)!;
    final edge = BorderSide(color: b.ink, width: 1.5);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.only(bottom: 5),
                    decoration: BoxDecoration(border: Border(bottom: edge)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(caption.toUpperCase(),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: printed(context, size: 11.5, color: b.ink2)),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(BiletPeriod.of(context),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: serialFont, fontSize: 9, color: b.muted)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox.square(dimension: 64, child: FittedBox(child: picture)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title.toUpperCase(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: slabFont, fontSize: 20, height: 1.1, color: b.ink)),
                            if (subtitle.isNotEmpty)
                              Text(subtitle.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: printed(context, size: 16, weight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(border: Border.fromBorderSide(edge), borderRadius: BorderRadius.circular(3)),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (index, (label, value)) in fields.indexed)
                            // The time is the longest field
                            Expanded(
                              flex: index == 1 ? 3 : 2,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(8, 3, 6, 4),
                                decoration: BoxDecoration(border: index == 0 ? null : Border(left: edge)),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(label.toUpperCase(), style: printed(context, size: 10)),
                                    DefaultTextStyle.merge(
                                      style: TextStyle(fontFamily: slabFont, fontSize: 15, color: b.ink),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      child: value,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _Stub(
            width: 64,
            color: b,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    children: [
                      Text('1', style: TextStyle(fontFamily: slabFont, fontSize: 38, height: 1, color: b.ink)),
                      Text(rankLabel.toUpperCase(), style: printed(context, size: 9)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(color: b.ground, shape: BoxShape.circle),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(width: 34, height: 92, child: CustomPaint(painter: _BarcodePainter(title, b.ink))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A share as a thin strip in [colors]
class BiletBar extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const BiletBar({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => Container(
          height: 4,
          color: BiletColors.of(context)?.perf.withValues(alpha: 0.35),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: share.clamp(0.0, 1.0),
            heightFactor: 1,
            child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [colors.$2, colors.$1]))),
          ),
        ),
      );
}

/// The hours as a rubber stamp: rings, the busiest hour and its plays round the rim, a slice for each hour as far
/// out as its plays (the shown one darkest) and its hour in the middle, all in worn ink
class StampPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final Color ink;
  final String rim;
  final String label;

  StampPainter({required this.hours, required this.shown, required this.ink, required this.rim, required this.label});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 260;
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.scale(s);
    const c = Offset(130, 130);
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-7 * math.pi / 180);
    canvas.translate(-c.dx, -c.dy);
    Paint ring(double width) => Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    canvas.drawCircle(c, 122, ring(3.2));
    canvas.drawCircle(c, 112, ring(1.3));
    canvas.drawCircle(c, 90, ring(1.3));
    // The rim's text twice round, letter by letter on a circle of 100
    final text = '$rim$rim';
    final style = TextStyle(fontFamily: condFont, fontWeight: FontWeight.w700, fontSize: 12.5, color: ink);
    final letters = [
      for (final char in text.characters)
        TextPainter(text: TextSpan(text: char, style: style), textDirection: TextDirection.ltr)..layout(),
    ];
    final natural = letters.fold(0.0, (sum, letter) => sum + letter.width);
    final gap = (2 * math.pi * 100 - natural) / letters.length;
    var along = 0.0;
    for (final letter in letters) {
      final angle = (along + letter.width / 2) / 100;
      canvas.save();
      canvas.translate(c.dx + 100 * math.sin(angle), c.dy - 100 * math.cos(angle));
      canvas.rotate(angle);
      letter.paint(canvas, Offset(-letter.width / 2, -letter.height + 3));
      canvas.restore();
      along += letter.width + gap;
    }
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    for (final (hour, value) in hours.indexed) {
      if (value == 0) continue;
      final reach = 40 + 46 * value / most;
      final a0 = hour * step + 0.04 - math.pi / 2;
      final sweep = step - 0.08;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: c, radius: reach), a0, sweep, true)
        ..arcTo(Rect.fromCircle(center: c, radius: 38), a0 + sweep, -sweep, false)
        ..close();
      canvas.drawPath(path, Paint()..color = ink.withValues(alpha: hour == shown ? 1 : 0.45 + 0.45 * value / most));
    }
    void centered(String text, double y, TextStyle style) {
      final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
      painter.paint(canvas, Offset(c.dx - painter.width / 2, y - painter.height));
    }

    centered(shown.toString().padLeft(2, '0'), 147, TextStyle(fontFamily: slabFont, fontSize: 34, color: ink));
    centered(label, 160,
        TextStyle(fontFamily: condFont, fontWeight: FontWeight.w700, fontSize: 9, letterSpacing: 1.4, color: ink));
    // Worn ink: small specks rubbed out of the stamp, the same each time
    final random = math.Random(4);
    final rub = Paint()..blendMode = BlendMode.dstOut;
    for (var k = 0; k < 500; k++) {
      final at = Offset(random.nextDouble() * 260, random.nextDouble() * 260);
      canvas.drawCircle(at, 0.4 + random.nextDouble() * 1.1, rub..color = Colors.black.withValues(alpha: 0.5 + random.nextDouble() * 0.5));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(StampPainter old) =>
      old.shown != shown || old.hours != hours || old.ink != ink || old.rim != rim || old.label != label;
}
