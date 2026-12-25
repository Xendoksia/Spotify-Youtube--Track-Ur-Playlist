/// The home screen widgets of the retro layouts (WİDGET TEMA PLANI v2, part 3): Pixel, Cassette, Hi-Fi, Ticket,
/// Jukebox, Zine, Board, Teletext, Jazz and Record Shop
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layouts/bilet.dart';
import '../../layouts/caz.dart';
import '../../layouts/fanzin.dart';
import '../../layouts/hifi.dart';
import '../../layouts/jukebox.dart';
import '../../layouts/kaset.dart';
import '../../layouts/pano.dart';
import '../../layouts/pixel.dart';
import '../../layouts/plak.dart';
import '../../layouts/tele.dart';
import 'kit.dart';
import 'spec.dart';

Brightness _brightness(bool dark) => dark ? Brightness.dark : Brightness.light;

/// A small picture drawn from rows of X's, a square of [q] for each
void _pixelArt(Canvas canvas, List<String> rows, Offset at, double q, Color color) {
  final paint = fill(color);
  for (final (y, row) in rows.indexed) {
    for (var x = 0; x < row.length; x++) {
      if (row[x] == 'X') canvas.drawRect(Rect.fromLTWH(at.dx + x * q, at.dy + y * q, q, q), paint);
    }
  }
}

/// The Pixel layout: an eight-bit game's scene, a sky dithered into the ground and grass at the foot, the cover in
/// big pixels in a stepped frame, the song in a dialog box with its cursor and the numbers in two more with a heart
/// and a note. Today's slices are stacks of blocks.
class PixelWidget extends WidgetDesign {
  PixelWidget(super.dark, super.language);

  late final p = PixelColors.from(null, _brightness(dark));

  static const _px = WidgetFont('PixelifySans');
  static const _px6 = WidgetFont('PixelifySans', 600);
  static const _px7 = WidgetFont('PixelifySans', 700);

  static const _heart = ['.XX.XX.', 'XXXXXXX', 'XXXXXXX', '.XXXXX.', '..XXX..', '...X...'];
  static const _note = ['...XXX', '...X.X', '...X..', '.XXX..', 'XXXX..', '.XX...'];

  void _scene(Canvas canvas, Size size, double q) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, fill(p.ground));
    // The sky's band and its dithered edge, two checkered rows
    final band = 9 * q;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, band), fill(p.band));
    for (var row = 0; row < 3; row++) {
      for (var x = 0.0; x < size.width; x += q) {
        final on = row == 0 ? ((x / q).round() + row).isEven : row == 1 ? (x / q).round() % 3 == 0 : (x / q).round() % 5 == 0;
        if (on) canvas.drawRect(Rect.fromLTWH(x, band + row * q, q, q), fill(p.band));
      }
    }
    final random = seeded(31);
    if (dark) {
      for (var k = 0; k < 40; k++) {
        canvas.drawRect(Rect.fromLTWH((random() * size.width / q).floor() * q, (random() * size.height * 0.8 / q).floor() * q, q, q),
            fill(p.edge.withValues(alpha: 0.25 + random() * 0.5)));
      }
    } else {
      for (final (cx, cy) in [(0.62, 0.06), (0.9, 0.22), (0.3, 0.16)]) {
        _pixelArt(canvas, const ['..XXX...', '.XXXXXX.', 'XXXXXXXX'], Offset((size.width * cx / q).floor() * q, (size.height * cy / q).floor() * q), q,
            Colors.white.withValues(alpha: 0.85));
      }
    }
    // Grass and earth at the foot
    final ground = size.height - 7 * q;
    canvas.drawRect(Rect.fromLTWH(0, ground, size.width, size.height - ground), fill(p.dim));
    canvas.drawRect(Rect.fromLTWH(0, ground, size.width, 2 * q), fill(p.peak));
    canvas.drawRect(Rect.fromLTWH(0, ground + 2 * q, size.width, q), fill(p.mid));
    for (var x = 0.0; x < size.width; x += q * 3) {
      if (random() < 0.5) canvas.drawRect(Rect.fromLTWH(x, ground - q, q, q), fill(p.peak));
      if (random() < 0.3) canvas.drawRect(Rect.fromLTWH(x + q, ground + 4 * q + (random() * 2).floor() * q, q, q), fill(p.mid.withValues(alpha: 0.7)));
    }
  }

  /// A dialog box: notched corners in the edge color, a lit inner edge, a hard shadow
  void _box(Canvas canvas, Rect r, double q) {
    canvas.drawRect(Rect.fromLTRB(r.left + q, r.top + q, r.right + q, r.bottom + q), fill(Colors.black.withValues(alpha: dark ? 0.5 : 0.2)));
    final edge = fill(p.edge);
    canvas.drawRect(Rect.fromLTRB(r.left + q, r.top, r.right - q, r.bottom), edge);
    canvas.drawRect(Rect.fromLTRB(r.left, r.top + q, r.right, r.bottom - q), edge);
    final inner = Rect.fromLTRB(r.left + q, r.top + q, r.right - q, r.bottom - q);
    canvas.drawRect(inner, fill(p.surface));
    canvas.drawRect(Rect.fromLTWH(inner.left, inner.top, inner.width, q), fill(mix(p.surface, Colors.white, dark ? 0.12 : 0.8)));
    canvas.drawRect(Rect.fromLTWH(inner.left, inner.bottom - q, inner.width, q), fill(mix(p.surface, p.ink, 0.12)));
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final q = 2 * u;
    final w = size.width, h = size.height;
    final side = ((h - 66 * u) / q).floor() * q;
    final cover = Rect.fromLTWH(14 * u, 16 * u, side, side);
    final dialog = Rect.fromLTRB(cover.right + 14 * u, 12 * u, w - 12 * u, 12 * u + 74 * u);
    final statsTop = dialog.bottom + 10 * u;
    final statsBottom = h - 9 * q;
    final half = (dialog.width - 8 * u) / 2;
    final today = Rect.fromLTWH(dialog.left, statsTop, half, statsBottom - statsTop);
    final streak = Rect.fromLTWH(dialog.left + half + 8 * u, statsTop, half, statsBottom - statsTop);
    final inner = dialog.deflate(5 * q);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _scene(canvas, size, q);
        _box(canvas, cover.inflate(2 * q), q);
        // The picture's place before a song: a question block
        canvas.drawRect(cover, fill(p.mid));
        _pixelArt(canvas, const ['.XXXX.', 'XX..XX', '...XX.', '..XX..', '......', '..XX..'], cover.center - Offset(3 * q * 1.5, 3 * q * 1.5), q * 1.5, p.edge);
        _box(canvas, dialog, q);
        _box(canvas, today, q);
        _box(canvas, streak, q);
        // The dialog's cursor
        _pixelArt(canvas, const ['X..', 'XX.', 'XXX', 'XX.', 'X..'], Offset(inner.left, inner.top + 1 * u), q * 0.8, p.peak);
        _pixelArt(canvas, _note, Offset(today.left + 4 * q, today.center.dy - 3 * q), q, p.peak);
        _pixelArt(canvas, _heart, Offset(streak.left + 4 * q, streak.center.dy - 3 * q), q, const Color(0xFFE5484D));
      },
      live: (canvas) {
        _pixelArt(canvas, _note, Offset(cover.right - 4 * q, cover.top - 8 * q), q, p.peak);
        _pixelArt(canvas, _note, Offset(cover.right + 3 * q, cover.top - 4 * q), q * 0.8, p.edge);
      },
      cover: CoverSpot(cover, pixels: 28),
      texts: [
        TextSpot('caption', Rect.fromLTWH(inner.left + 5 * q, inner.top, inner.width - 5 * q, 10 * u), _px6, 8.8 * u, p.muted,
            active: p.peak, min: 7 * u),
        TextSpot('title', Rect.fromLTWH(inner.left, inner.top + 15 * u, inner.width, 17 * u), _px7, 16 * u, p.ink, min: 11 * u),
        TextSpot('artist', Rect.fromLTWH(inner.left, inner.top + 36 * u, inner.width, 13 * u), _px, 12.5 * u, p.muted, min: 10 * u),
        for (final (box, label, value) in [(today, 'todayLabel', 'todayValue'), (streak, 'streakLabel', 'streakValue')]) ...[
          TextSpot(label, Rect.fromLTWH(box.left + 13 * q, box.center.dy - 12 * u, box.width - 15 * q, 9 * u), _px6, 8 * u, p.muted),
          TextSpot(value, Rect.fromLTWH(box.left + 13 * q, box.center.dy - 1 * u, box.width - 15 * q, 14 * u), _px7, 13.5 * u, p.ink, min: 9 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final q = 2 * u;
    final w = size.width, h = size.height;
    final dialog = Rect.fromLTRB(10 * u, 10 * u, w - 10 * u, 68 * u);
    final inner = dialog.deflate(5 * q);
    final bars = Rect.fromLTRB(16 * u, 80 * u, w - 16 * u, h - 7 * q);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _scene(canvas, size, q);
        _box(canvas, dialog, q);
        _pixelArt(canvas, const ['X..', 'XX.', 'XXX', 'XX.', 'X..'], Offset(inner.left, inner.top + 1 * u), q * 0.8, p.peak);
      },
      bars: BarSpot(
        area: bars,
        gap: 5 * u,
        step: 4 * q,
        minHeight: 4 * q,
        emptyHeight: 2 * q,
        full: (canvas, size, peak) {
          final color = peak ? p.peak : p.mid;
          for (var y = size.height; y > 0; y -= 4 * q) {
            final block = Rect.fromLTWH(0, y - 3 * q, size.width, 3 * q);
            canvas.drawRect(block, fill(color));
            canvas.drawRect(Rect.fromLTWH(block.left, block.top, block.width, q * 0.5), fill(mix(color, Colors.white, 0.45)));
            canvas.drawRect(Rect.fromLTWH(block.left, block.bottom - q * 0.5, block.width, q * 0.5), fill(mix(color, Colors.black, 0.3)));
          }
        },
        empty: (canvas, size) => canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), fill(p.surface.withValues(alpha: 0.6))),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(inner.left + 5 * q, inner.top, inner.width - 5 * q, 10 * u), _px6, 9 * u, p.muted),
        TextSpot('todayValue', Rect.fromLTWH(inner.left, inner.top + 13 * u, inner.width, 19 * u), _px7, 18 * u, p.ink, min: 12 * u),
        TextSpot('todayPlays', Rect.fromLTWH(inner.left, inner.top + 33 * u, inner.width, 11 * u), _px, 10.5 * u, p.muted, min: 8 * u),
      ],
    );
  }
}

/// The Cassette layout: a mixtape's inlay card ruled in blue with a colored spine, the cover pasted on with tape
/// over a cassette's window and its two reels, the song written in ballpoint on the lines and the labels printed.
/// Today's slices are bars hatched by hand.
class KasetWidget extends WidgetDesign {
  KasetWidget(super.dark, super.language);

  late final k = KasetColors.from(null, _brightness(dark));

  static const _hand = WidgetFont('PatrickHand');
  static const _print = WidgetFont('SairaExtraCondensed', 700);

