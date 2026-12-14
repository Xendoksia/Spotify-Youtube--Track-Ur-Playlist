/// The Cyberpunk layout (canvas "dört tema", Siberpunk), as the desktop app's layouts/siber.css and siber.tsx: a
/// rainy neon city. At night the page is the city in pink and cyan haze, by day the same city at a rainy dusk. Panels
/// are glass with cut corners and scan lines, numbers glitch in cyan and magenta with their hexadecimal under them,
/// the number one song is a neon sign mirrored on the wet street and the artist an ID card, bars are data segments in
/// each row's color, the days towers on a wet street and the hours a ring of neon tubes.
///
/// Everything heavy is drawn once: the city as a picture the screen caches, the glows as faint wider shapes without
/// any blur, the scan lines and segments as one repeated gradient each.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';
import 'painted_once.dart';

const tubeFont = 'Monoton';
const glitchFont = 'Tektur';
const dataFont = 'Rajdhani';

/// The layout's colors, given to the pages it dresses as a theme extension
class SiberColors extends ThemeExtension<SiberColors> {
  final bool dark;
  final Color neonA;
  final Color neonB;
  final Color acid;
  final Color glass;
  final Color glass2;
  final Color top;
  final Color ground;
  final Color text;
  final Color muted;
  final Color border;
  final Color grid;
  final Color added;
  final Color removed;

  /// The page's color on the towers and the signs of the city
  final Color sign;

  const SiberColors({
    required this.dark,
    required this.neonA,
    required this.neonB,
    required this.acid,
    required this.glass,
    required this.glass2,
    required this.top,
    required this.ground,
    required this.text,
    required this.muted,
    required this.border,
    required this.grid,
    required this.added,
    required this.removed,
    required this.sign,
  });

  /// The colors made so far, by the page's hue in steps, so a cover of nearly the same color keeps the same theme
  static final _made = <String, SiberColors>{};

  factory SiberColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 300) / 10).round() * 10.0;
    final c = (((mood?.chroma ?? 0.08) * 1.2 + 0.12) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return SiberColors(
        dark: dark,
        neonA: dark ? const Color(0xFFFF2A8A) : const Color(0xFFE0157A),
        neonB: dark ? const Color(0xFF19E3FF) : const Color(0xFF0796BD),
        acid: dark ? const Color(0xFFF3FF3A) : const Color(0xFFC9C200),
        glass: dark ? const Color(0xDB120A24) : const Color(0xE0F8F5FF),
        glass2: dark ? const Color(0xE61E1038) : const Color(0xEBFFFFFF),
        top: dark ? const Color(0xFF170A2E) : const Color(0xFFA99FC4),
        ground: dark ? const Color(0xFF07040F) : const Color(0xFFD6D0E3),
        text: dark ? const Color(0xFFF3EDFF) : const Color(0xFF1D1430),
        muted: dark ? const Color(0xFFAB9FD0) : const Color(0xFF5A5170),
        border: dark ? const Color(0x8CFF2A8A) : const Color(0x80E0157A),
        grid: dark ? const Color(0x2919E3FF) : const Color(0x330796BD),
        added: dark ? const Color(0xFF3DFFA8) : const Color(0xFF0D8A52),
        removed: dark ? const Color(0xFFFF4D6D) : const Color(0xFFC4183C),
        sign: oklchColor(dark ? 0.74 : 0.58, c, h),
      );
    });
  }

  /// The layout's colors on a page it dresses, null elsewhere
  static SiberColors? of(BuildContext context) => Theme.of(context).extension<SiberColors>();

  @override
  SiberColors copyWith() => this;

  @override
  SiberColors lerp(SiberColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: glass panels, a narrow technical sans
ThemeData siberTheme(ThemeData base, SiberColors s) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: dataFont, bodyColor: s.text, displayColor: s.text),
    colorScheme: base.colorScheme.copyWith(onSurface: s.text, surfaceContainer: s.glass2),
    cardTheme: base.cardTheme.copyWith(
      color: s.glass,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2), side: BorderSide(color: s.border)),
    ),
    extensions: [
      Palette(
        muted: s.muted,
        border: s.grid,
        chart: s.sign,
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

/// The page in the layout: the city at night (or dusk) behind its top, kept as a picture
class SiberPage extends StatelessWidget {
  final SiberColors colors;
  final Widget child;

  const SiberPage({super.key, required this.colors, required this.child});

  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : siberTheme(base, colors);
    _themes[colors] = (base, theme);
    // The city turned into an image once, as the phone's renderer would draw its thousand windows again every frame
    return CustomPaint(
      painter: PaintedOnce(_CityPainter(colors), key: colors, ratio: MediaQuery.devicePixelRatioOf(context)),
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: dataFont, fontWeight: FontWeight.w500, color: colors.text), child: child),
      ),
    );
  }
}

