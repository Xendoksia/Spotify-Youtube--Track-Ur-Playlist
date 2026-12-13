/// The Record Shop layout (canvas "düzen temaları", Plak dükkânı), as the desktop app's layouts/plak.css and plak.tsx:
/// a record shop's crates on wooden shelves. Tiles are price tags with a punched hole, cards dividers with a tab,
/// numbers handwritten, the number one song half out of its sleeve with a shelf note beside it, the artist behind a
/// divider with their initial, covers in a crate with the record's edge showing and the hours on a record. The
/// pictures stay as they are.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';

const signFont = 'Bungee';
const shopHand = 'Caveat';

/// The layout's colors, given to the pages it dresses as a theme extension
class PlakColors extends ThemeExtension<PlakColors> {
  final Color woodA;
  final Color woodB;
  final Color woodLine;
  final Color card;
  final Color talk;
  final Color onWood;
  final Color text;
  final Color muted;
  final Color grid;
  final Color added;
  final Color removed;

  /// The page's color and its second, the records' labels
  final Color mood;
  final Color mood2;

  const PlakColors({
    required this.woodA,
    required this.woodB,
    required this.woodLine,
    required this.card,
    required this.talk,
    required this.onWood,
    required this.text,
    required this.muted,
    required this.grid,
    required this.added,
    required this.removed,
    required this.mood,
    required this.mood2,
  });

  /// The colors made so far, by the page's colors in steps: a new period with a cover of nearly the same colors
  /// keeps the same colors and theme, so the whole page is not rebuilt for it (as PixelColors)
  static final _made = <String, PlakColors>{};

  factory PlakColors.from(Mood? mood, Brightness brightness) {
    double step(double value, double size) => (value / size).round() * size;
    final h = step(mood?.hue ?? 230, 10);
    final c = step(mood?.chroma ?? 0.08, 0.02);
    final h2 = step(mood?.hue2 ?? (h + 55) % 360, 10);
    final c2 = step(mood?.chroma2 ?? c, 0.02);
    final lift = step(mood?.lift ?? 0, 0.02);
    return _made.putIfAbsent('$h $c $h2 $c2 $lift ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      final light = (dark ? 0.66 : 0.58) + lift;
      return PlakColors(
        woodA: dark ? oklchColor(0.27, 0.035, 50) : oklchColor(0.74, 0.07, 62),
        woodB: dark ? oklchColor(0.24, 0.03, 48) : oklchColor(0.68, 0.075, 58),
        woodLine: dark ? oklchColor(0.18, 0.02, 45) : oklchColor(0.6, 0.07, 55),
        card: dark ? const Color(0xFF1D1B19) : const Color(0xFFF8F7F3),
        talk: dark ? oklchColor(0.88, 0.08, h2 + 70) : oklchColor(0.95, 0.07, h2 + 70),
        onWood: dark ? const Color(0xFFF2E7DA) : const Color(0xFF2A1A0E),
        text: dark ? const Color(0xFFF2EFE9) : const Color(0xFF1C1A18),
        muted: dark ? const Color(0xFFB9B3AA) : const Color(0xFF5B5650),
        grid: dark ? const Color(0xFF34302B) : const Color(0xFFD9D5CC),
        added: dark ? const Color(0xFF5FD387) : const Color(0xFF157A36),
        removed: dark ? const Color(0xFFFF7276) : const Color(0xFFBE2430),
        mood: oklchColor(light, c, h),
        mood2: oklchColor(light + 0.1, c2, h2),
      );
    });
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static PlakColors? of(BuildContext context) => Theme.of(context).extension<PlakColors>();

  @override
  PlakColors copyWith() => this;

  @override
  PlakColors lerp(PlakColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: cards on wooden shelves
ThemeData plakTheme(ThemeData base, PlakColors p) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    colorScheme: base.colorScheme.copyWith(onSurface: p.text, surfaceContainer: p.card),
    cardTheme: base.cardTheme.copyWith(
      color: p.card,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    extensions: [
      Palette(
        muted: p.muted,
        border: p.grid,
        chart: p.mood,
        added: p.added,
        removed: p.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: p.muted,
      ),
      p,
    ],
  );
}

/// The page in the layout on its shelves, with the layout's theme for everything on it
class PlakPage extends StatelessWidget {
  final PlakColors colors;
  final Widget child;

  const PlakPage({super.key, required this.colors, required this.child});

  /// The theme made for each set of colors, so a rebuild with the same colors gives the same theme and nothing under
  /// it is rebuilt for it
  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : plakTheme(base, colors);
    _themes[colors] = (base, theme);
    // The ground is the same frame after frame: kept as a picture the screen caches, so scrolling does not draw
    // its texture again on every frame
    return CustomPaint(
      painter: _ShelvesPainter(colors),
      isComplex: true,
      willChange: false,
      child: Theme(data: theme, child: DefaultTextStyle.merge(style: TextStyle(color: colors.text), child: child)),
    );
  }
}

/// Wooden shelves: a board every 49 px with its darker edge
class _ShelvesPainter extends CustomPainter {
  final PlakColors p;

  _ShelvesPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = p.woodA);
    final edge = Paint()..color = p.woodB;
    final line = Paint()..color = p.woodLine;
    for (var y = 46.0; y < size.height; y += 49) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2), edge);
      canvas.drawRect(Rect.fromLTWH(0, y + 2, size.width, 1), line);
    }
  }

  @override
  bool shouldRepaint(_ShelvesPainter old) => old.p != p;
}

/// A sign's letters
TextStyle sign({double size = 11, Color? color}) => TextStyle(fontFamily: signFont, fontSize: size, color: color);

