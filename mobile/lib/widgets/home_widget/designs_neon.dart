/// The home screen widgets of the Synthwave, Cyberpunk, Manga, Woodblock print, Tiles and marbling and Wizard school
/// layouts (WİDGET TEMA PLANI v2, part 2 and Wizard school of part 3)
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layouts/buyu.dart';
import '../../layouts/cini.dart';
import '../../layouts/manga.dart';
import '../../layouts/siber.dart';
import '../../layouts/synth.dart';
import '../../layouts/ukiyo.dart';
import 'kit.dart';
import 'spec.dart';

Brightness _brightness(bool dark) => dark ? Brightness.dark : Brightness.light;

/// Words of the chrome's own with an outline round them, as a sound effect is drawn
void _outlined(Canvas canvas, String text, TextStyle style, Offset at, Color outline, double width, {double angle = 0}) {
  words(canvas, text, style.copyWith(color: null, foreground: stroke(outline, width)..strokeJoin = StrokeJoin.round), at, angle: angle);
  words(canvas, text, style, at, angle: angle);
}

/// The Synthwave layout: an eighties sunset, the striped sun behind wire mountains and a neon grid running to the
/// horizon, the song on a glass panel with a neon top edge, its title glowing and the numbers in chrome. Today's
/// slices are neon columns with bright tips over the grid.
class SynthWidget extends WidgetDesign {
  SynthWidget(super.dark, super.language);

  late final s = SynthColors.from(null, _brightness(dark));

  static const _wide = WidgetFont('Audiowide');
  static const _petch = WidgetFont('ChakraPetch');
  static const _petchSemi = WidgetFont('ChakraPetch', 600);

  List<Color> get _chromeText => dark ? [Colors.white, s.sunA, s.neon] : [s.text, mix(s.text, s.neon, 0.4)];

  void _sunset(Canvas canvas, Size size, double horizon, Offset sun, double radius, double u) {
    final rect = Offset.zero & size;
    final sky = Rect.fromLTWH(0, 0, size.width, horizon);
    canvas.drawRect(sky, vertical(sky, dark ? [s.ground, s.glow, mix(s.glow, s.sunB, 0.35)] : [mix(s.ground, Colors.white, 0.4), s.glow, mix(s.glow, s.sunB, 0.3)]));
    if (dark) specks(canvas, Rect.fromLTWH(0, 0, size.width, horizon * 0.7), Colors.white, 70, 12, max: 0.8, alpha: 0.8);
    canvas.drawCircle(sun, radius * 1.3, soft(s.sunB.withValues(alpha: 0.45), radius * 0.35));
    canvas.save();
    canvas.clipRect(sky);
    paintStripedSun(canvas, Rect.fromCircle(center: sun, radius: radius), s.sunA, s.sunB, from: 0.42);
    canvas.restore();
    // Wire mountains along the horizon
    final random = seeded(7);
    final ridge = Path()..moveTo(0, horizon);
    final peaks = <Offset>[];
    for (var x = 0.0; x <= size.width; x += size.width / 9) {
      final p = Offset(x, horizon - (6 + random() * 22) * u);
      peaks.add(p);
      ridge.lineTo(p.dx, p.dy);
    }
    ridge
      ..lineTo(size.width, horizon)
      ..close();
    canvas.drawPath(ridge, fill(mix(s.ground, Colors.black, dark ? 0.35 : 0.1)));
    for (final p in peaks) {
      canvas.drawLine(p, Offset(p.dx + 6 * u, horizon), stroke(s.neon2.withValues(alpha: 0.35), 0.7));
    }
    canvas.drawPath(ridge, stroke(s.neon2.withValues(alpha: 0.85), 1));
    // The floor and its grid to the vanishing point
    final floor = Rect.fromLTRB(0, horizon, size.width, size.height);
    canvas.drawRect(floor, fill(mix(s.ground, Colors.black, dark ? 0.3 : 0.04)));
    canvas.save();
    canvas.clipRect(floor);
    final vanish = Offset(size.width * 0.6, horizon);
    for (var k = -14; k <= 14; k++) {
      final foot = Offset(vanish.dx + k * 34 * u, size.height + 20 * u);
      canvas.drawLine(vanish, foot, stroke(s.neon.withValues(alpha: 0.18), 3));
      canvas.drawLine(vanish, foot, stroke(s.neon.withValues(alpha: 0.7), 0.9));
    }
    for (var t = 0.08; t <= 1.05; t += 0.12) {
      final y = horizon + (size.height - horizon) * t * t;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), stroke(s.neon.withValues(alpha: 0.18), 3));
      canvas.drawLine(Offset(0, y), Offset(size.width, y), stroke(s.neon.withValues(alpha: 0.7), 0.9));
    }
    canvas.restore();
    canvas.drawLine(Offset(0, horizon), Offset(size.width, horizon), stroke(s.neon, 1.4));
    canvas.drawLine(Offset(0, horizon), Offset(size.width, horizon), stroke(s.neon.withValues(alpha: 0.3), 5));
    vignette(canvas, rect, Colors.black.withValues(alpha: dark ? 0.35 : 0.1), from: 0.6);
  }

  void _panel(Canvas canvas, Rect r, double u) {
    final box = RRect.fromRectAndRadius(r, Radius.circular(8 * u));
    canvas.drawRRect(box, fill(s.surface.withValues(alpha: 0.92)));
    canvas.drawRRect(box, stroke(s.border, 1));
    canvas.save();
    canvas.clipRRect(box);
    canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, 2.2 * u), fill(s.neon));
    canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, 8 * u), vertical(Rect.fromLTWH(r.left, r.top, r.width, 8 * u), [s.neon.withValues(alpha: 0.3), s.neon.withValues(alpha: 0)]));
    canvas.restore();
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final horizon = h * 0.6;
    final panel = Rect.fromLTRB(12 * u, 12 * u, w * 0.66, h - 12 * u);
    final side = math.min(58 * u, panel.height * 0.44);
    final cover = Rect.fromLTWH(panel.left + 11 * u, panel.top + 13 * u, side, side);
    final x0 = cover.right + 11 * u, x1 = panel.right - 10 * u;
    final statsTop = panel.bottom - 36 * u;
    final half = (panel.width - 30 * u) / 2;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _sunset(canvas, size, horizon, Offset(w * 0.83, horizon - h * 0.05), h * 0.3, u);
        _panel(canvas, panel, u);
        canvas.drawRect(cover.inflate(2 * u), soft(s.neon2.withValues(alpha: 0.7), 4 * u));
        canvas.drawRect(cover.inflate(1.5 * u), stroke(s.neon2, 1.2));
        canvas.drawRect(cover, vertical(cover, [s.sunB, s.glow]));
        paintStripedSun(canvas, Rect.fromCircle(center: cover.center, radius: cover.width * 0.28), s.sunA, s.sunB, from: 0.4);
        canvas.drawLine(Offset(panel.left + 11 * u, statsTop - 7 * u), Offset(panel.right - 11 * u, statsTop - 7 * u), stroke(s.grid, 1));
      },
      top: (canvas) => canvas.drawRect(cover, vertical(cover, [Colors.transparent, s.neon.withValues(alpha: 0.12)])),
      live: (canvas) {
        final at = Offset(panel.right - 12 * u, panel.top + 12 * u);
        canvas.drawCircle(at, 6 * u, soft(s.neon.withValues(alpha: 0.7), 3 * u));
        canvas.drawCircle(at, 2.4 * u, fill(Colors.white));
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(x0, cover.top + 1 * u, x1 - x0 - 10 * u, 10 * u), _petchSemi, 8.6 * u, s.neon, spacing: 1.4 * u, min: 6.5 * u),
        TextSpot('title', Rect.fromLTWH(x0, cover.top + 15 * u, x1 - x0, 15 * u), _wide, 13.5 * u, s.text,
            min: 10 * u, shadows: [Shadow(color: s.neon.withValues(alpha: 0.7), blurRadius: 6 * u)]),
        TextSpot('artist', Rect.fromLTWH(x0, cover.top + 35 * u, x1 - x0, 13 * u), _petch, 12 * u, s.muted, min: 9.5 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(panel.left + 11 * u + index * (half + 8 * u), statsTop, half, 9 * u), _petchSemi, 7.8 * u, s.muted, spacing: 1.2 * u),
          TextSpot(valueId, Rect.fromLTWH(panel.left + 11 * u + index * (half + 8 * u), statsTop + 12 * u, half, 16 * u), _wide, 14.5 * u, _chromeText.first,
              gradient: _chromeText, min: 10 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final horizon = h * 0.6;
    final panel = Rect.fromLTRB(10 * u, 10 * u, w - 10 * u, 66 * u);
    final bars = Rect.fromLTRB(18 * u, 78 * u, w - 18 * u, h - 14 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _sunset(canvas, size, horizon, Offset(w / 2, horizon - 6 * u), h * 0.26, u);
        _panel(canvas, panel, u);
      },
      bars: BarSpot(
        area: bars,
        gap: 7 * u,
        minHeight: 6 * u,
        capHeight: 4 * u,
        emptyHeight: 2 * u,
        full: (canvas, size, peak) {
          final r = Offset.zero & size;
          canvas.drawRect(r, vertical(r, peak ? [s.sunA, s.sunB.withValues(alpha: 0.7)] : [s.neon, s.neon2.withValues(alpha: 0.55)]));
          canvas.drawRect(Rect.fromLTWH(size.width / 2 - 0.8 * u, 0, 1.6 * u, size.height), fill(Colors.white.withValues(alpha: 0.6)));
        },
        cap: (canvas, size, peak) {
          canvas.drawRect(Rect.fromLTWH(0, size.height * 0.3, size.width, size.height * 0.7), soft((peak ? s.sunA : s.neon).withValues(alpha: 0.9), 2 * u));
          canvas.drawRect(Rect.fromLTWH(0, size.height - 2 * u, size.width, 2 * u), fill(Colors.white));
        },
        empty: (canvas, size) => canvas.drawRect(Offset.zero & size, fill(s.neon.withValues(alpha: 0.6))),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(panel.left + 10 * u, panel.top + 9 * u, panel.width - 20 * u, 9 * u), _petchSemi, 8.6 * u, s.neon, spacing: 1.4 * u),
        TextSpot('todayValue', Rect.fromLTWH(panel.left + 10 * u, panel.top + 21 * u, panel.width - 20 * u, 19 * u), _wide, 17.5 * u, _chromeText.first,
            gradient: _chromeText, min: 11 * u),
        TextSpot('todayPlays', Rect.fromLTWH(panel.left + 10 * u, panel.top + 41 * u, panel.width - 20 * u, 11 * u), _petch, 10.5 * u, s.muted),
      ],
    );
  }
}

