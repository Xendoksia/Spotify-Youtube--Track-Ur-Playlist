/// The High fantasy layout (canvas "destan temaları", Yüksek fantazi), as the desktop app's layouts/fantazi.css and
/// fantazi.tsx: an epic fantasy book's map. The page lies on a hand drawn map whose seas take the page's color and
/// whose places are named after the period's songs and artists, cards are map legends with a double rule washed in
/// the page's color and stars on their corners, the number one song sits in a gilt frame under a wax seal, the
/// artist in a medallion lettered in runes, ranks are red Roman numerals, bars pennants on a staff, the days a
/// mountain range and the hours a compass rose. By night the same map by candlelight on dark sepia.
///
/// The map, the frames, the medallion and the drawings are painted once and kept: nothing is drawn again while the
/// page scrolls.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';
import 'painted_once.dart';

const bookFont = 'Alegreya';
const capsFont = 'AlegreyaSC';
const quillFont = 'Fondamento';
const runeFont = 'NotoSansRunic';

/// The places the map is named after: the number one song, the number one artist and the next three artists, set by
/// the statistics page
final fantaziPlaces = ValueNotifier<List<String>>(const []);

/// The layout's colors, given to the pages it dresses as a theme extension
class FantaziColors extends ThemeExtension<FantaziColors> {
  final bool dark;
  final Color paper;
  final Color paper2;
  final Color ink;
  final Color ink2;
  final Color rubric;
  final Color giltA;
  final Color giltB;
  final Color border;
  final Color grid;
  final Color added;

  /// The page's color as a hand colored wash: see-through, mixed into the paper, and deeper for the highest peak
  final Color tint;
  final Color wash;
  final Color washSolid;
  final Color washDeep;
  final Color seal;
  final Color seal2;

  /// The ink on the map's ground, outside the cards, and the map's own lines, fills and seas
  final Color groundInk;
  final Color groundInk2;
  final Color mapInk;
  final Color mapFill;
  final Color mapWash;

  const FantaziColors({
    required this.dark,
    required this.paper,
    required this.paper2,
    required this.ink,
    required this.ink2,
    required this.rubric,
    required this.giltA,
    required this.giltB,
    required this.border,
    required this.grid,
    required this.added,
    required this.tint,
    required this.wash,
    required this.washSolid,
    required this.washDeep,
    required this.seal,
    required this.seal2,
    required this.groundInk,
    required this.groundInk2,
    required this.mapInk,
    required this.mapFill,
    required this.mapWash,
  });

  static final _made = <String, FantaziColors>{};

  factory FantaziColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 160) / 10).round() * 10.0;
    final c = (((mood?.chroma ?? 0.06) * 1.2 + 0.02) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      final paper2 = dark ? oklchColor(0.79, 0.075, 76) : const Color(0xFFF0E4C7);
      final tint = dark ? oklchColor(0.5, c * 1.15 + 0.02, h) : oklchColor(0.55, c, h);
      final ink = dark ? const Color(0xFF1D1208) : const Color(0xFF2E1F12);
      return FantaziColors(
        dark: dark,
        paper: dark ? const Color(0xFF2A1D10) : const Color(0xFFE8D8B3),
        paper2: paper2,
        ink: ink,
        ink2: dark ? const Color(0xFF4A3319) : const Color(0xFF6B5236),
        rubric: dark ? const Color(0xFF8F1D10) : const Color(0xFFA2291C),
        giltA: dark ? const Color(0xFFF0CF78) : const Color(0xFFE6C46E),
        giltB: dark ? const Color(0xFF7D5A1C) : const Color(0xFF866020),
        border: ink.withValues(alpha: dark ? 0.8 : 0.72),
        grid: ink.withValues(alpha: 0.25),
        added: dark ? const Color(0xFF2C5A1B) : const Color(0xFF3B6A25),
        tint: tint,
        wash: tint.withValues(alpha: dark ? 0.42 : 0.34),
        washSolid: Color.lerp(paper2, tint, dark ? 0.28 : 0.22)!,
        washDeep: Color.lerp(paper2, tint, dark ? 0.48 : 0.42)!,
        seal: oklchColor(dark ? 0.42 : 0.45, c + (dark ? 0.05 : 0.04), h),
        seal2: oklchColor(dark ? 0.57 : 0.6, c + (dark ? 0.05 : 0.04), h),
        groundInk: dark ? const Color(0xFFF3E2BD) : ink,
        groundInk2: dark ? const Color(0xFFD1B583) : const Color(0xFF6B5236),
        mapInk: dark ? const Color(0xFFF2DFB5) : ink,
        mapFill: dark ? const Color(0xFF3B2A17) : paper2,
        mapWash: dark ? oklchColor(0.56, c * 1.2 + 0.03, h).withValues(alpha: 0.5) : tint.withValues(alpha: 0.34),
      );
    });
  }

  static FantaziColors? of(BuildContext context) => Theme.of(context).extension<FantaziColors>();

  @override
  FantaziColors copyWith() => this;

  @override
  FantaziColors lerp(FantaziColors? other, double t) => t < 0.5 || other == null ? this : other;
}

