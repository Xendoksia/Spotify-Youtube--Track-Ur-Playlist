/// The home screen widgets of the Card game, Space opera and High fantasy layouts (WİDGET TEMA PLANI v2, part 1)
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layouts/fantazi.dart';
import '../../layouts/kart.dart';
import '../../layouts/uzay.dart';
import 'kit.dart';
import 'spec.dart';

Brightness _brightness(bool dark) => dark ? Brightness.dark : Brightness.light;

/// The Card game: a trading card on the felt with a face down card behind it, its plate saying what plays, the
/// cover in its art window and today's plays on its badge, beside a card frame in gold with the song and the numbers.
/// Today is a hand of three cards, the middle one with today's slices as stacks of cards in its art window.
class KartWidget extends WidgetDesign {
  KartWidget(super.dark, super.language);

  late final k = KartColors.from(null, _brightness(dark));

  static const _face = Color(0xFFF4ECD9);
  static const _faceInk = Color(0xFF2A221B);
  static const _frameInk = Color(0xFF2A2420);
  static const _marcellus = WidgetFont('MarcellusSC');
  static const _signika = WidgetFont('Signika');
  static const _signikaSemi = WidgetFont('Signika', 600);
  static const _signikaBold = WidgetFont('Signika', 700);

  void _felt(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.2, -0.6),
          radius: 1.25,
          colors: [mix(k.felt, Colors.white, dark ? 0.05 : 0.18), k.felt, k.felt2],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );
    final fibreCount = (size.width * size.height / 10).round();
    fibres(canvas, rect, Colors.white.withValues(alpha: dark ? 0.05 : 0.12), fibreCount, 3, length: 2.6, width: 0.45);
    fibres(canvas, rect, Colors.black.withValues(alpha: dark ? 0.12 : 0.06), fibreCount, 5, length: 2.2, width: 0.45);
    vignette(canvas, rect, Colors.black.withValues(alpha: dark ? 0.5 : 0.2), from: 0.45);
    // The table's padded rail and its gold beading
    canvas.drawRRect(widgetBox(size).deflate(1.6), stroke(mix(k.felt2, Colors.black, 0.45), 3.2));
    canvas.drawRRect(widgetBox(size).deflate(3.8), stroke(gilt.withValues(alpha: dark ? 0.3 : 0.45), 0.8));
  }

  void _cardBack(Canvas canvas, Rect r) {
    final box = RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.08));
    dropShadow(canvas, box, blur: 5, color: const Color(0x80000000));
    canvas.drawRRect(box, fill(_frameInk));
    final inner = box.deflate(r.width * 0.07);
    canvas.drawRRect(inner, diagonal(inner.outerRect, [mix(k.gem, _frameInk, 0.2), mix(k.gem, _frameInk, 0.65)]));
    canvas.save();
    canvas.clipRRect(inner);
    final step = r.width / 5;
    final line = stroke(gilt.withValues(alpha: 0.32), 0.6);
    for (var d = -r.height; d < r.width + r.height; d += step) {
      canvas.drawLine(Offset(r.left + d, r.top), Offset(r.left + d + r.height, r.bottom), line);
      canvas.drawLine(Offset(r.left + d, r.bottom), Offset(r.left + d + r.height, r.top), line);
    }
    canvas.restore();
    canvas.drawRRect(inner, stroke(gilt, 1));
    canvas.drawRRect(box.deflate(1.2), stroke(gilt.withValues(alpha: 0.45), 0.7));
    canvas.drawCircle(r.center, r.width * 0.2, fill(_frameInk));
    canvas.drawCircle(r.center, r.width * 0.2, stroke(gilt, 1));
    paintGem(canvas, r.center, r.width * 0.13, k.gem);
  }

  ({Rect plate, Rect art, Rect type, Rect badge}) _parts(Rect r, double u) {
    final i = r.width * 0.05;
    final plateH = math.max(12 * u, r.height * 0.1);
    final plate = Rect.fromLTWH(r.left + i, r.top + i, r.width - 2 * i, plateH);
    final type = Rect.fromLTWH(r.left + i, r.bottom - i - plateH, r.width - 2 * i, plateH);
    final art = Rect.fromLTRB(r.left + i, plate.bottom + i * 0.6, r.right - i, type.top - i * 0.6);
    final badge = Rect.fromLTWH(r.right - 31 * u, r.bottom - 20 * u + 1, 32 * u, 20 * u);
    return (plate: plate, art: art, type: type, badge: badge);
  }

  /// A legendary trading card: a gold frame, its plate and type line in cream, a black art window, a badge
  void _tradingCard(Canvas canvas, Rect r, double u, {bool streakBadge = false, bool emblem = true}) {
    final parts = _parts(r, u);
    final box = RRect.fromRectAndRadius(r, Radius.circular(8 * u));
    dropShadow(canvas, box, blur: 7, color: const Color(0x8C000000), offset: Offset(0, 4 * u));
    canvas.drawRRect(box, diagonal(r, const [Color(0xFFF0B43C), Color(0xFF8A5A10), Color(0xFFF0B43C), Color(0xFF9A6A18)], const [0, 0.45, 0.8, 1]));
    canvas.drawRRect(box.deflate(1.2), stroke(const Color(0x66FFF3C8), 0.8));
    canvas.drawRRect(box.deflate(r.width * 0.035), stroke(const Color(0x59000000), 0.6));
    for (final plate in [parts.plate, parts.type]) {
      canvas.drawRRect(RRect.fromRectAndRadius(plate, Radius.circular(3 * u)), fill(_face));
      canvas.drawRRect(RRect.fromRectAndRadius(plate, Radius.circular(3 * u)), stroke(const Color(0x806B4A12), 0.7));
    }
    final art = RRect.fromRectAndRadius(parts.art, Radius.circular(2 * u));
    canvas.drawRRect(art, fill(const Color(0xFF111111)));
    // The art window waiting for its picture: a dark glow in the gem's color with the gem in its middle
    canvas.drawRRect(
      art,
      Paint()
        ..shader = RadialGradient(colors: [mix(k.gem, Colors.black, 0.45), const Color(0xFF0B0B0D)], stops: const [0, 1])
            .createShader(parts.art),
    );
    specks(canvas, parts.art, const Color(0xFFFFF3C8), (parts.art.width * parts.art.height / 90).round(), 11, max: 0.7, alpha: 0.5);
    if (emblem) paintGem(canvas, parts.art.center, parts.art.width * 0.12, k.gem, rimWidth: 1.2);
    final badge = RRect.fromRectAndRadius(parts.badge, Radius.circular(parts.badge.height / 2));
    canvas.drawRRect(badge, fill(_frameInk));
    canvas.drawRRect(badge, stroke(gilt, 1.5 * u));
    if (streakBadge) _flame(canvas, Offset(parts.badge.left + 9 * u, parts.badge.center.dy), 4.2 * u);
  }

  void _flame(Canvas canvas, Offset c, double r) {
    final flame = Path()
      ..moveTo(c.dx, c.dy - r * 1.3)
      ..cubicTo(c.dx + r * 1.1, c.dy - r * 0.3, c.dx + r * 0.9, c.dy + r, c.dx, c.dy + r)
      ..cubicTo(c.dx - r * 0.9, c.dy + r, c.dx - r * 1.1, c.dy - r * 0.2, c.dx, c.dy - r * 1.3)
      ..close();
    canvas.drawPath(flame, fill(const Color(0xFFE8892A)));
    canvas.drawPath(flame, stroke(gilt, 0.8));
    canvas.drawCircle(c + Offset(0, r * 0.35), r * 0.38, fill(const Color(0xFFFFE08A)));
  }

  void _frame(Canvas canvas, Rect r, double u) {
    final box = RRect.fromRectAndRadius(r, Radius.circular(12 * u));
    dropShadow(canvas, box, blur: 6, color: const Color(0x66000000));
    canvas.drawRRect(box, fill(k.surface));
    canvas.drawRRect(box.deflate(0.75), stroke(k.border, 1.5));
    canvas.drawRRect(box.deflate(4 * u), stroke(gilt.withValues(alpha: 0.4), 1));
    for (final corner in [r.topLeft + Offset(4 * u, 4 * u), r.topRight + Offset(-4 * u, 4 * u), r.bottomLeft + Offset(4 * u, -4 * u), r.bottomRight + Offset(-4 * u, -4 * u)]) {
      canvas.drawPath(diamondPath(corner, 2.4 * u), fill(gilt));
    }
    paintGem(canvas, Offset(r.right - 17 * u, r.top + 17 * u), 7 * u, k.gem);
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final pad = 12 * u;
    final cardH = h - 2 * pad - 2 * u;
    final card = Rect.fromLTWH(pad + 4 * u, pad + 1 * u, cardH * 104 / 146, cardH);
    final parts = _parts(card, u);
    final panel = Rect.fromLTRB(card.right + 26 * u, pad, w - pad, h - pad);
    final inner = panel.deflate(14 * u);
    final divider = inner.top + 52 * u;
    final statsTop = divider + math.max(8 * u, (inner.bottom - divider - 31 * u) / 2);
    final column = (inner.width - 10 * u) / 2;
    final second = inner.left + column + 10 * u;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _felt(canvas, size);
        turned(canvas, card.bottomCenter, 10, () => _cardBack(canvas, card.shift(Offset(15 * u, -2 * u))));
        _tradingCard(canvas, card, u);
        words(canvas, say('Song', 'Şarkı'), letters(_signikaSemi, 8 * u, _faceInk), Offset(parts.type.left + 4 * u, parts.type.top + (parts.type.height - 8 * u) / 2));
        _frame(canvas, panel, u);
        // A gold rule with a gem in its middle between the song and the numbers
        final rule = stroke(k.border, 1);
        canvas.drawLine(Offset(inner.left, divider), Offset(inner.center.dx - 8 * u, divider), rule);
        canvas.drawLine(Offset(inner.center.dx + 8 * u, divider), Offset(inner.right, divider), rule);
        canvas.drawPath(diamondPath(Offset(inner.center.dx, divider), 4 * u), fill(gilt));
        paintGem(canvas, Offset(inner.left + 4.5 * u, statsTop + 5 * u), 4.5 * u, k.gem, rimWidth: 1);
        canvas.drawPath(starPath(Offset(second + 4.5 * u, statsTop + 5 * u), 5.2 * u, 2.2 * u), fill(gilt));
      },
      top: (canvas) {
        // The art window's bevel and a little gloss over the picture
        canvas.drawRRect(RRect.fromRectAndRadius(parts.art, Radius.circular(2 * u)), stroke(const Color(0x99000000), 1.2));
        canvas.save();
        canvas.clipRect(parts.art);
        canvas.drawPath(
          Path()
            ..moveTo(parts.art.left, parts.art.top)
            ..lineTo(parts.art.left + parts.art.width * 0.55, parts.art.top)
            ..lineTo(parts.art.left, parts.art.top + parts.art.height * 0.45)
            ..close(),
          fill(const Color(0x14FFFFFF)),
        );
        canvas.restore();
      },
      live: (canvas) {
        // A card in play: lit in gold, sparkling at its corners
        final box = RRect.fromRectAndRadius(card.inflate(1.5 * u), Radius.circular(9 * u));
        glowPath(canvas, Path()..addRRect(box), gilt.withValues(alpha: 0.75), 3 * u, 4 * u);
        sparkle(canvas, card.topRight + Offset(2 * u, 2 * u), 6 * u, const Color(0xFFFFF1C2));
        sparkle(canvas, card.bottomLeft + Offset(-1 * u, -10 * u), 4.5 * u, const Color(0xFFFFF1C2));
      },
      cover: CoverSpot(parts.art.deflate(1), radius: 1.5 * u),
      texts: [
        TextSpot('state', Rect.fromLTWH(parts.plate.left + 5 * u, parts.plate.top + (parts.plate.height - 8.4 * u) / 2, parts.plate.width - 10 * u, 9 * u),
            _marcellus, 8.4 * u, _faceInk, active: const Color(0xFF9B2D1F), spacing: 0.5 * u, min: 6 * u),
        TextSpot('clock', Rect.fromLTWH(parts.type.left + 30 * u, parts.type.top + (parts.type.height - 8 * u) / 2, parts.type.width - 30 * u - 29 * u, 8 * u),
            _signikaSemi, 8 * u, _faceInk, align: TextAlign.right),
        TextSpot('playsCount', Rect.fromLTWH(parts.badge.left + 4 * u, parts.badge.top + (parts.badge.height - 10.5 * u) / 2, parts.badge.width - 8 * u, 11 * u),
            _signikaBold, 10.5 * u, gilt, align: TextAlign.center, min: 7 * u),
        TextSpot('title', Rect.fromLTWH(inner.left, inner.top, inner.width - 20 * u, 18 * u), _marcellus, 16.5 * u, k.text, min: 11 * u),
        TextSpot('artist', Rect.fromLTWH(inner.left, inner.top + 25 * u, inner.width, 14 * u), _signika, 12.5 * u, k.muted, min: 10 * u),
        TextSpot('todayLabel', Rect.fromLTWH(inner.left + 13 * u, statsTop, column - 13 * u, 10 * u), _marcellus, 9 * u, k.gold, spacing: 1 * u),
        TextSpot('todayValue', Rect.fromLTWH(inner.left, statsTop + 14 * u, column, 17 * u), _signikaBold, 16 * u, k.text, min: 11 * u),
        TextSpot('streakLabel', Rect.fromLTWH(second + 13 * u, statsTop, column - 13 * u, 10 * u), _marcellus, 9 * u, k.gold, spacing: 1 * u),
        TextSpot('streakValue', Rect.fromLTWH(second, statsTop + 14 * u, column, 17 * u), _signikaBold, 16 * u, k.text, min: 11 * u),
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final cardH = h - 22 * u;
    final cardW = math.min(cardH * 0.72, w - 52 * u);
    final card = Rect.fromLTWH((w - cardW) / 2, 10 * u, cardW, cardH);
    final parts = _parts(card, u);
    final bars = Rect.fromLTRB(parts.art.left + 7 * u, parts.art.top + 36 * u, parts.art.right - 7 * u, parts.art.bottom - 7 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _felt(canvas, size);
        // A hand of three, the two behind fanned out
        turned(canvas, card.bottomCenter, -13, () => _cardBack(canvas, card.deflate(4 * u)));
        turned(canvas, card.bottomCenter, 13, () => _cardBack(canvas, card.deflate(4 * u)));
        _tradingCard(canvas, card, u, streakBadge: true, emblem: false);
        // The art window's floor the stacks stand on
        canvas.drawLine(Offset(bars.left - 2 * u, bars.bottom + 0.5), Offset(bars.right + 2 * u, bars.bottom + 0.5), stroke(gilt.withValues(alpha: 0.6), 1));
      },
      bars: BarSpot(
        area: bars,
        gap: 4 * u,
        step: 4 * u,
        minHeight: 4 * u,
        capHeight: 5 * u,
        emptyHeight: 2 * u,
        full: (canvas, size, peak) {
          final edge = stroke(const Color(0xFF6B5A3A), 0.5);
          var index = 0;
          for (var y = size.height; y > 0; y -= 4 * u) {
            final r = RRect.fromRectAndRadius(Rect.fromLTWH(0.6 + (index.isOdd ? 0.6 : 0), y - 3.5 * u, size.width - 1.8, 3.4 * u), const Radius.circular(1));
            canvas.drawRRect(r, fill(_face));
            canvas.drawRRect(r, edge);
            index++;
          }
        },
        cap: (canvas, size, peak) {
          final r = RRect.fromRectAndRadius(Rect.fromLTWH(0.5, 0.3, size.width - 1, size.height - 0.8), const Radius.circular(1.2));
          canvas.drawRRect(r, fill(peak ? gilt : mix(k.gem, _frameInk, 0.35)));
          canvas.drawRRect(r, stroke(peak ? const Color(0xFFFFF6D8) : gilt, 0.7));
        },
        empty: (canvas, size) => canvas.drawRect(Rect.fromLTWH(0, size.height - 1.5 * u, size.width, 1.5 * u), fill(_face.withValues(alpha: 0.25))),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(parts.plate.left + 4 * u, parts.plate.top + (parts.plate.height - 9 * u) / 2, parts.plate.width - 8 * u, 9 * u),
            _marcellus, 9 * u, _faceInk, align: TextAlign.center, spacing: 0.8 * u, min: 6.5 * u),
        TextSpot('todayValue', Rect.fromLTWH(parts.art.left + 4 * u, parts.art.top + 9 * u, parts.art.width - 8 * u, 20 * u),
            _signikaBold, 19 * u, _face, align: TextAlign.center, min: 12 * u,
            shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 1))]),
        TextSpot('todayPlays', Rect.fromLTWH(parts.type.left + 4 * u, parts.type.top + (parts.type.height - 8.4 * u) / 2, parts.type.width - 36 * u, 9 * u),
            _signikaSemi, 8.4 * u, _faceInk, min: 6.5 * u),
        TextSpot('streakCount', Rect.fromLTWH(parts.badge.left + 15 * u, parts.badge.top + (parts.badge.height - 10.5 * u) / 2, parts.badge.width - 19 * u, 11 * u),
            _signikaBold, 10.5 * u, gilt, align: TextAlign.center, min: 7 * u),
      ],
    );
  }
}