/// A random number source with the same numbers every time, as the desktop app's seeded()
double Function() _seeded(int seed) => () {
  seed = (seed * 16807) % 2147483647;
  return seed / 2147483647;
};

class _CityPainter extends CustomPainter {
  final SiberColors s;

  _CityPainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [s.top, s.ground],
          stops: [0, math.min(1, 560 / math.max(1, size.height))],
        ).createShader(rect),
    );
    for (final (x, color, alpha) in [(0.15, s.neonA, 0.22), (0.9, s.neonB, 0.2)]) {
      final haze = Rect.fromCircle(center: Offset(w * x, 0), radius: 400);
      canvas.drawRect(
        rect,
        Paint()..shader = RadialGradient(colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)], stops: const [0, 0.7]).createShader(haze),
      );
    }
    // The city on its own layer, faded downwards as it is drawn
    const h = 360.0;
    final band = Rect.fromLTWH(0, 0, w, h);
    canvas.saveLayer(band, Paint());
    final r = _seeded(31);
    for (final (x, color) in [(w * 0.15, s.neonA), (w * 0.85, s.neonB), (w * 0.5, s.sign)]) {
      final haze = Rect.fromCircle(center: Offset(x, 150), radius: 240);
      canvas.drawRect(
        band,
        Paint()..shader = RadialGradient(colors: [color.withValues(alpha: s.dark ? 0.35 : 0.25), color.withValues(alpha: 0)]).createShader(haze),
      );
    }
    final lit = Paint();
    for (final (layer, low, high) in [(0, 90.0, 190.0), (1, 50.0, 140.0)]) {
      var x = -10.0;
      final body = Paint()
        ..color = s.dark
            ? (layer == 1 ? const Color(0xFF140A28) : const Color(0xFF1F1240))
            : (layer == 1 ? const Color(0xFF3B2C5C) : const Color(0xFF6A5B8E)).withValues(alpha: 0.55);
      while (x < w) {
        final bw = 16 + r() * 36, bh = low + r() * (high - low), y = 280 - bh + layer * 40;
        canvas.drawRect(Rect.fromLTWH(x, y, bw, h - y), body);
        for (var wy = y + 5; wy < h - 4; wy += 7) {
          for (var wx = x + 3; wx < x + bw - 3; wx += 5) {
            if (r() < (s.dark ? 0.25 : 0.16)) {
              lit.color = (r() < 0.5 ? s.neonA : s.acid).withValues(alpha: s.dark ? 0.6 : 0.45);
              canvas.drawRect(Rect.fromLTWH(wx, wy, 2, 3), lit);
            }
          }
        }
        // An upright neon sign, its glow a faint wider bar
        if (r() < 0.3) {
          final color = r() < 0.5 ? s.neonA : s.neonB;
          final tube = Rect.fromLTWH(x + 3, y + 8, 4, 30 + r() * 30);
          canvas.drawRect(tube.inflate(3), Paint()..color = color.withValues(alpha: s.dark ? 0.25 : 0.12));
          canvas.drawRect(tube, Paint()..color = color);
        }
        x += bw + 2;
      }
    }
    final rain = Paint()
      ..color = s.dark ? const Color(0x33AAC8FF) : const Color(0x24281E50)
      ..strokeWidth = 1;
    for (var k = 0; k < w * h / 700; k++) {
      final x0 = r() * w, y0 = r() * h, l = 8 + r() * 16;
      canvas.drawLine(Offset(x0, y0), Offset(x0 - l * 0.25, y0 + l), rain);
    }
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF000000), Color(0x99000000), Color(0x00000000)],
          stops: [0, 0.7, 1],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CityPainter old) => old.s != s;
}

