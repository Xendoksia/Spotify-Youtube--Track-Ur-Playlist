/// The Wizard school layout (canvas "dört tema", Büyücülük okulu), as the desktop app's layouts/buyu.css and buyu.tsx:
/// a school's great hall. At night the hall under its starry ceiling with floating candles, by day the same hall at
/// dusk with a lavender sky and ivory panels in gold. The tiles are four banners in four colors with their signs (a
/// star, a moon, a key, a leaf), the number one song a portrait in a gilt frame, the artist on a newspaper's front
/// page, bars score tubes with stones in each row's color, the days candles and the hours an astronomical clock.
///
/// The ceiling and the candles are turned into images once (PaintedOnce), the phone's renderer keeping no pictures.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../l10n/strings.dart';
import '../theme/palette.dart';
import 'painted_once.dart';

const gothicFont = 'GrenzeGotisch';
const spectralFont = 'Spectral';

/// The four banners' colors: the cloth and its sign
const _banners = [
  (Color(0xFF7A1420), Color(0xFFE9C46A)),
  (Color(0xFF1A4D2E), Color(0xFFD4DBE0)),
  (Color(0xFF1B2F5E), Color(0xFFD4A06A)),
  (Color(0xFF9A700F), Color(0xFF1D1608)),
];

/// The layout's colors, given to the pages it dresses as a theme extension
class BuyuColors extends ThemeExtension<BuyuColors> {
  final bool dark;
  final Color gold;
  final Color hall;
  final Color hall2;
  final Color title;
  final Color text;
  final Color muted;
  final Color border;
  final Color grid;
  final Color added;
  final Color removed;

  /// The page's color on the clock's band, its busiest ray and the tallest candle
  final Color mood;

  const BuyuColors({
    required this.dark,
    required this.gold,
    required this.hall,
    required this.hall2,
    required this.title,
    required this.text,
    required this.muted,
    required this.border,
    required this.grid,
    required this.added,
    required this.removed,
    required this.mood,
  });

  static final _made = <String, BuyuColors>{};

  factory BuyuColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 290) / 10).round() * 10.0;
    final c = (((mood?.chroma ?? 0.08) + 0.03) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return BuyuColors(
        dark: dark,
        gold: dark ? const Color(0xFFD9B45A) : const Color(0xFF9C7419),
        hall: dark ? const Color(0xFF1D1626) : const Color(0xFFFBF6EC),
        hall2: dark ? const Color(0xFF251C31) : const Color(0xFFFFFDF8),
        title: dark ? const Color(0xFFD9B45A) : const Color(0xFF4A2F6B),
        text: dark ? const Color(0xFFF1E7D0) : const Color(0xFF2A1F35),
        muted: dark ? const Color(0xFFB7A88C) : const Color(0xFF66597A),
        border: dark ? const Color(0x73D9B45A) : const Color(0x8C9C7419),
        grid: dark ? const Color(0x29D9B45A) : const Color(0x295A4678),
        added: dark ? const Color(0xFF7FD18E) : const Color(0xFF2C6B33),
        removed: dark ? const Color(0xFFFF8B7A) : const Color(0xFFA8261C),
        mood: oklchColor(dark ? 0.7 : 0.5, c, h),
      );
    });
  }

  static BuyuColors? of(BuildContext context) => Theme.of(context).extension<BuyuColors>();

  @override
  BuyuColors copyWith() => this;

  @override
  BuyuColors lerp(BuyuColors? other, double t) => t < 0.5 || other == null ? this : other;
}

ThemeData buyuTheme(ThemeData base, BuyuColors b) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: spectralFont, bodyColor: b.text, displayColor: b.text),
    colorScheme: base.colorScheme.copyWith(onSurface: b.text, surfaceContainer: b.hall),
    cardTheme: base.cardTheme.copyWith(
      color: b.hall,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4), side: BorderSide(color: b.border)),
    ),
    extensions: [
      Palette(
        muted: b.muted,
        border: b.grid,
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

/// The page in the layout: the hall's ground with its enchanted ceiling, as one image
class BuyuPage extends StatelessWidget {
  final BuyuColors colors;
  final Widget child;

  const BuyuPage({super.key, required this.colors, required this.child});

  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : buyuTheme(base, colors);
    _themes[colors] = (base, theme);
    return CustomPaint(
      painter: PaintedOnce(_HallPainter(colors), key: colors, ratio: MediaQuery.devicePixelRatioOf(context)),
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: spectralFont, color: colors.text), child: child),
      ),
    );
  }
}