/// The page's theme in the layout: a book's letters, the ink of the ground above the cards
ThemeData fantaziTheme(ThemeData base, FantaziColors f) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: bookFont, bodyColor: f.ink, displayColor: f.ink),
    colorScheme: base.colorScheme.copyWith(
      onSurface: f.ink,
      surfaceContainer: f.paper2,
      surfaceContainerHighest: Color.lerp(f.paper2, f.ink, 0.12),
    ),
    appBarTheme: base.appBarTheme.copyWith(backgroundColor: f.paper, foregroundColor: f.groundInk, surfaceTintColor: Colors.transparent),
    iconTheme: base.iconTheme.copyWith(color: f.groundInk),
    cardTheme: base.cardTheme.copyWith(
      color: f.paper2,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: f.border, width: 1.5)),
    ),
    extensions: [
      Palette(
        muted: f.ink2,
        border: f.grid,
        chart: f.tint,
        added: f.added,
        removed: f.rubric,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: f.ink2,
      ),
      f,
    ],
  );
}

/// The page in the layout: the map behind it, the screen tall, painted once for its size, colors and names
class FantaziPage extends StatelessWidget {
  final FantaziColors colors;
  final Widget child;

  const FantaziPage({super.key, required this.colors, required this.child});

  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : fantaziTheme(base, colors);
    _themes[colors] = (base, theme);
    final page = Theme(
      data: theme,
      child: DefaultTextStyle.merge(style: TextStyle(fontFamily: bookFont, color: colors.ink), child: child),
    );
    return ValueListenableBuilder<List<String>>(
      valueListenable: fantaziPlaces,
      child: page,
      // The map turned into an image once, as the phone's renderer would draw its strokes again every frame
      builder: (context, places, page) => CustomPaint(
        painter: PaintedOnce(_MapPainter(colors, places), key: (colors, places.join('|')), ratio: MediaQuery.devicePixelRatioOf(context)),
        child: page,
      ),
    );
  }
}

/// The names on the map, in the app's language
List<String> placeNames(String Function(String key, Map<String, Object> values) t, List<String> places) => [
  for (final (index, key) in const ['sea', 'mountains', 'forest', 'lake', 'coast'].indexed)
    index < places.length && places[index].isNotEmpty ? t('layout.fantazi.$key', {'name': places[index]}) : '',
];

class _MapPainter extends CustomPainter {
  final FantaziColors f;
  final List<String> names;

