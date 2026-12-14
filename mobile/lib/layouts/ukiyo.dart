/// The Woodblock print layout (canvas "çini ve baskı", Ahşap baskı), as the desktop app's layouts/ukiyo.css and
/// ukiyo.tsx: an Edo woodblock print and a street. The page's top is a sky in the page's color over a snow-capped
/// mountain, bands of mist, a cherry branch in full bloom with falling petals and a band of waves. Panels are shoji
/// screens in dark wooden frames, tiles carry their word in Japanese on a vermilion slip, the number one song is a
/// print with a cherry sprig and the seal 一番 (number one), the artist sits on an open fan, bars are dyed as kasuri,
/// the days are waves breaking in white claws and the hours a janome umbrella seen from below. At night the same
/// street under the moon.
///
/// The sky and the waves are turned into images once (PaintedOnce), the kasuri marks are one repeated gradient.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';
import 'painted_once.dart';

const hinaFont = 'HinaMincho';
const sawarabiFont = 'SawarabiMincho';

/// The tiles' words in Japanese: plays, time, songs, singers, the first and the last time
const kanji = {'plays': '再生', 'time': '時間', 'tracks': '曲', 'artists': '歌手', 'first': '初回', 'last': '最終'};

const _paperLight = Color(0xFFFBF6EA);
const _bark = Color(0xFF4A2F1E);

/// The layout's colors, given to the pages it dresses as a theme extension
class UkiyoColors extends ThemeExtension<UkiyoColors> {
  final bool dark;
  final Color washi;
  final Color washi2;
  final Color sumi;
  final Color ai;
  final Color shu;
  final Color ochre;
  final Color wood;
  final Color sakura;
  final Color lattice;
  final Color muted;
  final Color grid;
  final Color added;
  final Color removed;

  /// The page's color in the sky, and deeper on the highest wave and as the bars' default
  final Color sky;
  final Color wave;

  const UkiyoColors({
    required this.dark,
    required this.washi,
    required this.washi2,
    required this.sumi,
    required this.ai,
    required this.shu,
    required this.ochre,
    required this.wood,
    required this.sakura,
    required this.lattice,
    required this.muted,
    required this.grid,
    required this.added,
    required this.removed,
    required this.sky,
    required this.wave,
  });

  static final _made = <String, UkiyoColors>{};

  factory UkiyoColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 230) / 10).round() * 10.0;
    final c = ((mood?.chroma ?? 0.08) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return UkiyoColors(
        dark: dark,
        washi: dark ? const Color(0xFF1B2537) : const Color(0xFFF3EAD6),
        washi2: dark ? const Color(0xFF222E43) : _paperLight,
        sumi: dark ? const Color(0xFFF1E8D4) : const Color(0xFF1F1A17),
        ai: dark ? const Color(0xFF8FB0D8) : const Color(0xFF24406B),
        shu: dark ? const Color(0xFFE8705A) : const Color(0xFFC8432B),
        ochre: dark ? const Color(0xFFD9AE55) : const Color(0xFFC79A3E),
        wood: dark ? const Color(0xFF8A6440) : const Color(0xFF6B4A2B),
        sakura: dark ? const Color(0xFFE59AB0) : const Color(0xFFF4A3BB),
        lattice: dark ? const Color(0x12F1E8D4) : const Color(0x216B4A2B),
        muted: dark ? const Color(0xFFAEB4BD) : const Color(0xFF6B6257),
        grid: dark ? const Color(0x2E8FB0D8) : const Color(0x2424406B),
        added: dark ? const Color(0xFF86D29A) : const Color(0xFF3C7A4A),
        removed: dark ? const Color(0xFFF08A72) : const Color(0xFFB9381F),
        sky: oklchColor(dark ? 0.62 : 0.6, c + 0.03, h),
        wave: oklchColor(dark ? 0.7 : 0.5, c + 0.04, h),
      );
    });
  }

  static UkiyoColors? of(BuildContext context) => Theme.of(context).extension<UkiyoColors>();

  @override
  UkiyoColors copyWith() => this;

  @override
  UkiyoColors lerp(UkiyoColors? other, double t) => t < 0.5 || other == null ? this : other;
}