/// A random number source with the same numbers every time, as the desktop app's seeded()
double Function() _seeded(int seed) => () {
  seed = (seed * 16807) % 2147483647;
  return seed / 2147483647;
};

class _HallPainter extends CustomPainter {
  final BuyuColors b;

  _HallPainter(this.b);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final height = math.max(1.0, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: b.dark ? const [Color(0xFF1A1230), Color(0xFF120C1C)] : const [Color(0xFFB9A9D3), Color(0xFFD8CFE6), Color(0xFFE9E3F1)],
          stops: b.dark ? [0, math.min(1, 460 / height)] : [0, math.min(1, 360 / height), math.min(1, 720 / height)],
        ).createShader(rect),
    );
    // The ceiling on its own layer, faded downwards
    const h = 360.0;
    final band = Rect.fromLTWH(0, 0, w, h);
    canvas.saveLayer(band, Paint());
    final r = _seeded(31);
    final star = Paint();
    for (var k = 0; k < w * h / 1400; k++) {
      star.color = b.dark ? const Color(0xFFFFF0D2).withValues(alpha: 0.2 + r() * 0.6) : const Color(0xFFFFFCF0).withValues(alpha: 0.35 + r() * 0.5);
      canvas.drawCircle(Offset(r() * w, r() * h * 0.8), r() * 1.1 + 0.3, star);
    }
    for (var k = 0; k < (w / 34).round(); k++) {
      final x = 12 + r() * (w - 24), y = 40 + r() * (h - 120), s = 0.7 + r() * 0.6;
      final glow = Offset(x, y - 10 * s);
      canvas.drawCircle(
        glow,
        22 * s,
        Paint()
          ..shader = RadialGradient(colors: [const Color(0xFFFFC86E).withValues(alpha: b.dark ? 0.35 : 0.45), const Color(0x00FFC86E)])
              .createShader(Rect.fromCircle(center: glow, radius: 22 * s)),
      );
      canvas.drawRect(Rect.fromLTWH(x - 2.5 * s, y - 4 * s, 5 * s, 18 * s), Paint()..color = const Color(0xF2FAF2DE));
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y - 8 * s), width: 4 * s, height: 8 * s), Paint()..color = const Color(0xFFFFC857));
    }
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF000000), Color(0x99000000), Color(0x00000000)],
          stops: [0, 0.6, 1],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HallPainter old) => old.b != b;
}

/// The hall's black letter
TextStyle gothic({double size = 19, Color? color}) => TextStyle(fontFamily: gothicFont, fontSize: size, fontWeight: FontWeight.w600, color: color, height: 1.1);

/// A card's frame: a thin edge, a gold rule inside a small gap
class BuyuFrame extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const BuyuFrame({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _FramePainter(BuyuColors.of(context)!), child: Padding(padding: padding, child: child));
}

class _FramePainter extends CustomPainter {
  final BuyuColors b;

  _FramePainter(this.b);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final box = RRect.fromRectAndRadius(rect, const Radius.circular(4));
    canvas.drawRRect(
      box,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [b.hall2, b.hall]).createShader(rect),
    );
    canvas.drawRRect(
      box.deflate(0.5),
      Paint()
        ..color = b.border
        ..style = PaintingStyle.stroke,
    );
    canvas.drawRect(
      rect.deflate(4.5),
      Paint()
        ..color = b.gold.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.b != b;
}

/// A card: a gold framed panel, its title centered in black letter
class BuyuSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const BuyuSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final b = BuyuColors.of(context)!;
    return BuyuFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: gothic(size: 19, color: b.gold)),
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

/// A tile as a banner hung from a gold rod, in the color of its [place] with its sign, a swallow tail at its foot
class HallBanner extends StatelessWidget {
  final int place;
  final String label;
  final Widget value;
  final String? note;

  const HallBanner({super.key, required this.place, required this.label, required this.value, this.note});

  @override
  Widget build(BuildContext context) {
    final (cloth, sign) = _banners[place % 4];
    return CustomPaint(
      painter: _BannerPainter(cloth, sign, place % 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 30),
        child: Column(
          children: [
            const SizedBox(height: 22),
            Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: spectralFont, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1, color: sign),
            ),
            const SizedBox(height: 2),
            value,
            if (note != null)
              Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: Color(0xCCFFF6E1))),
          ],
        ),
      ),
    );
  }
}