  _MapPainter(this.f, this.names);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = f.paper);
    final random = math.Random(23);
    double r() => random.nextDouble();
    final u = math.min(1.5, w / 360);
    final ink = f.mapInk;
    Paint stroke(double alpha, double width) => Paint()
      ..color = ink.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Paper: grain and a few stains
    final grain = Paint();
    for (var k = 0; k < w * h / 700; k++) {
      grain.color = ink.withValues(alpha: 0.04 + r() * 0.08);
      canvas.drawRect(Rect.fromLTWH(r() * w, r() * h, 0.9, 0.9), grain);
    }
    for (var k = 0; k < 6; k++) {
      final at = Offset(r() * w, r() * h);
      final radius = (50 + r() * 110) * u;
      canvas.drawCircle(
        at,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [ink.withValues(alpha: 0.035), ink.withValues(alpha: 0)], stops: const [0.2, 1])
              .createShader(Rect.fromCircle(center: at, radius: radius)),
      );
    }
    Path line(List<Offset> points) => Path()..addPolygon(points, false);
    // A coast: the sea side washed, then the shore line and its echoes out to sea
    void coast(List<Offset> points, List<Offset> corner, Offset echo) {
      canvas.drawPath(Path()..addPolygon([...points, ...corner], true), Paint()..color = f.mapWash);
      for (final (o, a, width) in const [(0, 0.62, 1.3), (1, 0.32, 0.9), (2, 0.2, 0.8), (3, 0.12, 0.7)]) {
        canvas.drawPath(line([for (final p in points) p + echo * o.toDouble()]), stroke(a, width));
      }
    }

    double wobble(double t, double phase, double amount) =>
        amount * u * (math.sin(t * 17 + phase) + 0.45 * math.sin(t * 43 + phase * 2));
    final fA = r() * 6;
    final topSea = [
      for (var k = 0; k <= 44; k++) Offset(w * (0.64 + 0.44 * math.pow(k / 44, 1.5)) + wobble(k / 44, fA, 10), -10 + 440 * u * k / 44),
    ];
    coast(topSea, [Offset(w + 10, 440 * u), Offset(w + 10, -10)], Offset(6 * u, 2 * u));
    final fB = r() * 6;
    final lowSea = [
      for (var k = 0; k <= 44; k++)
        Offset(-10 + w * 0.46 * math.pow(k / 44, 1.2) + wobble(k / 44, fB, 9), h * 0.64 + (h * 0.36 + 10) * math.pow(k / 44, 0.8)),
    ];
    coast(lowSea, [Offset(-10, h + 10)], Offset(-6 * u, 2 * u));
    void waves(int n, Offset Function() at) {
      final paint = stroke(0.4, 0.9);
      for (var k = 0; k < n; k++) {
        final p = at();
        if (p.dx < 6 || p.dx > w - 6) continue;
        for (final dx in [0.0, 7 * u]) {
          canvas.drawArc(Rect.fromCircle(center: p + Offset(dx, 0), radius: 4 * u), math.pi * 1.1, math.pi * 0.8, false, paint);
        }
      }
    }

    waves(8, () {
      final p = topSea[4 + (r() * 30).floor()];
      return p + Offset((34 + r() * 60) * u, -6 + r() * 12);
    });
    waves(8, () {
      final p = lowSea[6 + (r() * 34).floor()];
      return p + Offset(-(30 + r() * 70) * u, 10 + r() * 30);
    });
    // A lake
    final lake = Offset(w * 0.74, h * 0.43);
    final shore = [
      for (var k = 0; k < 24; k++)
        () {
          final a = k / 24 * math.pi * 2, swell = 1 + 0.18 * math.sin(a * 3 + 1);
          return lake + Offset(36 * u * swell * math.cos(a), 17 * u * swell * math.sin(a));
        }(),
    ];
    canvas.drawPath(Path()..addPolygon(shore, true), Paint()..color = f.mapWash);
    canvas.drawPath(Path()..addPolygon(shore, true), stroke(0.6, 1.1));
    // Mountains, back to front, each shaded on its right side
    final fill = Paint()..color = f.mapFill.withValues(alpha: 0.9);
    void hill(double x, double y, double s) {
      final path = Path()
        ..moveTo(x - s, y)
        ..quadraticBezierTo(x - s * 0.55, y - s * 1.05, x, y - s * 1.15)
        ..quadraticBezierTo(x + s * 0.55, y - s, x + s, y);
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke(0.62, 1));
      final hatch = Path();
      for (var k = 1; k <= 3; k++) {
        final t = k / 4, sx = x + s * 0.75 * t, sy = y - s * 1.1 * (1 - t) + 1;
        hatch
          ..moveTo(sx, sy)
          ..lineTo(sx - 2.5 * u, sy + 4 * u);
      }
      canvas.drawPath(hatch, stroke(0.45, 0.8));
    }

    void range(int n, Offset from, Offset to, double jitter, double s0, double s1) {
      final hills = [
        for (var k = 0; k < n; k++)
          (Offset.lerp(from, to, k / (n - 1))! + Offset((r() - 0.5) * jitter, (r() - 0.5) * jitter), (s0 + r() * (s1 - s0)) * u),
      ]..sort((a, b) => a.$1.dy.compareTo(b.$1.dy));
      for (final (at, s) in hills) {
        hill(at.dx, at.dy, s);
      }
    }

    range(16, Offset(w * 0.05, h * 0.19), Offset(w * 0.52, h * 0.12), 26 * u, 9, 19);
    range(11, Offset(w * 0.6, h * 0.7), Offset(w * 0.95, h * 0.64), 22 * u, 8, 16);
    // Forests
    final leaf = Paint()..color = f.mapFill.withValues(alpha: 0.7);
    void forest(int n, Offset from, double sw, double sh) {
      for (var k = 0; k < n; k++) {
        final at = from + Offset(sw * r(), sh * r());
        final radius = (2.2 + r() * 1.4) * u;
        canvas.drawLine(at + Offset(0, radius), at + Offset(0, radius + 3 * u), stroke(0.5, 0.9));
        canvas.drawCircle(at, radius, leaf);
        canvas.drawCircle(at, radius, stroke(0.55, 0.9));
      }
    }

    forest(30, Offset(w * 0.4, h * 0.22), w * 0.22, h * 0.05);
    forest(24, Offset(w * 0.1, h * 0.44), w * 0.22, h * 0.05);
    Path smooth(List<Offset> points) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var k = 1; k < points.length - 1; k++) {
        final mid = (points[k] + points[k + 1]) / 2;
        path.quadraticBezierTo(points[k].dx, points[k].dy, mid.dx, mid.dy);
      }
      return path..lineTo(points.last.dx, points.last.dy);
    }

    // A river from the upper range to the sea
    final mouth = topSea[30];
    canvas.drawPath(
      smooth([Offset(w * 0.3, h * 0.13), Offset(w * 0.4, h * 0.17), Offset(w * 0.5, h * 0.1), Offset(w * 0.62, h * 0.14), mouth + Offset(-20 * u, 6), mouth]),
      stroke(0.5, 1.2),
    );
    // The road, dotted, down the whole map, with two towers on it
    final road = [
      Offset(w * 0.03, h * 0.27), Offset(w * 0.3, h * 0.31), Offset(w * 0.2, h * 0.52), Offset(w * 0.55, h * 0.55),
      Offset(w * 0.42, h * 0.8), Offset(w * 0.8, h * 0.93), Offset(w * 0.9, h + 20),
    ];
    final dot = Paint()..color = ink.withValues(alpha: 0.55);
    for (final metric in smooth(road).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7 * u) {
        final at = metric.getTangentForOffset(d)?.position;
        if (at != null) canvas.drawCircle(at, 0.65, dot);
      }
    }
    void tower(Offset at) {
      final x = at.dx, y = at.dy;
      canvas.drawRect(Rect.fromLTWH(x - 4 * u, y - 11 * u, 8 * u, 11 * u), Paint()..color = f.mapFill.withValues(alpha: 0.9));
      canvas.drawPath(
        line([
          Offset(x - 4 * u, y), Offset(x - 4 * u, y - 13 * u), Offset(x - 2 * u, y - 13 * u), Offset(x - 2 * u, y - 11 * u),
          Offset(x + 2 * u, y - 11 * u), Offset(x + 2 * u, y - 13 * u), Offset(x + 4 * u, y - 13 * u), Offset(x + 4 * u, y),
        ]),
        stroke(0.65, 1),
      );
      canvas.drawPath(line([Offset(x, y - 11 * u), Offset(x, y - 18 * u), Offset(x + 5 * u, y - 16.5 * u), Offset(x, y - 15 * u)]), stroke(0.65, 1));
    }

    tower(road[2]);
    tower(road[4]);
    // The places' names
    void label(String text, Offset at, double size, double turn, {bool capitals = false}) {
      if (text.isEmpty) return;
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: capitals ? capsFont : quillFont,
            fontSize: size * u,
            letterSpacing: capitals ? size * u * 0.18 : 0,
            color: ink.withValues(alpha: 0.62),
            fontFeatures: const [FontFeature.disable('locl')],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(turn);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height * 0.8));
      canvas.restore();
    }

    if (names.length == 5) {
      label(names[0], Offset((topSea[8].dx + w) / 2 + 6 * u, w > 600 ? 72 : 90), 11.5, 0.05, capitals: true);
      label(names[1], Offset(w * 0.3, h * 0.1), 12.5, -0.12);
      label(names[2], Offset(w * 0.52, h * 0.3), 12, 0.04);
      label(names[3], lake + Offset(0, 34 * u), 11.5, 0);
      label(names[4], Offset(w * 0.2, h * 0.9), 12, -0.1);
    }
    // The edges darker, as an old sheet's
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [Colors.transparent, (f.dark ? const Color(0xFF080401) : const Color(0xFF6E4B1E)).withValues(alpha: f.dark ? 0.55 : 0.18)],
          stops: const [0.55, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.f != f || !listEquals(old.names, names);
}