ThemeData ukiyoTheme(ThemeData base, UkiyoColors u) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: sawarabiFont, bodyColor: u.sumi, displayColor: u.sumi),
    colorScheme: base.colorScheme.copyWith(onSurface: u.sumi, surfaceContainer: u.washi2),
    cardTheme: base.cardTheme.copyWith(
      color: u.washi2,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: u.wood, width: 3)),
    ),
    extensions: [
      Palette(
        muted: u.muted,
        border: u.grid,
        chart: u.wave,
        added: u.added,
        removed: u.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: u.muted,
      ),
      u,
    ],
  );
}

/// The print's letters
TextStyle hina({double size = 18, Color? color}) => TextStyle(fontFamily: hinaFont, fontSize: size, color: color, height: 1.2);

/// The page in the layout: the print's sky, mountain, mist, cherry branch and waves at its top, as one image
class UkiyoPage extends StatelessWidget {
  final UkiyoColors colors;
  final Widget child;

  const UkiyoPage({super.key, required this.colors, required this.child});

  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : ukiyoTheme(base, colors);
    _themes[colors] = (base, theme);
    return CustomPaint(
      painter: PaintedOnce(_PrintPainter(colors), key: colors, ratio: MediaQuery.devicePixelRatioOf(context)),
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: sawarabiFont, color: colors.sumi), child: child),
      ),
    );
  }
}

/// A random number source with the same numbers every time, as the desktop app's seeded()
double Function() _seeded(int seed) => () {
  seed = (seed * 16807) % 2147483647;
  return seed / 2147483647;
};

/// A five petalled cherry blossom, each petal notched at its tip, as the desktop app's blossom()
Path blossomPath(double cx, double cy, double r, [double turn = 0]) {
  final path = Path();
  Offset point(double radius, double angle) => Offset(cx + radius * math.cos(angle), cy + radius * math.sin(angle));
  for (var k = 0; k < 5; k++) {
    final a = turn + k * math.pi * 2 / 5;
    final p1 = point(r * 0.9, a - 0.5), p2 = point(r, a - 0.12), notch = point(r * 0.78, a), p3 = point(r, a + 0.12), p4 = point(r * 0.9, a + 0.5);
    path
      ..moveTo(cx, cy)
      ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy)
      ..lineTo(notch.dx, notch.dy)
      ..lineTo(p3.dx, p3.dy)
      ..quadraticBezierTo(p4.dx, p4.dy, cx, cy)
      ..close();
  }
  return path;
}

class _PrintPainter extends CustomPainter {
  final UkiyoColors u;

