/// The Manga layout (canvas "dört tema", Manga), as the desktop app's layouts/manga.css and manga.tsx: a manga page
/// in black and white, the page's color its only color as on a color page. Panels in thick ink, two tiles cut on the
/// slant, screen tone dots, labels in caption boxes, the number ones drawn at with focus lines and real sound effects
/// (ドン! for the song, ゴゴゴゴ for the artist), the days toned columns under a burst balloon and the hours speed
/// lines round a shout balloon. At night the page is printed inverted, as a manga's night scenes.
///
/// The ground, the focus lines and the columns are turned into images once (PaintedOnce), and the screen tone is one
/// small tile of a dot repeated, so nothing draws hundreds of dots on every frame.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/mood.dart';
import '../theme/palette.dart';
import 'painted_once.dart';

const inkFont = 'DelaGothicOne';
const roundFont = 'MPLUSRounded1c';

/// The layout's colors, given to the pages it dresses as a theme extension
class MangaColors extends ThemeExtension<MangaColors> {
  final bool dark;
  final Color paper;
  final Color ink;
  final Color muted;
  final Color grid;

  /// The page's color, the only color on the page
  final Color spot;

  const MangaColors({required this.dark, required this.paper, required this.ink, required this.muted, required this.grid, required this.spot});

  Color get tone => ink.withValues(alpha: dark ? 0.5 : 0.55);

  static final _made = <String, MangaColors>{};

  factory MangaColors.from(Mood? mood, Brightness brightness) {
    final h = ((mood?.hue ?? 20) / 10).round() * 10.0;
    final c = (((mood?.chroma ?? 0.08) * 1.3 + 0.1) * 50).round() / 50;
    return _made.putIfAbsent('$h $c ${brightness.name}', () {
      final dark = brightness == Brightness.dark;
      return MangaColors(
        dark: dark,
        paper: dark ? const Color(0xFF101010) : const Color(0xFFFBFAF6),
        ink: dark ? const Color(0xFFF4F2EC) : const Color(0xFF111111),
        muted: dark ? const Color(0xFFB5B2AA) : const Color(0xFF555555),
        grid: dark ? const Color(0x38F4F2EC) : const Color(0x33111111),
        spot: oklchColor(dark ? 0.72 : 0.6, c, h),
      );
    });
  }

  static MangaColors? of(BuildContext context) => Theme.of(context).extension<MangaColors>();

  @override
  MangaColors copyWith() => this;

  @override
  MangaColors lerp(MangaColors? other, double t) => t < 0.5 || other == null ? this : other;
}

ThemeData mangaTheme(ThemeData base, MangaColors m) {
  final palette = base.extension<Palette>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: roundFont, bodyColor: m.ink, displayColor: m.ink),
    colorScheme: base.colorScheme.copyWith(onSurface: m.ink, surfaceContainer: m.paper),
    cardTheme: base.cardTheme.copyWith(
      color: m.paper,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: m.ink, width: 3)),
    ),
    extensions: [
      Palette(
        muted: m.muted,
        border: m.grid,
        chart: m.spot,
        added: m.ink,
        removed: m.ink,
        unplayable: palette.unplayable,
        playable: palette.playable,
        initial: m.muted,
      ),
      m,
    ],
  );
}

/// A random number source with the same numbers every time, as the desktop app's seeded()
double Function() _seeded(int seed) => () {
  seed = (seed * 16807) % 2147483647;
  return seed / 2147483647;
};

/// Screen tone: one dot of [color] in a [step] square, as an image repeated over whatever it fills
Paint tone(Color color, {double step = 4, double radius = 1.2, required double ratio}) {
  final key = (color, step, radius, ratio);
  final image = _tones[key] ??= () {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..scale(ratio)
      ..drawCircle(Offset(step / 2, step / 2), radius, Paint()..color = color);
    final picture = recorder.endRecording();
    final made = picture.toImageSync((step * ratio).round(), (step * ratio).round());
    picture.dispose();
    return made;
  }();
  return Paint()
    ..shader = ImageShader(image, TileMode.repeated, TileMode.repeated, Matrix4.diagonal3Values(1 / ratio, 1 / ratio, 1).storage);
}