  void _card(Canvas canvas, Size size, double spine, double u, List<double> lines) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, fill(k.paper));
    fibres(canvas, rect, k.pencil.withValues(alpha: 0.12), (size.width * size.height / 40).round(), 4, length: 3, width: 0.4);
    for (final y in lines) {
      canvas.drawLine(Offset(spine, y), Offset(size.width, y), stroke(k.rule, 1));
    }
    canvas.drawLine(Offset(spine + 8 * u, 0), Offset(spine + 8 * u, size.height), stroke(const Color(0x66E06A6A), 0.8));
    // The spine in the tape's colors, its stripes and its print
    final band = Rect.fromLTWH(0, 0, spine, size.height);
    canvas.drawRect(band, fill(k.mood));
    canvas.save();
    canvas.clipRect(band);
    for (var y = -spine; y < size.height; y += 14 * u) {
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..lineTo(spine, y - spine * 0.6)
          ..lineTo(spine, y - spine * 0.6 + 5 * u)
          ..lineTo(0, y + 5 * u)
          ..close(),
        fill(k.mood2.withValues(alpha: 0.6)),
      );
    }
    canvas.restore();
    dashed(canvas, Offset(spine, 0), Offset(spine, size.height), stroke(k.shellEdge.withValues(alpha: 0.35), 0.8), dash: 3 * u, gap: 2 * u);
    if (spine > 18 * u) {
      words(canvas, 'SONGLOG  ·  C-90', letters(_print, 9 * u, k.label, spacing: 2 * u), Offset(spine / 2 - 5 * u, size.height - 14 * u), angle: -90);
    }
  }

  void _cassette(Canvas canvas, Rect r, double u) {
    final shell = RRect.fromRectAndRadius(r, Radius.circular(5 * u));
    canvas.drawRRect(shell.shift(Offset(0, 2 * u)), fill(Colors.black.withValues(alpha: 0.25)));
    canvas.drawRRect(shell, vertical(r, [mix(k.shell, Colors.white, 0.12), k.shell]));
    canvas.drawRRect(shell, stroke(k.shellEdge, 1));
    final window = RRect.fromRectAndRadius(Rect.fromCenter(center: r.center, width: r.width * 0.72, height: r.height * 0.5), Radius.circular(r.height * 0.25));
    canvas.drawRRect(window, fill(const Color(0xFF15161A)));
    final reel = math.min(r.height * 0.21, r.width * 0.13);
    for (final x in [r.left + r.width * 0.3, r.left + r.width * 0.7]) {
      final c = Offset(x, r.center.dy);
      canvas.drawCircle(c, reel * 1.25, fill(const Color(0xFF4A3426)));
      canvas.drawCircle(c, reel, fill(k.label));
      canvas.drawCircle(c, reel * 0.45, fill(const Color(0xFF15161A)));
      for (var t = 0; t < 6; t++) {
        final a = t * math.pi / 3;
        canvas.drawRect(Rect.fromCenter(center: c + Offset(math.cos(a), math.sin(a)) * reel * 0.38, width: reel * 0.18, height: reel * 0.18), fill(k.label));
      }
    }
    for (final corner in [r.topLeft + Offset(4 * u, 4 * u), r.topRight + Offset(-4 * u, 4 * u), r.bottomLeft + Offset(4 * u, -4 * u), r.bottomRight + Offset(-4 * u, -4 * u)]) {
      canvas.drawCircle(corner, 1.4 * u, fill(k.shellEdge));
    }
  }

  void _tape(Canvas canvas, Offset c, double degrees, double u) => turned(canvas, c, degrees, () {
        final r = Rect.fromCenter(center: c, width: 26 * u, height: 9 * u);
        canvas.drawRect(r, fill(const Color(0xA6F2E7C4)));
        canvas.drawRect(r, stroke(const Color(0x33000000), 0.5));
      });

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final spine = 26 * u;
    final side = math.min(86 * u, h - 82 * u);
    final cover = Rect.fromLTWH(w - 16 * u - side, 14 * u, side, side);
    final deck = Rect.fromLTRB(cover.left - 4 * u, cover.bottom + 10 * u, cover.right + 4 * u, h - 12 * u);
    final x0 = spine + 16 * u, x1 = cover.left - 14 * u;
    // The words sit on the card's lines: each line drawn under a baseline
    const caption = 10.0, title = 20.0, artist = 15.5, label = 9.5, value = 17.0;
    final titleSpot = TextSpot('title', Rect.fromLTWH(x0, 26 * u, x1 - x0, title * u), _hand, title * u, k.ink, min: 13 * u);
    final artistSpot = TextSpot('artist', Rect.fromLTWH(x0, 52 * u, x1 - x0, artist * u), _hand, artist * u, k.pencil, min: 11 * u);
    final rows = [h - 52 * u, h - 28 * u];
    final lines = [
      26 * u + titleSpot.metrics().$1 + 3 * u,
      52 * u + artistSpot.metrics().$1 + 3 * u,
      for (final top in rows) top + TextSpot('x', Rect.zero, _hand, value * u, k.ink).metrics().$1 + 3 * u,
    ];
    final labelW = 46 * u;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _card(canvas, size, spine, u, lines);
        _cassette(canvas, deck, u);
        canvas.drawRect(cover.inflate(4 * u).shift(Offset(1.5 * u, 2 * u)), fill(Colors.black.withValues(alpha: 0.18)));
        canvas.drawRect(cover.inflate(4 * u), fill(k.label));
        // The photo's place before a song: a pencil sketch of a cassette
        canvas.drawRect(cover, fill(mix(k.paper, k.mood, 0.15)));
        canvas.drawRRect(RRect.fromRectAndRadius(cover.deflate(cover.width * 0.2), Radius.circular(4 * u)), stroke(k.pencil, 1));
        for (final x in [0.38, 0.62]) {
          canvas.drawCircle(Offset(cover.left + cover.width * x, cover.center.dy), cover.width * 0.08, stroke(k.pencil, 1));
        }
      },
      top: (canvas) {
        _tape(canvas, cover.topLeft + Offset(4 * u, 2 * u), -32, u);
        _tape(canvas, cover.topRight + Offset(-4 * u, 2 * u), 32, u);
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(x0, 12 * u, x1 - x0, caption * u), _print, caption * u, k.mood,
            spacing: 1.2 * u, min: 8 * u),
        titleSpot,
        artistSpot,
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(x0, rows[index] + 6 * u, labelW, label * u), _print, label * u, k.muted, spacing: 1 * u, min: 7 * u),
          TextSpot(valueId, Rect.fromLTWH(x0 + labelW + 4 * u, rows[index], x1 - x0 - labelW - 4 * u, value * u), _hand, value * u, k.ink, min: 12 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final spine = 14 * u;
    final x0 = spine + 14 * u;
    final valueSpot = TextSpot('todayValue', Rect.fromLTWH(x0, 26 * u, w - x0 - 12 * u, 28 * u), _hand, 28 * u, k.ink, min: 17 * u);
    final playsSpot = TextSpot('todayPlays', Rect.fromLTWH(x0, 58 * u, w - x0 - 12 * u, 15 * u), _hand, 15 * u, k.pencil, min: 11 * u);
    final bars = Rect.fromLTRB(x0, 88 * u, w - 14 * u, h - 16 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _card(canvas, size, spine, u, [26 * u + valueSpot.metrics().$1 + 3 * u, 58 * u + playsSpot.metrics().$1 + 3 * u, bars.bottom + 1]);
      },
      bars: BarSpot(
        area: bars,
        gap: 6 * u,
        minHeight: 6 * u,
        emptyHeight: 3 * u,
        full: (canvas, size, peak) {
          final box = Rect.fromLTWH(1, 1, size.width - 2, size.height + 4);
          if (peak) canvas.drawRect(box, fill(k.mood.withValues(alpha: 0.45)));
          canvas.save();
          canvas.clipRect(box);
          for (var d = -size.width; d < size.height + size.width; d += 3 * u) {
            canvas.drawLine(Offset(0, d + size.width), Offset(size.width, d), stroke(k.ink.withValues(alpha: 0.55), 0.8));
          }
          canvas.restore();
          canvas.drawRect(box, stroke(k.ink, 1.1));
          canvas.drawRect(box.shift(const Offset(0.6, -0.5)), stroke(k.ink.withValues(alpha: 0.4), 0.6));
        },
        empty: (canvas, size) => canvas.drawLine(Offset(1, size.height / 2), Offset(size.width - 1, size.height / 2), stroke(k.pencil, 1)),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(x0, 12 * u, w - x0 - 12 * u, 10 * u), _print, 10 * u, k.mood, spacing: 1.4 * u),
        valueSpot,
        playsSpot,
      ],
    );
  }
}

/// The Hi-Fi layout: an eighties stereo's brushed metal front with screws, the cover in a recessed bezel, the song on
/// the display glass in dot matrix letters over a faint 888, transport buttons whose play key lights while a song
/// plays and the numbers on small displays under engraved labels. Today is a VU meter over an LED ladder.
class HifiWidget extends WidgetDesign {
  HifiWidget(super.dark, super.language);

  late final f = HifiColors.from(null, _brightness(dark));

  static const _dot = WidgetFont('Doto', 800);
  static const _engrave = WidgetFont('Michroma');

  List<Shadow> get _engraved => [Shadow(color: f.edgeHi, offset: const Offset(0, 0.7))];