/// The Cyberpunk layout: a rainy neon city, haze in pink and cyan over two rows of towers with lit windows, the
/// cover in a cut cornered neon frame mirrored on the wet street, the song on glass with scan lines, its title
/// glitching in cyan and magenta, the numbers on data chips. Today's slices are towers with antennas.
class SiberWidget extends WidgetDesign {
  SiberWidget(super.dark, super.language);

  late final c = SiberColors.from(null, _brightness(dark));

  static const _glitch = WidgetFont('Tektur', 700);
  static const _data = WidgetFont('Rajdhani', 500);
  static const _dataBold = WidgetFont('Rajdhani', 700);
  static const _alarm = Color(0xFFFF4D6D);

  Color get _value => dark ? c.acid : c.text;

  void _city(Canvas canvas, Size size, double street, double u, {bool near = true}) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, vertical(rect, [c.top, c.ground]));
    canvas.drawRect(rect, Paint()..shader = RadialGradient(center: const Alignment(-0.9, 0.9), radius: 1.0, colors: [c.neonA.withValues(alpha: 0.3), c.neonA.withValues(alpha: 0)]).createShader(rect));
    canvas.drawRect(rect, Paint()..shader = RadialGradient(center: const Alignment(1, 0.2), radius: 0.9, colors: [c.neonB.withValues(alpha: 0.22), c.neonB.withValues(alpha: 0)]).createShader(rect));
    final random = seeded(29);
    void row(double tallest, Color body, double lit, int seed) {
      final r = seeded(seed);
      for (var x = -4 * u; x < size.width;) {
        final width = (14 + r() * 26) * u;
        final top = street - tallest * (0.35 + r() * 0.65);
        final tower = Rect.fromLTRB(x, top, x + width, street);
        canvas.drawRect(tower, fill(body));
        for (var wy = top + 4 * u; wy < street - 3 * u; wy += 5 * u) {
          for (var wx = x + 3 * u; wx < x + width - 3 * u; wx += 5 * u) {
            final pick = r();
            if (pick < lit) {
              canvas.drawRect(Rect.fromLTWH(wx, wy, 2.4 * u, 2 * u),
                  fill((pick < lit * 0.4 ? c.neonB : pick < lit * 0.7 ? c.acid : c.neonA).withValues(alpha: 0.75)));
            }
          }
        }
        if (r() < 0.4) {
          canvas.drawLine(Offset(x + width / 2, top), Offset(x + width / 2, top - 8 * u), stroke(body, 1.2));
          canvas.drawCircle(Offset(x + width / 2, top - 8 * u), 1.3 * u, fill(_alarm));
        }
        x += width + r() * 4 * u;
      }
    }

    row(size.height * 0.62, mix(c.top, c.ground, 0.55), 0.18, 3);
    if (near) row(size.height * 0.42, mix(c.ground, Colors.black, dark ? 0.2 : 0.55), 0.3, 9);
    // The wet street and the signs mirrored in it
    final wet = Rect.fromLTRB(0, street, size.width, size.height);
    canvas.drawRect(wet, fill(mix(c.ground, Colors.black, dark ? 0.3 : 0.6)));
    for (var k = 0; k < 14; k++) {
      final x = random() * size.width;
      canvas.drawRect(Rect.fromLTWH(x, street, (1 + random() * 3) * u, wet.height), fill((k.isEven ? c.neonA : c.neonB).withValues(alpha: 0.22)));
    }
    // Rain
    for (var k = 0; k < size.width * size.height / 120; k++) {
      final at = Offset(random() * size.width, random() * size.height);
      canvas.drawLine(at, at + Offset(-2 * u, 9 * u), stroke(Colors.white.withValues(alpha: 0.1 + random() * 0.12), 0.6));
    }
  }

  Path _cut(Rect r, double cut) => Path()
    ..moveTo(r.left + cut, r.top)
    ..lineTo(r.right, r.top)
    ..lineTo(r.right, r.bottom - cut)
    ..lineTo(r.right - cut, r.bottom)
    ..lineTo(r.left, r.bottom)
    ..lineTo(r.left, r.top + cut)
    ..close();

  void _glass(Canvas canvas, Rect r, double u, {Color? edge}) {
    final path = _cut(r, 8 * u);
    canvas.drawPath(path, fill(c.glass2));
    canvas.save();
    canvas.clipPath(path);
    for (var y = r.top; y < r.bottom; y += 3 * u) {
      canvas.drawRect(Rect.fromLTWH(r.left, y, r.width, 1 * u), fill(c.text.withValues(alpha: 0.035)));
    }
    canvas.drawRect(Rect.fromLTWH(r.left, r.top, 2.5 * u, r.height), fill(edge ?? c.neonA));
    canvas.restore();
    canvas.drawPath(path, stroke(c.border, 1));
  }

  List<Shadow> _glitched(double u) => [Shadow(color: c.neonB.withValues(alpha: 0.85), offset: Offset(-1.3 * u, 0)), Shadow(color: c.neonA.withValues(alpha: 0.85), offset: Offset(1.3 * u, 0))];

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final street = h - 26 * u;
    final side = math.min(h - 64 * u, w * 0.3);
    final cover = Rect.fromLTWH(16 * u, street - side - 4 * u, side, side);
    final x0 = cover.right + 16 * u, x1 = w - 12 * u;
    final panel = Rect.fromLTRB(x0, 12 * u, x1, 12 * u + 70 * u);
    final chipTop = h - 12 * u - 32 * u;
    final half = (panel.width - 8 * u) / 2;
    final inner = panel.deflate(10 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _city(canvas, size, street, u);
        _glass(canvas, panel, u);
        words(canvas, '//SYS.27', letters(_dataBold, 7 * u, c.muted, spacing: 1 * u), Offset(panel.right - 8 * u, panel.top + 5 * u), align: TextAlign.right);
        for (var k = 0; k < 2; k++) {
          _glass(canvas, Rect.fromLTWH(x0 + k * (half + 8 * u), chipTop, half, 32 * u), u, edge: k == 0 ? c.neonB : c.neonA);
        }
        final frame = _cut(cover.inflate(4 * u), 9 * u);
        canvas.drawPath(frame, glowPathPaint(c.neonB.withValues(alpha: 0.6), 4 * u, 4 * u));
        canvas.drawPath(frame, fill(Colors.black.withValues(alpha: 0.65)));
        canvas.drawPath(frame, stroke(c.neonB, 1.5));
        canvas.drawRect(cover, vertical(cover, [c.top, c.ground]));
        words(canvas, '404', letters(_glitch, cover.height * 0.24, c.neonA.withValues(alpha: 0.8)), Offset(cover.center.dx, cover.center.dy - cover.height * 0.14), align: TextAlign.center);
      },
      top: (canvas) {
        canvas.save();
        canvas.clipRect(cover);
        for (var y = cover.top; y < cover.bottom; y += 3 * u) {
          canvas.drawRect(Rect.fromLTWH(cover.left, y, cover.width, 0.8 * u), fill(Colors.black.withValues(alpha: 0.12)));
        }
        canvas.restore();
      },
      live: (canvas) {
        final at = Offset(cover.right + 1 * u, cover.top - 1 * u);
        canvas.drawCircle(at, 6 * u, soft(c.neonA.withValues(alpha: 0.8), 3 * u));
        canvas.drawCircle(at, 2.5 * u, fill(Colors.white));
      },
      cover: CoverSpot(cover, reflection: math.min(22 * u, h - street - 2 * u + 4 * u), reflectionGap: 4 * u, reflectionAlpha: 0.35),
      texts: [
        TextSpot('caption', Rect.fromLTWH(inner.left + 2 * u, inner.top, inner.width - 44 * u, 10 * u), _glitch, 8.6 * u, c.neonA, spacing: 1.4 * u, min: 6.5 * u),
        TextSpot('title', Rect.fromLTWH(inner.left + 2 * u, inner.top + 13 * u, inner.width - 2 * u, 19 * u), _dataBold, 18 * u, c.text,
            min: 13 * u, shadows: _glitched(u)),
        TextSpot('artist', Rect.fromLTWH(inner.left + 2 * u, inner.top + 34 * u, inner.width - 2 * u, 14 * u), _data, 13 * u, c.muted, min: 10 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(x0 + index * (half + 8 * u) + 9 * u, chipTop + 4 * u, half - 14 * u, 9 * u), _dataBold, 8 * u, c.muted, spacing: 1.4 * u),
          TextSpot(valueId, Rect.fromLTWH(x0 + index * (half + 8 * u) + 9 * u, chipTop + 14 * u, half - 14 * u, 15 * u), _glitch, 13.5 * u, _value, min: 9.5 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final street = h - 14 * u;
    final panel = Rect.fromLTRB(10 * u, 10 * u, w - 10 * u, 68 * u);
    final bars = Rect.fromLTRB(14 * u, 78 * u, w - 14 * u, street);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _city(canvas, size, street, u, near: false);
        _glass(canvas, panel, u);
      },
      bars: BarSpot(
        area: bars,
        gap: 4 * u,
        minHeight: 8 * u,
        capHeight: 9 * u,
        emptyHeight: 3 * u,
        full: (canvas, size, peak) {
          final body = Offset.zero & size;
          canvas.drawRect(body, fill(mix(c.ground, c.top, 0.35)));
          canvas.drawRect(body, stroke((peak ? c.neonA : c.neonB).withValues(alpha: 0.7), 1));
          final r = seeded(peak ? 17 : 11);
          for (var y = size.height - 4 * u; y > 2 * u; y -= 4.5 * u) {
            for (var x = 2.5 * u; x < size.width - 3 * u; x += 4.2 * u) {
              if (r() < 0.62) canvas.drawRect(Rect.fromLTWH(x, y, 2.2 * u, 2 * u), fill((peak ? c.neonA : (r() < 0.5 ? c.neonB : c.acid)).withValues(alpha: 0.85)));
            }
          }
        },
        cap: (canvas, size, peak) {
          canvas.drawRect(Rect.fromLTWH(1 * u, size.height - 2 * u, size.width - 2 * u, 2 * u), fill(mix(c.ground, c.top, 0.5)));
          canvas.drawLine(Offset(size.width / 2, size.height - 2 * u), Offset(size.width / 2, 2 * u), stroke(mix(c.text, c.ground, 0.4), 1));
          canvas.drawCircle(Offset(size.width / 2, 2 * u), 1.6 * u, fill(peak ? c.acid : _alarm));
        },
        empty: (canvas, size) => canvas.drawRect(Offset.zero & size, fill(mix(c.ground, c.top, 0.4))),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(panel.left + 12 * u, panel.top + 8 * u, panel.width - 24 * u, 10 * u), _glitch, 8.6 * u, c.neonA, spacing: 1.4 * u),
        TextSpot('todayValue', Rect.fromLTWH(panel.left + 12 * u, panel.top + 20 * u, panel.width - 22 * u, 20 * u), _glitch, 18.5 * u, _value,
            min: 12 * u, shadows: _glitched(u)),
        TextSpot('todayPlays', Rect.fromLTWH(panel.left + 12 * u, panel.top + 42 * u, panel.width - 24 * u, 12 * u), _data, 11.5 * u, c.muted),
      ],
    );
  }
}