/// The Space opera: a ship's viewport on a field of stars with a ringed planet in its corner, the cover held in a
/// targeting reticle with a hologram's scan lines, the song in the screens' letters and the numbers on HUD readouts.
/// Today's slices are blades of light on their hilts under a radar's arcs. By day the viewport sits in the white
/// corridor's steel.
class UzayWidget extends WidgetDesign {
  UzayWidget(super.dark, super.language);

  late final s = UzayColors.from(null, _brightness(dark));

  static const _tech = WidgetFont('Oxanium', 600);
  static const _news = WidgetFont('NewsCycle');
  static const _newsBold = WidgetFont('NewsCycle', 700);
  static const _void = Color(0xFF04060B);

  RRect _port(Size size, double u) => RRect.fromRectAndRadius((Offset.zero & size).deflate(7 * u), Radius.circular(16 * u));

  void _hull(Canvas canvas, Size size, double u) {
    final rect = Offset.zero & size;
    if (dark) {
      canvas.drawRect(rect, vertical(rect, const [Color(0xFF1A212D), Color(0xFF0B0F16)]));
    } else {
      canvas.drawRect(rect, vertical(rect, const [Color(0xFFF4F6F8), Color(0xFFD9DFE6)]));
    }
    final seam = fill(dark ? const Color(0x33000000) : const Color(0x4D8C98A8));
    for (var x = size.width * 0.33; x < size.width; x += size.width * 0.33) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), seam);
    }
    // Rivets along the hull
    final rivet = fill(dark ? const Color(0xFF2A3342) : const Color(0xFFB7C0CB));
    for (var x = 16.0 * u; x < size.width - 10 * u; x += 22 * u) {
      canvas.drawCircle(Offset(x, 3.5 * u), 1.1 * u, rivet);
      canvas.drawCircle(Offset(x, size.height - 3.5 * u), 1.1 * u, rivet);
    }
    final port = _port(size, u);
    canvas.drawRRect(port.inflate(1.5 * u), fill(dark ? const Color(0xFF05070C) : const Color(0xFF8E9AA8)));
    canvas.drawRRect(port.inflate(2.5 * u), stroke(dark ? const Color(0x3396CDFF) : Colors.white, 1));
  }

  void _space(Canvas canvas, RRect port, int seed, double u, {List<Rect> clear = const []}) {
    canvas.save();
    canvas.clipRRect(port);
    final r = port.outerRect;
    canvas.drawRect(r, fill(_void));
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(center: const Alignment(0.75, -0.9), radius: 1.0, colors: [s.screenMood.withValues(alpha: 0.28), s.screenMood.withValues(alpha: 0)])
            .createShader(r),
    );
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(center: const Alignment(-0.8, 1), radius: 0.9, colors: [const Color(0xFFB65CFF).withValues(alpha: 0.14), const Color(0x00B65CFF)])
            .createShader(r),
    );
    // The galaxy's band across, thick with faint stars
    final random = seeded(seed);
    final band = Paint();
    for (var k = 0; k < r.width * 2.2; k++) {
      final t = random();
      final off = (random() - 0.5) * (random() - 0.5) * r.height * 0.9;
      final at = Offset(r.left + t * r.width, r.top + r.height * (0.95 - 0.8 * t) + off);
      if (clear.any((box) => box.contains(at))) continue;
      band.color = const Color(0xFFDCE8FF).withValues(alpha: 0.06 + random() * 0.18);
      canvas.drawCircle(at, 0.25 + random() * 0.45, band);
    }
    final count = (r.width * r.height / 48).round();
    final dot = Paint();
    for (var k = 0; k < count; k++) {
      final tint = random();
      final at = Offset(r.left + random() * r.width, r.top + random() * r.height);
      final big = random() < 0.06;
      if (clear.any((box) => box.contains(at))) continue;
      dot.color = (tint < 0.08 ? const Color(0xFFFFE8BA) : tint < 0.2 ? const Color(0xFFBADCFF) : const Color(0xFFECF3FF))
          .withValues(alpha: 0.3 + random() * 0.7);
      canvas.drawCircle(at, big ? 0.9 + random() * 0.6 : 0.3 + random() * 0.45, dot);
    }
    // A few bright ones with their rays
    for (var k = 0; k < 6; k++) {
      final at = Offset(r.left + random() * r.width, r.top + random() * r.height);
      if (clear.any((box) => box.inflate(5 * u).contains(at))) continue;
      canvas.drawCircle(at, 2.2 * u, soft(const Color(0x66BADCFF), 2));
      sparkle(canvas, at, 4.5 * u, const Color(0xFFF4F8FF));
    }
    // A dark screen behind the words, so no star crosses a letter
    for (final box in clear) {
      canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(3 * u)), soft(const Color(0x8C02040A), 4 * u));
    }
    canvas.restore();
  }

  void _planet(Canvas canvas, Offset c, double r) {
    final tilt = -16 * math.pi / 180;
    void ring(bool front) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(tilt);
      canvas.clipRect(front ? Rect.fromLTRB(-r * 3, 0, r * 3, r * 3) : Rect.fromLTRB(-r * 3, -r * 3, r * 3, 0));
      final oval = Rect.fromCenter(center: Offset.zero, width: r * 4.2, height: r * 0.95);
      canvas.drawOval(oval, stroke(const Color(0x99E8D3A8), r * 0.16));
      canvas.drawOval(oval.deflate(r * 0.22), stroke(const Color(0x66C9A774), r * 0.08));
      canvas.restore();
    }

    ring(false);
    final body = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r * 1.15, soft(const Color(0x40E7A15C), r * 0.4));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(center: const Alignment(-0.45, -0.5), radius: 1.1, colors: const [Color(0xFFF3C58A), Color(0xFFB0643A), Color(0xFF2A140C)], stops: const [0, 0.5, 1])
            .createShader(body),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(body));
    for (var k = -2; k <= 2; k++) {
      canvas.drawRect(Rect.fromLTWH(c.dx - r, c.dy + k * r * 0.32 - r * 0.06, r * 2, r * 0.1), fill(const Color(0x22000000)));
    }
    canvas.restore();
    ring(true);
  }

  void _readout(Canvas canvas, Rect r, double u) {
    final cut = 7 * u;
    final box = Path()
      ..moveTo(r.left, r.top)
      ..lineTo(r.right - cut, r.top)
      ..lineTo(r.right, r.top + cut)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..close();
    canvas.drawPath(box, fill(const Color(0xE6081120)));
    canvas.drawPath(box, stroke(s.screenMood.withValues(alpha: 0.5), 1));
    canvas.drawRect(Rect.fromLTWH(r.left, r.top - 1, 12 * u, 2 * u), fill(s.screenMood));
    for (var x = r.left + 4 * u; x < r.right - 4 * u; x += 4 * u) {
      canvas.drawRect(Rect.fromLTWH(x, r.bottom - 3 * u, 1, x % (16 * u) < 4 * u ? 2 * u : 1 * u), fill(s.screenMood.withValues(alpha: 0.35)));
    }
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final port = _port(size, u);
    final side = math.min(port.height - 34 * u, size.width * 0.32);
    final cover = Rect.fromLTWH(port.left + 18 * u, port.center.dy - side / 2, side, side);
    final x0 = cover.right + 22 * u, x1 = port.right - 14 * u;
    final captionTop = port.top + 15 * u;
    final readTop = port.bottom - 14 * u - 38 * u;
    final column = (x1 - x0 - 8 * u) / 2;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _hull(canvas, size, u);
        _space(canvas, port, 19, u, clear: [Rect.fromLTRB(x0 - 4 * u, captionTop - 3 * u, x1 - 28 * u, captionTop + 12 * u), Rect.fromLTRB(x0 - 4 * u, captionTop + 13 * u, x1 + 2 * u, captionTop + 56 * u)]);
        canvas.save();
        canvas.clipRRect(port);
        _planet(canvas, Offset(port.right - 5 * u, port.top + 2 * u), 17 * u);
        // The reticle round the cover: a ring of degrees, its four marks and the brackets at its corners
        final c = cover.center;
        final ring = side * 0.62;
        canvas.drawCircle(c, ring, stroke(s.screenMood.withValues(alpha: 0.28), 1));
        for (var d = 0; d < 360; d += 10) {
          final a = d * math.pi / 180;
          final inner = ring - (d % 90 == 0 ? 8 * u : d % 30 == 0 ? 4 * u : 2 * u);
          canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * inner, c + Offset(math.cos(a), math.sin(a)) * ring,
              stroke(s.screenMood.withValues(alpha: d % 90 == 0 ? 0.8 : 0.35), d % 90 == 0 ? 1.5 : 0.8));
        }
        canvas.restore();
        canvas.drawRect(cover.inflate(1), fill(const Color(0xFF0A1424)));
        // The cover's place before a song: the projector's empty beam
        canvas.drawRect(cover, vertical(cover, [s.screenMood.withValues(alpha: 0.05), s.screenMood.withValues(alpha: 0.22)]));
        canvas.drawCircle(cover.center, side * 0.18, stroke(s.screenMood.withValues(alpha: 0.6), 1.2));
        canvas.drawCircle(cover.center, side * 0.04, fill(s.screenMood));
        canvas.save();
        canvas.translate(cover.left - 6 * u, cover.top - 6 * u);
        Brackets(s.screenMood, inset: 0, length: 12 * u).paint(canvas, cover.inflate(6 * u).size);
        canvas.restore();
        canvas.save();
        canvas.translate(port.left, port.top);
        Brackets(s.screenMood.withValues(alpha: 0.7), inset: 6 * u, length: 10 * u).paint(canvas, port.outerRect.size);
        canvas.restore();
        // The caption's marker and the ruler under the words
        canvas.drawPath(
          Path()
            ..moveTo(x0, captionTop + 1 * u)
            ..lineTo(x0 + 5 * u, captionTop + 4.5 * u)
            ..lineTo(x0, captionTop + 8 * u)
            ..close(),
          fill(s.screenMood),
        );
        for (var x = x0; x < x1; x += 5 * u) {
          canvas.drawRect(Rect.fromLTWH(x, readTop - 11 * u, 1, (x - x0) % (25 * u) < 5 * u ? 4 * u : 2 * u), fill(s.screenMood.withValues(alpha: 0.4)));
        }
        _readout(canvas, Rect.fromLTWH(x0, readTop, column, 38 * u), u);
        _readout(canvas, Rect.fromLTWH(x0 + column + 8 * u, readTop, column, 38 * u), u);
      },
      top: (canvas) {
        // The hologram's scan lines and its glow round the picture
        canvas.save();
        canvas.clipRect(cover);
        for (var y = cover.top; y < cover.bottom; y += 3 * u) {
          canvas.drawRect(Rect.fromLTWH(cover.left, y, cover.width, 1 * u), fill(const Color(0x14FFFFFF)));
        }
        canvas.drawRect(cover, vertical(cover, [s.holo.withValues(alpha: 0.0), s.holo.withValues(alpha: 0.16)]));
        canvas.restore();
        canvas.drawRect(cover, stroke(s.screenMood.withValues(alpha: 0.7), 1));
      },
      live: (canvas) {
        final at = Offset(x1 - 3 * u, captionTop + 4.5 * u);
        canvas.drawCircle(at, 6 * u, soft(crawlYellow.withValues(alpha: 0.6), 3));
        canvas.drawCircle(at, 2.6 * u, fill(crawlYellow));
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(x0 + 10 * u, captionTop, x1 - x0 - 34 * u, 10 * u), _tech, 8.6 * u, s.screenMood,
            active: crawlYellow, spacing: 1.4 * u, min: 6.5 * u),
        TextSpot('title', Rect.fromLTWH(x0, captionTop + 16 * u, x1 - x0, 20 * u), _newsBold, 17.5 * u, screenText, min: 12.5 * u),
        TextSpot('artist', Rect.fromLTWH(x0, captionTop + 39 * u, x1 - x0, 14 * u), _news, 12.5 * u, screenMuted, min: 10 * u),
        TextSpot('todayLabel', Rect.fromLTWH(x0 + 8 * u, readTop + 7 * u, column - 14 * u, 8 * u), _tech, 7.4 * u, screenMuted, spacing: 1.2 * u),
        TextSpot('todayValue', Rect.fromLTWH(x0 + 8 * u, readTop + 17 * u, column - 12 * u, 16 * u), _tech, 15 * u, screenText, min: 10 * u),
        TextSpot('streakLabel', Rect.fromLTWH(x0 + column + 16 * u, readTop + 7 * u, column - 14 * u, 8 * u), _tech, 7.4 * u, screenMuted, spacing: 1.2 * u),
        TextSpot('streakValue', Rect.fromLTWH(x0 + column + 16 * u, readTop + 17 * u, column - 12 * u, 16 * u), _tech, 15 * u, crawlYellow,
            min: 10 * u, shadows: [Shadow(color: crawlYellow.withValues(alpha: 0.55), blurRadius: 7 * u)]),
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final port = _port(size, u);
    final left = port.left + 13 * u;
    final bars = Rect.fromLTRB(port.left + 14 * u, port.top + 70 * u, port.right - 14 * u, port.bottom - 19 * u);
    final barWidth = (bars.width - 5 * 7 * u) / 6;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _hull(canvas, size, u);
        _space(canvas, port, 23, u, clear: [Rect.fromLTRB(left - 4 * u, port.top + 10 * u, port.right - 8 * u, port.top + 66 * u)]);
        canvas.save();
        canvas.clipRRect(port);
        // The radar's arcs from the corner, its sweep and a contact
        final corner = port.outerRect.topRight;
        for (final r in [26.0, 42.0, 58.0]) {
          canvas.drawCircle(corner, r * u, stroke(s.screenMood.withValues(alpha: 0.3), 1));
        }
        canvas.drawLine(corner, corner + Offset(-math.cos(0.5), math.sin(0.5)) * 64 * u, stroke(s.screenMood.withValues(alpha: 0.6), 1.2));
        canvas.drawPath(
          Path()
            ..moveTo(corner.dx, corner.dy)
            ..arcTo(Rect.fromCircle(center: corner, radius: 64 * u), math.pi - 0.5, -0.45, false)
            ..close(),
          fill(s.screenMood.withValues(alpha: 0.12)),
        );
        canvas.drawCircle(corner + Offset(-34 * u, 30 * u), 2 * u, fill(crawlYellow));
        // The targeting screen's lines behind the blades
        for (var y = bars.bottom; y > bars.top; y -= 12 * u) {
          canvas.drawRect(Rect.fromLTWH(bars.left - 4 * u, y, bars.width + 8 * u, 1), fill(const Color(0x298FD8FF)));
        }
        canvas.restore();
        // The blades' hilts
        for (var k = 0; k < 6; k++) {
          final cx = bars.left + k * (barWidth + 7 * u) + barWidth / 2;
          final hilt = Rect.fromLTWH(cx - 2.6 * u, bars.bottom + 1 * u, 5.2 * u, 9 * u);
          canvas.drawRRect(RRect.fromRectAndRadius(hilt, Radius.circular(1 * u)),
              horizontal(hilt, const [Color(0xFF5B6574), Color(0xFFC9D2DE), Color(0xFF4B5361)]));
          for (var y = hilt.top + 3 * u; y < hilt.bottom - 1; y += 2.2 * u) {
            canvas.drawRect(Rect.fromLTWH(hilt.left, y, hilt.width, 0.8), fill(const Color(0xFF1B2028)));
          }
        }
        canvas.save();
        canvas.translate(port.left, port.top);
        Brackets(s.screenMood.withValues(alpha: 0.7), inset: 6 * u, length: 10 * u).paint(canvas, port.outerRect.size);
        canvas.restore();
      },
      bars: BarSpot(
        area: bars,
        gap: 7 * u,
        minHeight: 6 * u,
        capHeight: 4 * u,
        emptyHeight: 3 * u,
        full: (canvas, size, peak) {
          final glow = peak ? crawlYellow : s.screenMood;
          final cx = size.width / 2;
          canvas.drawRect(Rect.fromLTRB(cx - 4.5 * u, 0, cx + 4.5 * u, size.height), fill(glow.withValues(alpha: 0.16)));
          canvas.drawRect(Rect.fromLTRB(cx - 2.8 * u, 0, cx + 2.8 * u, size.height), fill(glow.withValues(alpha: 0.38)));
          canvas.drawRect(Rect.fromLTRB(cx - 1.3 * u, 0, cx + 1.3 * u, size.height), fill(const Color(0xFFF6FBFF)));
        },
        cap: (canvas, size, peak) {
          final glow = peak ? crawlYellow : s.screenMood;
          final cx = size.width / 2;
          canvas.drawOval(Rect.fromLTRB(cx - 4.5 * u, 0, cx + 4.5 * u, size.height * 2), fill(glow.withValues(alpha: 0.16)));
          canvas.drawOval(Rect.fromLTRB(cx - 2.8 * u, size.height * 0.25, cx + 2.8 * u, size.height * 2), fill(glow.withValues(alpha: 0.38)));
          canvas.drawOval(Rect.fromLTRB(cx - 1.3 * u, size.height * 0.5, cx + 1.3 * u, size.height * 1.6), fill(const Color(0xFFF6FBFF)));
        },
        empty: (canvas, size) => canvas.drawCircle(Offset(size.width / 2, size.height / 2), 1.3 * u, fill(s.screenMood.withValues(alpha: 0.55))),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(left, port.top + 13 * u, port.width - 80 * u, 9 * u), _tech, 8.6 * u, s.screenMood, spacing: 1.4 * u),
        TextSpot('todayValue', Rect.fromLTWH(left, port.top + 26 * u, port.width - 26 * u, 22 * u), _tech, 21 * u, crawlYellow,
            min: 13 * u, shadows: [Shadow(color: crawlYellow.withValues(alpha: 0.5), blurRadius: 8 * u)]),
        TextSpot('todayPlays', Rect.fromLTWH(left, port.top + 51 * u, port.width - 26 * u, 12 * u), _news, 11.5 * u, screenMuted, min: 9 * u),
      ],
    );
  }
}