  void _metal(Canvas canvas, Size size, double u) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, vertical(rect, [f.panel, f.panel2]));
    final random = seeded(13);
    for (var k = 0; k < size.height * 2.2; k++) {
      final y = random() * size.height;
      final x = random() * size.width;
      final light = random() < 0.5;
      canvas.drawLine(Offset(x, y), Offset(x + 30 * u + random() * 90 * u, y),
          stroke((light ? Colors.white : Colors.black).withValues(alpha: (dark ? 0.02 : 0.05) + random() * 0.05), 0.5));
    }
    canvas.drawRRect(widgetBox(size).deflate(0.8), stroke(f.edgeHi, 1.2));
    for (final c in [Offset(9 * u, 9 * u), Offset(size.width - 9 * u, 9 * u), Offset(9 * u, size.height - 9 * u), Offset(size.width - 9 * u, size.height - 9 * u)]) {
      _screw(canvas, c, 3 * u);
    }
  }

  void _screw(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(c, r, diagonal(Rect.fromCircle(center: c, radius: r), [mix(f.panel, Colors.white, 0.5), mix(f.panel2, Colors.black, 0.4)]));
    canvas.drawCircle(c, r, stroke(f.edgeLo, 0.6));
    canvas.drawLine(c + Offset(-r * 0.7, r * 0.3), c + Offset(r * 0.7, -r * 0.3), stroke(f.edgeLo, r * 0.35));
  }

  /// Cut into the metal: dark on its upper edge, lit on its lower
  void _recess(Canvas canvas, RRect box, double u) {
    canvas.drawRRect(box.inflate(1.5 * u), fill(f.edgeLo));
    canvas.drawRRect(box.inflate(1.5 * u).shift(Offset(0, 1.2 * u)), stroke(f.edgeHi, 1));
  }

  void _display(Canvas canvas, Rect r, double u, {String ghost = '8888888888888888'}) {
    final box = RRect.fromRectAndRadius(r, Radius.circular(3 * u));
    _recess(canvas, box, u);
    canvas.drawRRect(box, fill(f.dispBg));
    canvas.save();
    canvas.clipRRect(box);
    final style = letters(_dot, 11 * u, f.dispGhost);
    for (var y = r.top + 3 * u; y < r.bottom; y += 13 * u) {
      words(canvas, ghost, style, Offset(r.left + 4 * u, y));
    }
    canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.45), fill(Colors.white.withValues(alpha: 0.04)));
    canvas.restore();
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final side = math.min(86 * u, h - 66 * u);
    final cover = Rect.fromLTWH(16 * u, 16 * u, side, side);
    final display = Rect.fromLTRB(cover.right + 14 * u, 16 * u, w - 16 * u, 16 * u + 60 * u);
    final readoutTop = h - 16 * u - 24 * u;
    final half = (display.width - 10 * u) / 2;
    final buttonsY = display.bottom + 10 * u;
    final buttonW = (display.width - 3 * 6 * u) / 4;
    final play = Rect.fromLTWH(display.left + buttonW + 6 * u, buttonsY, buttonW, 13 * u);
    final led = Offset(cover.left + 6 * u, h - 22 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _metal(canvas, size, u);
        _recess(canvas, RRect.fromRectAndRadius(cover, Radius.circular(2 * u)), u);
        canvas.drawRect(cover, fill(f.dispBg));
        // Before a song: a turning disc drawn on the dark glass
        canvas.drawCircle(cover.center, cover.width * 0.32, stroke(f.dispInk.withValues(alpha: 0.4), 1));
        canvas.drawCircle(cover.center, cover.width * 0.08, fill(f.dispInk.withValues(alpha: 0.5)));
        _display(canvas, display, u);
        // The transport keys, the play key lit while a song plays
        final symbols = <void Function(Rect)>[
          (b) => canvas.drawPath(Path()..addPolygon([b.center + Offset(1 * u, -3 * u), b.center + Offset(-4 * u, 0), b.center + Offset(1 * u, 3 * u)], true)
            ..addPolygon([b.center + Offset(5 * u, -3 * u), b.center + Offset(0, 0), b.center + Offset(5 * u, 3 * u)], true), fill(f.engrave)),
          (b) => canvas.drawPath(Path()..addPolygon([b.center + Offset(-2.5 * u, -3.5 * u), b.center + Offset(3.5 * u, 0), b.center + Offset(-2.5 * u, 3.5 * u)], true), fill(f.engrave)),
          (b) => canvas.drawRect(Rect.fromCenter(center: b.center, width: 6 * u, height: 6 * u), fill(f.engrave)),
          (b) => canvas.drawPath(Path()..addPolygon([b.center + Offset(-1 * u, -3 * u), b.center + Offset(4 * u, 0), b.center + Offset(-1 * u, 3 * u)], true)
            ..addPolygon([b.center + Offset(-5 * u, -3 * u), b.center + Offset(0, 0), b.center + Offset(-5 * u, 3 * u)], true), fill(f.engrave)),
        ];
        for (var k = 0; k < 4; k++) {
          final b = Rect.fromLTWH(display.left + k * (buttonW + 6 * u), buttonsY, buttonW, 13 * u);
          final key = RRect.fromRectAndRadius(b, Radius.circular(2 * u));
          canvas.drawRRect(key.shift(Offset(0, 1.2 * u)), fill(f.edgeLo));
          canvas.drawRRect(key, vertical(b, [mix(f.panel, Colors.white, dark ? 0.1 : 0.5), f.panel2]));
          canvas.drawRRect(key, stroke(f.border, 0.7));
          symbols[k](b);
        }
        for (final x in [display.left, display.left + half + 10 * u]) {
          _display(canvas, Rect.fromLTWH(x, readoutTop, half, 24 * u), u, ghost: '88888888');
        }
        canvas.drawCircle(led, 2.4 * u, fill(f.ledOff));
        canvas.drawCircle(led, 2.4 * u, stroke(f.edgeLo, 0.8));
        words(canvas, 'SONGLOG', letters(_engrave, 7 * u, f.engrave, spacing: 1.6 * u).copyWith(shadows: _engraved), Offset(led.dx + 7 * u, led.dy - 4 * u));
      },
      live: (canvas) {
        canvas.drawCircle(led, 6 * u, soft(f.added.withValues(alpha: 0.6), 3 * u));
        canvas.drawCircle(led, 2.4 * u, fill(f.added));
        canvas.drawRRect(RRect.fromRectAndRadius(play, Radius.circular(2 * u)), fill(f.mood.withValues(alpha: 0.35)));
        canvas.drawPath(Path()..addPolygon([play.center + Offset(-2.5 * u, -3.5 * u), play.center + Offset(3.5 * u, 0), play.center + Offset(-2.5 * u, 3.5 * u)], true),
            fill(f.mood));
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(display.left + 7 * u, display.top + 6 * u, display.width - 14 * u, 9 * u), _dot, 9 * u,
            f.dispInk.withValues(alpha: 0.75), active: f.dispInk, spacing: 0.6 * u, min: 7 * u),
        TextSpot('title', Rect.fromLTWH(display.left + 7 * u, display.top + 19 * u, display.width - 14 * u, 16 * u), _dot, 15.5 * u, f.dispInk, min: 11 * u),
        TextSpot('artist', Rect.fromLTWH(display.left + 7 * u, display.top + 39 * u, display.width - 14 * u, 12 * u), _dot, 11.5 * u,
            f.dispInk.withValues(alpha: 0.8), min: 9 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(display.left + index * (half + 10 * u), readoutTop - 11 * u, half, 8 * u), _engrave, 6.6 * u, f.engrave,
              spacing: 1 * u, shadows: _engraved, min: 5.5 * u),
          TextSpot(valueId, Rect.fromLTWH(display.left + index * (half + 10 * u) + 6 * u, readoutTop + 6 * u, half - 12 * u, 13 * u), _dot, 13 * u,
              f.dispInk, min: 9 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final meter = Rect.fromLTRB(14 * u, 14 * u, w - 14 * u, 70 * u);
    final display = Rect.fromLTRB(14 * u, meter.bottom + 10 * u, w - 14 * u, meter.bottom + 36 * u);
    final bars = Rect.fromLTRB(18 * u, display.bottom + 10 * u, w - 18 * u, h - 14 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _metal(canvas, size, u);
        // The VU meter: its cream face, its scale with the red zone, its needle
        final face = RRect.fromRectAndRadius(meter, Radius.circular(3 * u));
        _recess(canvas, face, u);
        canvas.drawRRect(face, vertical(meter, [mix(f.vuFace, Colors.white, 0.25), f.vuFace]));
        final pivot = Offset(meter.center.dx, meter.bottom + meter.height * 0.55);
        final radius = meter.height * 1.05;
        canvas.save();
        canvas.clipRRect(face);
        final arc = Rect.fromCircle(center: pivot, radius: radius);
        canvas.drawArc(arc, -math.pi / 2 - 0.62, 0.86, false, stroke(f.vuInk, 1));
        canvas.drawArc(arc, -math.pi / 2 + 0.24, 0.38, false, stroke(f.vuRed, 2.6 * u));
        for (var k = 0; k <= 12; k++) {
          final a = -math.pi / 2 - 0.62 + k * 1.24 / 12;
          final inner = radius - (k.isEven ? 6 * u : 3.5 * u);
          canvas.drawLine(pivot + Offset(math.cos(a), math.sin(a)) * inner, pivot + Offset(math.cos(a), math.sin(a)) * radius,
              stroke(k > 8 ? f.vuRed : f.vuInk, 0.9));
        }
        final needle = -math.pi / 2 + 0.12;
        canvas.drawLine(pivot, pivot + Offset(math.cos(needle), math.sin(needle)) * (radius + 2 * u), stroke(f.vuInk, 1.2));
        canvas.restore();
        words(canvas, 'VU', letters(_engrave, 7 * u, f.vuInk), Offset(meter.right - 18 * u, meter.bottom - 13 * u));
        _display(canvas, display, u, ghost: '8888888888');
        // The ladder's frame
        canvas.drawLine(Offset(bars.left - 4 * u, bars.bottom + 2 * u), Offset(bars.right + 4 * u, bars.bottom + 2 * u), stroke(f.edgeLo, 1));
      },
      bars: BarSpot(
        area: bars,
        gap: 4 * u,
        step: 4 * u,
        minHeight: 4 * u,
        emptyHeight: 3 * u,
        full: (canvas, size, peak) {
          for (var y = size.height; y > 0; y -= 4 * u) {
            final share = 1 - y / size.height;
            final color = share > 0.82 ? f.vuRed : share > 0.6 ? const Color(0xFFE0A030) : (peak ? f.mood2 : f.mood);
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, y - 3 * u, size.width, 3 * u), Radius.circular(0.8 * u)), fill(color));
          }
        },
        empty: (canvas, size) => canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(0.8 * u)), fill(f.ledOff)),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(meter.left + 8 * u, meter.top + 6 * u, meter.width * 0.6, 8 * u), _engrave, 7 * u, f.vuInk, spacing: 1 * u),
        TextSpot('todayValue', Rect.fromLTWH(display.left + 7 * u, display.top + 5 * u, display.width - 14 * u, 17 * u), _dot, 16.5 * u, f.dispInk, min: 11 * u),
        TextSpot('todayPlays', Rect.fromLTWH(meter.left + 8 * u, meter.top + 18 * u, meter.width * 0.5, 8 * u), _engrave, 6.5 * u, f.vuInk, min: 5.5 * u),
      ],
    );
  }
}

/// The Ticket layout: the widget is a concert ticket, cut round its notches with a perforation before its stub, a
/// guilloche pattern on its stock, a printed header, the song's fields and the stub's time and barcode turned on
/// their side with a punched hole. Today is a ticket standing up, its slices a roll of stubs.
class BiletWidget extends WidgetDesign {
  BiletWidget(super.dark, super.language);

  late final b = BiletColors.from(null, _brightness(dark));

  static const _slab = WidgetFont('AlfaSlabOne');
  static const _cond = WidgetFont('BarlowCondensed', 600);
  static const _condBold = WidgetFont('BarlowCondensed', 700);
  static const _condLight = WidgetFont('BarlowCondensed', 500);
  static const _serial = WidgetFont('MartianMono');

