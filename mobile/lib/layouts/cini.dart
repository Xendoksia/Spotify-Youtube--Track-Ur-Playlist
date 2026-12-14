/// The Tiles and marbling layout (canvas "çini ve baskı", Çini ve Ebru), as the desktop app's layouts/cini.css and
/// cini.tsx: Iznik tiles and ebru paper. The page's top is ebru marbled in the page's color, tiles are glazed tiles
/// whose corner rosettes meet their neighbours', cards are framed in a zencerek band with titles in cartouches, the
/// number one song sits in a pointed window arch and the artist in a shemse, ranks on lozenge tiles, bars strips of
/// small tiles, the days a wall of tiles with a tulip on the highest and the hours a shemse of 24 petals. By day white
/// glaze and cobalt, at night deep blue with gold lines.
///
/// The ebru and the tile wall are turned into images once (PaintedOnce), the zencerek's dots are one small tile of a
/// dot repeated, the bars' tiles one repeated gradient.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';
import 'painted_once.dart';

const kufiFont = 'ReemKufi';
const amiriFont = 'Amiri';

/// The layout's colors, given to the pages it dresses as a theme extension
class CiniColors extends ThemeExtension<CiniColors> {
  final bool dark;
  final Color cobalt;
  final Color turq;
  final Color coral;
  final Color gold;
  final Color glaze;
  final Color glaze2;
  final Color ink;
  final Color muted;
  final Color grid;
  final Color added;
  final Color removed;

  /// The page's color in the ebru, on the busiest day's tiles and as the bars' default
  final Color mood;

  const CiniColors({
    required this.dark,
    required this.cobalt,
    required this.turq,
    required this.coral,
    required this.gold,
    required this.glaze,
    required this.glaze2,
    required this.ink,
    required this.muted,
    required this.grid,
    required this.added,
    required this.removed,
    required this.mood,
  });

  static final _made = <String, CiniColors>{};

  factory CiniColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 230) / 10).round() * 10.0;
    final c = (((mood?.chroma ?? 0.08) + 0.04) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return CiniColors(
        dark: dark,
        cobalt: dark ? const Color(0xFF79A3EC) : const Color(0xFF1D4F9A),
        turq: dark ? const Color(0xFF5CC3BD) : const Color(0xFF23868C),
        coral: dark ? const Color(0xFFEC6F58) : const Color(0xFFC23B2A),
        gold: dark ? const Color(0xFFD9B45E) : const Color(0xFFB0832A),
        glaze: dark ? const Color(0xFF12234A) : const Color(0xFFF7F3E8),
        glaze2: dark ? const Color(0xFF172B57) : const Color(0xFFFFFDF6),
        ink: dark ? const Color(0xFFF3ECDC) : const Color(0xFF1C2433),
        muted: dark ? const Color(0xFFAAB4CC) : const Color(0xFF545C6E),
        grid: dark ? const Color(0x2E79A3EC) : const Color(0x241D4F9A),
        added: dark ? const Color(0xFF7FD39A) : const Color(0xFF2F7A45),
        removed: dark ? const Color(0xFFF08A78) : const Color(0xFFB8321F),
        mood: oklchColor(dark ? 0.7 : 0.5, c, h),
      );
    });
  }

  static CiniColors? of(BuildContext context) => Theme.of(context).extension<CiniColors>();

  @override
  CiniColors copyWith() => this;

  @override
  CiniColors lerp(CiniColors? other, double t) => t < 0.5 || other == null ? this : other;
}

ThemeData ciniTheme(ThemeData base, CiniColors k) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: amiriFont, bodyColor: k.ink, displayColor: k.ink),
    colorScheme: base.colorScheme.copyWith(onSurface: k.ink, surfaceContainer: k.glaze),
    cardTheme: base.cardTheme.copyWith(
      color: k.glaze,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3), side: BorderSide(color: k.cobalt, width: 2)),
    ),
    extensions: [
      Palette(
        muted: k.muted,
        border: k.grid,
        chart: k.mood,
        added: k.added,
        removed: k.removed,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: k.muted,
      ),
      k,
    ],
  );
}