/// A wide soft stroke's paint, for a neon tube's glow
Paint glowPathPaint(Color color, double width, double blur) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

/// The Manga layout: a manga page in ink, the cover in a panel cut on the slant under focus lines and its sound
/// effect ドン!, the song in a speech balloon pointing at it with a narration box saying what plays, and the numbers in
/// two toned panels. At night the page prints inverted. Today's slices are toned columns under a burst balloon.
class MangaWidget extends WidgetDesign {
  MangaWidget(super.dark, super.language);

  late final m = MangaColors.from(null, _brightness(dark));

  static const _ink = WidgetFont('DelaGothicOne');
  static const _round = WidgetFont('MPLUSRounded1c', 500);
  static const _roundBold = WidgetFont('MPLUSRounded1c', 700);

  void _tone(Canvas canvas, Path area, double u, {double step = 4}) {
    canvas.save();
    canvas.clipPath(area);
    final b = area.getBounds();
    for (var y = b.top; y < b.bottom; y += step * u) {
      final shift = ((y - b.top) / (step * u)).round().isOdd ? step * u / 2 : 0;
      for (var x = b.left + shift; x < b.right; x += step * u) {
        canvas.drawCircle(Offset(x, y), 0.85 * u, fill(m.ink.withValues(alpha: 0.55)));
      }
    }
    canvas.restore();
  }

  void _focus(Canvas canvas, Path area, Offset center, double clear, double u, int seed) {
    canvas.save();
    canvas.clipPath(area);
    final random = seeded(seed);
    for (var k = 0; k < 90; k++) {
      final a = random() * math.pi * 2;
      final width = (0.006 + random() * 0.018);
      final inner = clear * (1 + random() * 0.35);
      final far = 400 * u;
      canvas.drawPath(
        Path()
          ..moveTo(center.dx + math.cos(a) * inner, center.dy + math.sin(a) * inner)
          ..lineTo(center.dx + math.cos(a - width) * far, center.dy + math.sin(a - width) * far)
          ..lineTo(center.dx + math.cos(a + width) * far, center.dy + math.sin(a + width) * far)
          ..close(),
        fill(m.ink.withValues(alpha: 0.85)),
      );
    }
    canvas.restore();
  }

  void _panel(Canvas canvas, Path panel, double u) {
    canvas.drawPath(panel, fill(m.paper));
  }