  Path _ticket(Rect r, double radius, List<Offset> notches, double notch, {Offset? hole, double holeR = 0}) {
    var path = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));
    final cuts = Path();
    for (final c in notches) {
      cuts.addOval(Rect.fromCircle(center: c, radius: notch));
    }
    if (hole != null) cuts.addOval(Rect.fromCircle(center: hole, radius: holeR));
    path = Path.combine(PathOperation.difference, path, cuts);
    return path;
  }

  void _stock(Canvas canvas, Path ticket, Rect r, double u) {
    canvas.drawPath(ticket.shift(Offset(0, 2.5 * u)), soft(Colors.black.withValues(alpha: 0.35), 4));
    canvas.drawPath(ticket, fill(b.stock));
    canvas.save();
    canvas.clipPath(ticket);
    // The guilloche: waves of fine lines across the stock
    for (var k = 0; k < 18; k++) {
      final path = Path();
      for (var x = r.left; x <= r.right; x += 2) {
        final y = r.top + r.height * (k / 17) + math.sin(x / (9 * u) + k * 0.6) * 3.2 * u;
        x == r.left ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, stroke(b.stock2, 0.7));
    }
    canvas.restore();
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final r = Rect.fromLTRB(3 * u, 4 * u, w - 3 * u, h - 4 * u);
    final perf = r.left + r.width * 0.75;
    final band = Rect.fromLTRB(r.left, r.top, perf, r.top + 20 * u);
    final side = math.min(r.height - 20 * u - 22 * u, (perf - r.left) * 0.36);
    final cover = Rect.fromLTWH(r.left + 12 * u, band.bottom + 10 * u, side, side);
    final x0 = cover.right + 12 * u, x1 = perf - 12 * u;
    final fields = r.bottom - 40 * u;
    final half = (x1 - x0 - 8 * u) / 2;
    final stub = Rect.fromLTRB(perf, r.top, r.right, r.bottom);
    final hole = Offset(stub.center.dx, r.top + 16 * u);
    final ticket = _ticket(r, 8 * u, [Offset(perf, r.top), Offset(perf, r.bottom)], 8 * u, hole: hole, holeR: 4.5 * u);
    // The stub's words between its hole and its barcode
    final from = hole.dy + 8 * u, to = r.bottom - 42 * u;
    final length = to - from;
    final middle = (from + to) / 2;
    final column = (stub.width - 12 * u) / 2;
    return Composition(
      size: size,
      chrome: (canvas) {
        _stock(canvas, ticket, r, u);
        canvas.save();
        canvas.clipPath(ticket);
        canvas.drawRect(band, fill(b.ink2));
        words(canvas, '★ ${say('ADMIT ONE', 'GİRİŞ BİLETİ')} ★', letters(_condBold, 9.5 * u, b.stock, spacing: 1.8 * u), Offset(band.left + 12 * u, band.top + 5 * u));
        canvas.restore();
        // The cover's frame, and the picture's place before a song: a star in the print's colors
        canvas.drawRect(cover.inflate(2 * u), fill(b.stock));
        canvas.drawRect(cover.inflate(2 * u), stroke(b.ink, 1));
        canvas.drawRect(cover, fill(b.stock2));
        canvas.drawPath(starPath(cover.center, cover.width * 0.28, cover.width * 0.12), fill(b.ink2.withValues(alpha: 0.6)));
        // The fields' rules
        dashed(canvas, Offset(x0, fields - 4 * u), Offset(x1, fields - 4 * u), stroke(b.perf, 1), dash: 2 * u, gap: 2 * u);
        canvas.drawLine(Offset(x0 + half + 4 * u, fields), Offset(x0 + half + 4 * u, r.bottom - 10 * u), stroke(b.perf, 1));
        // The perforation, and the stub's barcode
        for (var y = r.top + 12 * u; y < r.bottom - 10 * u; y += 6 * u) {
          canvas.drawCircle(Offset(perf, y), 1.4 * u, fill(b.perf));
        }
        final bars = barcodeBars('SONGLOG');
        final codeTop = r.bottom - 12 * u - 26 * u;
        for (final (x, width) in bars) {
          if (x > 90) break;
          canvas.drawRect(Rect.fromLTWH(stub.left + 10 * u + x / 90 * (stub.width - 20 * u), codeTop, width * 0.5 * u, 26 * u), fill(b.ink));
        }
        canvas.drawCircle(hole, 4.5 * u, stroke(b.perf, 1));
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(band.right - 130 * u, band.top + 5 * u, 118 * u, 10 * u), _condBold, 9.5 * u, b.stock,
            align: TextAlign.right, spacing: 1 * u, min: 7.5 * u),
        TextSpot('title', Rect.fromLTWH(x0, band.bottom + 10 * u, x1 - x0, 17 * u), _slab, 15.5 * u, b.ink, min: 11 * u),
        TextSpot('artist', Rect.fromLTWH(x0, band.bottom + 31 * u, x1 - x0, 14 * u), _cond, 13 * u, b.ink2, min: 10 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(x0 + index * (half + 8 * u), fields + 1 * u, half, 9 * u), _condLight, 8.5 * u, b.muted, spacing: 1.2 * u),
          TextSpot(valueId, Rect.fromLTWH(x0 + index * (half + 8 * u), fields + 12 * u, half, 16 * u), _condBold, 16 * u, b.ink, min: 11 * u),
        ],
        TextSpot('state', Rect.fromCenter(center: Offset(stub.left + 6 * u + column / 2, middle), width: length, height: 11 * u),
            _condBold, 10 * u, b.ink2, align: TextAlign.center, angle: -90, spacing: 1 * u, min: 7 * u),
        TextSpot('clock', Rect.fromCenter(center: Offset(stub.left + 6 * u + column * 1.5, middle), width: length, height: 12 * u),
            _serial, 11 * u, b.ink, align: TextAlign.center, angle: -90, min: 8 * u),
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final r = Rect.fromLTRB(6 * u, 3 * u, w - 6 * u, h - 3 * u);
    final perf = r.top + r.height * 0.58;
    final band = Rect.fromLTRB(r.left, r.top, r.right, r.top + 22 * u);
    final ticket = _ticket(r, 8 * u, [Offset(r.left, perf), Offset(r.right, perf)], 7 * u);
    final bars = Rect.fromLTRB(r.left + 14 * u, perf + 9 * u, r.right - 14 * u, r.bottom - 10 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        _stock(canvas, ticket, r, u);
        canvas.save();
        canvas.clipPath(ticket);
        canvas.drawRect(band, fill(b.ink2));
        canvas.restore();
        for (var x = r.left + 12 * u; x < r.right - 10 * u; x += 6 * u) {
          canvas.drawCircle(Offset(x, perf), 1.4 * u, fill(b.perf));
        }
      },
      bars: BarSpot(
        area: bars,
        gap: 5 * u,
        step: 5 * u,
        minHeight: 5 * u,
        emptyHeight: 2 * u,
        full: (canvas, size, peak) {
          for (var y = size.height; y > 0; y -= 5 * u) {
            final stubRect = Rect.fromLTWH(0, y - 4 * u, size.width, 4 * u);
            canvas.drawRect(stubRect, fill(peak ? b.mood : b.ink2.withValues(alpha: 0.85)));
            canvas.drawCircle(stubRect.centerLeft, 1.2 * u, fill(b.stock));
            canvas.drawCircle(stubRect.centerRight, 1.2 * u, fill(b.stock));
          }
        },
        empty: (canvas, size) => dashed(canvas, Offset(0, size.height / 2), Offset(size.width, size.height / 2), stroke(b.perf, 1), dash: 2 * u, gap: 2 * u),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(band.left + 8 * u, band.top + 6 * u, band.width - 16 * u, 10 * u), _condBold, 10 * u, b.stock,
            align: TextAlign.center, spacing: 2 * u),
        TextSpot('todayValue', Rect.fromLTWH(r.left + 8 * u, band.bottom + 10 * u, r.width - 16 * u, 22 * u), _slab, 20 * u, b.ink,
            align: TextAlign.center, min: 13 * u),
        TextSpot('todayPlays', Rect.fromLTWH(r.left + 8 * u, band.bottom + 36 * u, r.width - 16 * u, 13 * u), _cond, 12.5 * u, b.ink2,
            align: TextAlign.center, min: 9 * u),
      ],
    );
  }
}

/// The Jukebox layout: a fifties jukebox's front in chrome with bubbling tubes at its sides, the cover in a chrome
/// porthole (a 45 waiting there before a song), the song on a selection strip under a lit plate that says what plays
/// and the numbers on lit glass. Today's slices are bubble tubes under an arch of light.
class JukeboxWidget extends WidgetDesign {
  JukeboxWidget(super.dark, super.language);

  late final j = JukeboxColors.from(null, _brightness(dark));

  static const _script = WidgetFont('Shrikhand');
  static const _heavy = WidgetFont('ArchivoBlack');
  static const _narrow = WidgetFont('ArchivoNarrow', 700);
  static const _narrowSemi = WidgetFont('ArchivoNarrow', 600);
  static const _stripInk = Color(0xFF1E1B22);

  static const _chromeColors = [Color(0xFFF7F9FB), Color(0xFFAEB6C1), Color(0xFFFFFFFF), Color(0xFF7D8691), Color(0xFFDDE2E8)];

  Paint _chrome(Rect r) => diagonal(r, _chromeColors);