/// The geometric kufi letters at the weight the layout uses
TextStyle kufi({double size = 16, Color? color}) =>
    TextStyle(fontFamily: kufiFont, fontSize: size, color: color, fontVariations: const [FontVariation('wght', 600)], height: 1.15);

/// The page in the layout: the ground with ebru at its top, as one image
class CiniPage extends StatelessWidget {
  final CiniColors colors;
  final Widget child;

  const CiniPage({super.key, required this.colors, required this.child});

  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : ciniTheme(base, colors);
    _themes[colors] = (base, theme);
    return CustomPaint(
      painter: PaintedOnce(_EbruPainter(colors), key: colors, ratio: MediaQuery.devicePixelRatioOf(context)),
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: amiriFont, color: colors.ink), child: child),
      ),
    );
  }
}

/// A random number source with the same numbers every time, as the desktop app's seeded()
double Function() _seeded(int seed) => () {
  seed = (seed * 16807) % 2147483647;
  return seed / 2147483647;
};

class _EbruPainter extends CustomPainter {
  final CiniColors k;

  _EbruPainter(this.k);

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
          colors: k.dark ? const [Color(0xFF0F1D3D), Color(0xFF0B1630)] : const [Color(0xFFE8E0CC), Color(0xFFEFE9DA)],
          stops: [0, math.min(1, 560 / height)],
        ).createShader(rect),
    );
    // Paint dropped on size: each new drop pushes every earlier one outward
    // (p' = C + (p − C)·√(1 + r²/|p − C|²)), then the tray is combed in waves (gel-git)
    const h = 420.0;
    final band = Rect.fromLTWH(0, 0, w, h);
    canvas.saveLayer(band, Paint());
    canvas.drawRect(band, Paint()..color = k.dark ? const Color(0xFF0F1D3D) : const Color(0xFFE8DFCA));
    final r = _seeded(31);
    final colors = [k.mood, k.cobalt, k.glaze2, k.turq, k.mood, k.cobalt, k.glaze2];
    final drops = <(List<Offset>, Color)>[];
    final count = (w * h / 7000).round() + 16;
    for (var n = 0; n < count; n++) {
      final cx = r() * w, cy = r() * h * 0.85, radius = (12 + r() * 40) * (w > 600 ? 1.35 : 1);
      for (final (points, _) in drops) {
        for (var j = 0; j < points.length; j++) {
          final dx = points[j].dx - cx, dy = points[j].dy - cy;
          final d2 = dx * dx + dy * dy;
          final f = math.sqrt(1 + radius * radius / (d2 == 0 ? 1e-6 : d2));
          points[j] = Offset(cx + dx * f, cy + dy * f);
        }
      }
      final points = [
        for (var j = 0; j < 64; j++) Offset(cx + radius * math.cos(j / 64 * math.pi * 2), cy + radius * math.sin(j / 64 * math.pi * 2)),
      ];
      drops.add((points, r() < 0.08 ? (n.isOdd ? k.gold : k.coral) : colors[n % colors.length]));
    }
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = (k.dark ? Colors.black : const Color(0xFF1C2433)).withValues(alpha: k.dark ? 0.22 : 0.14);
    for (final (points, color) in drops) {
      final path = Path();
      for (var j = 0; j < points.length; j++) {
        var p = points[j];
        p = Offset(p.dx + 11 * math.sin(p.dy / 23), p.dy);
        p = Offset(p.dx, p.dy + 4 * math.sin(p.dx / 37));
        j == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.92));
      canvas.drawPath(path, edge);
    }
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF000000), Color(0x99000000), Color(0x00000000)],
          stops: [0, 0.55, 1],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EbruPainter old) => old.k != k;
}