  _PrintPainter(this.u);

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
          colors: u.dark ? const [Color(0xFF0E1523), Color(0xFF111826)] : const [Color(0xFFEBE0C6), Color(0xFFEFE5CF)],
          stops: [0, math.min(1, 600 / height)],
        ).createShader(rect),
    );
    const h = 320.0;
    final band = Rect.fromLTWH(0, 0, w, h);
    canvas.saveLayer(band, Paint());
    final r = _seeded(31);
    // Bokashi: the page's color fading down to the paper
    const skyBand = Rect.fromLTWH(0, 0, 4000, 190);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, 190),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [u.sky.withValues(alpha: u.dark ? 0.6 : 0.5), u.sky.withValues(alpha: 0)]).createShader(skyBand),
    );
    if (u.dark) canvas.drawCircle(Offset(w * 0.86, 46), 16, Paint()..color = const Color(0xD9F6EFDF));
    // The mountain, its snow cap ending in a ragged edge
    final px = w * (w > 600 ? 0.66 : 0.8), py = w > 600 ? 54.0 : 100.0, half = math.min(w * 0.4, 300.0);
    const base = 236.0;
    canvas.drawPath(
      Path()
        ..moveTo(px - half, base)
        ..quadraticBezierTo(px - half * 0.45, base - 40, px - 22, py + 6)
        ..quadraticBezierTo(px, py - 4, px + 22, py + 6)
        ..quadraticBezierTo(px + half * 0.45, base - 40, px + half, base)
        ..close(),
      Paint()..color = u.ai.withValues(alpha: u.dark ? 0.5 : 0.42),
    );
    final snow = Path()
      ..moveTo(px - 22, py + 6)
      ..quadraticBezierTo(px, py - 4, px + 22, py + 6)
      ..lineTo(px + 36, py + 30);
    for (var k = 0; k < 8; k++) {
      snow.lineTo(px + 36 - (k + 1) * 9, py + 30 + (k.isOdd ? -8 : 4));
    }
    canvas.drawPath(snow..close(), Paint()..color = u.dark ? const Color(0xE6F1E8D4) : _paperLight);
    for (final (y, alpha) in [(178.0, 0.55), (212.0, 0.45)]) {
      final mist = Rect.fromLTWH(0, y - 10, w, 20);
      final a = u.dark ? alpha * 0.35 : alpha;
      canvas.drawRect(
        mist,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_paperLight.withValues(alpha: 0), _paperLight.withValues(alpha: a), _paperLight.withValues(alpha: 0)],
          ).createShader(mist),
      );
    }
    // Cherry branches in full bloom: one from each top corner, only the right one on a phone, where the month's bar
    // covers the left corner
    final bark = u.dark ? const Color(0xFFB8936C) : _bark;
    final pale = u.dark ? const Color(0xFFF6C9D6) : const Color(0xFFFDE4EC);
    final heart = u.dark ? const Color(0xFFC94F6D) : const Color(0xFFD9708C);
    void tree(double x0, double y0, double dir, double len) {
      final twigs = [
        (x0, y0, x0 + dir * len * 0.55, y0 + len * 0.22, 5.0),
        (x0 + dir * len * 0.3, y0 + len * 0.12, x0 + dir * len * 0.62, y0 + len * 0.02, 2.6),
        (x0 + dir * len * 0.55, y0 + len * 0.22, x0 + dir * len, y0 + len * 0.5, 3.2),
        (x0 + dir * len * 0.45, y0 + len * 0.18, x0 + dir * len * 0.58, y0 + len * 0.55, 2.2),
        (x0 + dir * len * 0.15, y0 + len * 0.06, x0 + dir * len * 0.22, y0 + len * 0.36, 1.8),
      ];
      for (final (x1, y1, x2, y2, width) in twigs) {
        canvas.drawPath(
          Path()
            ..moveTo(x1, y1)
            ..quadraticBezierTo((x1 + x2) / 2 + dir * 4, math.min(y1, y2) - 8, x2, y2),
          Paint()
            ..color = bark
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = width,
        );
      }
      final edge = Paint()
        ..color = Colors.white.withValues(alpha: u.dark ? 0.35 : 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      for (var k = 0; k < (len / 7).round(); k++) {
        final (x1, y1, x2, y2, _) = twigs[k % twigs.length];
        final t = 0.15 + r() * 0.85;
        final bx = x1 + (x2 - x1) * t + (r() - 0.5) * 12, by = y1 + (y2 - y1) * t + (r() - 0.5) * 12;
        if (r() < 0.18) {
          canvas.save();
          canvas.translate(bx, by);
          canvas.rotate(r() * 3);
          canvas.drawOval(const Rect.fromLTWH(-2.6, -3.6, 5.2, 7.2), Paint()..color = u.shu.withValues(alpha: 0.85));
          canvas.restore();
          continue;
        }
        final radius = 7 + r() * 6;
        final petals = blossomPath(bx, by, radius, r() * 6);
        canvas.drawPath(petals, Paint()..color = r() < 0.5 ? u.sakura : pale);
        canvas.drawPath(petals, edge);
        canvas.drawCircle(Offset(bx, by), radius * 0.28, Paint()..color = heart);
        for (var s = 0; s < 5; s++) {
          final a = s * 1.26 + r();
          canvas.drawCircle(Offset(bx + radius * 0.45 * math.cos(a), by + radius * 0.45 * math.sin(a)), 0.9, Paint()..color = u.shu);
        }
      }
    }

    if (w > 600) {
      tree(-12, 14, 1, math.min(w * 0.5, 300));
      tree(w + 12, 8, -1, math.min(w * 0.3, 240));
    } else {
      tree(w + 12, 10, -1, math.min(w * 0.62, 300));
    }
    for (var k = 0; k < (w / 11).round(); k++) {
      final x = r() * w, y = 30 + r() * 250, s = 3.2 + r() * 3.4;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(r() * 6);
      canvas.drawPath(
        Path()
          ..moveTo(0, -s)
          ..quadraticBezierTo(s * 0.9, -s * 0.1, 0, s)
          ..quadraticBezierTo(-s * 0.9, -s * 0.1, 0, -s)
          ..close(),
        Paint()..color = (r() < 0.5 ? u.sakura : pale).withValues(alpha: 0.85),
      );
      canvas.restore();
    }
    // Seigaiha: rows of fans, each painted over the row above
    final fan = Paint()..color = u.washi;
    final arc = Paint()
      ..color = u.ai.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (var row = 0; row < 10; row++) {
      final y = 254.0 + row * 7;
      for (var x = (row.isOdd ? 7.0 : 0.0) - 7; x < w + 14; x += 14) {
        canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: 7), math.pi, math.pi, true, fan);
        for (final radius in const [7.0, 5.0, 3.0]) {
          canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: radius), math.pi, math.pi, false, arc);
        }
      }
    }
    final fibre = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (var k = 0; k < w * h / 900; k++) {
      final x = r() * w, y = r() * h, l = 4 + r() * 9;
      fibre.color = u.sumi.withValues(alpha: 0.04 + r() * 0.05);
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + l * 0.5, y + (r() - 0.5) * 4, x + l, y + (r() - 0.5) * 3),
        fibre,
      );
    }
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF000000), Color(0x99000000), Color(0x00000000)],
          stops: [0, 0.66, 1],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PrintPainter old) => old.u != u;
}