  void _ground(Canvas canvas, Size size, double u) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, fill(j.ground));
    canvas.drawRect(rect, Paint()..shader = RadialGradient(center: const Alignment(0, -0.2), radius: 0.9, colors: [j.glow, j.ground]).createShader(rect));
    canvas.drawDRRect(widgetBox(size), widgetBox(size, widgetRadius - 5 * u).deflate(5 * u), _chrome(rect));
    canvas.drawRRect(widgetBox(size, widgetRadius - 5 * u).deflate(5 * u), stroke(Colors.black.withValues(alpha: 0.35), 1));
  }

  void _tube(Canvas canvas, Rect r, double u, int seed, {Color? color}) {
    final tube = RRect.fromRectAndRadius(r, Radius.circular(r.width / 2));
    canvas.drawRRect(tube, horizontal(r, [mix(color ?? j.mood, Colors.black, 0.25), mix(color ?? j.mood, Colors.white, 0.35), color ?? j.mood]));
    final random = seeded(seed);
    for (var y = r.bottom - 4 * u; y > r.top + 4 * u; y -= 5 * u + random() * 7 * u) {
      canvas.drawCircle(Offset(r.center.dx + (random() - 0.5) * r.width * 0.3, y), (0.8 + random() * 1.3) * u, stroke(Colors.white.withValues(alpha: 0.75), 0.8));
    }
    canvas.drawRRect(tube, stroke(Colors.white.withValues(alpha: 0.4), 0.8));
  }

  void _glass(Canvas canvas, Rect r, double u) {
    final box = RRect.fromRectAndRadius(r, Radius.circular(5 * u));
    canvas.drawRRect(box.inflate(2.5 * u), _chrome(r.inflate(2.5 * u)));
    canvas.drawRRect(box, vertical(r, [mix(j.glassBottom, Colors.black, 0.1), mix(j.glassBottom, Colors.black, 0.35)]));
    canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.32), topLeft: Radius.circular(5 * u), topRight: Radius.circular(5 * u)),
        fill(Colors.white.withValues(alpha: 0.1)));
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final radius = (h - 40 * u) / 2;
    final center = Offset(22 * u + radius, h / 2);
    final cover = Rect.fromCircle(center: center, radius: radius - 7 * u);
    final x0 = center.dx + radius + 14 * u, x1 = w - 26 * u;
    final plate = Rect.fromLTRB(x0, 16 * u, x1, 36 * u);
    final strip = Rect.fromLTRB(x0, plate.bottom + 7 * u, x1, plate.bottom + 51 * u);
    final glassTop = strip.bottom + 9 * u;
    final half = (x1 - x0 - 8 * u) / 2;
    final tubes = [Rect.fromLTWH(w - 19 * u, 22 * u, 8 * u, h - 44 * u)];
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _ground(canvas, size, u);
        for (final (index, tube) in tubes.indexed) {
          _tube(canvas, tube, u, index + 3);
        }
        // The porthole: a chrome ring round a 45 waiting on the turntable
        canvas.drawCircle(center, radius, _chrome(Rect.fromCircle(center: center, radius: radius)));
        canvas.drawCircle(center, radius - 5.5 * u, fill(Colors.black.withValues(alpha: 0.6)));
        canvas.drawCircle(center, radius - 7 * u, fill(const Color(0xFF141416)));
        for (var g = radius - 10 * u; g > radius * 0.42; g -= 2.2 * u) {
          canvas.drawCircle(center, g, stroke(Colors.white.withValues(alpha: 0.05), 0.6));
        }
        canvas.drawCircle(center, radius * 0.36, fill(j.mood));
        canvas.drawCircle(center, radius * 0.14, fill(j.ground));
        // The plate saying what plays, and the selection strip
        final plateBox = RRect.fromRectAndRadius(plate, Radius.circular(plate.height / 2));
        canvas.drawRRect(plateBox.inflate(2 * u), _chrome(plate.inflate(2 * u)));
        canvas.drawRRect(plateBox, fill(_stripInk));
        canvas.drawRect(strip.inflate(2 * u), _chrome(strip.inflate(2 * u)));
        canvas.drawRect(strip, fill(j.strip));
        canvas.drawRect(Rect.fromLTWH(strip.left, strip.top, strip.width, 3 * u), fill(j.mood));
        canvas.drawRect(Rect.fromLTWH(strip.left, strip.bottom - 3 * u, strip.width, 3 * u), fill(j.mood));
        final code = Rect.fromLTWH(strip.left + 5 * u, strip.center.dy - 9 * u, 20 * u, 18 * u);
        canvas.drawRRect(RRect.fromRectAndRadius(code, Radius.circular(3 * u)), fill(j.mood));
        words(canvas, 'A1', letters(_heavy, 9 * u, Colors.white), Offset(code.center.dx, code.top + 4 * u), align: TextAlign.center);
        for (final x in [x0, x0 + half + 8 * u]) {
          _glass(canvas, Rect.fromLTWH(x, glassTop, half, h - 18 * u - glassTop), u);
        }
      },
      top: (canvas) {
        // The porthole's glass catching the light
        canvas.drawArc(cover.deflate(4 * u), -2.6, 1.0, false, stroke(Colors.white.withValues(alpha: 0.35), 2 * u));
      },
      live: (canvas) {
        for (final tube in tubes) {
          canvas.drawRRect(RRect.fromRectAndRadius(tube.inflate(3 * u), Radius.circular(tube.width)), soft(j.mood.withValues(alpha: 0.55), 5 * u));
        }
        canvas.drawCircle(center, radius + 2 * u, stroke(j.mood.withValues(alpha: 0.6), 2 * u));
      },
      cover: CoverSpot(cover, circle: true),
      texts: [
        TextSpot('caption', Rect.fromLTWH(plate.left + 10 * u, plate.top + 3 * u, plate.width - 20 * u, 14 * u), _script, 12 * u, j.strip,
            active: mix(j.mood2, Colors.white, 0.3), align: TextAlign.center, textCase: TextCase.sentence, min: 9 * u,
            shadows: [Shadow(color: j.mood.withValues(alpha: 0.8), blurRadius: 6 * u)]),
        TextSpot('title', Rect.fromLTWH(strip.left + 31 * u, strip.top + 8 * u, strip.width - 37 * u, 15 * u), _narrow, 14.5 * u, _stripInk, min: 10.5 * u),
        TextSpot('artist', Rect.fromLTWH(strip.left + 31 * u, strip.top + 25 * u, strip.width - 37 * u, 12 * u), _narrowSemi, 11.5 * u,
            const Color(0xFF55505C), min: 9 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(x0 + index * (half + 8 * u) + 7 * u, glassTop + 4 * u, half - 14 * u, 9 * u), _narrowSemi, 8.5 * u,
              Colors.white.withValues(alpha: 0.85), spacing: 1 * u),
          TextSpot(valueId, Rect.fromLTWH(x0 + index * (half + 8 * u) + 7 * u, glassTop + 15 * u, half - 14 * u, 14 * u), _heavy, 13 * u, Colors.white,
              min: 9 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final plate = Rect.fromLTRB(16 * u, 14 * u, w - 16 * u, 34 * u);
    final glass = Rect.fromLTRB(16 * u, plate.bottom + 9 * u, w - 16 * u, plate.bottom + 48 * u);
    final bars = Rect.fromLTRB(20 * u, glass.bottom + 12 * u, w - 20 * u, h - 14 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _ground(canvas, size, u);
        // The arch of light behind the tubes, its rays from the floor
        final foot = Offset(size.width / 2, size.height);
        for (var k = 0; k < 14; k++) {
          final a = math.pi + (k + 0.5) * math.pi / 14;
          canvas.drawPath(
            Path()
              ..moveTo(foot.dx, foot.dy)
              ..lineTo(foot.dx + math.cos(a - 0.05) * h, foot.dy + math.sin(a - 0.05) * h)
              ..lineTo(foot.dx + math.cos(a + 0.05) * h, foot.dy + math.sin(a + 0.05) * h)
              ..close(),
            fill(j.mood.withValues(alpha: k.isEven ? 0.16 : 0.06)),
          );
        }
        final plateBox = RRect.fromRectAndRadius(plate, Radius.circular(plate.height / 2));
        canvas.drawRRect(plateBox.inflate(2 * u), _chrome(plate.inflate(2 * u)));
        canvas.drawRRect(plateBox, fill(_stripInk));
        _glass(canvas, glass, u);
      },
      bars: BarSpot(
        area: bars,
        gap: 6 * u,
        minHeight: 8 * u,
        capHeight: 5 * u,
        emptyHeight: 4 * u,
        full: (canvas, size, peak) => _tube(canvas, Rect.fromLTWH(0, 0, size.width, size.height + size.width), u, peak ? 9 : 5, color: peak ? j.mood2 : j.mood),
        cap: (canvas, size, peak) {
          final r = Rect.fromLTWH(0, 0, size.width, size.height * 2);
          canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(size.width / 2)), _chrome(r));
        },
        empty: (canvas, size) => canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)), _chrome(Offset.zero & size)),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(plate.left + 10 * u, plate.top + 3 * u, plate.width - 20 * u, 14 * u), _script, 12 * u, j.strip,
            align: TextAlign.center, textCase: TextCase.sentence, shadows: [Shadow(color: j.mood.withValues(alpha: 0.8), blurRadius: 6 * u)]),
        TextSpot('todayValue', Rect.fromLTWH(glass.left + 8 * u, glass.top + 7 * u, glass.width - 16 * u, 19 * u), _heavy, 18 * u, Colors.white,
            align: TextAlign.center, min: 12 * u),
        TextSpot('todayPlays', Rect.fromLTWH(glass.left + 8 * u, glass.top + 27 * u, glass.width - 16 * u, 10 * u), _narrowSemi, 10 * u,
            Colors.white.withValues(alpha: 0.85), align: TextAlign.center),
      ],
    );
  }
}

/// The Zine layout: a photocopied page, toner specks and a dark streak at its edge, the cover a grey photocopy
/// taped on at a tilt, the title on a cut out scrap, the artist in marker over a highlighter stroke, a label maker's
/// strip saying what plays and the numbers big and underlined on another scrap. Today's slices are highlighter strokes.
class FanzinWidget extends WidgetDesign {
  FanzinWidget(super.dark, super.language);

  late final f = FanzinColors.from(null, _brightness(dark));

  static const _cut = WidgetFont('Anton');
  static const _marker = WidgetFont('SedgwickAve');