/// A dot of [color] in a [step] square as an image, repeated over whatever it fills
Paint dots(Color color, {required double step, required double radius, required double ratio}) {
  final key = (color, step, radius, ratio);
  final image = _dots[key] ??= () {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..scale(ratio)
      ..drawCircle(Offset(step / 2, step / 2), radius, Paint()..color = color);
    final picture = recorder.endRecording();
    final made = picture.toImageSync((step * ratio).round(), (step * ratio).round());
    picture.dispose();
    return made;
  }();
  return Paint()..shader = ImageShader(image, TileMode.repeated, TileMode.repeated, Matrix4.diagonal3Values(1 / ratio, 1 / ratio, 1).storage);
}

final _dots = <Object, ui.Image>{};

/// A card's frame: a zencerek band of white dots on cobalt between gold hairlines, glaze inside
class CiniFrame extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const CiniFrame({super.key, required this.child, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _FramePainter(CiniColors.of(context)!, MediaQuery.devicePixelRatioOf(context)),
    child: Padding(padding: padding + const EdgeInsets.all(8), child: child),
  );
}

class _FramePainter extends CustomPainter {
  final CiniColors k;
  final double ratio;

  _FramePainter(this.k, this.ratio);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    final inner = RRect.fromRectAndRadius(rect.deflate(8), const Radius.circular(1));
    canvas.drawRRect(inner, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [k.glaze2, k.glaze]).createShader(rect));
    canvas.drawDRRect(outer, inner, Paint()..color = k.cobalt);
    canvas.drawDRRect(outer, inner, dots(k.glaze2, step: 8, radius: 1.25, ratio: ratio));
    canvas.drawRRect(
      outer.inflate(0.5),
      Paint()
        ..color = k.gold
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.k != k || old.ratio != ratio;
}

/// A card: a zencerek frame, its title in a cartouche pointed at both ends
class CiniSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const CiniSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final k = CiniColors.of(context)!;
    final text = Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: kufi(size: 16, color: k.cobalt));
    return CiniFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (trailing == null)
            Center(
              child: CustomPaint(
                painter: _CartouchePainter(Color.lerp(k.glaze2, k.turq, 0.16)!),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 3), child: text),
              ),
            )
          else
            Row(children: [Expanded(child: text), trailing!]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _CartouchePainter extends CustomPainter {
  final Color color;

  _CartouchePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(11, 0)
        ..lineTo(w - 11, 0)
        ..lineTo(w, h / 2)
        ..lineTo(w - 11, h)
        ..lineTo(11, h)
        ..lineTo(0, h / 2)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CartouchePainter old) => old.color != color;
}

/// A tile as a glazed tile: a cobalt edge, a turquoise line inside, a quarter rosette in each corner
class GlazedTile extends StatelessWidget {
  final Widget child;

  const GlazedTile({super.key, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TilePainter(CiniColors.of(context)!),
    child: Padding(padding: const EdgeInsets.fromLTRB(12, 16, 12, 14), child: child),
  );
}

class _TilePainter extends CustomPainter {
  final CiniColors k;

  _TilePainter(this.k);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = k.glaze2);
    canvas.save();
    canvas.clipRect(rect);
    for (final corner in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
      canvas.drawCircle(corner, 14, Paint()..color = k.turq);
      canvas.drawCircle(corner, 12, Paint()..color = k.glaze2);
      canvas.drawCircle(corner, 10, Paint()..color = k.cobalt);
      canvas.drawCircle(corner, 3.5, Paint()..color = k.coral);
    }
    canvas.restore();
    canvas.drawRect(
      rect.deflate(3.5),
      Paint()
        ..color = k.turq.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke,
    );
    canvas.drawRect(
      rect.deflate(1),
      Paint()
        ..color = k.cobalt
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_TilePainter old) => old.k != k;
}

/// The number one song in a pointed window arch edged in gold and cobalt
class ArchWindow extends StatelessWidget {
  final Widget image;