/// A legend's frame: a double rule, the band between washed in the page's color, a star on each corner
class _FramePainter extends CustomPainter {
  final FantaziColors f;

  const _FramePainter(this.f);

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    // A little see-through, the map faintly under it, as the desktop app's legends
    canvas.drawRect(box, Paint()..color = f.paper2.withValues(alpha: 0.88));
    canvas.drawRect(
      box.deflate(3.25),
      Paint()
        ..color = f.wash
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    canvas.drawRect(
      box.deflate(0.75),
      Paint()
        ..color = f.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawRect(
      box.deflate(6.5),
      Paint()
        ..color = f.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );
    for (final corner in [box.topLeft, box.topRight, box.bottomLeft, box.bottomRight]) {
      paintCompassStar(canvas, corner + Offset(corner.dx == 0 ? 0.75 : -0.75, corner.dy == 0 ? 0.75 : -0.75), 7.4, f);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.f != f;
}

/// A small star of four points in ink with a red heart, the frames' corners
void paintCompassStar(Canvas canvas, Offset at, double r, FantaziColors f) {
  final k = r / 7.4;
  final star = Path()
    ..moveTo(at.dx, at.dy - 7.4 * k)
    ..lineTo(at.dx + 1.5 * k, at.dy - 1.5 * k)
    ..lineTo(at.dx + 7.4 * k, at.dy)
    ..lineTo(at.dx + 1.5 * k, at.dy + 1.5 * k)
    ..lineTo(at.dx, at.dy + 7.4 * k)
    ..lineTo(at.dx - 1.5 * k, at.dy + 1.5 * k)
    ..lineTo(at.dx - 7.4 * k, at.dy)
    ..lineTo(at.dx - 1.5 * k, at.dy - 1.5 * k)
    ..close();
  canvas.drawPath(star, Paint()..color = f.ink);
  canvas.drawCircle(at, 1.4 * k, Paint()..color = f.paper2);
}

/// A map legend round [child]: its frame painted once, behind it
class FantaziFrame extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const FantaziFrame({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _FramePainter(FantaziColors.of(context)!),
    isComplex: true,
    child: RepaintBoundary(child: Padding(padding: padding, child: child)),
  );
}

/// Small capitals of the book, for labels and titles; a song's or an artist's [name] keeps its own dotless i, where
/// the app's Turkish words take their dotted İ
TextStyle smallCaps({double size = 13, Color? color, FontWeight weight = FontWeight.w500, double spacing = 0.08, bool name = false}) =>
    TextStyle(
      fontFamily: capsFont,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: size * spacing,
      color: color,
      fontFeatures: name ? const [FontFeature.disable('locl')] : null,
    );

/// The map's handwriting
TextStyle quill({double size = 13, Color? color}) => TextStyle(fontFamily: quillFont, fontSize: size, color: color);

/// A card: a map legend, its title in small capitals between two rules ending in red dots
class FantaziSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const FantaziSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final f = FantaziColors.of(context)!;
    Widget rule(bool left) => Expanded(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 84),
        height: 6,
        child: CustomPaint(painter: _RulePainter(f, left)),
      ),
    );
    return FantaziFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              rule(true),
              const SizedBox(width: 10),
              Flexible(
                flex: 4,
                child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: smallCaps(size: 15.5, color: f.ink, weight: FontWeight.w700, spacing: 0.05)),
              ),
              const SizedBox(width: 10),
              rule(false),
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