  void _copy(Canvas canvas, Size size, double u) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, fill(f.ground));
    specks(canvas, rect, f.ink, (size.width * size.height / 14).round(), 21, max: 0.6, alpha: 0.35);
    canvas.drawRect(Rect.fromLTWH(0, 0, 10 * u, size.height), horizontal(Rect.fromLTWH(0, 0, 10 * u, size.height), [f.ink.withValues(alpha: 0.35), f.ink.withValues(alpha: 0)]));
    final random = seeded(5);
    for (var k = 0; k < 4; k++) {
      final x = random() * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x + 3 * u, size.height), stroke(f.ink.withValues(alpha: 0.06), 1.5));
    }
  }

  /// A scrap of paper cut with scissors: its edges a little uneven
  void _scrap(Canvas canvas, Rect r, double degrees, double u, int seed) => turned(canvas, r.center, degrees, () {
        final random = seeded(seed);
        final points = <Offset>[];
        void edge(Offset a, Offset b, int count) {
          for (var k = 0; k < count; k++) {
            final t = k / count;
            final normal = Offset(-(b - a).dy, (b - a).dx) / (b - a).distance;
            points.add(Offset.lerp(a, b, t)! + normal * (random() - 0.5) * 2.4 * u);
          }
        }

        edge(r.topLeft, r.topRight, 8);
        edge(r.topRight, r.bottomRight, 4);
        edge(r.bottomRight, r.bottomLeft, 8);
        edge(r.bottomLeft, r.topLeft, 4);
        final path = Path()..addPolygon(points, true);
        canvas.drawPath(path.shift(Offset(1.5 * u, 2 * u)), fill(Colors.black.withValues(alpha: dark ? 0.6 : 0.22)));
        canvas.drawPath(path, fill(f.paper));
      });

  void _tape(Canvas canvas, Offset c, double degrees, double u) => turned(canvas, c, degrees, () {
        canvas.drawRect(Rect.fromCenter(center: c, width: 28 * u, height: 9 * u), fill(f.tape));
      });

  void _squiggle(Canvas canvas, Offset from, double width, double u) {
    final path = Path()..moveTo(from.dx, from.dy);
    for (var x = 0.0; x <= width; x += 4 * u) {
      path.lineTo(from.dx + x, from.dy + (((x / (4 * u)).round()).isEven ? -1.2 : 1.2) * u);
    }
    canvas.drawPath(path, stroke(f.mood, 2.2 * u)..strokeCap = StrokeCap.round);
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final side = math.min(h - 50 * u, w * 0.3);
    final cover = Rect.fromLTWH(18 * u, 20 * u, side, side);
    final x0 = cover.right + 22 * u, x1 = w - 16 * u;
    final label = Rect.fromLTWH(x0, 12 * u, math.min(132 * u, x1 - x0), 15 * u);
    final titleScrap = Rect.fromLTRB(x0 - 6 * u, 32 * u, x1, 62 * u);
    final stats = Rect.fromLTRB(x0 - 4 * u, h - 58 * u, x1 + 2 * u, h - 12 * u);
    final half = (stats.width - 20 * u) / 2;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _copy(canvas, size, u);
        // The photo pasted on, a halftone of nothing before a song
        turned(canvas, cover.center, -4, () {
          canvas.drawRect(cover.inflate(6 * u).shift(Offset(2 * u, 3 * u)), fill(Colors.black.withValues(alpha: dark ? 0.6 : 0.25)));
          canvas.drawRect(cover.inflate(6 * u), fill(f.paper));
          canvas.drawRect(cover, fill(mix(f.paper, f.ink, 0.25)));
          for (var y = cover.top + 3 * u; y < cover.bottom; y += 4 * u) {
            for (var x = cover.left + 3 * u; x < cover.right; x += 4 * u) {
              canvas.drawCircle(Offset(x, y), (0.4 + 1.2 * (y - cover.top) / cover.height) * u, fill(f.ink.withValues(alpha: 0.5)));
            }
          }
        });
        // The label maker's strip
        turned(canvas, label.center, -1.5, () => canvas.drawRect(label, fill(f.ink)));
        _scrap(canvas, titleScrap, 1.5, u, 3);
        // The highlighter stroke under the artist's name
        canvas.drawRect(Rect.fromLTWH(x0, 68 * u, (x1 - x0) * 0.62, 12 * u), fill(f.mood.withValues(alpha: 0.6)));
        _scrap(canvas, stats, -1.2, u, 8);
        _squiggle(canvas, Offset(stats.left + 10 * u, stats.bottom - 7 * u), half * 0.75, u);
        _squiggle(canvas, Offset(stats.left + half + 20 * u, stats.bottom - 7 * u), half * 0.75, u);
        // Doodles: a star, two marks
        canvas.drawPath(starPath(Offset(w - 22 * u, 20 * u), 8 * u, 3.4 * u), stroke(f.ink, 1.4)..strokeJoin = StrokeJoin.round);
        words(canvas, '!!', letters(_marker, 16 * u, f.ink), Offset(cover.right + 4 * u, cover.bottom - 6 * u), angle: 8);
      },
      top: (canvas) {
        _tape(canvas, Offset(cover.left + 2 * u, cover.top - 3 * u), -38, u);
        _tape(canvas, Offset(cover.right - 2 * u, cover.top - 3 * u), 32, u);
      },
      cover: CoverSpot(cover, angle: -4, mono: true),
      texts: [
        TextSpot('caption', label.deflate(2.5 * u).translate(2 * u, 1 * u), _cut, 9.5 * u, f.paper, spacing: 1.4 * u, angle: -1.5, min: 7 * u),
        TextSpot('title', Rect.fromLTWH(titleScrap.left + 8 * u, titleScrap.top + 6 * u, titleScrap.width - 16 * u, 20 * u), _cut, 19.5 * u, f.ink,
            textCase: TextCase.upper, angle: 1.5, min: 13 * u),
        TextSpot('artist', Rect.fromLTWH(x0 + 2 * u, 66 * u, x1 - x0 - 2 * u, 15 * u), _marker, 14.5 * u, f.ink, min: 11 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(stats.left + 10 * u + index * (half + 10 * u), stats.top + 6 * u, half, 11 * u), _marker, 10.5 * u, f.muted,
              textCase: TextCase.lower, angle: -1.2),
          TextSpot(valueId, Rect.fromLTWH(stats.left + 10 * u + index * (half + 10 * u), stats.top + 18 * u, half, 20 * u), _cut, 19 * u, f.ink,
              min: 12 * u, angle: -1.2),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final scrap = Rect.fromLTRB(12 * u, 12 * u, w - 12 * u, 78 * u);
    final bars = Rect.fromLTRB(20 * u, 92 * u, w - 20 * u, h - 20 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _copy(canvas, size, u);
        _scrap(canvas, scrap, -2, u, 6);
        _squiggle(canvas, Offset(scrap.left + 12 * u, scrap.top + 50 * u), scrap.width * 0.5, u);
        // The hand drawn floor and its arrow
        final floor = Path()..moveTo(bars.left - 6 * u, bars.bottom + 3 * u);
        for (var x = bars.left; x <= bars.right + 6 * u; x += 8 * u) {
          floor.lineTo(x, bars.bottom + 3 * u + ((x / (8 * u)).round().isEven ? 0.8 : -0.8) * u);
        }
        canvas.drawPath(floor, stroke(f.ink, 1.4)..strokeCap = StrokeCap.round);
        canvas.drawPath(Path()..moveTo(bars.right + 1 * u, bars.bottom - 1 * u)..lineTo(bars.right + 6 * u, bars.bottom + 3 * u)..lineTo(bars.right + 1 * u, bars.bottom + 7 * u),
            stroke(f.ink, 1.4));
      },
      bars: BarSpot(
        area: bars,
        gap: 6 * u,
        mode: BarMode.stretch,
        minHeight: 8 * u,
        emptyHeight: 7 * u,
        full: (canvas, size, peak) {
          final random = seeded(peak ? 4 : 2);
          final top = Path()..moveTo(0, size.height);
          top.lineTo(0, 4 * u);
          for (var x = 0.0; x <= size.width; x += size.width / 4) {
            top.lineTo(x, (random() * 4) * u);
          }
          top
            ..lineTo(size.width, size.height)
            ..close();
          canvas.drawPath(top, fill((peak ? f.mood : mix(f.mood, f.ground, 0.2)).withValues(alpha: 0.85)));
          if (peak) canvas.drawPath(top, stroke(f.ink, 1.2));
        },
        empty: (canvas, size) {
          final c = size.center(Offset.zero);
          canvas.drawLine(c + Offset(-3 * u, -3 * u), c + Offset(3 * u, 3 * u), stroke(f.ink, 1.3));
          canvas.drawLine(c + Offset(3 * u, -3 * u), c + Offset(-3 * u, 3 * u), stroke(f.ink, 1.3));
        },
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(scrap.left + 12 * u, scrap.top + 7 * u, scrap.width - 24 * u, 12 * u), _marker, 12 * u, f.muted,
            textCase: TextCase.lower, angle: -2),
        TextSpot('todayValue', Rect.fromLTWH(scrap.left + 12 * u, scrap.top + 20 * u, scrap.width - 24 * u, 27 * u), _cut, 26 * u, f.ink,
            angle: -2, min: 15 * u),
        TextSpot('todayPlays', Rect.fromLTWH(scrap.left + 12 * u + scrap.width * 0.5 + 6 * u, scrap.top + 47 * u, scrap.width * 0.5 - 30 * u, 12 * u), _marker,
            11 * u, f.ink, angle: -2, min: 8 * u),
      ],
    );
  }
}

/// The Board layout: an airport's departure board in its housing, column heads in condensed capitals, the song's name
/// on split flaps, the state lit in amber with its lamp and the time on amber flaps, the numbers on flaps along the
/// foot with a lamp line under each row. Today's slices are columns of lit cells.
class PanoWidget extends WidgetDesign {
  PanoWidget(super.dark, super.language);

  late final p = PanoColors.from(null, _brightness(dark));

  static const _flap = WidgetFont('BigShouldersDisplay', 800);
  static const _label = WidgetFont('SairaCondensed', 600);

  Cells _cells(double width, double height) => Cells(width: width, height: height, gap: 1.5, top: p.flapHi, bottom: p.flapLo, split: p.split, radius: 1.5);

  void _board(Canvas canvas, Size size, Rect board, double u) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, vertical(rect, [p.groundTop, p.ground]));
    final box = RRect.fromRectAndRadius(board, Radius.circular(10 * u));
    canvas.drawRRect(box.shift(Offset(0, 1.5 * u)), fill(Colors.black.withValues(alpha: 0.3)));
    canvas.drawRRect(box, fill(p.board));
    canvas.drawRRect(box, stroke(p.border, 1));
    for (final c in [board.topLeft + Offset(6 * u, 6 * u), board.topRight + Offset(-6 * u, 6 * u), board.bottomLeft + Offset(6 * u, -6 * u), board.bottomRight + Offset(-6 * u, -6 * u)]) {
      canvas.drawCircle(c, 1.4 * u, fill(p.border));
    }
  }

  void _lamps(Canvas canvas, double left, double right, double y, double u, int lit) {
    var k = 0;
    for (var x = left; x < right; x += 5 * u, k++) {
      canvas.drawCircle(Offset(x, y), 1.1 * u, fill(k < lit ? p.lamp : p.grid));
    }
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final board = Rect.fromLTRB(6 * u, 6 * u, w - 6 * u, h - 6 * u);
    final head = board.top + 8 * u;
    final side = math.min(64 * u, h - 104 * u);
    final cover = Rect.fromLTWH(board.left + 10 * u, head + 14 * u, side, side);
    final x0 = cover.right + 10 * u, x1 = board.right - 10 * u;
    final titleTop = head + 14 * u;
    final stateTop = titleTop + 42 * u;
    final clockW = 5 * (10 * u + 1.5) - 1.5;
    final statsTop = math.max(cover.bottom, stateTop + 16 * u) + 10 * u;
    final half = (board.width - 20 * u - 10 * u) / 2;
    final lamp = Offset(x0 + 3 * u, stateTop + 6 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _board(canvas, size, board, u);
        final head2 = letters(_label, 7.5 * u, p.muted, spacing: 1.4 * u);
        words(canvas, say('SONG', 'ŞARKI'), head2, Offset(x0, head));
        words(canvas, say('TIME', 'SAAT'), head2, Offset(x1, head), align: TextAlign.right);
        canvas.drawLine(Offset(board.left + 10 * u, head + 11 * u), Offset(board.right - 10 * u, head + 11 * u), stroke(p.border, 1));
        canvas.drawRect(cover.inflate(1.5 * u), fill(p.split));
        canvas.drawRect(cover, vertical(cover, [p.flapHi, p.flapLo]));
        canvas.drawRect(Rect.fromLTWH(cover.left, cover.center.dy - 0.5, cover.width, 1), fill(p.split));
        words(canvas, '♪', letters(_flap, cover.height * 0.45, p.muted), Offset(cover.center.dx, cover.center.dy - cover.height * 0.3), align: TextAlign.center);
        canvas.drawCircle(lamp, 3.4 * u, fill(p.grid));
        canvas.drawCircle(lamp, 3.4 * u, stroke(p.border, 0.8));
        _lamps(canvas, x0, x1, titleTop + 24 * u, u, 3);
        _lamps(canvas, board.left + 10 * u, board.right - 10 * u, board.bottom - 8 * u, u, 6);
      },
      live: (canvas) {
        canvas.drawCircle(lamp, 7 * u, soft(p.amber.withValues(alpha: 0.6), 3 * u));
        canvas.drawCircle(lamp, 3.4 * u, fill(p.amber));
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('title', Rect.fromLTWH(x0, titleTop, x1 - x0, 19 * u), _flap, 14 * u, p.letter, cells: _cells(10.5 * u, 19 * u)),
        TextSpot('artist', Rect.fromLTWH(x0, titleTop + 27 * u, x1 - x0, 12 * u), _label, 12 * u, p.muted, min: 9.5 * u),
        TextSpot('state', Rect.fromLTWH(x0 + 11 * u, stateTop + 1 * u, x1 - x0 - 11 * u - clockW - 6 * u, 11 * u), _label, 10.5 * u, p.muted,
            active: p.amber, spacing: 1 * u, min: 8 * u),
        TextSpot('clock', Rect.fromLTWH(x1 - clockW, stateTop - 3 * u, clockW + 1, 17 * u), _flap, 12 * u, p.amber, cells: _cells(10 * u, 17 * u)),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(board.left + 10 * u + index * (half + 10 * u), statsTop, half, 8 * u), _label, 7.5 * u, p.muted, spacing: 1.4 * u),
          TextSpot(valueId, Rect.fromLTWH(board.left + 10 * u + index * (half + 10 * u), statsTop + 11 * u, half, 17 * u), _flap, 12 * u, p.letter,
              cells: _cells(9.5 * u, 17 * u)),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final board = Rect.fromLTRB(6 * u, 6 * u, w - 6 * u, h - 6 * u);
    final bars = Rect.fromLTRB(board.left + 10 * u, board.top + 76 * u, board.right - 10 * u, board.bottom - 14 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _board(canvas, size, board, u);
        canvas.drawLine(Offset(board.left + 10 * u, board.top + 20 * u), Offset(board.right - 10 * u, board.top + 20 * u), stroke(p.border, 1));
        _lamps(canvas, board.left + 10 * u, board.right - 10 * u, board.bottom - 7 * u, u, 4);
      },
      bars: BarSpot(
        area: bars,
        gap: 4 * u,
        step: 6.5 * u,
        minHeight: 6.5 * u,
        emptyHeight: 5 * u,
        full: (canvas, size, peak) {
          for (var y = size.height; y > 0; y -= 6.5 * u) {
            final cell = RRect.fromRectAndRadius(Rect.fromLTWH(0, y - 5 * u, size.width, 5 * u), Radius.circular(1 * u));
            canvas.drawRRect(cell, fill(peak ? p.amber : p.lamp));
            canvas.drawRect(Rect.fromLTWH(0, y - 5 * u, size.width, 1 * u), fill(Colors.white.withValues(alpha: 0.25)));
          }
        },
        empty: (canvas, size) => canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(1 * u)), stroke(p.border, 1)),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(board.left + 10 * u, board.top + 8 * u, board.width - 20 * u, 9 * u), _label, 8.5 * u, p.muted, spacing: 1.6 * u),
        TextSpot('todayValue', Rect.fromLTWH(board.left + 10 * u, board.top + 26 * u, board.width - 20 * u, 24 * u), _flap, 16 * u, p.letter,
            cells: _cells(11.5 * u, 24 * u)),
        TextSpot('todayPlays', Rect.fromLTWH(board.left + 10 * u, board.top + 56 * u, board.width - 20 * u, 12 * u), _label, 11 * u, p.amber, spacing: 0.6 * u),
      ],
    );
  }
}