class _BannerPainter extends CustomPainter {
  final Color cloth;
  final Color sign;
  final int kind;

  _BannerPainter(this.cloth, this.sign, this.kind);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final banner = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..lineTo(w / 2, h - 16)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      banner,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [cloth, Color.lerp(cloth, Colors.black, 0.3)!],
        ).createShader(rect),
    );
    final rod = Rect.fromLTWH(0, 0, w, 8);
    canvas.drawRect(
      rod,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE9C873), Color(0xFF8A6A26)]).createShader(rod),
    );
    paintSign(canvas, Offset(w / 2, 25), 9, kind, sign);
  }

  @override
  bool shouldRepaint(_BannerPainter old) => old.cloth != cloth || old.sign != sign || old.kind != kind;
}

/// A banner's sign, [r] its half size: a star, a moon, a key or a leaf
void paintSign(Canvas canvas, Offset at, double r, int kind, Color color) {
  final paint = Paint()..color = color;
  switch (kind) {
    case 0:
      final star = Path();
      for (var p = 0; p < 10; p++) {
        final a = -math.pi / 2 + p * math.pi / 5, d = p.isEven ? r : r * 0.42;
        final point = at + Offset(d * math.cos(a), d * math.sin(a));
        p == 0 ? star.moveTo(point.dx, point.dy) : star.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(star..close(), paint);
    case 1:
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: at, radius: r)),
          Path()..addOval(Rect.fromCircle(center: at + Offset(r * 0.5, -r * 0.25), radius: r * 0.82)),
        ),
        paint,
      );
    case 2:
      final bow = at + Offset(-r * 0.4, -r * 0.4);
      canvas.drawCircle(
        bow,
        r * 0.42,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.25,
      );
      final shaft = Paint()
        ..color = color
        ..strokeWidth = r * 0.24
        ..strokeCap = StrokeCap.round;
      final tip = at + Offset(r * 0.8, r * 0.8);
      canvas.drawLine(bow + Offset(r * 0.3, r * 0.3), tip, shaft);
      canvas.drawLine(at + Offset(r * 0.5, r * 0.5), at + Offset(r * 0.2, r * 0.8), shaft);
      canvas.drawLine(tip, tip + Offset(-r * 0.3, r * 0.15), shaft);
    default:
      final leaf = Path()
        ..moveTo(at.dx, at.dy - r)
        ..cubicTo(at.dx - r, at.dy - r * 0.2, at.dx - r * 0.6, at.dy + r * 0.6, at.dx, at.dy + r)
        ..cubicTo(at.dx + r * 0.6, at.dy + r * 0.6, at.dx + r, at.dy - r * 0.2, at.dx, at.dy - r);
      canvas.drawPath(leaf, paint);
      canvas.drawLine(
        at + Offset(0, -r * 0.5),
        at + Offset(0, r * 1.1),
        Paint()
          ..color = Color.lerp(color, Colors.white, 0.5)!
          ..strokeWidth = 1,
      );
  }
}

/// The number one song as a portrait in a thick gilt frame
class GiltPortrait extends StatelessWidget {
  final Widget image;

  const GiltPortrait({super.key, required this.image});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(3),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF3D98C), Color(0xFF8A6A26), Color(0xFFF0D47F), Color(0xFF7A5A18)],
        stops: [0, 0.35, 0.55, 1],
      ),
      border: Border.all(color: const Color(0xFF3A2A08)),
    ),
    child: Container(
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFF3A2A08))),
      child: ClipRect(child: SizedBox(width: 78, height: 94, child: FittedBox(fit: BoxFit.cover, child: image))),
    ),
  );
}

/// The number one artist on the front page of the school's newspaper: its masthead, the photo, a headline
class NightPost extends StatelessWidget {
  final Widget image;
  final String title;

  const NightPost({super.key, required this.image, required this.title});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B2418);
    return Transform.rotate(
      angle: -2 * math.pi / 180,
      child: Container(
        width: 112,
        padding: const EdgeInsets.fromLTRB(7, 6, 7, 7),
        decoration: const BoxDecoration(
          color: Color(0xFFEFE6CF),
          boxShadow: [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 3), blurRadius: 6)],
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 2),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ink, width: 2.5))),
              child: Text(context.t('layout.buyu.paper'), textAlign: TextAlign.center, style: gothic(size: 13, color: ink)),
            ),
            const SizedBox(height: 4),
            ClipOval(child: SizedBox.square(dimension: 64, child: FittedBox(fit: BoxFit.cover, child: image))),
            const SizedBox(height: 4),
            Text(
              context.t('layout.buyu.headline', {'name': title}),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: gothic(size: 11, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// A share as a score tube: a glass tube ringed in gold, stones of [colors].$2 in [colors].$1 inside it
class ScoreTube extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const ScoreTube({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final b = BuyuColors.of(context)!;
    return SizedBox(
      height: 10,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _TubePainter(share, colors, b)),
      ),
    );
  }
}