  const ArchWindow({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final k = CiniColors.of(context)!;
    return SizedBox(
      width: 88,
      height: 110,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _ArchPainter(k))),
          Positioned(
            left: 7,
            top: 7,
            width: 74,
            height: 96,
            child: ClipPath(clipper: _ArchClip(), child: FittedBox(fit: BoxFit.cover, child: image)),
          ),
        ],
      ),
    );
  }
}

/// A pointed arch filling its box
Path archPath(Size size, [Offset at = Offset.zero]) {
  final w = size.width, h = size.height;
  return Path()
    ..moveTo(at.dx, at.dy + h)
    ..lineTo(at.dx, at.dy + h * 0.42)
    ..cubicTo(at.dx, at.dy + h * 0.2, at.dx + w * 0.32, at.dy + h * 0.08, at.dx + w / 2, at.dy)
    ..cubicTo(at.dx + w * 0.68, at.dy + h * 0.08, at.dx + w, at.dy + h * 0.2, at.dx + w, at.dy + h * 0.42)
    ..lineTo(at.dx + w, at.dy + h)
    ..close();
}

class _ArchClip extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => archPath(size);

  @override
  bool shouldReclip(_ArchClip old) => false;
}

class _ArchPainter extends CustomPainter {
  final CiniColors k;

  _ArchPainter(this.k);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(archPath(size), Paint()..color = k.gold);
    canvas.drawPath(archPath(Size(size.width - 6, size.height - 6), const Offset(3, 3)), Paint()..color = k.cobalt);
  }

  @override
  bool shouldRepaint(_ArchPainter old) => old.k != k;
}

/// The number one artist in a shemse: twelve gold lobes round a cobalt ring
class Shemse extends StatelessWidget {
  final Widget image;

  const Shemse({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final k = CiniColors.of(context)!;
    return SizedBox.square(
      dimension: 108,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(child: CustomPaint(painter: _ShemsePainter(k))),
          ClipOval(child: SizedBox.square(dimension: 74, child: FittedBox(fit: BoxFit.cover, child: image))),
        ],
      ),
    );
  }
}

class _ShemsePainter extends CustomPainter {
  final CiniColors k;

  _ShemsePainter(this.k);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final lobe = Paint()..color = k.gold;
    for (var n = 0; n < 12; n++) {
      final a = n / 12 * math.pi * 2;
      canvas.drawCircle(c + Offset(45 * math.cos(a), 45 * math.sin(a)), 9, lobe);
    }
    canvas.drawCircle(c, 46, Paint()..color = k.cobalt);
    final ring = Paint()
      ..color = k.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(c, 41, ring);
    canvas.drawCircle(c, 38, ring);
  }

  @override
  bool shouldRepaint(_ShemsePainter old) => old.k != k;
}

/// A list's rank on a cobalt lozenge tile
class RankLozenge extends StatelessWidget {
  final int rank;

  const RankLozenge({super.key, required this.rank});

  @override
  Widget build(BuildContext context) {
    final k = CiniColors.of(context)!;
    return SizedBox.square(
      dimension: 26,
      child: CustomPaint(
        painter: _LozengePainter(k.cobalt),
        child: Center(child: Text('$rank', style: kufi(size: rank > 99 ? 8 : 11, color: k.glaze2).copyWith(height: 1))),
      ),
    );
  }
}

class _LozengePainter extends CustomPainter {
  final Color color;

  _LozengePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w / 2, 0)
        ..lineTo(w, h / 2)
        ..lineTo(w / 2, h)
        ..lineTo(0, h / 2)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_LozengePainter old) => old.color != color;
}

/// A share as a strip of small tiles in [color], white grout between them and a white dot on each
class TileStrip extends StatelessWidget {
  final double share;
  final Color color;

  const TileStrip({super.key, required this.share, required this.color});