final _tones = <Object, ui.Image>{};

/// The page in the layout: paper, focus lines and a band of tone at its top, as one image
class MangaPage extends StatelessWidget {
  final MangaColors colors;
  final Widget child;

  const MangaPage({super.key, required this.colors, required this.child});

  static final _themes = Expando<(ThemeData, ThemeData)>();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final made = _themes[colors];
    final theme = made != null && identical(made.$1, base) ? made.$2 : mangaTheme(base, colors);
    _themes[colors] = (base, theme);
    return CustomPaint(
      painter: PaintedOnce(_LinesPainter(colors), key: colors, ratio: MediaQuery.devicePixelRatioOf(context)),
      child: Theme(
        data: theme,
        child: DefaultTextStyle.merge(style: TextStyle(fontFamily: roundFont, fontWeight: FontWeight.w500, color: colors.ink), child: child),
      ),
    );
  }
}

class _LinesPainter extends CustomPainter {
  final MangaColors m;

  _LinesPainter(this.m);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas.drawRect(Offset.zero & size, Paint()..color = m.paper);
    const h = 300.0;
    final band = Rect.fromLTWH(0, 0, w, h);
    canvas.saveLayer(band, Paint());
    final r = _seeded(31);
    final center = Offset(w * 0.92, -20);
    final line = Paint()..strokeCap = StrokeCap.butt;
    for (var k = 0; k < 150; k++) {
      final a = math.pi * (0.5 + r() * 0.62), r0 = 70 + r() * 60, r1 = math.max(520.0, w);
      line
        ..color = m.ink.withValues(alpha: 0.1 + r() * 0.25)
        ..strokeWidth = 0.4 + r() * 1.6;
      canvas.drawLine(center + Offset(r0 * math.cos(a), r0 * math.sin(a)), center + Offset(r1 * math.cos(a), r1 * math.sin(a)), line);
    }
    final dot = Paint()..color = m.ink.withValues(alpha: 0.22);
    for (var y = 0.0; y < 90; y += 5) {
      for (var x = (y / 5).round().isOdd ? 2.5 : 0.0; x < w * 0.55; x += 5) {
        final radius = 1.3 * (1 - x / (w * 0.55));
        if (radius > 0.2) canvas.drawCircle(Offset(x, y), radius, dot);
      }
    }
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF000000), Color(0x99000000), Color(0x00000000)],
          stops: [0, 0.5, 1],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LinesPainter old) => old.m != m;
}

/// The heavy letters of titles, numbers and sound effects
TextStyle heavy({double size = 17, Color? color}) => TextStyle(fontFamily: inkFont, fontSize: size, color: color, height: 1.15);

/// A panel in thick ink; a tile's [slant] cuts its left (1) or right (2) side on the slant, and [toned] lays screen
/// tone fading in from its right
class MangaPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final int slant;
  final bool toned;

  const MangaPanel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.slant = 0, this.toned = false});

  @override
  Widget build(BuildContext context) {
    final m = MangaColors.of(context)!;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return CustomPaint(
      painter: toned ? PaintedOnce(_PanelPainter(m, slant, true, ratio), key: (m, slant, 'toned'), ratio: ratio) : _PanelPainter(m, slant, false, ratio),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _PanelPainter extends CustomPainter {
  final MangaColors m;
  final int slant;
  final bool toned;
  final double ratio;

  _PanelPainter(this.m, this.slant, this.toned, this.ratio);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final panel = Path()
      ..moveTo(0, 0)
      ..lineTo(slant == 2 ? w * 0.92 : w, 0)
      ..lineTo(w, h)
      ..lineTo(slant == 1 ? w * 0.09 : 0, h)
      ..close();
    canvas.drawPath(panel, Paint()..color = m.paper);
    if (toned) {
      canvas.save();
      canvas.clipPath(panel);
      final rect = Offset.zero & size;
      final dot = Paint()..color = m.tone;
      for (var y = 2.5; y < h; y += 5) {
        for (var x = 2.5; x < w; x += 5) {
          canvas.drawCircle(Offset(x, y), 1, dot);
        }
      }
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-1, -0.35),
            end: const Alignment(1, 0.35),
            colors: [m.paper, m.paper, m.paper.withValues(alpha: 0.3)],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
      canvas.restore();
    }
    canvas.drawPath(
      panel,
      Paint()
        ..color = m.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.miter,
    );
  }

  @override
  bool shouldRepaint(_PanelPainter old) => old.m != m || old.slant != slant || old.toned != toned || old.ratio != ratio;
}