/// Spaced out capitals for labels
TextStyle dataCaps({double size = 11.5, Color? color, double spacing = 0.16}) =>
    TextStyle(fontFamily: dataFont, fontSize: size, fontWeight: FontWeight.w700, letterSpacing: size * spacing, color: color);

/// The screens' letters
TextStyle glitch({double size = 14, Color? color}) => TextStyle(fontFamily: glitchFont, fontSize: size, fontWeight: FontWeight.w700, color: color);

/// A number as a machine reads it, in hexadecimal (436 → 0x1B4)
String hexOf(int value) => '0x${value.toRadixString(16).toUpperCase().padLeft(3, '0')}';

/// A glass panel: two corners cut, faint scan lines, a cyan band along the top corner's cut
class SiberPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const SiberPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    final s = SiberColors.of(context)!;
    return CustomPaint(painter: _PanelPainter(s), child: Padding(padding: padding, child: child));
  }
}

class _PanelPainter extends CustomPainter {
  final SiberColors s;

  _PanelPainter(this.s);

  static const _cut = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final panel = Path()
      ..moveTo(0, 0)
      ..lineTo(w - _cut, 0)
      ..lineTo(w, _cut)
      ..lineTo(w, h)
      ..lineTo(_cut, h)
      ..lineTo(0, h - _cut)
      ..close();
    final rect = Offset.zero & size;
    canvas.drawPath(
      panel,
      Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [s.glass2, s.glass]).createShader(rect),
    );
    // The scan lines: one line in three, as a single repeated gradient
    canvas.drawPath(
      panel,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x09FFFFFF), Color(0x09FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF)],
          stops: [0, 1 / 3, 1 / 3, 1],
          tileMode: TileMode.repeated,
        ).createShader(const Rect.fromLTWH(0, 0, 1, 3)),
    );
    canvas.drawPath(
      panel,
      Paint()
        ..color = s.border
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w - _cut, 0)
        ..lineTo(w - _cut - 6, 0)
        ..lineTo(w, _cut + 6)
        ..lineTo(w, _cut)
        ..close(),
      Paint()..color = s.neonB,
    );
  }

  @override
  bool shouldRepaint(_PanelPainter old) => old.s != s;
}

/// A card: a glass panel, its title in neon capitals
class SiberSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const SiberSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final s = SiberColors.of(context)!;
    return SiberPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: glitch(size: 13, color: s.neonA).copyWith(letterSpacing: 1.3),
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

/// A number glitching apart in cyan and magenta
TextStyle glitched(SiberColors s, {double size = 26}) => glitch(size: size, color: s.text).copyWith(
  shadows: s.dark
      ? [Shadow(color: s.neonB, offset: const Offset(-2, 0)), Shadow(color: s.neonA, offset: const Offset(2, 0))]
      : [Shadow(color: s.neonB.withValues(alpha: 0.75), offset: const Offset(-1.5, 0)), Shadow(color: s.neonA.withValues(alpha: 0.75), offset: const Offset(1.5, 0))],
);