  void _border(Canvas canvas, Path panel, double u) => canvas.drawPath(panel, stroke(m.ink, 2.6 * u)..strokeJoin = StrokeJoin.miter);

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final g = 7 * u;
    final split = h * 0.74;
    final slant = 12 * u;
    final a = Path()..addPolygon([Offset(g, g), Offset(split + slant, g), Offset(split - slant, h - g), Offset(g, h - g)], true);
    final rightTop = h * 0.56;
    final b = Path()..addPolygon([Offset(split + slant + g, g), Offset(w - g, g), Offset(w - g, rightTop), Offset(split + slant * (1 - 2 * rightTop / h) + g, rightTop)], true);
    final mid = (split + w) / 2 + 8 * u;
    final bottomLeft = split - slant * (2 * (rightTop + g) / h - 1) + g;
    final c1 = Path()..addPolygon([Offset(bottomLeft, rightTop + g), Offset(mid + 6 * u, rightTop + g), Offset(mid - 6 * u, h - g), Offset(split - slant + g, h - g)], true);
    final c2 = Path()..addPolygon([Offset(mid + 6 * u + g, rightTop + g), Offset(w - g, rightTop + g), Offset(w - g, h - g), Offset(mid - 6 * u + g, h - g)], true);
    final side = math.min(split - 2 * g - 20 * u, h - 2 * g - 30 * u);
    final cover = Rect.fromLTWH(g + (split - g - side) / 2 - 2 * u, g + 11 * u, side, side);
    final bubble = Rect.fromLTRB(split + slant + g + 8 * u, g + 12 * u, w - g - 6 * u, rightTop - 6 * u);
    final caption = Rect.fromLTWH(split + slant + g - 2 * u, g - 3 * u, math.min(118 * u, w - split - slant - 2 * g), 15 * u);
    final c1Box = Rect.fromLTRB(bottomLeft + 8 * u, rightTop + g + 7 * u, mid - 10 * u, h - g - 7 * u);
    final c2Box = Rect.fromLTRB(mid + g + 6 * u, rightTop + g + 7 * u, w - g - 7 * u, h - g - 7 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        canvas.drawRect(Offset.zero & size, fill(m.paper));
        for (final panel in [a, b, c1, c2]) {
          _panel(canvas, panel, u);
        }
        _focus(canvas, a, cover.center, side * 0.72, u, 3);
        _tone(canvas, c1, u);
        _tone(canvas, c2, u, step: 3);
        for (final panel in [a, b, c1, c2]) {
          _border(canvas, panel, u);
        }
        // The cover's own frame, and before a song an ink splash
        canvas.drawRect(cover.inflate(3 * u), fill(m.paper));
        canvas.drawRect(cover.inflate(3 * u), stroke(m.ink, 1.8 * u));
        canvas.drawRect(cover, fill(m.paper));
        canvas.drawPath(starPath(cover.center, cover.width * 0.32, cover.width * 0.14, points: 9), fill(m.spot));
        canvas.drawPath(starPath(cover.center, cover.width * 0.32, cover.width * 0.14, points: 9), stroke(m.ink, 1.5 * u));
        // The speech balloon and its tail toward the cover
        final tail = Path()..addPolygon([Offset(bubble.left + 14 * u, bubble.bottom - 12 * u), Offset(split - 6 * u, cover.bottom - 10 * u), Offset(bubble.left + 28 * u, bubble.bottom - 4 * u)], true);
        canvas.drawPath(tail, fill(m.paper));
        canvas.drawPath(tail, stroke(m.ink, 1.8 * u));
        canvas.drawOval(bubble, fill(m.paper));
        canvas.drawOval(bubble, stroke(m.ink, 1.8 * u));
        canvas.drawPath(tail.shift(Offset.zero), fill(m.paper));
        canvas.drawRect(caption, fill(m.paper));
        canvas.drawRect(caption, stroke(m.ink, 1.5 * u));
        for (final box in [c1Box, c2Box]) {
          final r = RRect.fromRectAndRadius(box, Radius.circular(3 * u));
          canvas.drawRRect(r, fill(m.paper));
          canvas.drawRRect(r, stroke(m.ink, 1.3 * u));
        }
      },
      top: (canvas) => _outlined(canvas, 'ドン!', letters(_ink, 20 * u, m.spot), Offset(g + 6 * u, h - g - 30 * u), m.ink, 3 * u, angle: -12),
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(caption.left + 6 * u, caption.top + 3.5 * u, caption.width - 12 * u, 9 * u), _ink, 8 * u, m.ink, min: 6 * u),
        TextSpot('title', Rect.fromLTWH(bubble.left + bubble.width * 0.12, bubble.top + bubble.height * 0.2, bubble.width * 0.76, 30 * u), _roundBold, 13.5 * u, m.ink,
            align: TextAlign.center, lines: 2),
        TextSpot('artist', Rect.fromLTWH(bubble.left + bubble.width * 0.16, bubble.top + bubble.height * 0.2 + 32 * u, bubble.width * 0.68, 12 * u), _round, 11 * u,
            m.muted, align: TextAlign.center, min: 8.5 * u),
        for (final (box, labelId, valueId) in [(c1Box, 'todayLabel', 'todayValue'), (c2Box, 'streakLabel', 'streakValue')]) ...[
          TextSpot(labelId, Rect.fromLTWH(box.left + 6 * u, box.top + 4 * u, box.width - 12 * u, 8 * u), _ink, 7.4 * u, m.ink, min: 6 * u),
          TextSpot(valueId, Rect.fromLTWH(box.left + 6 * u, box.top + 14 * u, box.width - 12 * u, 15 * u), _roundBold, 13.5 * u, m.ink, min: 9 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final g = 7 * u;
    final panel = Path()..addRect(Rect.fromLTRB(g, g, w - g, h - g));
    final burst = Offset(w / 2, 46 * u);
    final bars = Rect.fromLTRB(18 * u, 96 * u, w - 18 * u, h - 16 * u);
    final caption = Rect.fromLTWH(g - 2 * u, g - 3 * u, 64 * u, 15 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        canvas.drawRect(Offset.zero & size, fill(m.paper));
        _focus(canvas, panel, burst, 50 * u, u, 5);
        final spikes = starPath(burst, math.min(w * 0.46, 72 * u), math.min(w * 0.36, 54 * u), points: 16);
        canvas.drawPath(spikes, fill(m.paper));
        canvas.drawPath(spikes, stroke(m.ink, 1.8 * u)..strokeJoin = StrokeJoin.miter);
        canvas.drawRect(Rect.fromLTRB(bars.left - 6 * u, bars.top - 4 * u, bars.right + 6 * u, bars.bottom + 4 * u), fill(m.paper));
        _border(canvas, panel, u);
        canvas.drawRect(caption, fill(m.paper));
        canvas.drawRect(caption, stroke(m.ink, 1.5 * u));
        canvas.drawLine(Offset(bars.left - 4 * u, bars.bottom + 1.5 * u), Offset(bars.right + 4 * u, bars.bottom + 1.5 * u), stroke(m.ink, 1.6 * u));
      },
      bars: BarSpot(
        area: bars,
        gap: 6 * u,
        minHeight: 6 * u,
        emptyHeight: 4 * u,
        full: (canvas, size, peak) {
          final box = Rect.fromLTWH(0.8 * u, 0.8 * u, size.width - 1.6 * u, size.height + 4 * u);
          canvas.drawRect(box, fill(peak ? m.spot : m.paper));
          if (!peak) _tone(canvas, Path()..addRect(box), u, step: 3);
          canvas.drawRect(box, stroke(m.ink, 1.4 * u));
        },
        empty: (canvas, size) => canvas.drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height), stroke(m.ink, 1.4 * u)),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(caption.left + 6 * u, caption.top + 3.5 * u, caption.width - 12 * u, 9 * u), _ink, 8 * u, m.ink),
        TextSpot('todayValue', Rect.fromLTWH(burst.dx - w * 0.3, burst.dy - 14 * u, w * 0.6, 20 * u), _roundBold, 18 * u, m.ink, align: TextAlign.center, min: 12 * u),
        TextSpot('todayPlays', Rect.fromLTWH(burst.dx - w * 0.26, burst.dy + 8 * u, w * 0.52, 11 * u), _round, 10.5 * u, m.muted, align: TextAlign.center, min: 8 * u),
      ],
    );
  }
}

/// The Woodblock print layout: an Edo print's sky in the page's color over a snow capped mountain, mist, waves with
/// white claws along the foot and a cherry branch, the cover printed on a mat with a vermilion seal, the song on a
/// shoji panel in a wooden frame beside a vermilion slip lettered 一曲 (a song, in letters the layout's font carries).
/// Today's slices are breaking waves under a slip lettered 時間 (time).
class UkiyoWidget extends WidgetDesign {
  UkiyoWidget(super.dark, super.language);

  late final k = UkiyoColors.from(null, _brightness(dark));

  static const _hina = WidgetFont('HinaMincho');
  static const _sawarabi = WidgetFont('SawarabiMincho');