/// Handwriting
TextStyle shopHandwriting({double size = 16, Color? color, FontWeight weight = FontWeight.w700}) =>
    TextStyle(fontFamily: shopHand, fontSize: size, fontWeight: weight, height: 1.05, color: color);

/// A card as a divider in the crate: its title on a tab above its top left corner
class PlakSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const PlakSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = PlakColors.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 27,
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          decoration: BoxDecoration(color: p.card, borderRadius: const BorderRadius.vertical(top: Radius.circular(10))),
          child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: sign(size: 12, color: p.text)),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(10),
              bottomLeft: Radius.circular(10),
              bottomRight: Radius.circular(10),
            ),
            boxShadow: const [BoxShadow(color: Color(0x2E281400), offset: Offset(0, 2))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [if (trailing != null) Align(alignment: Alignment.centerRight, child: trailing), child],
          ),
        ),
      ],
    );
  }
}

/// A price tag: its left end cut to a point with a punched hole
class PriceTag extends StatelessWidget {
  final Widget child;

  const PriceTag({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = PlakColors.of(context)!;
    return ClipPath(
      clipper: const _TagClipper(),
      child: Container(
        color: p.card,
        padding: const EdgeInsets.fromLTRB(30, 10, 12, 10),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            Positioned(
              left: -19,
              top: 0,
              bottom: 0,
              child: Center(child: Container(width: 8, height: 8, decoration: BoxDecoration(color: p.woodA, shape: BoxShape.circle))),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagClipper extends CustomClipper<Path> {
  const _TagClipper();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(16, 0)
    ..lineTo(size.width - 4, 0)
    ..quadraticBezierTo(size.width, 0, size.width, 4)
    ..lineTo(size.width, size.height - 4)
    ..quadraticBezierTo(size.width, size.height, size.width - 4, size.height)
    ..lineTo(16, size.height)
    ..lineTo(0, size.height / 2)
    ..close();

  @override
  bool shouldReclip(_TagClipper old) => false;
}

/// A record's grooves round a label in [label]
class _RecordPainter extends CustomPainter {
  final Color label;
  final double labelShare;

  const _RecordPainter(this.label, {this.labelShare = 0.29});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF141414));
    final groove = Paint()
      ..color = const Color(0xFF252525)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var at = r * labelShare + 2; at < r; at += 2.5) {
      canvas.drawCircle(c, at, groove);
    }
    canvas.drawCircle(c, r * labelShare, Paint()..color = label);
    canvas.drawCircle(c, 3, Paint()..color = const Color(0xFFE6E6E6));
  }

  @override
  bool shouldRepaint(_RecordPainter old) => old.label != label;
}

/// The number one song half out of its sleeve: the cover with its record sliding out to the right
class Sleeve extends StatelessWidget {
  final Widget cover;

  const Sleeve({super.key, required this.cover});

  @override
  Widget build(BuildContext context) {
    final p = PlakColors.of(context)!;
    return SizedBox(
      width: 148,
      height: 104,
      child: Stack(
        children: [
          Positioned(
            left: 44,
            top: 2,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: const Cubic(0.2, 0.8, 0.3, 1),
              builder: (context, t, child) => Transform.translate(
                offset: Offset(-44 * (1 - t), 0),
                child: Transform.rotate(angle: -120 * math.pi / 180 * (1 - t), child: child),
              ),
              child: SizedBox.square(dimension: 100, child: CustomPaint(painter: _RecordPainter(p.mood))),
            ),
          ),
          Container(
            width: 104,
            height: 104,
            decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x59000000), offset: Offset(2, 3), blurRadius: 4)]),
            child: FittedBox(child: cover),
          ),
        ],
      ),
    );
  }
}

/// A list's cover in the crate, the record's edge with its label in [label] showing behind it
class CrateCover extends StatelessWidget {
  final Widget cover;
  final Color label;

  const CrateCover({super.key, required this.cover, required this.label});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 58,
        height: 42,
        child: Stack(
          children: [
            Positioned(left: 16, top: 1, child: SizedBox.square(dimension: 40, child: CustomPaint(painter: _RecordPainter(label, labelShare: 0.22)))),
            SizedBox.square(dimension: 42, child: FittedBox(child: cover)),
          ],
        ),
      );
}

/// A round price sticker in [color] with a number on it
class PriceSticker extends StatelessWidget {
  final String text;
  final Color color;

  const PriceSticker({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: -10 * math.pi / 180,
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 1))],
          ),
          child: FittedBox(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(text, style: sign(size: 13, color: Colors.white)),
            ),
          ),
        ),
      );
}

/// The hours as slices on a record's grooves, the shown one strongest, its label in the page's second color
class VinylClockPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final PlakColors p;

  VinylClockPainter({required this.hours, required this.shown, required this.p});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    canvas.drawCircle(c, 120, Paint()..color = const Color(0xFF121212));
    final groove = Paint()
      ..color = const Color(0xFF2A2A2A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var k = 0; k < 16; k++) {
      canvas.drawCircle(c, 44 + k * 4.6, groove);
    }
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    for (final (hour, value) in hours.indexed) {
      if (value == 0) continue;
      final a0 = hour * step + 0.03 - math.pi / 2;
      final sweep = step - 0.06;
      final path = Path()
        ..arcTo(Rect.fromCircle(center: c, radius: 42 + 74 * value / most), a0, sweep, true)
        ..arcTo(Rect.fromCircle(center: c, radius: 42), a0 + sweep, -sweep, false)
        ..close();
      canvas.drawPath(path, Paint()..color = p.mood.withValues(alpha: hour == shown ? 0.95 : 0.35 + 0.45 * value / most));
    }
    canvas.drawCircle(c, 40, Paint()..color = p.mood2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(VinylClockPainter old) => old.shown != shown || old.hours != hours || old.p != p;
}