class _TubePainter extends CustomPainter {
  final double share;
  final (Color, Color) colors;
  final BuyuColors b;

  _TubePainter(this.share, this.colors, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    final tube = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6));
    canvas.drawRRect(tube, Paint()..color = b.text.withValues(alpha: 0.08));
    canvas.drawRRect(
      tube.deflate(0.5),
      Paint()
        ..color = b.gold.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke,
    );
    final end = (size.width - 4) * share.clamp(0.0, 1.0);
    if (end < 1) return;
    final fill = Rect.fromLTWH(2, 2, end, size.height - 4);
    canvas.drawRRect(RRect.fromRectAndRadius(fill, const Radius.circular(4)), Paint()..color = colors.$1);
    // The stones: one row of small squares as a single repeated gradient
    final stones = Rect.fromLTWH(2, size.height / 2 - 1.4, end, 2.8);
    canvas.drawRect(
      stones,
      Paint()
        ..shader = LinearGradient(
          colors: [colors.$2.withValues(alpha: 0), colors.$2.withValues(alpha: 0), colors.$2, colors.$2],
          stops: const [0, 0.27, 0.27, 0.73],
          tileMode: TileMode.repeated,
        ).createShader(Rect.fromLTWH(2, 0, 6, 1)),
    );
  }

  @override
  bool shouldRepaint(_TubePainter old) => old.share != share || old.colors != colors || old.b != b;
}

/// The days as candles, the tallest lit brighter with [peakLabel]; [labels] (null where a day has none) under them
class Candles extends StatelessWidget {
  final List<int> values;
  final List<String?> labels;
  final String Function(int index, int value) peakLabel;

  const Candles({super.key, required this.values, required this.labels, required this.peakLabel});

  @override
  Widget build(BuildContext context) {
    final b = BuyuColors.of(context)!;
    final most = values.isEmpty ? 0 : values.reduce(math.max);
    final peak = values.indexOf(most);
    final flag = most == 0 ? '' : peakLabel(peak, most);
    return SizedBox(
      height: 172,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: PaintedOnce(
            _CandlePainter(values, labels, flag, b),
            key: (b, flag, values.join(','), labels.join('|')),
            ratio: MediaQuery.devicePixelRatioOf(context),
          ),
        ),
      ),
    );
  }
}

class _CandlePainter extends CustomPainter {
  final List<int> values;
  final List<String?> labels;
  final String flag;
  final BuyuColors b;