  @override
  Widget build(BuildContext context) {
    final k = CiniColors.of(context)!;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      height: 9,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _StripPainter(share, color, k, ratio)),
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  final double share;
  final Color color;
  final CiniColors k;
  final double ratio;

  _StripPainter(this.share, this.color, this.k, this.ratio);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = k.grid);
    final end = size.width * share.clamp(0.0, 1.0);
    if (end < 0.5) return;
    final fill = Rect.fromLTWH(0, 0, end, size.height);
    canvas.drawRect(
      fill,
      Paint()
        ..shader = LinearGradient(
          colors: [color, color, k.glaze2, k.glaze2],
          stops: const [0, 7.5 / 9, 7.5 / 9, 1],
          tileMode: TileMode.repeated,
        ).createShader(const Rect.fromLTWH(0, 0, 9, 1)),
    );
    canvas.drawRect(fill, dots(Colors.white.withValues(alpha: 0.85), step: 9, radius: 1.1, ratio: ratio));
  }

  @override
  bool shouldRepaint(_StripPainter old) => old.share != share || old.color != color || old.k != k || old.ratio != ratio;
}

/// The tulip on the highest day, its foot at 0,0, one unit tall
Path tulip(Offset at, double size) {
  Offset p(double x, double y) => at + Offset(x * size, y * size);
  final a = p(-.48, -.06), b = p(-.5, -.58), c = p(-.34, -.92), d = p(.5, -.58), e = p(.48, -.06), f = p(.34, -.92);
  return Path()
    ..moveTo(at.dx, at.dy)
    ..cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy)
    ..lineTo(p(-.16, -.6).dx, p(-.16, -.6).dy)
    ..lineTo(p(0, -1).dx, p(0, -1).dy)
    ..lineTo(p(.16, -.6).dx, p(.16, -.6).dy)
    ..lineTo(f.dx, f.dy)
    ..cubicTo(d.dx, d.dy, e.dx, e.dy, at.dx, at.dy)
    ..close();
}

/// The days as a wall of glazed tiles, the highest topped with a coral tulip and [peakLabel]; [labels] (null where a
/// day has none) under it
class TileWall extends StatelessWidget {
  final List<int> values;
  final List<String?> labels;
  final String Function(int index, int value) peakLabel;

  const TileWall({super.key, required this.values, required this.labels, required this.peakLabel});

  @override
  Widget build(BuildContext context) {
    final k = CiniColors.of(context)!;
    final most = values.isEmpty ? 0 : values.reduce(math.max);
    final peak = values.indexOf(most);
    final flag = most == 0 ? '' : peakLabel(peak, most);
    return SizedBox(
      height: 156,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: PaintedOnce(
            _WallPainter(values, labels, flag, k),
            key: (k, flag, values.join(','), labels.join('|')),
            ratio: MediaQuery.devicePixelRatioOf(context),
          ),
        ),
      ),
    );
  }
}

class _WallPainter extends CustomPainter {
  final List<int> values;
  final List<String?> labels;
  final String flag;
  final CiniColors k;