/// A panel as a shoji screen: a dark wooden frame, paper inside, the faint lattice of its slats
class ShojiFrame extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const ShojiFrame({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ShojiPainter(UkiyoColors.of(context)!), child: Padding(padding: padding, child: child));
}

class _ShojiPainter extends CustomPainter {
  final UkiyoColors u;

  _ShojiPainter(this.u);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = u.washi2);
    final slat = Paint()..color = u.lattice;
    for (var k = 1; k < 4; k++) {
      canvas.drawRect(Rect.fromLTWH(size.width * k / 4 - 0.75, 3, 1.5, size.height - 6), slat);
    }
    for (var y = 54.0; y < size.height - 3; y += 54) {
      canvas.drawRect(Rect.fromLTWH(3, y - 0.75, size.width - 6, 1.5), slat);
    }
    canvas.drawRect(
      rect.deflate(1.5),
      Paint()
        ..color = u.wood
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawRect(
      rect.deflate(3.5),
      Paint()
        ..color = u.wood.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_ShojiPainter old) => old.u != u;
}

/// A card: a shoji screen, its title in the print's letters over a band of the page's color fading out (bokashi)
class UkiyoSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const UkiyoSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final u = UkiyoColors.of(context)!;
    return ShojiFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 1, 34, 1),
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [u.wave.withValues(alpha: 0.32), u.wave.withValues(alpha: 0)])),
                  child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: hina(size: 18, color: u.sumi)),
                ),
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

/// A tile's word in Japanese, top to bottom on a vermilion slip
class KanjiSlip extends StatelessWidget {
  final String text;