/// The High fantasy: an old map with a scale along its border, a coast washed in the sea's color, the compass rose
/// casting its rhumb lines and mountains by the edge. The song stands on a legend in the map's corner, the cover in
/// a gilt frame sealed in wax, the numbers on a ribbon. Today's slices are a range of mountains, the busiest flagged.
class FantaziWidget extends WidgetDesign {
  FantaziWidget(super.dark, super.language);

  late final f = FantaziColors.from(null, _brightness(dark));

  static const _book = WidgetFont('Alegreya', 500);
  static const _bookItalic = WidgetFont('Alegreya', 400, true);
  static const _caps = WidgetFont('AlegreyaSC', 700);

  void _map(Canvas canvas, Size size, double u, {required Path sea, int seed = 7}) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, fill(f.paper));
    // Old paper: soft blotches and specks, browner at the edges
    final random = seeded(seed);
    for (var k = 0; k < 26; k++) {
      final at = Offset(random() * size.width, random() * size.height);
      canvas.drawCircle(at, (10 + random() * 26) * u, soft((random() < 0.5 ? f.ink : f.paper2).withValues(alpha: 0.05), 8));
    }
    specks(canvas, rect, f.mapInk, (size.width * size.height / 60).round(), seed + 1, max: 0.6, alpha: 0.18);
    canvas.drawPath(sea, fill(f.mapWash));
    // The coast drawn again and again further out, as engravers hatched it
    for (var k = 1; k <= 3; k++) {
      canvas.save();
      canvas.translate(k * 2.4 * u, k * 2.4 * u);
      canvas.drawPath(sea, stroke(f.mapInk.withValues(alpha: 0.38 - k * 0.09), 0.7));
      canvas.restore();
    }
    canvas.drawPath(sea, stroke(f.mapInk.withValues(alpha: 0.85), 1.2));
    vignette(canvas, rect, mix(f.ink, f.paper, 0.4).withValues(alpha: dark ? 0.55 : 0.35), from: 0.5);
  }

  /// The map's border: two rules with the scale's alternating bars between them
  void _border(Canvas canvas, Size size, double u) {
    final outer = widgetBox(size).deflate(4 * u);
    final inner = widgetBox(size, widgetRadius - 4 * u).deflate(9 * u);
    canvas.drawDRRect(outer, inner, fill(f.paper2));
    canvas.drawRRect(outer, stroke(f.mapInk, 1.2));
    canvas.drawRRect(inner, stroke(f.mapInk, 0.8));
    final bar = fill(f.mapInk.withValues(alpha: 0.85));
    final step = 10 * u;
    for (var x = widgetRadius; x < size.width - widgetRadius - step; x += step * 2) {
      canvas.drawRect(Rect.fromLTWH(x, 4 * u + 1, step, 4 * u), bar);
      canvas.drawRect(Rect.fromLTWH(x + step, size.height - 8 * u - 1, step, 4 * u), bar);
    }
    for (var y = widgetRadius; y < size.height - widgetRadius - step; y += step * 2) {
      canvas.drawRect(Rect.fromLTWH(4 * u + 1, y, 4 * u, step), bar);
      canvas.drawRect(Rect.fromLTWH(size.width - 8 * u - 1, y + step, 4 * u, step), bar);
    }
  }

  void _compass(Canvas canvas, Offset c, double r, Size size, double u) {
    // The rhumb lines out across the map
    for (var k = 0; k < 16; k++) {
      final a = k * math.pi / 8;
      canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * size.width * 1.5, stroke(f.mapInk.withValues(alpha: 0.13), 0.6));
    }
    canvas.drawCircle(c, r * 0.78, fill(f.mapFill.withValues(alpha: 0.85)));
    canvas.drawCircle(c, r * 0.78, stroke(f.mapInk, 0.9));
    canvas.drawCircle(c, r * 0.68, stroke(f.mapInk, 0.5));
    for (var k = 0; k < 8; k++) {
      final a = -math.pi / 2 + k * math.pi / 4;
      final long = k.isEven ? r : r * 0.62;
      final tip = c + Offset(math.cos(a), math.sin(a)) * long;
      final left = c + Offset(math.cos(a - math.pi / 2), math.sin(a - math.pi / 2)) * r * 0.16;
      final right = c + Offset(math.cos(a + math.pi / 2), math.sin(a + math.pi / 2)) * r * 0.16;
      final north = k == 0;
      canvas.drawPath(Path()..moveTo(c.dx, c.dy)..lineTo(tip.dx, tip.dy)..lineTo(left.dx, left.dy)..close(), fill(north ? f.rubric : f.mapInk));
      canvas.drawPath(Path()..moveTo(c.dx, c.dy)..lineTo(tip.dx, tip.dy)..lineTo(right.dx, right.dy)..close(), fill(f.mapFill));
      canvas.drawPath(Path()..moveTo(left.dx, left.dy)..lineTo(tip.dx, tip.dy)..lineTo(right.dx, right.dy)..close(), stroke(f.mapInk, 0.7));
    }
    canvas.drawCircle(c, r * 0.1, fill(f.rubric));
    words(canvas, say('N', 'K'), letters(_caps, 8 * u, f.mapInk), c + Offset(0, -r - 10 * u), align: TextAlign.center);
  }

  void _waves(Canvas canvas, List<Offset> at, double u) {
    for (final c in at) {
      for (var k = 0; k < 2; k++) {
        final o = c + Offset(k * 7 * u, 0);
        canvas.drawPath(
          Path()
            ..moveTo(o.dx - 3 * u, o.dy)
            ..quadraticBezierTo(o.dx, o.dy - 2.6 * u, o.dx + 3 * u, o.dy),
          stroke(f.mapInk.withValues(alpha: 0.6), 0.8),
        );
      }
    }
  }

  void _trees(Canvas canvas, Offset at, double u, int count, int seed) {
    final random = seeded(seed);
    for (var k = 0; k < count; k++) {
      final c = at + Offset(random() * 26 * u, random() * 10 * u);
      canvas.drawLine(c, c + Offset(0, 4 * u), stroke(f.mapInk, 0.8));
      canvas.drawCircle(c, 2.6 * u, fill(f.mapFill));
      canvas.drawCircle(c, 2.6 * u, stroke(f.mapInk, 0.8));
    }
  }

  /// A legend: the paper, its washed band between two rules and a star on each corner
  void _legend(Canvas canvas, Rect r, double u) {
    canvas.drawRect(r.shift(Offset(1.5 * u, 2 * u)), fill(f.ink.withValues(alpha: 0.18)));
    canvas.drawRect(r, fill(f.paper2));
    canvas.drawRect(r.deflate(3.25 * u), stroke(f.wash, 5 * u));
    canvas.drawRect(r.deflate(0.75), stroke(f.border, 1.5));
    canvas.drawRect(r.deflate(6.5 * u), stroke(f.border, 0.75));
    for (final corner in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      paintCompassStar(canvas, corner + Offset(corner.dx == r.left ? 0.75 : -0.75, corner.dy == r.top ? 0.75 : -0.75), 7 * u, f);
    }
  }

  void _ribbon(Canvas canvas, Rect r, double u) {
    final tail = 11 * u, drop = 5 * u;
    final back = mix(f.paper2, f.ink, 0.18);
    for (final left in [true, false]) {
      final x = left ? r.left : r.right;
      final out = left ? -tail : tail;
      final end = Path()
        ..moveTo(x + (left ? 6 * u : -6 * u), r.top + drop)
        ..lineTo(x + out, r.top + drop)
        ..lineTo(x + out + (left ? 5 * u : -5 * u), r.center.dy + drop)
        ..lineTo(x + out, r.bottom + drop)
        ..lineTo(x + (left ? 6 * u : -6 * u), r.bottom + drop)
        ..close();
      canvas.drawPath(end, fill(back));
      canvas.drawPath(end, stroke(f.mapInk, 0.9));
      final fold = Path()
        ..moveTo(x, r.bottom)
        ..lineTo(x + (left ? 6 * u : -6 * u), r.bottom + drop)
        ..lineTo(x + (left ? 6 * u : -6 * u), r.bottom)
        ..close();
      canvas.drawPath(fold, fill(mix(back, f.ink, 0.35)));
    }
    final band = Path()
      ..moveTo(r.left, r.top)
      ..quadraticBezierTo(r.center.dx, r.top - 2.5 * u, r.right, r.top)
      ..lineTo(r.right, r.bottom)
      ..quadraticBezierTo(r.center.dx, r.bottom - 2.5 * u, r.left, r.bottom)
      ..close();
    canvas.drawPath(band, fill(f.paper2));
    canvas.drawPath(band, stroke(f.mapInk, 1));
    canvas.drawLine(Offset(r.center.dx, r.top + 5 * u), Offset(r.center.dx, r.bottom - 5 * u), stroke(f.border, 0.75));
    paintCompassStar(canvas, Offset(r.center.dx, r.center.dy - 1 * u), 4.5 * u, f);
  }

  void _giltFrame(Canvas canvas, Rect cover, double u) {
    final outer = cover.inflate(7 * u);
    canvas.drawRect(outer.shift(Offset(2 * u, 3 * u)), fill(f.ink.withValues(alpha: 0.3)));
    canvas.drawRect(outer, diagonal(outer, [f.giltA, f.giltB, f.giltA, f.giltB], const [0, 0.4, 0.7, 1]));
    canvas.drawRect(outer.deflate(1), stroke(const Color(0x66FFF6D6), 0.8));
    final bead = fill(mix(f.giltA, Colors.white, 0.35));
    for (var x = outer.left + 5 * u; x < outer.right - 3 * u; x += 5 * u) {
      canvas.drawCircle(Offset(x, outer.top + 3.5 * u), 0.9 * u, bead);
      canvas.drawCircle(Offset(x, outer.bottom - 3.5 * u), 0.9 * u, bead);
    }
    for (var y = outer.top + 5 * u; y < outer.bottom - 3 * u; y += 5 * u) {
      canvas.drawCircle(Offset(outer.left + 3.5 * u, y), 0.9 * u, bead);
      canvas.drawCircle(Offset(outer.right - 3.5 * u, y), 0.9 * u, bead);
    }
    canvas.drawRect(cover.inflate(1.2), fill(f.ink));
    // The frame waiting for its picture: a sketch of hills under a star
    canvas.drawRect(cover, fill(f.mapFill));
    canvas.save();
    canvas.clipRect(cover);
    final base = cover.bottom - cover.height * 0.18;
    for (final (x, wide, tall) in [(0.05, 0.5, 0.42), (0.42, 0.62, 0.55), (0.25, 0.42, 0.3)]) {
      final left = cover.left + cover.width * x, right = left + cover.width * wide;
      final peak = Offset((left + right) / 2, base - cover.height * tall);
      canvas.drawPath(Path()..moveTo(left, base)..lineTo(peak.dx, peak.dy)..lineTo(right, base)..close(), fill(f.mapFill));
      for (var k = 1; k < 5; k++) {
        final t = k / 5;
        canvas.drawLine(Offset(peak.dx + (right - peak.dx) * t * 0.9, peak.dy + (base - peak.dy) * t * 0.9), Offset(peak.dx + (right - peak.dx) * t * 0.3, base),
            stroke(f.mapInk.withValues(alpha: 0.6), 0.6));
      }
      canvas.drawPath(Path()..moveTo(left, base)..lineTo(peak.dx, peak.dy)..lineTo(right, base), stroke(f.mapInk, 1));
    }
    canvas.drawLine(Offset(cover.left, base), Offset(cover.right, base), stroke(f.mapInk, 1));
    dashed(canvas, Offset(cover.left + 4 * u, base + 7 * u), Offset(cover.right - 4 * u, base + 4 * u), stroke(f.rubric, 1), dash: 2 * u, gap: 2 * u);
    canvas.restore();
    paintCompassStar(canvas, Offset(cover.center.dx, cover.top + cover.height * 0.28), 8 * u, f);
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final side = math.min(h - 78 * u, w * 0.28);
    final cover = Rect.fromLTWH(w - 21 * u - side, 21 * u, side, side);
    final legend = Rect.fromLTRB(20 * u, 18 * u, cover.left - 20 * u, h - 66 * u);
    final ribbon = Rect.fromLTRB(legend.left + 10 * u, h - 52 * u, legend.right - 10 * u, h - 22 * u);
    final half = ribbon.width / 2;
    final sea = Path()
      ..moveTo(w * 0.5, h)
      ..cubicTo(w * 0.58, h * 0.86, w * 0.66, h * 0.8, w * 0.72, h * 0.74)
      ..cubicTo(w * 0.8, h * 0.66, w * 0.92, h * 0.7, w, h * 0.6)
      ..lineTo(w, h)
      ..close();
    final inner = legend.deflate(13 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _map(canvas, size, u, sea: sea);
        _compass(canvas, Offset(cover.center.dx - 4 * u, h - 38 * u), 19 * u, size, u);
        _waves(canvas, [Offset(w * 0.9, h * 0.8), Offset(w * 0.8, h * 0.92), Offset(w * 0.96, h * 0.92)], u);
        _trees(canvas, Offset(w * 0.46, 14 * u), u, 5, 8);
        // A red dotted road over the land
        dashedPath(
          canvas,
          Path()
            ..moveTo(legend.right + 4 * u, legend.bottom - 6 * u)
            ..quadraticBezierTo(legend.right + 18 * u, h - 40 * u, cover.left - 4 * u, h - 30 * u),
          stroke(f.rubric, 1.2),
          dash: 2.5 * u,
          gap: 2.5 * u,
        );
        _border(canvas, size, u);
        _legend(canvas, legend, u);
        _ribbon(canvas, ribbon, u);
        _giltFrame(canvas, cover, u);
      },
      top: (canvas) {
        canvas.save();
        canvas.translate(cover.left - 14 * u, cover.bottom - 15 * u);
        SealPainter(f).paint(canvas, Size(28 * u, 28 * u));
        canvas.restore();
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(inner.left, inner.top, inner.width, 10 * u), _caps, 9.5 * u, f.rubric,
            spacing: 1 * u, textCase: TextCase.lower, min: 7 * u),
        TextSpot('title', Rect.fromLTWH(inner.left, inner.top + 14 * u, inner.width, 19 * u), _book, 17.5 * u, f.ink, min: 12.5 * u),
        TextSpot('artist', Rect.fromLTWH(inner.left, inner.top + 36 * u, inner.width, 15 * u), _bookItalic, 13.5 * u, f.ink2, min: 10.5 * u),
        TextSpot('todayLabel', Rect.fromLTWH(ribbon.left + 6 * u, ribbon.top + 4 * u, half - 16 * u, 9 * u), _caps, 8.4 * u, f.rubric,
            align: TextAlign.center, spacing: 0.8 * u, textCase: TextCase.lower),
        TextSpot('todayValue', Rect.fromLTWH(ribbon.left + 6 * u, ribbon.top + 14 * u, half - 16 * u, 13 * u), _book, 12.5 * u, f.ink,
            align: TextAlign.center, min: 9 * u),
        TextSpot('streakLabel', Rect.fromLTWH(ribbon.left + half + 10 * u, ribbon.top + 4 * u, half - 16 * u, 9 * u), _caps, 8.4 * u, f.rubric,
            align: TextAlign.center, spacing: 0.8 * u, textCase: TextCase.lower),
        TextSpot('streakValue', Rect.fromLTWH(ribbon.left + half + 10 * u, ribbon.top + 14 * u, half - 16 * u, 13 * u), _book, 12.5 * u, f.ink,
            align: TextAlign.center, min: 9 * u),
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final legend = Rect.fromLTRB(18 * u, 17 * u, w - 18 * u, 80 * u);
    final bars = Rect.fromLTRB(24 * u, 92 * u, w - 24 * u, h - 22 * u);
    final sea = Path()
      ..moveTo(w * 0.62, 0)
      ..cubicTo(w * 0.72, h * 0.18, w * 0.86, h * 0.1, w, h * 0.3)
      ..lineTo(w, 0)
      ..close();
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _map(canvas, size, u, sea: sea, seed: 9);
        // The road the range stands on, and a tuft of grass here and there
        dashed(canvas, Offset(bars.left - 6 * u, bars.bottom + 4 * u), Offset(bars.right + 6 * u, bars.bottom + 4 * u), stroke(f.rubric, 1.2),
            dash: 2.5 * u, gap: 2.5 * u);
        canvas.drawLine(Offset(bars.left - 8 * u, bars.bottom + 0.5), Offset(bars.right + 8 * u, bars.bottom + 0.5), stroke(f.mapInk, 1));
        _waves(canvas, [Offset(w * 0.86, h * 0.08), Offset(w * 0.93, h * 0.17)], u);
        _border(canvas, size, u);
        _legend(canvas, legend, u);
      },
      bars: BarSpot(
        area: bars,
        gap: -7 * u,
        mode: BarMode.stretch,
        minHeight: 8 * u,
        capHeight: 11 * u,
        emptyHeight: 5 * u,
        full: (canvas, size, peak) {
          final w = size.width;
          final hill = Path()..moveTo(0.6, size.height)..lineTo(w / 2, 0.6)..lineTo(w - 0.6, size.height)..close();
          canvas.drawPath(hill, fill(peak ? f.washSolid : f.mapFill));
          for (var k = 1; k < 6; k++) {
            final t = k / 6;
            canvas.drawLine(Offset(w / 2 + w * 0.5 * t * 0.95, size.height * t * 0.95), Offset(w / 2 + w * 0.5 * t * 0.2, size.height),
                stroke(f.mapInk.withValues(alpha: 0.55), 0.6));
          }
          canvas.drawPath(Path()..moveTo(0.6, size.height)..lineTo(w / 2, 0.6)..lineTo(w - 0.6, size.height), stroke(f.mapInk, 1.1));
          // A cap of snow on the high ones
          canvas.drawPath(
            Path()
              ..moveTo(size.width / 2, 0)
              ..lineTo(size.width / 2 - size.width * 0.16, size.height * 0.16)
              ..lineTo(size.width / 2, size.height * 0.12)
              ..lineTo(size.width / 2 + size.width * 0.16, size.height * 0.16)
              ..close(),
            fill(f.mapInk.withValues(alpha: 0.75)),
          );
        },
        cap: (canvas, size, peak) {
          if (!peak) return;
          final x = size.width / 2;
          canvas.drawLine(Offset(x, size.height), Offset(x, 0), stroke(f.mapInk, 1));
          canvas.drawPath(Path()..moveTo(x, 0)..lineTo(x + 8 * u, 2.5 * u)..lineTo(x, 5 * u)..close(), fill(f.rubric));
        },
        empty: (canvas, size) {
          final c = Offset(size.width / 2, size.height);
          for (final a in [-0.5, 0.0, 0.5]) {
            canvas.drawLine(c, c + Offset(math.sin(a) * 5 * u, -math.cos(a) * 5 * u), stroke(f.mapInk, 0.8));
          }
        },
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(legend.left + 12 * u, legend.top + 11 * u, legend.width - 24 * u, 10 * u), _caps, 9.5 * u, f.rubric,
            align: TextAlign.center, spacing: 1 * u, textCase: TextCase.lower),
        TextSpot('todayValue', Rect.fromLTWH(legend.left + 10 * u, legend.top + 23 * u, legend.width - 20 * u, 21 * u), _book, 20 * u, f.ink,
            align: TextAlign.center, min: 13 * u),
        TextSpot('todayPlays', Rect.fromLTWH(legend.left + 12 * u, legend.top + 46 * u, legend.width - 24 * u, 12 * u), _bookItalic, 11.5 * u, f.ink2,
            align: TextAlign.center, min: 9 * u),
      ],
    );
  }
}