class _RulePainter extends CustomPainter {
  final FantaziColors f;
  final bool left;

  _RulePainter(this.f, this.left);

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final line = Rect.fromLTWH(0, y - 0.5, size.width, 1);
    canvas.drawRect(
      line,
      Paint()
        ..shader = LinearGradient(colors: left ? [f.border.withValues(alpha: 0), f.border] : [f.border, f.border.withValues(alpha: 0)])
            .createShader(line),
    );
    canvas.drawCircle(Offset(left ? size.width - 3 : 3, y), 2.5, Paint()..color = f.rubric);
  }

  @override
  bool shouldRepaint(_RulePainter old) => old.f != f || old.left != left;
}

/// The period's bar on the map in a legend of its own, so its words read on the night's dark ground too
class FantaziBanner extends StatelessWidget {
  final Widget child;

  const FantaziBanner({super.key, required this.child});

  @override
  Widget build(BuildContext context) => FantaziFrame(padding: const EdgeInsets.fromLTRB(8, 6, 8, 6), child: child);
}

/// A share as a pennant on a staff: swallow tailed, in [colors], growing to its share
class PennantBar extends StatelessWidget {
  final double share;
  final (Color, Color) colors;

  const PennantBar({super.key, required this.share, required this.colors});

  @override
  Widget build(BuildContext context) {
    final f = FantaziColors.of(context)!;
    return SizedBox(
      height: 14,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _PennantPainter(share, colors, f)),
      ),
    );
  }
}

class _PennantPainter extends CustomPainter {
  final double share;
  final (Color, Color) colors;
  final FantaziColors f;

  _PennantPainter(this.share, this.colors, this.f);

  @override
  void paint(Canvas canvas, Size size) {
    const top = 3.0;
    const bottom = 13.0;
    final end = 3 + (size.width - 3) * share.clamp(0.0, 1.0);
    if (end > 4) {
      final cut = math.min(7.0, (end - 3) / 2);
      final flag = Path()
        ..moveTo(3, top)
        ..lineTo(end, top)
        ..lineTo(end - cut, (top + bottom) / 2)
        ..lineTo(end, bottom)
        ..lineTo(3, bottom)
        ..close();
      final box = Rect.fromLTRB(3, top, end, bottom);
      canvas.drawPath(flag, Paint()..shader = LinearGradient(colors: [colors.$1, colors.$2]).createShader(box));
      canvas.drawPath(
        flag,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x38FFFFFF), Color(0x00FFFFFF), Color(0x24000000)],
            stops: [0, 0.45, 1],
          ).createShader(box),
      );
    }
    canvas.drawRect(const Rect.fromLTWH(0, 0, 1.5, 16), Paint()..color = f.ink);
    canvas.drawCircle(const Offset(0.75, 0), 2.5, Paint()..color = f.giltB);
  }

  @override
  bool shouldRepaint(_PennantPainter old) => old.share != share || old.colors != colors || old.f != f;
}