  const KanjiSlip({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final u = UkiyoColors.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      decoration: BoxDecoration(color: u.shu, borderRadius: BorderRadius.circular(1)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (final character in text.characters) Text(character, style: hina(size: 12, color: _paperLight).copyWith(height: 1.05))],
      ),
    );
  }
}

/// A small cherry sprig in bloom, laid over a print's corner
class _SprigPainter extends CustomPainter {
  final UkiyoColors u;

  _SprigPainter(this.u);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 80);
    canvas.drawPath(
      Path()
        ..moveTo(2, 4)
        ..quadraticBezierTo(22, 10, 38, 26)
        ..quadraticBezierTo(54, 42, 76, 54)
        ..moveTo(26, 15)
        ..quadraticBezierTo(29, 5, 40, 2)
        ..moveTo(44, 32)
        ..quadraticBezierTo(56, 26, 62, 14),
      Paint()
        ..color = _bark
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.6,
    );
    final edge = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (final (x, y, r, turn, pale) in [(38.0, 26.0, 11.0, 0.3, false), (17.0, 11.0, 8.5, 1.0, true), (62.0, 44.0, 9.0, 0.6, false), (58.0, 15.0, 7.0, 2.0, true)]) {
      final petals = blossomPath(x, y, r, turn);
      canvas.drawPath(petals, Paint()..color = pale ? const Color(0xFFFDE4EC) : u.sakura);
      canvas.drawPath(petals, edge);
      canvas.drawCircle(Offset(x, y), r * 0.24, Paint()..color = const Color(0xFFD9708C));
    }
    canvas.drawOval(const Rect.fromLTWH(38.6, 1.6, 4.8, 6.8), Paint()..color = u.shu);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SprigPainter old) => old.u != u;
}

/// The number one song as a print in its paper margin, a cherry sprig over its corner and the seal 一番
class Print extends StatelessWidget {
  final Widget image;

  const Print({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final u = UkiyoColors.of(context)!;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(7, 7, 7, 16),
          decoration: BoxDecoration(color: u.washi, border: Border.all(color: u.wood)),
          child: ClipRect(child: SizedBox.square(dimension: 80, child: FittedBox(fit: BoxFit.cover, child: image))),
        ),
        Positioned(left: -24, top: -22, width: 76, height: 57, child: IgnorePointer(child: CustomPaint(painter: _SprigPainter(u)))),
        Positioned(
          right: -10,
          bottom: -8,
          child: Transform.rotate(
            angle: -5 * math.pi / 180,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
              decoration: BoxDecoration(color: u.shu, borderRadius: BorderRadius.circular(2)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [for (final character in const ['一', '番']) Text(character, style: hina(size: 14, color: _paperLight).copyWith(height: 1.05))],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The open fan's paper: an annulus from 160° to 20° above its pin
Path fanPath() {
  const cx = 66.0, cy = 84.0, outer = 78.0, inner = 20.0, a1 = -160 * math.pi / 180, a2 = -20 * math.pi / 180;
  Offset at(double r, double a) => Offset(cx + r * math.cos(a), cy + r * math.sin(a));
  final i1 = at(inner, a1);
  return Path()
    ..moveTo(i1.dx, i1.dy)
    ..lineTo(at(outer, a1).dx, at(outer, a1).dy)
    ..arcTo(Rect.fromCircle(center: const Offset(cx, cy), radius: outer), a1, a2 - a1, false)
    ..lineTo(at(inner, a2).dx, at(inner, a2).dy)
    ..arcTo(Rect.fromCircle(center: const Offset(cx, cy), radius: inner), a2, a1 - a2, false)
    ..close();
}

class _FanClip extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => fanPath().shift(const Offset(12, -6));

  @override
  bool shouldReclip(_FanClip old) => false;
}

class _FanPainter extends CustomPainter {
  final UkiyoColors u;

  _FanPainter(this.u);

  @override
  void paint(Canvas canvas, Size size) {
    const cx = 66.0, cy = 84.0, outer = 78.0, inner = 20.0, a1 = -160 * math.pi / 180, a2 = -20 * math.pi / 180;
    Offset at(double r, double a) => Offset(cx + r * math.cos(a), cy + r * math.sin(a));
    final fold = Paint()
      ..color = _paperLight.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (var k = 1; k < 10; k++) {
      final a = a1 + (a2 - a1) * k / 10;
      canvas.drawLine(at(inner, a), at(outer, a), fold);
    }
    canvas.drawPath(
      fanPath(),
      Paint()
        ..color = u.sumi
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
    final guard = Paint()
      ..color = u.wood
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(at(outer, a1), const Offset(cx, cy + 4), guard);
    canvas.drawLine(at(outer, a2), const Offset(cx, cy + 4), guard);
    canvas.drawCircle(const Offset(cx, cy), 3.5, Paint()..color = u.shu);
  }

  @override
  bool shouldRepaint(_FanPainter old) => old.u != u;
}

/// The number one artist on the paper of an open fan, its folds, guards and pin
class Fan extends StatelessWidget {
  final Widget image;

  const Fan({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final u = UkiyoColors.of(context)!;
    return SizedBox(
      width: 132,
      height: 92,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -12,
            top: 6,
            width: 156,
            height: 78,
            child: ClipPath(clipper: _FanClip(), child: SizedBox.expand(child: FittedBox(fit: BoxFit.cover, child: image))),
          ),
          Positioned.fill(child: CustomPaint(painter: _FanPainter(u))),
        ],
      ),
    );
  }
}

/// A share dyed as kasuri: a strip in [colors], the blurred white marks of the resist along its middle
class KasuriBar extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const KasuriBar({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final u = UkiyoColors.of(context)!;
    return SizedBox(
      height: 8,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _KasuriPainter(share, colors, u.grid)),
      ),
    );
  }
}

class _KasuriPainter extends CustomPainter {
  final double share;
  final (Color, Color) colors;
  final Color track;