/// A share as data segments in [colors].$1 with a glitched block of [colors].$2 lifted out of it, its glow a faint
/// wider bar
class DataBar extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const DataBar({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final s = SiberColors.of(context)!;
    return SizedBox(
      height: 12,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _DataPainter(share, colors, s.grid)),
      ),
    );
  }
}

class _DataPainter extends CustomPainter {
  final double share;
  final (Color, Color) colors;
  final Color track;

  _DataPainter(this.share, this.colors, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final y = (size.height - 7) / 2 + 1;
    canvas.drawRect(Rect.fromLTWH(0, y, size.width, 7), Paint()..color = track);
    final end = size.width * share.clamp(0.0, 1.0);
    if (end < 0.5) return;
    final fill = Rect.fromLTWH(0, y, end, 7);
    canvas.drawRect(fill.inflate(1.5), Paint()..color = colors.$1.withValues(alpha: 0.2));
    canvas.drawRect(
      fill,
      Paint()
        ..shader = LinearGradient(
          colors: [colors.$1, colors.$1, colors.$1.withValues(alpha: 0), colors.$1.withValues(alpha: 0)],
          stops: const [0, 0.75, 0.75, 1],
          tileMode: TileMode.repeated,
        ).createShader(Rect.fromLTWH(0, y, 8, 7)),
    );
    // The block sits at the bar's end
    final block = math.min(12.0, end);
    canvas.drawRect(Rect.fromLTWH(end - block, y - 2, block, 7), Paint()..color = colors.$2.withValues(alpha: 0.9));
  }

  @override
  bool shouldRepaint(_DataPainter old) => old.share != share || old.colors != colors || old.track != track;
}

/// The number one song on a neon sign, its picture mirrored on the wet street under it
class NeonSign extends StatelessWidget {
  final Widget image;

  const NeonSign({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final s = SiberColors.of(context)!;
    final picture = SizedBox.square(dimension: 84, child: FittedBox(fit: BoxFit.cover, child: image));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          painter: _SignGlow(s.neonA, s.dark),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(border: Border.all(color: s.neonA, width: 2), borderRadius: BorderRadius.circular(3)),
            child: ClipRect(child: picture),
          ),
        ),
        const SizedBox(height: 4),
        // The reflection: the picture upside down, fading away from the sign
        SizedBox(
          width: 84,
          height: 20,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x61000000), Color(0x00000000)],
            ).createShader(bounds),
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: 84,
                child: Transform.flip(flipY: true, child: picture),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The sign's neon glow: faint wider frames round it instead of a blur
class _SignGlow extends CustomPainter {
  final Color color;
  final bool dark;