const _roman = [(1000, 'M'), (900, 'CM'), (500, 'D'), (400, 'CD'), (100, 'C'), (90, 'XC'), (50, 'L'), (40, 'XL'), (10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I')];

/// A number in Roman numerals (12 → XII)
String roman(int n) {
  final out = StringBuffer();
  for (final (value, letters) in _roman) {
    while (n >= value) {
      out.write(letters);
      n -= value;
    }
  }
  return out.toString();
}

/// The ranks shown in Roman numerals, longer ones in digits as they grow too wide
const romanRanks = 39;

const _runes = {
  'a': 'ᚨ', 'b': 'ᛒ', 'c': 'ᚲ', 'ç': 'ᚲ', 'd': 'ᛞ', 'e': 'ᛖ', 'f': 'ᚠ', 'g': 'ᚷ', 'ğ': 'ᚷ', 'h': 'ᚺ', 'ı': 'ᛁ', 'i': 'ᛁ',
  'j': 'ᛃ', 'k': 'ᚲ', 'l': 'ᛚ', 'm': 'ᛗ', 'n': 'ᚾ', 'o': 'ᛟ', 'ö': 'ᛟ', 'p': 'ᛈ', 'q': 'ᚲ', 'r': 'ᚱ', 's': 'ᛊ', 'ş': 'ᛊ',
  't': 'ᛏ', 'u': 'ᚢ', 'ü': 'ᚢ', 'v': 'ᚹ', 'w': 'ᚹ', 'x': 'ᚲᛊ', 'y': 'ᛃ', 'z': 'ᛉ',
};

/// A name in the historical runes, letter by letter, words parted by the runic dot; decoration only
String toRunes(String text) => text
    .toLowerCase()
    .replaceAll('th', 'ᚦ')
    .replaceAll('ng', 'ᛜ')
    .split('')
    .map((letter) => _runes[letter] ?? (letter.trim().isEmpty ? '᛫' : 'ᚦᛜ'.contains(letter) ? letter : ''))
    .join()
    .replaceAll(RegExp('᛫+'), '᛫')
    .replaceAll(RegExp(r'^᛫|᛫$'), '');

/// The number one song in a gilt frame, sealed with the page's wax
class GiltFrame extends StatelessWidget {
  final Widget image;

  const GiltFrame({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final f = FantaziColors.of(context)!;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [f.giltA, f.giltB, f.giltA, f.giltB],
              stops: const [0, 0.4, 0.68, 1],
            ),
            border: Border.all(color: f.ink),
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(border: Border.all(color: f.ink)),
            child: SizedBox.square(dimension: 80, child: FittedBox(child: image)),
          ),
        ),
        Positioned(right: -15, bottom: -14, child: CustomPaint(size: const Size.square(40), painter: SealPainter(f))),
      ],
    );
  }
}

/// A blob of wax, its edge a little uneven, pressed with "I"
class SealPainter extends CustomPainter {
  final FantaziColors f;

  SealPainter(this.f);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40);
    final random = math.Random(41);
    final points = [
      for (var k = 0; k < 18; k++)
        () {
          final a = k / 18 * math.pi * 2, r = 17 + (random.nextDouble() - 0.5) * 3.2 + (k == 5 ? 2.6 : 0);
          return Offset(20 + r * math.cos(a), 20 + r * math.sin(a));
        }(),
    ];
    final start = (points.last + points.first) / 2;
    final wax = Path()..moveTo(start.dx, start.dy);
    for (var k = 0; k < 18; k++) {
      final mid = (points[k] + points[(k + 1) % 18]) / 2;
      wax.quadraticBezierTo(points[k].dx, points[k].dy, mid.dx, mid.dy);
    }
    canvas.drawPath(wax..close(), Paint()..color = f.seal);
    canvas.save();
    canvas.translate(15, 13);
    canvas.rotate(-30 * math.pi / 180);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 14, height: 9), Paint()..color = f.seal2.withValues(alpha: 0.55));
    canvas.restore();
    canvas.drawCircle(
      const Offset(20, 20),
      11.5,
      Paint()
        ..color = Color.lerp(f.seal, Colors.black, 0.4)!.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final mark = TextPainter(
      text: TextSpan(text: 'I', style: smallCaps(size: 15, weight: FontWeight.w700, color: Color.lerp(f.seal2, Colors.white, 0.7), spacing: 0)),
      textDirection: TextDirection.ltr,
    )..layout();
    mark.paint(canvas, Offset(20 - mark.width / 2, 20.5 - mark.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(SealPainter old) => old.f != f;
}

/// The number one artist in a medallion, their name in runes round it
class Medallion extends StatelessWidget {
  final Widget image;
  final String name;

  const Medallion({super.key, required this.image, required this.name});

  @override
  Widget build(BuildContext context) {
    final f = FantaziColors.of(context)!;
    return SizedBox.square(
      dimension: 112,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _MedalPainter(f, name)))),
          SizedBox.square(dimension: 74, child: FittedBox(child: image)),
        ],
      ),
    );
  }
}

class _MedalPainter extends CustomPainter {
  /// The runes laid out for each name and color, so a repaint does not lay out forty glyphs again
  static final _laid = <String, List<TextPainter>>{};

  final FantaziColors f;
  final String name;

  _MedalPainter(this.f, this.name);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120);
    const c = Offset(60, 60);
    canvas.drawCircle(
      c,
      49,
      Paint()
        ..color = f.washSolid
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15,
    );
    for (final (r, width) in const [(57.0, 1.4), (41.0, 0.8)]) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = f.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }
    // The runes along the band, each turned to face out, from the left round over the top
    final word = '${toRunes(name)}᛭';
    final glyphs = _laid['$name ${f.ink.toARGB32()}'] ?? <TextPainter>[];
    final laid = glyphs.isNotEmpty;
    var length = glyphs.fold(0.0, (sum, g) => sum + g.width);
    const circle = 2 * math.pi * 49;
    var full = laid;
    while (!full) {
      for (final rune in word.characters) {
        final glyph = TextPainter(
          text: TextSpan(text: rune, style: TextStyle(fontFamily: runeFont, fontSize: 9.5, color: f.ink)),
          textDirection: TextDirection.ltr,
        )..layout();
        if (glyph.width <= 0 || length + glyph.width > circle - 3) {
          full = true;
          break;
        }
        glyphs.add(glyph);
        length += glyph.width;
      }
    }
    _laid['$name ${f.ink.toARGB32()}'] = glyphs;
    final gap = glyphs.isEmpty ? 0 : (circle - length) / glyphs.length;
    var along = 0.0;
    for (final glyph in glyphs) {
      final a = math.pi + (along + glyph.width / 2) / 49;
      canvas.save();
      canvas.translate(c.dx + 49 * math.cos(a), c.dy + 49 * math.sin(a));
      canvas.rotate(a + math.pi / 2);
      glyph.paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2));
      canvas.restore();
      along += glyph.width + gap;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.f != f || old.name != name;
}