/// A card: an ink panel, its title in heavy letters
class MangaSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const MangaSection({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final m = MangaColors.of(context)!;
    return MangaPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: heavy(size: 17, color: m.ink))),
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

/// A label in a caption box
class CaptionBox extends StatelessWidget {
  final String text;
  final bool inverted;

  const CaptionBox({super.key, required this.text, this.inverted = false});

  @override
  Widget build(BuildContext context) {
    final m = MangaColors.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: inverted ? m.ink : m.paper, border: Border.all(color: m.ink, width: 1.5)),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: roundFont, fontSize: 12, fontWeight: FontWeight.w700, color: inverted ? m.paper : m.ink)),
    );
  }
}

/// Focus lines round a point, the way a page points at its hero, painted once for their box
class FocusLines extends StatelessWidget {
  final int seed;
  final Offset center;
  final double inner;

  const FocusLines({super.key, required this.seed, required this.center, required this.inner});

  @override
  Widget build(BuildContext context) {
    final m = MangaColors.of(context)!;
    return CustomPaint(
      painter: PaintedOnce(_FocusPainter(m, seed, center, inner), key: (m, seed, center, inner), ratio: MediaQuery.devicePixelRatioOf(context)),
    );
  }
}

class _FocusPainter extends CustomPainter {
  final MangaColors m;
  final int seed;
  final Offset center;
  final double inner;

  _FocusPainter(this.m, this.seed, this.center, this.inner);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final r = _seeded(seed);
    final line = Paint();
    final far = size.longestSide + 40;
    for (var k = 0; k < 90; k++) {
      final a = r() * math.pi * 2, r0 = inner + r() * 26;
      line
        ..color = m.ink.withValues(alpha: 0.25 + r() * 0.55)
        ..strokeWidth = 0.4 + r() * 1.6;
      canvas.drawLine(center + Offset(r0 * math.cos(a), r0 * math.sin(a)), center + Offset(far * math.cos(a), far * math.sin(a)), line);
    }
  }

  @override
  bool shouldRepaint(_FocusPainter old) => old.m != m || old.seed != seed || old.center != center || old.inner != inner;
}

/// A number one's picture in a thick ink border with its sound effect: ドン! over the song, ゴゴゴゴ down the artist's
/// side
class MangaPicture extends StatelessWidget {
  final Widget image;
  final bool round;

  const MangaPicture({super.key, required this.image, required this.round});