  _WallPainter(this.values, this.labels, this.flag, this.k);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const base = 126.0;
    const top = 32.0;
    final w = size.width;
    final cw = w / values.length;
    final s = math.max(5.0, math.min(cw - 2.5, 12.0));
    final most = math.max(1, values.reduce(math.max));
    final peak = values.indexOf(values.reduce(math.max));
    var last = values.length - 1;
    while (last >= 0 && values[last] == 0) {
      last--;
    }
    canvas.drawLine(
      const Offset(0, base + 0.75),
      Offset(w, base + 0.75),
      Paint()
        ..color = k.gold
        ..strokeWidth = 1.5,
    );
    final dot = Paint()..color = k.glaze2;
    for (final (index, value) in values.indexed) {
      if (index > last) continue;
      final x0 = index * cw + (cw - s) / 2;
      if (value == 0) {
        canvas.drawRect(Rect.fromLTWH(x0, base - 2, s, 2), Paint()..color = k.grid);
        continue;
      }
      final tiles = math.max(1, ((base - top) * value / most / (s + 1)).round());
      for (var j = 0; j < tiles; j++) {
        final y = base - (j + 1) * (s + 1);
        final color = index == peak ? k.mood : j.isOdd ? k.turq : k.cobalt;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x0, y, s, s), const Radius.circular(0.8)), Paint()..color = color);
        canvas.drawCircle(Offset(x0 + s / 2, y + s / 2), s * 0.17, dot);
      }
      if (index == peak && flag.isNotEmpty) {
        final cx = x0 + s / 2, ty = base - tiles * (s + 1) - 1, sz = math.max(12.0, s * 1.5);
        final flower = tulip(Offset(cx, ty), sz);
        canvas.drawPath(flower, Paint()..color = k.coral);
        canvas.drawPath(
          flower,
          Paint()
            ..color = k.glaze2
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
        final tag = TextPainter(text: TextSpan(text: flag, style: kufi(size: 12, color: k.coral)), textDirection: TextDirection.ltr)..layout();
        final right = cx < w * 0.62;
        tag.paint(canvas, Offset(right ? cx + sz * 0.55 + 4 : cx - sz * 0.55 - 4 - tag.width, ty - sz * 0.45 - tag.height * 0.8));
      }
    }
    for (final (index, label) in labels.indexed) {
      if (label == null) continue;
      final day = TextPainter(
        text: TextSpan(text: label, style: TextStyle(fontFamily: amiriFont, fontSize: 12, color: k.muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      day.paint(canvas, Offset((index + 0.5) * cw - day.width / 2, base + 4));
    }
  }

  @override
  bool shouldRepaint(_WallPainter old) =>
      old.k != k || old.flag != flag || !listEquals(old.values, values) || !listEquals(old.labels, labels);
}

/// The hours as a shemse of 24 petals, each as long as its hour's plays, cobalt and turquoise in turn, the shown one
/// in coral, round a hub of twelve gold lobes
class ShemseClockPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final CiniColors k;

  ShemseClockPainter({required this.hours, required this.shown, required this.k});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    Offset at(double r, double a) => c + Offset(r * math.sin(a), -r * math.cos(a));
    final step = 2 * math.pi / hours.length;
    // The rim kept inside the hour marks the clock writes round it
    canvas.drawCircle(
      c,
      106,
      Paint()
        ..color = k.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final bead = Paint()..color = k.gold;
    for (var n = 0; n < hours.length; n++) {
      canvas.drawCircle(at(110, n * step), 1.7, bead);
    }
    final most = math.max(1, hours.fold(0, math.max));
    for (final (hour, value) in hours.indexed) {
      final a = (hour + 0.5) * step;
      if (value == 0) {
        canvas.drawCircle(at(50, a), 2.2, Paint()..color = k.grid);
        continue;
      }
      final length = 50 + 50 * value / most, mid = (44 + length) / 2;
      final p = at(44, a), tip = at(length, a), left = at(mid, a - 0.13), right = at(mid, a + 0.13);
      canvas.drawPath(
        Path()
          ..moveTo(p.dx, p.dy)
          ..quadraticBezierTo(left.dx, left.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(right.dx, right.dy, p.dx, p.dy)
          ..close(),
        Paint()..color = hour == shown ? k.coral : hour.isOdd ? k.turq : k.cobalt,
      );
    }
    for (var n = 0; n < 12; n++) {
      canvas.drawCircle(at(38, n / 12 * math.pi * 2), 6.5, bead);
    }
    canvas.drawCircle(c, 38, Paint()..color = k.glaze2);
    canvas.drawCircle(
      c,
      38,
      Paint()
        ..color = k.cobalt
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShemseClockPainter old) => old.shown != shown || old.hours != hours || old.k != k;
}