  _KasuriPainter(this.share, this.colors, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    final end = size.width * share.clamp(0.0, 1.0);
    if (end < 0.5) return;
    final fill = Rect.fromLTWH(0, 0, end, size.height);
    canvas.drawRect(fill, Paint()..shader = LinearGradient(colors: [colors.$2, colors.$1]).createShader(fill));
    canvas.drawRect(
      Rect.fromLTWH(0, size.height / 2 - 1.5, end, 3),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x9EFFFFFF), Color(0x9EFFFFFF), Color(0x00FFFFFF)],
          stops: [0, 7 / 13, 7 / 13, 10 / 13, 10 / 13],
          tileMode: TileMode.repeated,
        ).createShader(const Rect.fromLTWH(0, 0, 13, 1)),
    );
  }

  @override
  bool shouldRepaint(_KasuriPainter old) => old.share != share || old.colors != colors || old.track != track;
}

/// The days as waves breaking in white claws, a snow-capped mountain far behind and a band of seigaiha under them,
/// the highest in the page's color with [peakLabel]; [labels] (null where a day has none) under them
class Waves extends StatelessWidget {
  final List<int> values;
  final List<String?> labels;
  final String Function(int index, int value) peakLabel;

  const Waves({super.key, required this.values, required this.labels, required this.peakLabel});

  @override
  Widget build(BuildContext context) {
    final u = UkiyoColors.of(context)!;
    final most = values.isEmpty ? 0 : values.reduce(math.max);
    final peak = values.indexOf(most);
    final flag = most == 0 ? '' : peakLabel(peak, most);
    return SizedBox(
      height: 168,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: PaintedOnce(
            _WavesPainter(values, labels, flag, u),
            key: (u, flag, values.join(','), labels.join('|')),
            ratio: MediaQuery.devicePixelRatioOf(context),
          ),
        ),
      ),
    );
  }
}

class _WavesPainter extends CustomPainter {
  final List<int> values;
  final List<String?> labels;
  final String flag;
  final UkiyoColors u;