  @override
  Widget build(BuildContext context) {
    final m = MangaColors.of(context)!;
    final picture = Container(
      width: 86,
      height: 86,
      decoration: BoxDecoration(color: m.paper, shape: round ? BoxShape.circle : BoxShape.rectangle, border: Border.all(color: m.ink, width: 3)),
      child: round
          ? ClipOval(child: SizedBox.expand(child: FittedBox(fit: BoxFit.cover, child: image)))
          : ClipRect(child: SizedBox.expand(child: FittedBox(fit: BoxFit.cover, child: image))),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        picture,
        if (round)
          Positioned(
            right: -18,
            top: 2,
            child: Column(
              children: [for (var k = 0; k < 4; k++) Text('ゴ', style: heavy(size: 16, color: m.ink).copyWith(height: 0.95))],
            ),
          )
        else
          Positioned(
            left: 0,
            right: 0,
            top: -24,
            child: Center(
              child: Transform.rotate(
                angle: -8 * math.pi / 180,
                child: Stack(
                  children: [
                    Text(
                      'ドン!',
                      style: heavy(size: 26).copyWith(
                        height: 1,
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 4
                          ..strokeJoin = StrokeJoin.round
                          ..color = m.ink,
                      ),
                    ),
                    Text('ドン!', style: heavy(size: 26, color: m.spot).copyWith(height: 1)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A list's rank in a black disc
class RankDisc extends StatelessWidget {
  final int rank;

  const RankDisc({super.key, required this.rank});

  @override
  Widget build(BuildContext context) {
    final m = MangaColors.of(context)!;
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: m.ink, shape: BoxShape.circle),
      child: Text('$rank', style: heavy(size: rank > 99 ? 8 : 11, color: m.paper).copyWith(height: 1)),
    );
  }
}

/// A share as an ink bordered strip of screen tone in [color] over a faint tint of it
class ToneBar extends StatelessWidget {
  final double share;
  final Color color;

  const ToneBar({super.key, required this.share, required this.color});

  @override
  Widget build(BuildContext context) {
    final m = MangaColors.of(context)!;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      height: 10,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: changeDuration,
        curve: changeCurve,
        builder: (context, share, _) => CustomPaint(painter: _ToneBarPainter(share, color, m, ratio)),
      ),
    );
  }
}

class _ToneBarPainter extends CustomPainter {
  final double share;
  final Color color;
  final MangaColors m;
  final double ratio;

  _ToneBarPainter(this.share, this.color, this.m, this.ratio);

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(box, Paint()..color = m.paper);
    final end = (size.width - 3) * share.clamp(0.0, 1.0);
    if (end > 0.5) {
      final fill = Rect.fromLTWH(1.5, 1.5, end, size.height - 3);
      canvas.drawRect(fill, Paint()..color = Color.lerp(m.paper, color, 0.18)!);
      canvas.drawRect(fill, tone(color, step: 4, radius: 1.3, ratio: ratio));
    }
    canvas.drawRect(
      box.deflate(0.75),
      Paint()
        ..color = m.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_ToneBarPainter old) => old.share != share || old.color != color || old.m != m || old.ratio != ratio;
}

/// The days as toned columns in ink, the busiest in the page's color under a burst balloon with [peakValue]; the days
/// to come dots on the ground, [labels] (null where a day has none) under it
class MangaColumns extends StatelessWidget {
  final List<int> values;
  final List<String?> labels;
  final String Function(int value) peakValue;

  const MangaColumns({super.key, required this.values, required this.labels, required this.peakValue});

  @override
  Widget build(BuildContext context) {
    final m = MangaColors.of(context)!;
    final most = values.isEmpty ? 0 : values.reduce(math.max);
    final shout = most == 0 ? '' : '${peakValue(most)}!';
    return SizedBox(
      height: 164,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: PaintedOnce(
            _ColumnsPainter(values, labels, shout, m),
            key: (m, shout, values.join(','), labels.join('|')),
            ratio: MediaQuery.devicePixelRatioOf(context),
          ),
        ),
      ),
    );
  }
}

class _ColumnsPainter extends CustomPainter {
  final List<int> values;
  final List<String?> labels;
  final String shout;
  final MangaColors m;

  _ColumnsPainter(this.values, this.labels, this.shout, this.m);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const base = 136.0;
    const top = 34.0;
    final w = size.width;
    final cw = w / values.length;
    final most = math.max(1, values.reduce(math.max));
    final peak = values.indexOf(values.reduce(math.max));
    var last = values.length - 1;
    while (last >= 0 && values[last] == 0) {
      last--;
    }
    final ink = Paint()
      ..color = m.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final dot = Paint()..color = m.ink;
    Offset? boom;
    for (final (index, value) in values.indexed) {
      final x0 = index * cw + 1.5, cwid = cw - 3;
      if (index > last) {
        canvas.drawCircle(Offset(x0 + cwid / 2, base - 2), 0.9, dot);
        continue;
      }
      final h = value > 0 ? math.max(3.0, (base - top) * value / most) : 2.0;
      final column = Rect.fromLTWH(x0, base - h, cwid, h);
      canvas.drawRect(column, Paint()..color = index == peak && value > 0 ? m.spot : m.paper);
      if (index != peak || value == 0) {
        for (var y = column.bottom - 2; y > column.top; y -= 4) {
          for (var x = column.left + 2; x < column.right; x += 4) {
            canvas.drawCircle(Offset(x, y), 1.1, dot);
          }
        }
      }
      canvas.drawRect(column, ink);
      if (index == peak && value > 0) boom = Offset((x0 + cwid / 2).clamp(30, w - 30), base - h - 18);
    }
    canvas.drawLine(
      const Offset(0, base),
      Offset(w, base),
      Paint()
        ..color = m.ink
        ..strokeWidth = 2,
    );
    if (boom != null && shout.isNotEmpty) {
      final balloon = Path();
      for (var k = 0; k < 16; k++) {
        final a = k / 16 * math.pi * 2, r = k.isOdd ? 11.0 : 20.0;
        final point = boom + Offset(r * 1.5 * math.cos(a), r * math.sin(a));
        k == 0 ? balloon.moveTo(point.dx, point.dy) : balloon.lineTo(point.dx, point.dy);
      }
      balloon.close();
      canvas.drawPath(balloon, Paint()..color = m.paper);
      canvas.drawPath(
        balloon,
        Paint()
          ..color = m.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final text = TextPainter(text: TextSpan(text: shout, style: heavy(size: 12, color: m.ink).copyWith(height: 1)), textDirection: TextDirection.ltr)
        ..layout();
      text.paint(canvas, boom - Offset(text.width / 2, text.height / 2));
    }
    for (final (index, label) in labels.indexed) {
      if (label == null) continue;
      final day = TextPainter(
        text: TextSpan(text: label, style: TextStyle(fontFamily: roundFont, fontSize: 11, fontWeight: FontWeight.w700, color: m.ink)),
        textDirection: TextDirection.ltr,
      )..layout();
      day.paint(canvas, Offset((index + 0.5) * cw - day.width / 2, base + 6));
    }
  }

  @override
  bool shouldRepaint(_ColumnsPainter old) =>
      old.m != m || old.shout != shout || !listEquals(old.values, values) || !listEquals(old.labels, labels);
}

/// The hours as speed lines out from the middle, thicker and longer the busier, the shown one in the page's color,
/// round a shout balloon that holds the hour
class SpeedPainter extends CustomPainter {
  final List<int> hours;
  final int shown;
  final MangaColors m;

  SpeedPainter({required this.hours, required this.shown, required this.m});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 260);
    const c = Offset(130, 130);
    final most = math.max(1, hours.fold(0, math.max));
    final step = 2 * math.pi / hours.length;
    Offset at(double r, double a) => c + Offset(r * math.sin(a), -r * math.cos(a));
    for (final (hour, value) in hours.indexed) {
      final a = (hour + 0.5) * step;
      canvas.drawLine(
        at(58, a),
        at(58 + (value > 0 ? 44 * value / most : 6), a),
        Paint()
          ..color = hour == shown ? m.spot : m.ink
          ..strokeCap = StrokeCap.round
          ..strokeWidth = value > 0 ? 2 + 7 * value / most : 1.2,
      );
    }
    // The balloon wide enough that the hour and its words stay inside its points
    final balloon = Path();
    for (var k = 0; k < 24; k++) {
      final a = k / 24 * math.pi * 2, r = k.isOdd ? 42.0 : 53.0;
      final point = c + Offset(r * math.cos(a), r * 0.82 * math.sin(a));
      k == 0 ? balloon.moveTo(point.dx, point.dy) : balloon.lineTo(point.dx, point.dy);
    }
    balloon.close();
    canvas.drawPath(balloon, Paint()..color = m.paper);
    canvas.drawPath(
      balloon,
      Paint()
        ..color = m.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(SpeedPainter old) => old.shown != shown || old.hours != hours || old.m != m;
}