/// The Teletext layout: a television's teletext page on its black screen, page number and time across the top, the
/// title double height on a band of the page's teletext color, the numbers as an index with dotted leaders, the
/// four fastext keys along the foot and scan lines over all. Today's slices are separated mosaic blocks.
class TeleWidget extends WidgetDesign {
  TeleWidget(super.dark, super.language);

  final t = TeleColors.from(null);

  static const _tele = WidgetFont('VT323');

  void _screen(Canvas canvas, Size size, double u, String page) {
    canvas.drawRect(Offset.zero & size, fill(Colors.black));
    final head = letters(_tele, 13 * u, Colors.white);
    words(canvas, page, head, Offset(10 * u, 6 * u));
    words(canvas, 'SONGLOG', head.copyWith(color: teleYellow), Offset(46 * u, 6 * u));
    // The fastext keys
    final keys = [(teleRed, say('Today', 'Bugün')), (teleGreen, say('Top', 'Liste')), (teleYellow, say('Discover', 'Keşfet')), (teleCyan, say('Friends', 'Dostlar'))];
    final slot = (size.width - 20 * u) / keys.length;
    for (final (index, (color, word)) in keys.indexed) {
      words(canvas, word, letters(_tele, 13 * u, color), Offset(10 * u + index * slot, size.height - 19 * u));
    }
  }

  void _scan(Canvas canvas, Size size, double u) {
    for (var y = 0.0; y < size.height; y += 2 * u) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 0.7 * u), fill(Colors.black.withValues(alpha: 0.22)));
    }
    vignette(canvas, Offset.zero & size, Colors.black.withValues(alpha: 0.5), from: 0.6);
  }

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final side = math.min(84 * u, h - 74 * u);
    final cover = Rect.fromLTWH(w - 12 * u - side, 26 * u, side, side);
    final x0 = 10 * u, x1 = cover.left - 10 * u;
    final band = Rect.fromLTRB(0, 24 * u, x1, 52 * u);
    final rows = [h - 52 * u, h - 38 * u];
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _screen(canvas, size, u, 'P100');
        canvas.drawRect(band, fill(t.tt));
        // Mosaic blocks framing the picture, separated as teletext draws them
        final block = 4 * u;
        for (var x = cover.left - block - 1 * u; x < cover.right + block; x += block + 1 * u) {
          canvas.drawRect(Rect.fromLTWH(x, cover.top - block - 1 * u, block, block), fill(t.tt));
          canvas.drawRect(Rect.fromLTWH(x, cover.bottom + 1 * u, block, block), fill(t.tt));
        }
        canvas.drawRect(cover, fill(teleBlue));
        words(canvas, '?', letters(_tele, cover.height * 0.6, Colors.white), Offset(cover.center.dx, cover.top + cover.height * 0.15), align: TextAlign.center);
        // The index's dotted leaders
        for (final y in rows) {
          for (var x = x0 + 48 * u; x < x1 - 62 * u; x += 4 * u) {
            canvas.drawRect(Rect.fromLTWH(x, y + 9 * u, 1.5 * u, 1.5 * u), fill(Colors.white.withValues(alpha: 0.6)));
          }
        }
      },
      top: (canvas) => _scan(canvas, size, u),
      cover: CoverSpot(cover),
      texts: [
        TextSpot('clock', Rect.fromLTWH(x1 - 60 * u, 6 * u, 60 * u, 13 * u), _tele, 13 * u, Colors.white, align: TextAlign.right),
        TextSpot('title', Rect.fromLTWH(x0, band.top + 2 * u, band.width - x0 - 6 * u, 25 * u), _tele, 25 * u, Colors.black, min: 17 * u),
        TextSpot('artist', Rect.fromLTWH(x0, band.bottom + 4 * u, x1 - x0, 16 * u), _tele, 16 * u, teleCyan, min: 12 * u),
        TextSpot('state', Rect.fromLTWH(x0, band.bottom + 20 * u, x1 - x0, 14 * u), _tele, 14 * u, teleGreen, active: teleYellow, min: 11 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(x0, rows[index], 46 * u, 15 * u), _tele, 15 * u, Colors.white, min: 11 * u),
          TextSpot(valueId, Rect.fromLTWH(x1 - 62 * u, rows[index], 62 * u, 15 * u), _tele, 15 * u, teleYellow, align: TextAlign.right, min: 11 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final band = Rect.fromLTRB(0, 24 * u, w, 54 * u);
    final bars = Rect.fromLTRB(12 * u, 82 * u, w - 12 * u, h - 26 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _screen(canvas, size, u, 'P101');
        canvas.drawRect(band, fill(t.tt));
      },
      top: (canvas) => _scan(canvas, size, u),
      bars: BarSpot(
        area: bars,
        gap: 4 * u,
        step: 6 * u,
        minHeight: 6 * u,
        emptyHeight: 3 * u,
        full: (canvas, size, peak) {
          for (var y = size.height; y > 0; y -= 6 * u) {
            canvas.drawRect(Rect.fromLTWH(0, y - 4.5 * u, size.width / 2 - 0.8 * u, 4.5 * u), fill(peak ? teleYellow : t.tt));
            canvas.drawRect(Rect.fromLTWH(size.width / 2 + 0.8 * u, y - 4.5 * u, size.width / 2 - 0.8 * u, 4.5 * u), fill(peak ? teleYellow : t.tt));
          }
        },
        empty: (canvas, size) => canvas.drawRect(Offset.zero & size, fill(teleBlue)),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(w - 72 * u, 6 * u, 62 * u, 13 * u), _tele, 13 * u, Colors.white, align: TextAlign.right),
        TextSpot('todayValue', Rect.fromLTWH(10 * u, band.top + 2 * u, w - 20 * u, 27 * u), _tele, 27 * u, Colors.black, min: 18 * u),
        TextSpot('todayPlays', Rect.fromLTWH(10 * u, band.bottom + 5 * u, w - 20 * u, 16 * u), _tele, 16 * u, teleCyan, min: 12 * u),
      ],
    );
  }
}

/// The Jazz layout: a sixties record sleeve in flat blocks, a block of the page's color holding the cover with a
/// disc of the second color rising behind, the title tall and condensed, small spaced lowercase labels, a thick rule
/// and "stereo" in the corner. Today's slices are thick square columns.
class CazWidget extends WidgetDesign {
  CazWidget(super.dark, super.language);

  late final c = CazColors.from(null, _brightness(dark));

  static const _tall = WidgetFont('LeagueGothic');
  static const _geo = WidgetFont('Jost');
  static const _geoSemi = WidgetFont('Jost', 600);

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final block = Rect.fromLTWH(0, 0, w * 0.4, h);
    final side = math.min(h - 40 * u, block.width - 30 * u);
    final cover = Rect.fromLTWH(16 * u, h - 18 * u - side, side, side);
    final x0 = block.right + 16 * u, x1 = w - 16 * u;
    final rule = 90 * u;
    final half = (x1 - x0 - 10 * u) / 2;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        canvas.drawRect(Offset.zero & size, fill(c.surface));
        specks(canvas, Offset.zero & size, c.text, (w * h / 30).round(), 4, max: 0.5, alpha: 0.12);
        canvas.drawRect(block, fill(c.block));
        canvas.drawCircle(Offset(block.right + 10 * u - side * 0.36, 16 * u), side * 0.36, fill(c.block2));
        canvas.drawRect(cover.inflate(1), fill(Colors.black.withValues(alpha: 0.25)));
        canvas.drawRect(cover, fill(mix(c.block, Colors.black, 0.3)));
        canvas.drawCircle(cover.center, cover.width * 0.3, fill(c.block2.withValues(alpha: 0.7)));
        canvas.drawRect(Rect.fromLTWH(x0, rule, x1 - x0, 5 * u), fill(c.block2));
        canvas.drawRect(Rect.fromLTWH(x0 + half + 5 * u, rule + 14 * u, 1.5 * u, h - rule - 30 * u), fill(c.grid));
        words(canvas, 'stereo', letters(_geoSemi, 7.5 * u, c.muted, spacing: 2 * u), Offset(x1, 12 * u), align: TextAlign.right);
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('caption', Rect.fromLTWH(x0, 12 * u, x1 - x0 - 54 * u, 9 * u), _geoSemi, 8 * u, c.muted, active: c.block,
            spacing: 1.6 * u, textCase: TextCase.lower, min: 6.5 * u),
        TextSpot('title', Rect.fromLTWH(x0, 26 * u, x1 - x0, 34 * u), _tall, 34 * u, c.text, textCase: TextCase.upper, min: 22 * u),
        TextSpot('artist', Rect.fromLTWH(x0, 66 * u, x1 - x0, 12 * u), _geoSemi, 10.5 * u, c.muted, spacing: 1.6 * u, textCase: TextCase.lower, min: 8 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(x0 + index * (half + 10 * u), rule + 14 * u, half, 10 * u), _geo, 8.5 * u, c.muted,
              spacing: 1.6 * u, textCase: TextCase.lower),
          TextSpot(valueId, Rect.fromLTWH(x0 + index * (half + 10 * u), rule + 27 * u, half, 26 * u), _tall, 26 * u, c.text, min: 17 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final bars = Rect.fromLTRB(16 * u, 96 * u, w - 16 * u, h - 18 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        canvas.drawRect(Offset.zero & size, fill(c.surface));
        canvas.drawCircle(Offset(w + 4 * u, -6 * u), 52 * u, fill(c.block2));
        canvas.drawRect(Rect.fromLTWH(0, h - 12 * u, w, 12 * u), fill(c.block));
        canvas.drawRect(Rect.fromLTWH(16 * u, 84 * u, 36 * u, 4 * u), fill(c.block));
      },
      bars: BarSpot(
        area: bars,
        gap: 6 * u,
        minHeight: 5 * u,
        emptyHeight: 2 * u,
        full: (canvas, size, peak) => canvas.drawRect(Offset.zero & size, fill(peak ? c.block : c.text)),
        empty: (canvas, size) => canvas.drawRect(Offset.zero & size, fill(c.grid)),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(16 * u, 16 * u, w * 0.55, 10 * u), _geoSemi, 8.5 * u, c.muted, spacing: 1.8 * u, textCase: TextCase.lower),
        TextSpot('todayValue', Rect.fromLTWH(16 * u, 30 * u, w - 32 * u, 36 * u), _tall, 36 * u, c.text, min: 22 * u),
        TextSpot('todayPlays', Rect.fromLTWH(60 * u, 81 * u, w - 76 * u, 10 * u), _geo, 9 * u, c.muted, spacing: 1.2 * u, textCase: TextCase.lower),
      ],
    );
  }
}