  _WavesPainter(this.values, this.labels, this.flag, this.u);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const base = 128.0;
    const top = 34.0;
    final w = size.width;
    final cw = w / values.length;
    final most = math.max(1, values.reduce(math.max));
    final peak = values.indexOf(values.reduce(math.max));
    var last = values.length - 1;
    while (last >= 0 && values[last] == 0) {
      last--;
    }
    final fx = w * 0.78, fw = math.min(150.0, w * 0.42);
    canvas.drawPath(
      Path()
        ..moveTo(fx - fw / 2, base)
        ..lineTo(fx - 14, base - 76)
        ..quadraticBezierTo(fx, base - 82, fx + 14, base - 76)
        ..lineTo(fx + fw / 2, base)
        ..close(),
      Paint()..color = u.ai.withValues(alpha: 0.22),
    );
    final snow = Path()
      ..moveTo(fx - 14, base - 76)
      ..quadraticBezierTo(fx, base - 82, fx + 14, base - 76)
      ..lineTo(fx + 22, base - 60);
    var sx = fx + 22, sy = base - 60;
    for (final (dx, dy) in const [(-6.0, 4.0), (-5.0, -6.0), (-6.0, 7.0), (-5.0, -7.0), (-6.0, 6.0), (-5.0, -5.0), (-6.0, 4.0)]) {
      sx += dx;
      sy += dy;
      snow.lineTo(sx, sy);
    }
    canvas.drawPath(snow..close(), Paint()..color = u.washi2);
    final ink = Paint()
      ..color = u.sumi
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final foam = Paint()
      ..color = _paperLight.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final claw = Paint()..color = _paperLight;
    final clawEdge = Paint()
      ..color = u.sumi
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    for (final (index, value) in values.indexed) {
      if (index > last) continue;
      final x0 = index * cw + 0.4, wd = cw - 0.8;
      if (value == 0) {
        canvas.drawPath(
          Path()
            ..moveTo(x0, base - 2)
            ..quadraticBezierTo(x0 + wd / 4, base - 5, x0 + wd / 2, base - 2)
            ..quadraticBezierTo(x0 + wd * 3 / 4, base + 1, x0 + wd, base - 2),
          Paint()
            ..color = u.ai.withValues(alpha: 0.6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        continue;
      }
      final h = math.max(8.0, (base - top) * value / most), y = base - h, r = math.min(wd * 0.5, 7.0);
      final body = Path()
        ..moveTo(x0, base)
        ..lineTo(x0, y + r)
        ..quadraticBezierTo(x0, y, x0 + wd * 0.55, y)
        ..quadraticBezierTo(x0 + wd * 1.08, y + r * 0.1, x0 + wd, y + r * 1.2)
        ..lineTo(x0 + wd, base)
        ..close();
      canvas.drawPath(body, Paint()..color = index == peak ? u.wave : u.ai);
      canvas.drawPath(body, ink);
      canvas.drawPath(
        Path()
          ..moveTo(x0 + wd * 0.15, y + r * 0.9)
          ..quadraticBezierTo(x0 + wd * 0.55, y + r * 0.2, x0 + wd * 0.92, y + r * 1.1),
        foam,
      );
      for (var k = 0; k < (wd > 7 ? 3 : 2); k++) {
        final cx = x0 + wd * (0.38 + k * 0.26), cy = y - 0.5 + k * 1.2, s = math.max(2.0, wd * 0.13 * 1.35);
        final shape = Path()
          ..moveTo(cx - s, cy + s)
          ..quadraticBezierTo(cx - s, cy - s * 0.8, cx + s * 0.6, cy - s)
          ..quadraticBezierTo(cx, cy - s * 0.2, cx + s * 0.3, cy + s * 0.6)
          ..close();
        canvas.drawPath(shape, claw);
        canvas.drawPath(shape, clawEdge);
      }
      if (index == peak && flag.isNotEmpty) {
        final tag = TextPainter(text: TextSpan(text: flag, style: hina(size: 13, color: u.shu)), textDirection: TextDirection.ltr)..layout();
        final cx = x0 + wd / 2, right = cx < w * 0.62;
        tag.paint(canvas, Offset(right ? cx + 9 : cx - 9 - tag.width, y - 7 - tag.height * 0.8));
      }
    }
    // A band of seigaiha under the waves
    final fan = Paint()..color = u.washi;
    final arc = Paint()
      ..color = u.ai
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (var row = 0; row < 2; row++) {
      final y = base + 7.0 + row * 7;
      for (var x = (row.isOdd ? 7.0 : 0.0); x < w + 7; x += 14) {
        canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: 7), math.pi, math.pi, true, fan);
        for (final radius in const [7.0, 4.0, 1.5]) {
          canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: radius), math.pi, math.pi, false, arc);
        }
      }
    }
    for (final (index, label) in labels.indexed) {
      if (label == null) continue;
      final day = TextPainter(
        text: TextSpan(text: label, style: TextStyle(fontFamily: sawarabiFont, fontSize: 11, color: u.muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      day.paint(canvas, Offset((index + 0.5) * cw - day.width / 2, base + 22));
    }
  }

  @override
  bool shouldRepaint(_WavesPainter old) =>
      old.u != u || old.flag != flag || !listEquals(old.values, values) || !listEquals(old.labels, labels);
}

/// The hours as a janome umbrella seen from below: 24 panels as long as their hour's plays, indigo and ochre in turn,
/// the shown one in vermilion, the white snake's eye ring, the ribs and their tips
class JanomePainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final UkiyoColors u;

  JanomePainter({required this.hours, required this.shown, required this.u});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    Offset at(double r, double a) => c + Offset(r * math.sin(a), -r * math.cos(a));
    final step = 2 * math.pi / hours.length;
    // The canopy kept inside the hour marks the clock writes round it
    const rim = 106.0;
    canvas.drawCircle(c, rim, Paint()..color = Color.lerp(u.washi2, u.shu, 0.16)!);
    canvas.drawCircle(
      c,
      rim,
      Paint()
        ..color = u.sumi
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final most = math.max(1, hours.fold(0, math.max));
    for (final (hour, value) in hours.indexed) {
      if (value == 0) continue;
      final length = 38 + 62 * value / most, a0 = hour * step + 0.012, a1 = (hour + 1) * step - 0.012;
      // Angles measured from the top, clockwise, as the canvas measures from the right
      final start = a0 - math.pi / 2, sweep = a1 - a0;
      final panel = Path()
        ..moveTo(at(34, a0).dx, at(34, a0).dy)
        ..lineTo(at(length, a0).dx, at(length, a0).dy)
        ..arcTo(Rect.fromCircle(center: c, radius: length), start, sweep, false)
        ..lineTo(at(34, a1).dx, at(34, a1).dy)
        ..arcTo(Rect.fromCircle(center: c, radius: 34), start + sweep, -sweep, false)
        ..close();
      canvas.drawPath(panel, Paint()..color = hour == shown ? u.shu : hour.isOdd ? u.ochre : u.ai);
    }
    canvas.drawCircle(
      c,
      90,
      Paint()
        ..color = _paperLight.withValues(alpha: 0.82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    final rib = Paint()
      ..color = u.wood.withValues(alpha: 0.85)
      ..strokeWidth = 0.8;
    final tip = Paint()..color = u.wood;
    for (var k = 0; k < hours.length; k++) {
      canvas.drawLine(at(34, k * step), at(rim, k * step), rib);
      canvas.drawCircle(at(rim + 2, k * step), 1.6, tip);
    }
    canvas.drawCircle(c, 34, Paint()..color = u.washi2);
    canvas.drawCircle(
      c,
      34,
      Paint()
        ..color = u.wood
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(JanomePainter old) => old.shown != shown || old.hours != hours || old.u != u;
}