/// The days as a mountain range: each as high as its plays, the highest flagged with [peakLabel], days without plays
/// a tuft of grass, the empty days at the end a dotted road, [previous] a faint dashed ridge behind and [labels] (null
/// where a day has none) under the ground
class MountainRange extends StatelessWidget {
  final List<int> values;
  final List<int>? previous;
  final List<String?> labels;
  final String Function(int index, int value) peakLabel;

  const MountainRange({super.key, required this.values, required this.labels, required this.peakLabel, this.previous});

  @override
  Widget build(BuildContext context) {
    final f = FantaziColors.of(context)!;
    final most = values.isEmpty ? 0 : values.reduce(math.max);
    final peak = values.indexOf(most);
    return SizedBox(
      height: 168,
      width: double.infinity,
      child: RepaintBoundary(
        child: Builder(
          builder: (context) {
            final flag = peak < 0 || most == 0 ? '' : peakLabel(peak, most);
            return CustomPaint(
              painter: PaintedOnce(
                _RangePainter(values, previous, labels, flag, f),
                key: (f, flag, values.join(','), previous?.join(','), labels.join('|')),
                ratio: MediaQuery.devicePixelRatioOf(context),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RangePainter extends CustomPainter {
  final List<int> values;
  final List<int>? previous;
  final List<String?> labels;
  final String flag;
  final FantaziColors f;

  _RangePainter(this.values, this.previous, this.labels, this.flag, this.f);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    // The first and last mountains' feet stay inside the card
    canvas.clipRect(Offset.zero & size);
    const base = 134.0;
    const top = 40.0;
    final w = size.width;
    final cw = w / values.length;
    final most = math.max(1, [...values, ...?previous].reduce(math.max));
    final peak = values.indexOf(values.reduce(math.max));
    var last = values.length - 1;
    while (last >= 0 && values[last] == 0) {
      last--;
    }
    final random = math.Random(7);
    final ink = Paint()
      ..color = f.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    (Path, double, double, double, double) ridge(int value, double cx, double jitter) {
      final h = (base - top) * value / most, bw = cw * (1.15 + 1.05 * value / most), px = cx + jitter, py = base - h;
      final path = Path()
        ..moveTo(cx - bw, base)
        ..quadraticBezierTo(cx - bw * 0.62, base - h * 0.86, px, py)
        ..quadraticBezierTo(cx + bw * 0.6, base - h * 0.8, cx + bw, base);
      return (path, h, bw, px, py);
    }

    // The previous period's range, faint and dashed by dots along it
    if (previous case final before?) {
      final dot = Paint()..color = f.ink.withValues(alpha: 0.4);
      for (final (index, value) in before.indexed) {
        if (value == 0 || index >= values.length) continue;
        for (final metric in ridge(value, (index + 0.5) * cw, 0).$1.computeMetrics()) {
          for (var d = 0.0; d < metric.length; d += 5) {
            final at = metric.getTangentForOffset(d)?.position;
            if (at != null) canvas.drawCircle(at, 0.5, dot);
          }
        }
      }
    }
    canvas.drawLine(const Offset(0, base), Offset(w, base), ink);
    final road = Paint()..color = f.ink.withValues(alpha: 0.55);
    final hatch = Paint()
      ..color = f.ink.withValues(alpha: 0.75)
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;
    Offset? flagAt;
    for (final (index, value) in values.indexed) {
      final cx = (index + 0.5) * cw;
      final jitter = (random.nextDouble() - 0.5) * cw * 0.4;
      if (index > last) {
        canvas.drawCircle(Offset(cx, base - 3), 0.95, road);
        continue;
      }
      if (value == 0) {
        final tuft = Paint()
          ..color = f.ink.withValues(alpha: 0.7)
          ..strokeWidth = 0.8
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(cx - 2.6, base), Offset(cx - 3.4, base - 3.6), tuft);
        canvas.drawLine(Offset(cx, base), Offset(cx, base - 4.6), tuft);
        canvas.drawLine(Offset(cx + 2.6, base), Offset(cx + 3.4, base - 3.6), tuft);
        continue;
      }
      final (path, h, bw, px, py) = ridge(value, cx, jitter);
      final closed = Path.from(path)..close();
      canvas.drawPath(closed, Paint()..color = index == peak ? f.washDeep : f.washSolid);
      canvas.drawPath(path, ink);
      final strokes = math.max(1, (h / 9).round());
      for (var k = 1; k <= strokes; k++) {
        final t = k / (strokes + 1);
        final sx = px + (cx + bw - px) * (1 - math.pow(1 - t, 1.6)) * 0.82, sy = py + (base - py) * t * 0.92;
        canvas.drawLine(Offset(sx, sy), Offset(sx - 3 - 3 * t, sy + math.min(8, base - sy - 1)), hatch);
      }
      if (index == peak) flagAt = Offset(px, py);
    }
    if (flagAt case final at? when flag.isNotEmpty) {
      final top = at - const Offset(0, 15);
      canvas.drawLine(at, top, ink);
      final pennant = Path()
        ..moveTo(top.dx, top.dy)
        ..relativeLineTo(10, 2.6)
        ..relativeLineTo(-3, 2.2)
        ..relativeLineTo(3, 2.4)
        ..relativeLineTo(-10, 0.4)
        ..close();
      canvas.drawPath(pennant, Paint()..color = f.rubric);
      final note = TextPainter(
        text: TextSpan(text: flag, style: quill(size: 12.5, color: f.rubric)),
        textDirection: TextDirection.ltr,
      )..layout();
      final right = at.dx < w * 0.62;
      note.paint(canvas, Offset(right ? at.dx + 15 : at.dx - 6 - note.width, top.dy - 5));
    }
    for (final (index, label) in labels.indexed) {
      if (label == null) continue;
      final day = TextPainter(
        text: TextSpan(text: label, style: quill(size: 12, color: f.ink2)),
        textDirection: TextDirection.ltr,
      )..layout();
      day.paint(canvas, Offset((index + 0.5) * cw - day.width / 2, base + 8));
    }
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      old.f != f || old.flag != flag || !listEquals(old.values, values) || !listEquals(old.previous, previous) || !listEquals(old.labels, labels);
}

/// The hours as a compass rose: a fixed star of four and eight points under 24 points as long as their hours' plays,
/// each half ink and half paper, the shown hour in red, midnight at north
class CompassPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final FantaziColors f;

  CompassPainter({required this.hours, required this.shown, required this.f});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    // A little inside the box, so the hours' marks sit outside the rim
    canvas.translate(130, 130);
    canvas.scale(0.86);
    const c = Offset.zero;
    Offset at(double r, double a) => Offset(r * math.sin(a), -r * math.cos(a));
    Paint line(double width, {double alpha = 1}) => Paint()
      ..color = f.ink.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(c, 118, line(1.5));
    canvas.drawCircle(c, 112, line(0.75));
    for (var k = 0; k < 72; k++) {
      final a = k * math.pi / 36;
      canvas.drawLine(at(k % 3 == 0 ? 112 : 114.5, a), at(118, a), line(0.7, alpha: 0.7));
    }
    final dark = Paint()..color = Color.lerp(f.paper2, f.ink, 0.22)!;
    final light = Paint()..color = f.paper2;
    void star(int n, double length, double half, double alpha) {
      for (var k = 0; k < n; k++) {
        final a = k * 2 * math.pi / n;
        final tip = at(length, a), left = at(half, a - math.pi / n), right = at(half, a + math.pi / n);
        final one = Path()..addPolygon([c, left, tip], true);
        final two = Path()..addPolygon([c, tip, right], true);
        canvas.drawPath(one, Paint()..color = dark.color.withValues(alpha: alpha));
        canvas.drawPath(two, Paint()..color = light.color.withValues(alpha: alpha));
        canvas.drawPath(one, line(0.6, alpha: alpha));
        canvas.drawPath(two, line(0.6, alpha: alpha));
      }
    }

    star(8, 74, 13, 0.7);
    star(4, 108, 19, 1);
    final ring = Rect.fromCircle(center: c, radius: 26);
    for (var a = 0.0; a < 2 * math.pi; a += 4 / 26) {
      canvas.drawArc(ring, a, 1.5 / 26, false, line(0.7));
    }
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    for (final (hour, value) in hours.indexed) {
      final a = (hour + 0.5) * step;
      final length = value == 0 ? 22.0 : 30 + 76 * value / most;
      final dir = Offset(math.sin(a), -math.cos(a)), side = Offset(math.cos(a), math.sin(a));
      final b = dir * 12;
      final left = b - side * 5.6, right = b + side * 5.6, tip = at(length, a);
      final red = hour == shown;
      final half = Path()..addPolygon([c, tip, right], true);
      canvas.drawPath(half, Paint()..color = red ? Color.lerp(f.paper2, f.rubric, 0.35)! : f.paper2);
      canvas.drawPath(half, Paint()
        ..color = red ? f.rubric : f.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..strokeJoin = StrokeJoin.round);
      canvas.drawPath(Path()..addPolygon([c, left, tip], true), Paint()..color = red ? f.rubric : f.ink);
    }
    canvas.drawCircle(c, 9, Paint()..color = f.paper2);
    canvas.drawCircle(c, 9, line(1.1));
    canvas.drawCircle(c, 2.4, Paint()..color = f.rubric);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CompassPainter old) => old.shown != shown || old.hours != hours || old.f != f;
}