/// The Record Shop layout: a wooden shelf, the cover as a sleeve with its record half out showing its label and
/// grooves, a divider card with a tab saying what plays and the song handwritten, and a price tag on a string with the
/// numbers. Today's slices are records stacked in a crate.
class PlakWidget extends WidgetDesign {
  PlakWidget(super.dark, super.language);

  late final p = PlakColors.from(null, _brightness(dark));

  static const _sign = WidgetFont('Bungee');
  static const _hand = WidgetFont('Caveat');
  static const _tagInk = Color(0xFF2A1A0E);

  void _wood(Canvas canvas, Size size, double u) {
    final plank = 28 * u;
    final random = seeded(17);
    for (var y = 0.0, k = 0; y < size.height; y += plank, k++) {
      final r = Rect.fromLTWH(0, y, size.width, plank);
      canvas.drawRect(r, fill(k.isEven ? p.woodA : p.woodB));
      for (var g = 0; g < 4; g++) {
        final gy = y + plank * (0.2 + g * 0.2);
        final path = Path()..moveTo(0, gy);
        for (var x = 0.0; x <= size.width; x += 12 * u) {
          path.lineTo(x, gy + math.sin(x / (30 * u) + g + k) * 1.4 * u);
        }
        canvas.drawPath(path, stroke(p.woodLine.withValues(alpha: 0.35), 0.7));
      }
      if (random() < 0.7) {
        final c = Offset(random() * size.width, y + plank * (0.3 + random() * 0.4));
        canvas.drawOval(Rect.fromCenter(center: c, width: 8 * u, height: 3.5 * u), stroke(p.woodLine.withValues(alpha: 0.6), 0.8));
      }
      canvas.drawRect(Rect.fromLTWH(0, y + plank - 1.2 * u, size.width, 1.2 * u), fill(p.woodLine));
    }
  }

  void _record(Canvas canvas, Offset c, double r, double u) {
    canvas.drawCircle(c + Offset(1.5 * u, 2 * u), r, fill(Colors.black.withValues(alpha: 0.35)));
    canvas.drawCircle(c, r, fill(const Color(0xFF111112)));
    for (var g = r - 2 * u; g > r * 0.38; g -= 1.6 * u) {
      canvas.drawCircle(c, g, stroke(Colors.white.withValues(alpha: 0.05), 0.5));
    }
    for (final a in [-0.9, 2.2]) {
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..arcTo(Rect.fromCircle(center: c, radius: r - 1), a, 0.5, false)
          ..close(),
        fill(Colors.white.withValues(alpha: 0.06)),
      );
    }
    canvas.drawCircle(c, r * 0.34, fill(p.mood));
    canvas.drawCircle(c, r * 0.34, stroke(p.mood2, 1.4 * u));
    canvas.drawCircle(c, r * 0.05, fill(p.woodB));
  }

  /// A price tag, its end notched and punched for its string
  void _tag(Canvas canvas, Rect r, double degrees, double u) => turned(canvas, r.center, degrees, () {
        final notch = 10 * u;
        final path = Path()
          ..moveTo(r.left + notch, r.top)
          ..lineTo(r.right, r.top)
          ..lineTo(r.right, r.bottom)
          ..lineTo(r.left + notch, r.bottom)
          ..lineTo(r.left, r.center.dy)
          ..close();
        canvas.drawPath(path.shift(Offset(1.5 * u, 2 * u)), fill(Colors.black.withValues(alpha: 0.3)));
        canvas.drawPath(path, fill(p.talk));
        canvas.drawPath(path, stroke(_tagInk.withValues(alpha: 0.4), 0.8));
        canvas.drawCircle(Offset(r.left + notch * 0.9, r.center.dy), 2.2 * u, fill(p.woodB));
        canvas.drawCircle(Offset(r.left + notch * 0.9, r.center.dy), 2.2 * u, stroke(_tagInk.withValues(alpha: 0.5), 0.8));
        canvas.drawPath(
          Path()
            ..moveTo(r.left + notch * 0.9, r.center.dy)
            ..quadraticBezierTo(r.left - 10 * u, r.center.dy - 14 * u, r.left - 18 * u, r.top - 6 * u),
          stroke(const Color(0xFFEDE4D0), 1),
        );
      });

  @override
  Composition compose(WidgetKind kind, Size size) => kind == WidgetKind.main ? _main(size) : _today(size);

  Composition _main(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final side = math.min(h - 50 * u, w * 0.32);
    final cover = Rect.fromLTWH(14 * u, (h - side) / 2, side, side);
    final recordR = side * 0.45;
    final recordC = Offset(cover.right - side * 0.02, cover.center.dy);
    final x0 = recordC.dx + recordR + 12 * u, x1 = w - 12 * u;
    final tab = Rect.fromLTWH(x0, 12 * u, math.min(112 * u, x1 - x0), 16 * u);
    final card = Rect.fromLTRB(x0, tab.bottom - 2 * u, x1, h - 62 * u);
    final tag = Rect.fromLTRB(x0 + 14 * u, h - 52 * u, x1, h - 12 * u);
    final half = (tag.width - 22 * u) / 2;
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _wood(canvas, size, u);
        _record(canvas, recordC, recordR, u);
        // The sleeve under the cover, and before a song a plain one with its round window
        canvas.drawRect(cover.shift(Offset(2 * u, 3 * u)), fill(Colors.black.withValues(alpha: 0.35)));
        canvas.drawRect(cover, fill(p.card));
        canvas.drawCircle(cover.center, side * 0.18, fill(p.mood));
        canvas.drawCircle(cover.center, side * 0.18, stroke(p.grid, 1));
        canvas.drawRRect(RRect.fromRectAndCorners(tab, topLeft: Radius.circular(5 * u), topRight: Radius.circular(5 * u)), fill(p.card));
        canvas.drawRRect(RRect.fromRectAndRadius(card, Radius.circular(3 * u)).shift(Offset(1.5 * u, 2 * u)), fill(Colors.black.withValues(alpha: 0.25)));
        canvas.drawRRect(RRect.fromRectAndRadius(card, Radius.circular(3 * u)), fill(p.card));
        _tag(canvas, tag, -2.5, u);
      },
      top: (canvas) {
        canvas.drawRect(Rect.fromLTWH(cover.left, cover.top, cover.width, 2 * u), fill(Colors.white.withValues(alpha: 0.18)));
        canvas.drawRect(cover, stroke(Colors.black.withValues(alpha: 0.25), 1));
      },
      cover: CoverSpot(cover),
      texts: [
        TextSpot('state', Rect.fromLTWH(tab.left + 8 * u, tab.top + 4 * u, tab.width - 16 * u, 9 * u), _sign, 8 * u, p.mood, min: 6 * u),
        TextSpot('title', Rect.fromLTWH(card.left + 10 * u, card.top + 6 * u, card.width - 20 * u, 23 * u), _hand, 23 * u, p.text, min: 15 * u),
        TextSpot('artist', Rect.fromLTWH(card.left + 10 * u, card.top + 30 * u, card.width - 20 * u, 17 * u), _hand, 17 * u, p.muted, min: 12 * u),
        for (final (index, (labelId, valueId)) in [('todayLabel', 'todayValue'), ('streakLabel', 'streakValue')].indexed) ...[
          TextSpot(labelId, Rect.fromLTWH(tag.left + 16 * u + index * (half + 4 * u), tag.top + 6 * u, half, 8 * u), _sign, 7 * u,
              _tagInk.withValues(alpha: 0.75), angle: -2.5),
          TextSpot(valueId, Rect.fromLTWH(tag.left + 16 * u + index * (half + 4 * u), tag.top + 15 * u, half, 19 * u), _hand, 19 * u, _tagInk,
              angle: -2.5, min: 13 * u),
        ],
      ],
    );
  }

  Composition _today(Size size) {
    final u = unit(size);
    final w = size.width, h = size.height;
    final sign = Rect.fromLTRB(12 * u, 12 * u, w - 12 * u, 76 * u);
    final crate = Rect.fromLTRB(10 * u, h - 26 * u, w - 10 * u, h - 8 * u);
    final bars = Rect.fromLTRB(20 * u, sign.bottom + 12 * u, w - 20 * u, crate.top + 6 * u);
    return Composition(
      size: size,
      chrome: (canvas) {
        clipWidget(canvas, size);
        _wood(canvas, size, u);
        canvas.drawRRect(RRect.fromRectAndRadius(sign, Radius.circular(4 * u)).shift(Offset(1.5 * u, 2 * u)), fill(Colors.black.withValues(alpha: 0.3)));
        canvas.drawRRect(RRect.fromRectAndRadius(sign, Radius.circular(4 * u)), fill(p.card));
        for (final x in [sign.left + 10 * u, sign.right - 10 * u]) {
          canvas.drawCircle(Offset(x, sign.top + 6 * u), 1.6 * u, fill(p.grid));
        }
      },
      top: (canvas) {
        // The crate's front plank over the records' feet, its handle cut out
        canvas.drawRRect(RRect.fromRectAndRadius(crate, Radius.circular(2 * u)), fill(mix(p.woodB, Colors.black, 0.15)));
        canvas.drawRRect(RRect.fromRectAndRadius(crate, Radius.circular(2 * u)), stroke(p.woodLine, 1));
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: crate.center, width: 30 * u, height: 6 * u), Radius.circular(3 * u)),
            fill(mix(p.woodLine, Colors.black, 0.4)));
      },
      bars: BarSpot(
        area: bars,
        gap: 5 * u,
        step: 3 * u,
        minHeight: 9 * u,
        capHeight: 5 * u,
        emptyHeight: 8 * u,
        full: (canvas, size, peak) {
          for (var y = size.height; y > 0; y -= 3 * u) {
            canvas.drawRect(Rect.fromLTWH(0, y - 2.6 * u, size.width, 2.6 * u), fill(const Color(0xFF161617)));
            canvas.drawRect(Rect.fromLTWH(0, y - 2.6 * u, size.width, 0.5 * u), fill(Colors.white.withValues(alpha: 0.18)));
          }
        },
        cap: (canvas, size, peak) {
          canvas.drawRect(Offset.zero & size, fill(peak ? p.mood2 : p.mood));
          canvas.drawRect(Rect.fromLTWH(size.width * 0.3, size.height * 0.3, size.width * 0.4, size.height * 0.4), fill(Colors.white.withValues(alpha: 0.7)));
        },
        empty: (canvas, size) => canvas.drawRect(Offset.zero & size, fill(const Color(0xFF161617).withValues(alpha: 0.5))),
      ),
      texts: [
        TextSpot('todayLabel', Rect.fromLTWH(sign.left + 10 * u, sign.top + 9 * u, sign.width - 20 * u, 9 * u), _sign, 8.5 * u, p.mood,
            align: TextAlign.center),
        TextSpot('todayValue', Rect.fromLTWH(sign.left + 8 * u, sign.top + 20 * u, sign.width - 16 * u, 27 * u), _hand, 27 * u, p.text,
            align: TextAlign.center, min: 17 * u),
        TextSpot('todayPlays', Rect.fromLTWH(sign.left + 8 * u, sign.top + 45 * u, sign.width - 16 * u, 15 * u), _hand, 15 * u, p.muted,
            align: TextAlign.center, min: 11 * u),
      ],
    );
  }
}