  void _print(Canvas canvas, Size size, double u, {required double mountainX, required double peak, required double base, double waves = 0}) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, fill(k.washi));
    final sky = Rect.fromLTWH(0, 0, size.width, base);
    canvas.drawRect(sky, vertical(sky, [k.sky, mix(k.sky, k.washi, 0.55), k.washi]));
    specks(canvas, rect, k.sumi, (size.width * size.height / 50).round(), 3, max: 0.5, alpha: 0.08);
    // The moon by night, the sun by day
    final orb = Offset(size.width * 0.16, size.height * 0.2);
    canvas.drawCircle(orb, 11 * u, fill(dark ? const Color(0xFFF3EBD2) : k.shu.withValues(alpha: 0.85)));
    // The mountain, darker at its top as the printers shaded it, its cap of snow
    final w = size.width;
    final half = w * 0.36;
    final mountain = Path()
      ..moveTo(mountainX - half, base)
      ..quadraticBezierTo(mountainX - half * 0.35, peak + (base - peak) * 0.25, mountainX - half * 0.12, peak)
      ..lineTo(mountainX + half * 0.12, peak)
      ..quadraticBezierTo(mountainX + half * 0.35, peak + (base - peak) * 0.25, mountainX + half, base)
      ..close();
    canvas.drawPath(mountain, vertical(Rect.fromLTRB(0, peak, w, base), [k.ai, mix(k.ai, k.washi, 0.7)]));
    final snow = Path()
      ..moveTo(mountainX - half * 0.12, peak)
      ..lineTo(mountainX + half * 0.12, peak)
      ..lineTo(mountainX + half * 0.24, peak + (base - peak) * 0.3);
    for (var t = 0.2; t >= -0.2; t -= 0.08) {
      snow.lineTo(mountainX + half * t, peak + (base - peak) * (0.22 + (t * 7).abs() % 0.12));
    }
    snow
      ..lineTo(mountainX - half * 0.24, peak + (base - peak) * 0.3)
      ..close();
    canvas.drawPath(snow, fill(k.washi2));
    // Bands of mist across
    for (final y in [base - 10 * u, peak + (base - peak) * 0.55]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-20 * u, y, w * 0.7, 7 * u), Radius.circular(4 * u)), soft(k.washi.withValues(alpha: 0.85), 3));
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.45, y + 9 * u, w * 0.7, 6 * u), Radius.circular(4 * u)), soft(k.washi.withValues(alpha: 0.7), 3));
    }
    if (waves > 0) _waves(canvas, Rect.fromLTWH(0, size.height - waves, w, waves), u);
  }

  void _waves(Canvas canvas, Rect band, double u) {
    canvas.drawRect(band, fill(k.ai));
    final step = 22 * u;
    for (var x = band.left - step / 2; x < band.right + step; x += step) {
      final crest = Path()
        ..moveTo(x, band.bottom)
        ..quadraticBezierTo(x + step * 0.1, band.top + 2 * u, x + step * 0.55, band.top + 1 * u)
        ..quadraticBezierTo(x + step * 0.85, band.top, x + step * 0.8, band.top + band.height * 0.35)
        ..quadraticBezierTo(x + step * 0.6, band.top + band.height * 0.2, x + step * 0.5, band.top + band.height * 0.45)
        ..lineTo(x + step, band.bottom)
        ..close();
      canvas.drawPath(crest, fill(k.wave));
      canvas.drawPath(crest, stroke(k.ai, 0.8));
      for (var c = 0; c < 4; c++) {
        canvas.drawCircle(Offset(x + step * (0.35 + c * 0.12), band.top + 1.5 * u + (c == 3 ? 2 * u : 0)), 1.1 * u, fill(k.washi2));
      }
    }
  }

  void _branch(Canvas canvas, Offset from, double u, double reach) {
    final branch = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(from.dx - reach * 0.3, from.dy + 18 * u, from.dx - reach, from.dy + 26 * u);
    canvas.drawPath(branch, stroke(k.wood, 2.6 * u)..strokeCap = StrokeCap.round);
    canvas.drawPath(Path()..moveTo(from.dx - reach * 0.45, from.dy + 19 * u)..quadraticBezierTo(from.dx - reach * 0.55, from.dy + 32 * u, from.dx - reach * 0.7, from.dy + 38 * u),
        stroke(k.wood, 1.6 * u)..strokeCap = StrokeCap.round);
    for (final (t, dy, r) in [(0.2, 9.0, 4.2), (0.45, 16.0, 5.0), (0.62, 30.0, 4.0), (0.8, 22.0, 4.6), (0.98, 25.0, 3.6)]) {
      final c = Offset(from.dx - reach * t, from.dy + dy * u);
      canvas.drawPath(blossomPath(c.dx, c.dy, r * u, t * 3), fill(k.sakura));
      canvas.drawCircle(c, 0.9 * u, fill(k.shu));
    }
  }

  void _shoji(Canvas canvas, Rect r, double u) {
    canvas.drawRect(r.shift(Offset(1.5 * u, 2 * u)), fill(Colors.black.withValues(alpha: 0.2)));
    canvas.drawRect(r, fill(k.washi2));
    canvas.drawRect(r.deflate(1.25 * u), stroke(k.wood, 2.5 * u));
    canvas.drawRect(r.deflate(4 * u), stroke(k.lattice, 0.8));
  }

  /// A vermilion slip with its words written down it
  void _slip(Canvas canvas, Rect r, String text, double u) {
    canvas.drawRect(r, fill(k.shu));
    var y = r.top + 4 * u;
    for (final ch in text.characters) {
      final size = words(canvas, ch, letters(_hina, r.width * 0.68, k.washi2), Offset(r.center.dx, y), align: TextAlign.center);
      y += size.height * 0.95;
    }
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final side = math.min(h - 56 * u, w * 0.3);
    final cover = Rect.fromLTWH(18 * u, 16 * u, side, side);
    final panel = Rect.fromLTRB(w * 0.5, 14 * u, w - 12 * u, h - 30 * u);
    final slip = Rect.fromLTWH(panel.right - 20 * u, panel.top + 8 * u, 13 * u, 34 * u);
    final x0 = panel.left + 11 * u, x1 = slip.left - 6 * u;
    final statsTop = panel.bottom - 32 * u;
    final half = (panel.width - 22 * u - 8 * u) / 2;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _print(canvas, size, u, mountainX: (cover.right + panel.left) / 2 + 6 * u, peak: 26 * u, base: h - 26 * u, waves: 22 * u);
        _branch(canvas, Offset(panel.left + 4 * u, -2 * u), u, panel.left - cover.right - 4 * u);
        canvas.drawRect(cover.inflate(5 * u).shift(Offset(1.5 * u, 2 * u)), fill(Colors.black.withValues(alpha: 0.2)));
        canvas.drawRect(cover.inflate(5 * u), fill(k.washi2));
        canvas.drawRect(cover.inflate(1.5 * u), stroke(k.sumi, 1));
        canvas.drawRect(cover, vertical(cover, [k.sky, k.washi]));
        canvas.drawPath(blossomPath(cover.center.dx, cover.center.dy, cover.width * 0.22), fill(k.sakura));
        _shoji(canvas, panel, u);
        _slip(canvas, slip, '一曲', u);
        canvas.drawLine(Offset(x0, statsTop - 6 * u), Offset(panel.right - 11 * u, statsTop - 6 * u), stroke(k.sumi.withValues(alpha: 0.35), 0.8));
      },
      top: (canvas) {
        // The print's seal on its corner
        final seal = Rect.fromLTWH(cover.right - 10 * u, cover.bottom - 10 * u, 16 * u, 16 * u);
        canvas.drawRRect(RRect.fromRectAndRadius(seal, Radius.circular(2 * u)), fill(k.shu));
        words(canvas, '一番', letters(_hina, 6.4 * u, k.washi2), Offset(seal.center.dx, seal.top + 2.5 * u), align: TextAlign.center);
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(x0, panel.top + 10 * u, x1 - x0, 10 * u), _hina, 9.5 * u, k.shu, spacing: 1 * u, min: 7.5 * u),
        TextSpot('title', Rect.fromLTWH(x0, panel.top + 24 * u, x1 - x0, 17 * u), _hina, 16 * u, k.sumi, min: 11.5 * u),
        TextSpot('artist', Rect.fromLTWH(x0, panel.top + 45 * u, panel.right - 11 * u - x0, 13 * u), _sawarabi, 12 * u, k.muted, min: 9.5 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(x0 + index * (half + 8 * u), statsTop, half, 9 * u), _sawarabi, 8 * u, k.muted, spacing: 0.8 * u),
          TextSpot(valueId, Rect.fromLTWH(x0 + index * (half + 8 * u), statsTop + 11 * u, half, 15 * u), _hina, 14 * u, k.sumi, min: 10 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final panel = Rect.fromLTRB(12 * u, 12 * u, w - 12 * u, 72 * u);
    final slip = Rect.fromLTWH(panel.right - 20 * u, panel.top + 8 * u, 13 * u, 34 * u);
    final bars = Rect.fromLTRB(10 * u, 92 * u, w - 10 * u, h - 6 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _print(canvas, size, u, mountainX: w * 0.6, peak: 70 * u, base: h - 20 * u);
        canvas.drawRect(Rect.fromLTWH(0, h - 12 * u, w, 12 * u), fill(k.ai));
        _shoji(canvas, panel, u);
        _slip(canvas, slip, '時間', u);
      },
      bars: BarSpot(
        area: bars,
        gap: -2 * u,
        mode: BarMode.stretch,
        minHeight: 12 * u,
        emptyHeight: 6 * u,
        full: (canvas, size, peak) {
          final w = size.width, hh = size.height;
          final body = Path()
            ..moveTo(0, hh)
            ..quadraticBezierTo(w * 0.05, hh * 0.15, w * 0.55, 0.5)
            ..quadraticBezierTo(w * 0.95, 0, w * 0.9, hh * 0.18)
            ..quadraticBezierTo(w * 0.7, hh * 0.1, w * 0.6, hh * 0.3)
            ..lineTo(w, hh)
            ..close();
          canvas.drawPath(body, vertical(Rect.fromLTWH(0, 0, w, hh), [peak ? k.wave : mix(k.wave, k.ai, 0.4), k.ai]));
          canvas.drawPath(body, stroke(k.ai, 0.9));
          for (var c = 0; c < 4; c++) {
            canvas.drawCircle(Offset(w * (0.3 + c * 0.14), hh * 0.04 + c * 0.3), 1.2 * u, fill(k.washi2));
          }
        },
        empty: (canvas, size) => canvas.drawPath(
            Path()
              ..moveTo(2 * u, size.height)
              ..quadraticBezierTo(size.width / 2, 0, size.width - 2 * u, size.height),
            stroke(k.ai, 1.2)),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(panel.left + 11 * u, panel.top + 10 * u, slip.left - panel.left - 17 * u, 10 * u), _hina, 9.5 * u, k.shu, spacing: 1 * u),
        TextSpot('todayValue', Rect.fromLTWH(panel.left + 11 * u, panel.top + 23 * u, slip.left - panel.left - 15 * u, 20 * u), _hina, 19 * u, k.sumi, min: 12 * u),
        TextSpot('todayPlays', Rect.fromLTWH(panel.left + 11 * u, panel.top + 44 * u, slip.left - panel.left - 15 * u, 12 * u), _sawarabi, 11 * u, k.muted),
      ],
    );
  }
}