  _CandlePainter(this.values, this.labels, this.flag, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const base = 146.0;
    const top = 44.0;
    final w = size.width;
    final cw = w / values.length;
    final most = math.max(1, values.reduce(math.max));
    final peak = values.indexOf(values.reduce(math.max));
    var last = values.length - 1;
    while (last >= 0 && values[last] == 0) {
      last--;
    }
    canvas.drawLine(
      const Offset(0, base),
      Offset(w, base),
      Paint()
        ..color = b.gold
        ..strokeWidth = 1.2,
    );
    final wax = Paint()..color = const Color(0xFFF3EAD2);
    final waxEdge = Paint()
      ..color = const Color(0xFFC9B78E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    final wick = Paint()
      ..color = const Color(0xFF3B2A1A)
      ..strokeWidth = 1;
    for (final (index, value) in values.indexed) {
      if (index > last) continue;
      final cx = (index + 0.5) * cw, cwid = math.max(3.0, cw * 0.5);
      if (value == 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(cx - cwid / 2, base - 4, cwid, 4), const Radius.circular(1)),
          Paint()..color = const Color(0xFF8F826B),
        );
        continue;
      }
      final h = math.max(10.0, (base - top) * value / most), y = base - h, f = 5 + 5 * value / most;
      final candle = RRect.fromRectAndRadius(Rect.fromLTWH(cx - cwid / 2, y, cwid, h), const Radius.circular(1));
      canvas.drawRRect(candle, index == peak ? (Paint()..color = Color.lerp(const Color(0xFFF3EAD2), b.mood, 0.4)!) : wax);
      canvas.drawRRect(candle, waxEdge);
      canvas.drawLine(Offset(cx, y), Offset(cx, y - 3), wick);
      if (index == peak) canvas.drawCircle(Offset(cx, y - f), f * 2.4, Paint()..color = const Color(0x33FFCF6B));
      final flame = Path()
        ..moveTo(cx, y - 2)
        ..relativeCubicTo(-f * 0.45, 0, -f * 0.4, -f * 1.1, 0, -f * 1.9)
        ..relativeCubicTo(f * 0.4, f * 0.8, f * 0.45, f * 1.9, 0, f * 1.9)
        ..close();
      canvas.drawPath(
        flame,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: const [Color(0xFFFF9A2E), Color(0xFFFFD166), Color(0xFFFFF4C2)],
            stops: const [0, 0.6, 1],
          ).createShader(Rect.fromLTWH(cx - f, y - 2 - f * 1.9, f * 2, f * 1.9)),
      );
      if (index == peak && flag.isNotEmpty) {
        final tag = TextPainter(text: TextSpan(text: flag, style: gothic(size: 13, color: b.gold)), textDirection: TextDirection.ltr)..layout();
        final right = cx < w * 0.62;
        tag.paint(canvas, Offset(right ? cx + 9 : cx - 9 - tag.width, y - f * 2 - tag.height * 0.75));
      }
    }
    for (final (index, label) in labels.indexed) {
      if (label == null) continue;
      final day = TextPainter(
        text: TextSpan(text: label, style: TextStyle(fontFamily: spectralFont, fontSize: 11, fontStyle: FontStyle.italic, color: b.muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      day.paint(canvas, Offset((index + 0.5) * cw - day.width / 2, base + 6));
    }
  }

  @override
  bool shouldRepaint(_CandlePainter old) =>
      old.b != b || old.flag != flag || !listEquals(old.values, values) || !listEquals(old.labels, labels);
}

/// The hours on an astronomical clock: gold rings round a band in the page's color, every other hour numbered, a ray
/// per hour as long as its plays, the shown one in the page's color, the moon in the middle
class AstroPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final BuyuColors b;

  AstroPainter({required this.hours, required this.shown, required this.b});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    // The rings kept inside the hour marks the clock writes round it
    canvas.drawCircle(
      c,
      108,
      Paint()
        ..color = b.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(
      c,
      96,
      Paint()
        ..color = b.mood.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13,
    );
    canvas.drawCircle(
      c,
      88,
      Paint()
        ..color = b.gold.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
    final step = 2 * math.pi / hours.length;
    Offset at(double r, double a) => c + Offset(r * math.sin(a), -r * math.cos(a));
    for (var hour = 0; hour < hours.length; hour += 2) {
      final number = TextPainter(
        text: TextSpan(text: '${hour + 1}', style: TextStyle(fontFamily: spectralFont, fontSize: 9, fontWeight: FontWeight.w600, color: b.muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(canvas, at(96, (hour + 0.5) * step) - Offset(number.width / 2, number.height / 2));
    }
    final most = math.max(1, hours.fold(0, math.max));
    final ray = Paint()..color = b.gold.withValues(alpha: 0.55);
    final rayEdge = Paint()
      ..color = b.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (final (hour, value) in hours.indexed) {
      if (value == 0) continue;
      final a = (hour + 0.5) * step;
      final tip = at(44 + 40 * value / most, a);
      final path = Path()
        ..moveTo(at(38, a - 0.1).dx, at(38, a - 0.1).dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(at(38, a + 0.1).dx, at(38, a + 0.1).dy)
        ..close();
      if (hour == shown) {
        canvas.drawPath(path, Paint()..color = b.mood);
      } else {
        canvas.drawPath(path, ray);
        canvas.drawPath(path, rayEdge);
      }
    }
    canvas.drawCircle(c, 36, Paint()..color = b.hall);
    canvas.drawCircle(
      c,
      36,
      Paint()
        ..color = b.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c + const Offset(-1, 0), radius: 14)),
        Path()..addOval(Rect.fromCircle(center: c + const Offset(6, -3), radius: 12)),
      ),
      Paint()..color = b.gold,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(AstroPainter old) => old.shown != shown || old.hours != hours || old.b != b;
}