  _SignGlow(this.color, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    for (final (grow, alpha) in [(7.0, 0.08), (4.0, 0.16), (1.5, 0.3)]) {
      canvas.drawRRect(
        box.inflate(grow / 2),
        Paint()
          ..color = color.withValues(alpha: dark ? alpha : alpha * 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = grow,
      );
    }
  }

  @override
  bool shouldRepaint(_SignGlow old) => old.color != color || old.dark != dark;
}

/// A name's number, as the desktop app's IdCard (FNV-1a over the name's characters)
int _nameKey(String title) {
  var h = 2166136261;
  for (final rune in title.runes) {
    final unit = rune > 0xFFFF ? 0xD800 + ((rune - 0x10000) >> 10) : rune;
    h = ((h ^ unit) * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

/// The number one artist on an ID card: the photo, a chip, a barcode from their name and a number
class IdCard extends StatelessWidget {
  final Widget image;
  final String title;

  const IdCard({super.key, required this.image, required this.title});

  @override
  Widget build(BuildContext context) {
    final s = SiberColors.of(context)!;
    final key = _nameKey(title);
    final narrow = 1 + key % 3;
    final wide = narrow + 2 + (key >> 3) % 3;
    return Container(
      width: 116,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: s.neonB),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(s.glass2, s.neonB, 0.35)!, s.glass]),
        boxShadow: [BoxShadow(color: s.neonB.withValues(alpha: 0.25), spreadRadius: 3)],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(shape: BoxShape.circle, color: s.neonB),
                child: ClipOval(child: SizedBox.square(dimension: 50, child: FittedBox(fit: BoxFit.cover, child: image))),
              ),
              const SizedBox(height: 5),
              SizedBox(height: 14, width: double.infinity, child: CustomPaint(painter: _BarcodePainter(narrow.toDouble(), wide.toDouble(), s.text))),
              const SizedBox(height: 5),
              Text('ID ${(key % 100000).toString().padLeft(5, '0')}', style: dataCaps(size: 9, color: s.neonB, spacing: 0.14)),
            ],
          ),
          Positioned(
            right: 0,
            top: 4,
            child: Container(
              width: 22,
              height: 17,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF6D36B), Color(0xFF9C7420)]),
                border: Border.all(color: const Color(0x4D000000)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarcodePainter extends CustomPainter {
  final double narrow;
  final double wide;
  final Color color;

  _BarcodePainter(this.narrow, this.wide, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.8);
    for (var x = 0.0; x < size.width; x += wide) {
      canvas.drawRect(Rect.fromLTWH(x, 0, math.min(narrow, size.width - x), size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => old.narrow != narrow || old.wide != wide || old.color != color;
}

/// The days as towers with lit windows, mirrored on the wet street, the highest with an antenna and [peakLabel];
/// [labels] (null where a day has none) under the street, the empty days at the end bare lots
class Skyline extends StatelessWidget {
  final List<int> values;
  final List<String?> labels;
  final String Function(int index, int value) peakLabel;

  const Skyline({super.key, required this.values, required this.labels, required this.peakLabel});

  @override
  Widget build(BuildContext context) {
    final s = SiberColors.of(context)!;
    final most = values.isEmpty ? 0 : values.reduce(math.max);
    final peak = values.indexOf(most);
    return SizedBox(
      height: 172,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: PaintedOnce(
            _SkylinePainter(values, labels, most == 0 ? '' : peakLabel(peak, most), s),
            key: (s, most == 0 ? '' : peakLabel(peak, most), values.join(','), labels.join('|')),
            ratio: MediaQuery.devicePixelRatioOf(context),
          ),
        ),
      ),
    );
  }
}

class _SkylinePainter extends CustomPainter {
  final List<int> values;
  final List<String?> labels;
  final String flag;
  final SiberColors s;

  _SkylinePainter(this.values, this.labels, this.flag, this.s);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    const base = 128.0;
    const top = 30.0;
    const wet = 24.0;
    final w = size.width;
    final cw = w / values.length;
    final most = math.max(1, values.reduce(math.max));
    final peak = values.indexOf(values.reduce(math.max));
    var last = values.length - 1;
    while (last >= 0 && values[last] == 0) {
      last--;
    }
    final towerFill = Color.lerp(s.dark ? const Color(0xFF120A24) : const Color(0xFF2A1D44), s.sign, s.dark ? 0.16 : 0.22)!;
    final peakFill = Color.lerp(const Color(0xFF120A24), s.neonA, 0.3)!;
    final edge = Paint()
      ..color = s.sign.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke;
    final peakEdge = Paint()
      ..color = s.neonA
      ..style = PaintingStyle.stroke;
    final on = Paint()..color = s.acid.withValues(alpha: 0.8);
    final off = Paint()..color = s.acid.withValues(alpha: 0.12);
    // The street's mirror: the towers upside down, fading as they go
    final mirror = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [towerFill.withValues(alpha: 0.6), towerFill.withValues(alpha: 0)],
      ).createShader(const Rect.fromLTWH(0, base, 1, wet));
    final r = _seeded(9);
    double peakTop = base;
    for (final (index, value) in values.indexed) {
      final x0 = index * cw + 1, tw = cw - 2;
      if (index > last) {
        canvas.drawRect(Rect.fromLTWH(x0, base - 2, tw, 2), Paint()..color = s.grid);
        continue;
      }
      final h = value > 0 ? math.max(8.0, (base - top) * value / most) : 4.0;
      final y = base - h;
      final tower = Rect.fromLTWH(x0, y, tw, h);
      canvas.drawRect(tower, Paint()..color = index == peak ? peakFill : towerFill);
      canvas.drawRect(tower.deflate(0.5), index == peak ? peakEdge : edge);
      for (var wy = y + 4; wy < base - 4; wy += 6) {
        for (var wx = x0 + 2; wx < x0 + tw - 2.5; wx += 4) {
          canvas.drawRect(Rect.fromLTWH(wx, wy, 1.8, 2.4), r() < 0.38 ? off : on);
        }
      }
      canvas.drawRect(Rect.fromLTWH(x0, base, tw, math.min(h, wet)), mirror);
      if (index == peak) peakTop = y;
    }
    canvas.drawLine(
      const Offset(0, base),
      Offset(w, base),
      Paint()
        ..color = s.neonB
        ..strokeWidth = 1.4,
    );
    if (flag.isNotEmpty) {
      final px = peak * cw + cw / 2;
      canvas.drawLine(
        Offset(px, peakTop),
        Offset(px, peakTop - 12),
        Paint()
          ..color = s.neonA
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(Offset(px, peakTop - 13), 2.2, Paint()..color = s.neonA);
      final tag = TextPainter(
        text: TextSpan(text: flag, style: glitch(size: 11, color: s.neonA)),
        textDirection: TextDirection.ltr,
      )..layout();
      final right = px < w * 0.62;
      tag.paint(canvas, Offset(right ? px + 8 : px - 8 - tag.width, peakTop - 8 - tag.height * 0.75));
    }
    for (final (index, label) in labels.indexed) {
      if (label == null) continue;
      final day = TextPainter(
        text: TextSpan(text: label, style: TextStyle(fontFamily: dataFont, fontSize: 11, fontWeight: FontWeight.w700, color: s.muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      day.paint(canvas, Offset((index + 0.5) * cw - day.width / 2, base + wet + 4));
    }
  }

  @override
  bool shouldRepaint(_SkylinePainter old) =>
      old.s != s || old.flag != flag || !listEquals(old.values, values) || !listEquals(old.labels, labels);
}

/// The hours as a ring of neon tubes, pink and cyan in turn, thicker and further out the busier, the shown hour in
/// acid yellow
class NeonRingPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final SiberColors s;

  NeonRingPainter({required this.hours, required this.shown, required this.s});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    final rim = Paint()
      ..color = s.grid
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(c, 60, rim);
    canvas.drawCircle(c, 112, rim);
    // The dashed ring inside, as short arcs
    final dash = Paint()
      ..color = s.neonB.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke;
    const dashR = 54.0;
    final dashStep = 8 / dashR;
    for (var a = 0.0; a < 2 * math.pi; a += dashStep) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: dashR), a, 2 / dashR, false, dash);
    }
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    for (final (hour, value) in hours.indexed) {
      final radius = 68 + 36 * value / most;
      final width = value > 0 ? 3 + 6 * value / most : 1.2;
      final color = hour == shown ? s.acid : hour.isOdd ? s.neonA : s.neonB;
      final arc = Rect.fromCircle(center: c, radius: radius);
      final start = -math.pi / 2 + hour * step + 0.06, sweep = step - 0.12;
      if (value > 0) {
        canvas.drawArc(
          arc,
          start,
          sweep,
          false,
          Paint()
            ..color = color.withValues(alpha: 0.22)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = width + 6,
        );
      }
      canvas.drawArc(
        arc,
        start,
        sweep,
        false,
        Paint()
          ..color = value > 0 ? color : color.withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(NeonRingPainter old) => old.shown != shown || old.hours != hours || old.s != s;
}