/// The Tiles and marbling layout: glazed tiles in a zencerek border with rosettes at its corners, ebru marbled in the
/// page's color across a corner, the cover in a pointed window arch, the song in a cartouche and the numbers on
/// tiles. Today's slices are strips of small tiles, the busiest topped with a coral tulip.
class CiniWidget extends WidgetDesign {
  CiniWidget(super.dark, super.language);

  late final c = CiniColors.from(null, _brightness(dark));

  static const _kufi = WidgetFont('ReemKufi');
  static const _amiri = WidgetFont('Amiri');
  static const _amiriBold = WidgetFont('Amiri', 700);

  void _glaze(Canvas canvas, Size size, double u) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, fill(c.glaze));
    specks(canvas, rect, c.cobalt, (size.width * size.height / 70).round(), 6, max: 0.5, alpha: 0.12);
  }

  /// The zencerek: a band of small tiles between two lines round the edge, a rosette at each corner
  void _border(Canvas canvas, Size size, double u) {
    final outer = widgetBox(size).deflate(4 * u);
    final inner = widgetBox(size, widgetRadius - 4 * u).deflate(11 * u);
    canvas.drawDRRect(outer, inner, fill(c.glaze2));
    canvas.drawRRect(outer, stroke(c.cobalt, 1.4));
    canvas.drawRRect(inner, stroke(c.cobalt, 1.4));
    final mid = widgetBox(size, widgetRadius - 2 * u).deflate(7.5 * u);
    final path = Path()..addRRect(mid);
    for (final metric in path.computeMetrics()) {
      var k = 0;
      for (var d = 0.0; d < metric.length; d += 6 * u, k++) {
        final p = metric.getTangentForOffset(d)!.position;
        if (k.isEven) {
          canvas.drawPath(diamondPath(p, 2.2 * u), fill(c.cobalt));
        } else {
          canvas.drawCircle(p, 1.1 * u, fill(c.turq));
        }
      }
    }
  }

  void _rosette(Canvas canvas, Offset at, double r) {
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4;
      canvas.drawOval(Rect.fromCenter(center: at + Offset(math.cos(a), math.sin(a)) * r * 0.55, width: r * 0.62, height: r * 0.62),
          fill(k.isEven ? c.coral : c.turq));
    }
    canvas.drawCircle(at, r * 0.35, fill(c.cobalt));
    canvas.drawCircle(at, r * 0.15, fill(c.gold));
  }

  void _ebru(Canvas canvas, Rect area, double u) {
    canvas.save();
    canvas.clipRect(area);
    final colors = [c.mood, c.cobalt, c.glaze2, c.turq, c.coral, c.glaze2];
    for (var k = 0; k < 14; k++) {
      final path = Path();
      for (var x = area.left; x <= area.right; x += 2) {
        final y = area.top + k * 4.5 * u + math.sin(x / (16 * u) + k * 0.8) * 5 * u + math.sin(x / (5 * u) + k) * 1.4 * u;
        x == area.left ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, stroke(colors[k % colors.length].withValues(alpha: 0.6), 4.5 * u));
    }
    canvas.restore();
  }

  /// A cartouche: a frame whose ends bulge in half circles
  void _cartouche(Canvas canvas, Rect r, double u) {
    final bulge = r.height * 0.3;
    final path = Path()
      ..moveTo(r.left + bulge, r.top)
      ..lineTo(r.right - bulge, r.top)
      ..arcToPoint(Offset(r.right - bulge, r.bottom), radius: Radius.circular(r.height / 2), clockwise: true)
      ..lineTo(r.left + bulge, r.bottom)
      ..arcToPoint(Offset(r.left + bulge, r.top), radius: Radius.circular(r.height / 2), clockwise: true)
      ..close();
    canvas.drawPath(path, fill(c.glaze2));
    canvas.drawPath(path, stroke(c.cobalt, 1.6));
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    canvas.scale((r.width - 6 * u) / r.width, (r.height - 6 * u) / r.height);
    canvas.translate(-r.center.dx, -r.center.dy);
    canvas.drawPath(path, stroke(c.gold, 1));
    canvas.restore();
  }

  void _tile(Canvas canvas, Rect r, double u) {
    canvas.drawRect(r, fill(c.glaze2));
    canvas.drawRect(r, stroke(c.cobalt, 1.4));
    for (final corner in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      canvas.save();
      canvas.clipRect(r);
      _rosette(canvas, corner, 9 * u);
      canvas.restore();
    }
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final side = math.min(h - 46 * u, w * 0.3);
    final cover = Rect.fromLTWH(22 * u, (h - side) / 2, side, side);
    final x0 = cover.right + 16 * u, x1 = w - 20 * u;
    final cartouche = Rect.fromLTRB(x0, 20 * u, x1, 82 * u);
    final tilesTop = cartouche.bottom + 8 * u;
    final half = (x1 - x0 - 8 * u) / 2;
    final arch = archPath(cover.size, cover.topLeft);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _glaze(canvas, size, u);
        _ebru(canvas, Rect.fromLTWH(w * 0.42, 0, w * 0.58, 40 * u), u);
        _border(canvas, size, u);
        for (final corner in [Offset(7.5 * u, 7.5 * u), Offset(w - 7.5 * u, 7.5 * u), Offset(7.5 * u, h - 7.5 * u), Offset(w - 7.5 * u, h - 7.5 * u)]) {
          _rosette(canvas, corner, 7 * u);
        }
        canvas.drawPath(arch, fill(c.cobalt));
        canvas.drawPath(archPath(Size(cover.width * 0.5, cover.height * 0.6), cover.topLeft + Offset(cover.width * 0.25, cover.height * 0.25)), fill(c.turq.withValues(alpha: 0.6)));
        _cartouche(canvas, cartouche, u);
        for (var k = 0; k < 2; k++) {
          _tile(canvas, Rect.fromLTWH(x0 + k * (half + 8 * u), tilesTop, half, h - 18 * u - tilesTop), u);
        }
      },
      top: (canvas) {
        // The arch over the picture: the glaze over its corners, its rim in cobalt and gold
        canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRect(cover.inflate(1)), arch), fill(c.glaze));
        canvas.drawPath(arch, stroke(c.cobalt, 3 * u));
        canvas.drawPath(arch, stroke(c.gold, 1));
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(x0 + 22 * u, cartouche.top + 8 * u, cartouche.width - 44 * u, 10 * u), _kufi, 9 * u, c.cobalt,
            align: TextAlign.center, spacing: 1 * u, min: 7 * u),
        TextSpot('title', Rect.fromLTWH(x0 + 18 * u, cartouche.top + 21 * u, cartouche.width - 36 * u, 17 * u), _amiriBold, 15.5 * u, c.ink,
            align: TextAlign.center, min: 11 * u),
        TextSpot('artist', Rect.fromLTWH(x0 + 20 * u, cartouche.top + 40 * u, cartouche.width - 40 * u, 13 * u), _amiri, 12 * u, c.muted,
            align: TextAlign.center, min: 9.5 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(x0 + index * (half + 8 * u) + 8 * u, tilesTop + 8 * u, half - 16 * u, 9 * u), _kufi, 8 * u, c.muted,
              align: TextAlign.center, spacing: 0.8 * u),
          TextSpot(valueId, Rect.fromLTWH(x0 + index * (half + 8 * u) + 8 * u, tilesTop + 19 * u, half - 16 * u, 16 * u), _amiriBold, 14.5 * u, c.ink,
              align: TextAlign.center, min: 10 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final cartouche = Rect.fromLTRB(18 * u, 18 * u, w - 18 * u, 76 * u);
    final bars = Rect.fromLTRB(24 * u, 86 * u, w - 24 * u, h - 20 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _glaze(canvas, size, u);
        _ebru(canvas, Rect.fromLTWH(0, 0, w, 48 * u), u);
        _border(canvas, size, u);
        for (final corner in [Offset(7.5 * u, 7.5 * u), Offset(w - 7.5 * u, 7.5 * u), Offset(7.5 * u, h - 7.5 * u), Offset(w - 7.5 * u, h - 7.5 * u)]) {
          _rosette(canvas, corner, 7 * u);
        }
        _cartouche(canvas, cartouche, u);
      },
      bars: BarSpot(
        area: bars,
        gap: 4 * u,
        step: 6 * u,
        minHeight: 6 * u,
        capHeight: 11 * u,
        emptyHeight: 4 * u,
        full: (canvas, size, peak) {
          for (var y = size.height; y > 0; y -= 6 * u) {
            final tile = Rect.fromLTWH(0.5, y - 5.5 * u, size.width - 1, 5.5 * u);
            canvas.drawRect(tile, fill(peak ? c.coral : c.glaze2));
            canvas.drawRect(tile, stroke(c.cobalt, 0.8));
            canvas.drawCircle(tile.center, 1.1 * u, fill(peak ? c.glaze2 : c.turq));
          }
        },
        cap: (canvas, size, peak) {
          if (!peak) return;
          canvas.drawPath(tulip(Offset(size.width / 2, size.height), size.height * 0.92), fill(c.coral));
          canvas.drawPath(tulip(Offset(size.width / 2, size.height), size.height * 0.92), stroke(c.cobalt, 0.8));
        },
        empty: (canvas, size) => _rosette(canvas, size.center(Offset.zero), size.height * 0.9),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(cartouche.left + 24 * u, cartouche.top + 8 * u, cartouche.width - 48 * u, 10 * u), _kufi, 9 * u, c.cobalt,
            align: TextAlign.center, spacing: 1 * u),
        TextSpot('todayValue', Rect.fromLTWH(cartouche.left + 18 * u, cartouche.top + 20 * u, cartouche.width - 36 * u, 21 * u), _amiriBold, 19 * u, c.ink,
            align: TextAlign.center, min: 12 * u),
        TextSpot('todayPlays', Rect.fromLTWH(cartouche.left + 24 * u, cartouche.top + 42 * u, cartouche.width - 48 * u, 12 * u), _amiri, 11 * u, c.muted,
            align: TextAlign.center),
      ],
    );
  }
}

/// The Wizard school layout: a great hall under its starry ceiling with floating candles (at dusk by day), the
/// cover a portrait in an ornate gilt frame with a nameplate saying what plays, the song on a framed panel in book
/// letters under a black letter heading and two house banners hanging at its corner. Today's slices are candles.
class BuyuWidget extends WidgetDesign {
  BuyuWidget(super.dark, super.language);

  late final b = BuyuColors.from(null, _brightness(dark));

  static const _gothic = WidgetFont('GrenzeGotisch', 600);
  static const _bookSemi = WidgetFont('Spectral', 600);
  static const _bookItalic = WidgetFont('Spectral', 400, true);
  static const _wax = Color(0xFFF3E9D2);
  static const _plateInk = Color(0xFF2A1F35);

  void _hall(Canvas canvas, Size size, double u, {bool candles = true}) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, vertical(rect, dark ? [mix(b.hall, Colors.black, 0.35), b.hall, b.hall2] : [mix(b.mood, b.hall, 0.55), mix(b.mood, b.hall, 0.85), b.hall]));
    final random = seeded(41);
    final stars = <Offset>[];
    for (var k = 0; k < (dark ? 90 : 30); k++) {
      final at = Offset(random() * size.width, random() * size.height * 0.7);
      stars.add(at);
      canvas.drawCircle(at, (0.3 + random() * 0.8) * u, fill((random() < 0.3 ? b.gold : Colors.white).withValues(alpha: dark ? 0.4 + random() * 0.5 : 0.5)));
    }
    for (var k = 0; k + 1 < 6; k++) {
      canvas.drawLine(stars[k], stars[k + 1], stroke(b.gold.withValues(alpha: 0.18), 0.6));
    }
    if (candles) {
      for (final (x, y, s) in [(0.42, 0.1, 1.0), (0.56, 0.06, 0.8), (0.95, 0.5, 0.9), (0.47, 0.86, 0.85)]) {
        _candle(canvas, Offset(size.width * x, size.height * y), 12 * u * s, u * s);
      }
    }
  }

  void _candle(Canvas canvas, Offset top, double tall, double u) {
    canvas.drawCircle(top + Offset(0, -3 * u), 9 * u, soft(const Color(0x59FFD27A), 5 * u));
    final body = Rect.fromLTWH(top.dx - 2.2 * u, top.dy, 4.4 * u, tall);
    canvas.drawRect(body, horizontal(body, [mix(_wax, Colors.black, 0.15), _wax, mix(_wax, Colors.black, 0.1)]));
    _flame(canvas, top, u);
  }

  void _flame(Canvas canvas, Offset base, double u, {double scale = 1}) {
    final h = 6 * u * scale, r = 1.8 * u * scale;
    final flame = Path()
      ..moveTo(base.dx, base.dy - h)
      ..quadraticBezierTo(base.dx + r * 1.4, base.dy - h * 0.35, base.dx, base.dy - 0.5 * u)
      ..quadraticBezierTo(base.dx - r * 1.4, base.dy - h * 0.35, base.dx, base.dy - h)
      ..close();
    canvas.drawPath(flame, vertical(Rect.fromLTWH(base.dx - r, base.dy - h, r * 2, h), const [Color(0xFFFFF6D6), Color(0xFFFFC24A), Color(0xFFE8792A)]));
  }

  void _frame(Canvas canvas, Rect cover, double u) {
    final outer = cover.inflate(8 * u);
    canvas.drawRect(outer.shift(Offset(2 * u, 3 * u)), fill(Colors.black.withValues(alpha: 0.35)));
    canvas.drawRect(outer, diagonal(outer, const [Color(0xFFF3D98A), Color(0xFF9C7419), Color(0xFFE9C766), Color(0xFF7A5A12)]));
    canvas.drawRect(outer.deflate(2.5 * u), stroke(const Color(0x99FFF3C8), 0.8));
    canvas.drawRect(cover.inflate(2.5 * u), stroke(const Color(0xFF5A420E), 1.5 * u));
    for (final corner in [outer.topLeft, outer.topRight, outer.bottomLeft, outer.bottomRight]) {
      final at = corner + Offset(corner.dx == outer.left ? 4 * u : -4 * u, corner.dy == outer.top ? 4 * u : -4 * u);
      canvas.drawCircle(at, 3.4 * u, fill(const Color(0xFFF3D98A)));
      canvas.drawCircle(at, 3.4 * u, stroke(const Color(0xFF7A5A12), 0.8));
      canvas.drawCircle(at, 1.2 * u, fill(b.mood));
    }
    canvas.drawRect(cover, vertical(cover, [mix(b.mood, b.hall, 0.3), b.hall2]));
    paintSign(canvas, cover.center, cover.width * 0.2, 1, b.gold);
  }

  void _panel(Canvas canvas, Rect r, double u) {
    canvas.drawRect(r.shift(Offset(1.5 * u, 2 * u)), fill(Colors.black.withValues(alpha: 0.3)));
    canvas.drawRect(r, fill(b.hall2));
    canvas.drawRect(r.deflate(2 * u), stroke(b.gold, 1));
    canvas.drawRect(r.deflate(4.5 * u), stroke(b.border, 0.8));
  }

  void _banner(Canvas canvas, Rect r, int sign, Color cloth, double u) {
    final path = Path()
      ..moveTo(r.left, r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.center.dx, r.bottom - r.width * 0.45)
      ..lineTo(r.left, r.bottom)
      ..close();
    canvas.drawPath(path.shift(Offset(1 * u, 1.5 * u)), fill(Colors.black.withValues(alpha: 0.3)));
    canvas.drawPath(path, fill(cloth));
    canvas.drawPath(path, stroke(b.gold, 1));
    canvas.drawRect(Rect.fromLTWH(r.left - 2 * u, r.top - 1.5 * u, r.width + 4 * u, 2.5 * u), fill(b.gold));
    paintSign(canvas, Offset(r.center.dx, r.top + r.height * 0.36), r.width * 0.3, sign, b.gold);
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final side = math.min(h - 64 * u, w * 0.28);
    final cover = Rect.fromLTWH(22 * u, 20 * u, side, side);
    final plate = Rect.fromCenter(center: Offset(cover.center.dx, cover.bottom + 22 * u), width: side + 12 * u, height: 15 * u);
    final panel = Rect.fromLTRB(cover.right + 22 * u, 14 * u, w - 14 * u, h - 14 * u);
    final inner = panel.deflate(12 * u);
    final statsTop = panel.bottom - 40 * u;
    final half = (inner.width - 10 * u) / 2;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _hall(canvas, size, u);
        _frame(canvas, cover, u);
        final plateBox = RRect.fromRectAndRadius(plate, Radius.circular(3 * u));
        canvas.drawRRect(plateBox.shift(Offset(0, 1.5 * u)), fill(Colors.black.withValues(alpha: 0.3)));
        canvas.drawRRect(plateBox, diagonal(plate, const [Color(0xFFF3D98A), Color(0xFFC9A24A), Color(0xFFF3D98A)]));
        canvas.drawRRect(plateBox.deflate(1.5 * u), stroke(const Color(0x995A420E), 0.7));
        _panel(canvas, panel, u);
        canvas.drawLine(Offset(inner.left, statsTop - 6 * u), Offset(inner.right, statsTop - 6 * u), stroke(b.border, 0.8));
        canvas.drawPath(diamondPath(Offset(inner.center.dx, statsTop - 6 * u), 3 * u), fill(b.gold));
        _banner(canvas, Rect.fromLTWH(panel.right - 34 * u, panel.top - 1 * u, 11 * u, 28 * u), 0, b.mood, u);
        _banner(canvas, Rect.fromLTWH(panel.right - 20 * u, panel.top - 1 * u, 11 * u, 24 * u), 3, mix(b.mood, const Color(0xFF2C6B33), 0.6), u);
      },
      live: (canvas) {
        for (final at in [plate.centerLeft + Offset(-6 * u, 0), plate.centerRight + Offset(6 * u, 0)]) {
          canvas.drawCircle(at + Offset(0, -2 * u), 7 * u, soft(const Color(0x80FFD27A), 4 * u));
          _flame(canvas, at + Offset(0, 3 * u), u, scale: 1.2);
        }
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('state', Rect.fromLTWH(plate.left + 5 * u, plate.top + 3.5 * u, plate.width - 10 * u, 9 * u), _bookSemi, 8 * u, _plateInk,
            align: TextAlign.center, spacing: 1 * u, min: 6 * u),
        TextSpot('caption', Rect.fromLTWH(inner.left, inner.top, inner.width - 34 * u, 14 * u), _gothic, 13 * u, b.title,
            textCase: TextCase.sentence, min: 9.5 * u),
        TextSpot('title', Rect.fromLTWH(inner.left, inner.top + 18 * u, inner.width, 18 * u), _bookSemi, 16 * u, b.text, min: 11.5 * u),
        TextSpot('artist', Rect.fromLTWH(inner.left, inner.top + 38 * u, inner.width, 14 * u), _bookItalic, 12.5 * u, b.muted, min: 10 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(inner.left + index * (half + 10 * u), statsTop, half, 9 * u), _bookSemi, 7.8 * u, b.gold, spacing: 1.4 * u),
          TextSpot(valueId, Rect.fromLTWH(inner.left + index * (half + 10 * u), statsTop + 11 * u, half, 16 * u), _bookSemi, 15 * u, b.text, min: 10.5 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final panel = Rect.fromLTRB(12 * u, 12 * u, w - 12 * u, 74 * u);
    final bars = Rect.fromLTRB(20 * u, 86 * u, w - 20 * u, h - 14 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _hall(canvas, size, u, candles: false);
        _panel(canvas, panel, u);
        canvas.drawRect(Rect.fromLTWH(bars.left - 8 * u, bars.bottom, bars.width + 16 * u, 3 * u), fill(b.gold.withValues(alpha: 0.6)));
      },
      bars: BarSpot(
        area: bars,
        gap: 6 * u,
        minHeight: 6 * u,
        capHeight: 13 * u,
        emptyHeight: 5 * u,
        full: (canvas, size, peak) {
          final body = Rect.fromLTWH(size.width * 0.2, 0, size.width * 0.6, size.height);
          canvas.drawRect(body, horizontal(body, [mix(_wax, Colors.black, 0.18), _wax, mix(_wax, Colors.black, 0.1)]));
          if (peak) canvas.drawRect(body, fill(b.mood.withValues(alpha: 0.25)));
        },
        cap: (canvas, size, peak) {
          final x = size.width / 2;
          final glow = peak ? b.mood : const Color(0xFFFFD27A);
          canvas.drawCircle(Offset(x, size.height * 0.45), size.height * 0.45, soft(glow.withValues(alpha: 0.55), 3 * u));
          final rim = Rect.fromLTWH(size.width * 0.17, size.height - 3 * u, size.width * 0.66, 3 * u);
          canvas.drawRRect(RRect.fromRectAndRadius(rim, Radius.circular(1.5 * u)), fill(_wax));
          canvas.drawLine(Offset(x, size.height - 3 * u), Offset(x, size.height - 5 * u), stroke(const Color(0xFF3A2A1A), 0.8));
          _flame(canvas, Offset(x, size.height - 4.5 * u), u, scale: peak ? 1.25 : 1);
        },
        empty: (canvas, size) {
          final body = Rect.fromLTWH(size.width * 0.2, 0, size.width * 0.6, size.height);
          canvas.drawRect(body, fill(mix(_wax, Colors.black, 0.25)));
        },
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(panel.left + 12 * u, panel.top + 9 * u, panel.width - 24 * u, 14 * u), _gothic, 13 * u, b.title,
            textCase: TextCase.sentence, align: TextAlign.center),
        TextSpot('todayValue', Rect.fromLTWH(panel.left + 10 * u, panel.top + 25 * u, panel.width - 20 * u, 20 * u), _bookSemi, 19 * u, b.text,
            align: TextAlign.center, min: 12 * u),
        TextSpot('todayPlays', Rect.fromLTWH(panel.left + 10 * u, panel.top + 46 * u, panel.width - 20 * u, 12 * u), _bookItalic, 11 * u, b.muted,
            align: TextAlign.center),
      ],
    );
  }
}
