/// What a layout's home screen widget is made of (ROADMAP "WİDGET TEMA PLANI v2"): the app draws the widget's chrome
/// without its words as pictures (under the cover, over it, and lit only while a song plays) and the bars' pieces,
/// and tells where each word stands, in which of the layout's letters, size, color, spacing and glow. The phone's
/// widget code (WidgetPicture.kt) lays the cover, the bars and the words on the chrome whenever the song or today's
/// numbers change, the app open or not. [paintComposition] does here what WidgetPicture.kt does there, for the tests
/// and the previews, so both follow the same rules.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The two widgets: Songlog 4 x 2 (the song, today and the streak) and Today 2 x 2 (today's time and slices)
enum WidgetKind { main, today }

/// A layout's letters as the widget code loads them: the font file in the app's assets for a family and weight
class WidgetFont {
  final String family;
  final int weight;
  final bool italic;

  const WidgetFont(this.family, [this.weight = 400, this.italic = false]);

  /// The families with a single file, whatever the weight
  static const _single = {'Caveat': 'Caveat', 'Anton': 'Anton', 'ReemKufi': 'ReemKufi-Variable'};

  /// The font file, as pubspec.yaml lists it
  String get file {
    final single = _single[family];
    if (single != null) return 'assets/fonts/$single.ttf';
    return 'assets/fonts/${family.replaceAll(' ', '')}-$weight${italic ? 'italic' : ''}.ttf';
  }

  TextStyle style(double size, Color color, {double spacing = 0}) => TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)],
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        color: color,
        letterSpacing: spacing,
        // Names keep their own dotless i, as the layouts' names do
        fontFeatures: const [FontFeature.disable('locl')],
        height: 1.0,
        leadingDistribution: TextLeadingDistribution.even,
      );
}

enum TextCase { none, upper, lower, sentence }

/// Split-flap cells a word is drawn on, a letter each (the Board layout)
class Cells {
  final double width;
  final double height;
  final double gap;
  final Color top;
  final Color bottom;
  final Color split;
  final double radius;

  const Cells({
    required this.width,
    required this.height,
    this.gap = 2,
    required this.top,
    required this.bottom,
    required this.split,
    this.radius = 2,
  });

  Map<String, Object?> toMap() => {
        'w': width,
        'h': height,
        'gap': gap,
        'top': top.toARGB32(),
        'bottom': bottom.toARGB32(),
        'split': split.toARGB32(),
        'r': radius,
      };
}

/// Where one of the widget's words stands and how it looks. [id] says which word: caption ("LAST PLAYED · 21:04"),
/// state ("LAST PLAYED"), clock ("21:04"), title, artist, todayLabel, todayValue ("1 h 12 min"), todayPlays
/// ("18 plays"), playsCount ("18"), streakLabel, streakValue ("27 days") or streakCount ("27").
class TextSpot {
  final String id;

  /// Its box: the words start at its top, are aligned in its width and cut with an ellipsis past it
  final Rect box;
  final WidgetFont font;
  final double size;
  final Color color;

  /// The color while a song plays, for the caption and the state
  final Color? active;

  /// Letter spacing in logical pixels at [size]
  final double spacing;
  final TextAlign align;
  final List<Shadow> shadows;
  final Color? stroke;
  final double strokeWidth;

  /// A fill from top to bottom in place of [color]
  final List<Color>? gradient;

  /// The smallest size a word too wide shrinks to before it is cut
  final double? min;
  final int lines;
  final TextCase textCase;

  /// Turned round its box's middle, in degrees
  final double angle;
  final Cells? cells;

  const TextSpot(
    this.id,
    this.box,
    this.font,
    this.size,
    this.color, {
    this.active,
    this.spacing = 0,
    this.align = TextAlign.left,
    this.shadows = const [],
    this.stroke,
    this.strokeWidth = 0,
    this.gradient,
    this.min,
    this.lines = 1,
    this.textCase = TextCase.none,
    this.angle = 0,
    this.cells,
  });

  TextStyle styleAt(double size, Color color) => font.style(size, color, spacing: spacing * size / this.size);

  /// The distance from the line's top to its baseline, and the line's height, at [size]
  (double, double) metrics([double? size]) {
    final painter = TextPainter(
      text: TextSpan(text: 'Hg', style: styleAt(size ?? this.size, color)),
      textDirection: TextDirection.ltr,
    )..layout();
    final base = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final height = painter.height;
    painter.dispose();
    return (base, height);
  }

  Map<String, Object?> toMap() {
    final (base, line) = metrics();
    return {
      'id': id,
      'x': box.left,
      'y': box.top,
      'w': box.width,
      'h': box.height,
      'base': base,
      'line': line,
      'font': font.file,
      'size': size,
      'color': color.toARGB32(),
      if (active != null) 'active': active!.toARGB32(),
      'spacing': spacing / size,
      'align': switch (align) { TextAlign.center => 1, TextAlign.right || TextAlign.end => 2, _ => 0 },
      'shadows': [
        for (final shadow in shadows.take(2))
          {'color': shadow.color.toARGB32(), 'blur': shadow.blurRadius, 'dx': shadow.offset.dx, 'dy': shadow.offset.dy},
      ],
      if (stroke != null) 'stroke': stroke!.toARGB32(),
      'strokeWidth': strokeWidth,
      if (gradient != null) 'gradient': [for (final color in gradient!) color.toARGB32()],
      'min': min ?? size,
      'lines': lines,
      'case': textCase.name,
      'angle': angle,
      if (cells != null) 'cells': cells!.toMap(),
    };
  }
}

/// Where the song's cover is laid, and how: rounded or round, turned, in big pixels, in grey as on a photocopy, or
/// mirrored under itself as on a wet street. Without a cover the chrome's own picture there shows.
class CoverSpot {
  final Rect box;
  final double radius;
  final bool circle;
  final double angle;
  final int pixels;
  final bool mono;

  /// The mirror image's height under the cover, its gap and how strong it starts
  final double reflection;
  final double reflectionGap;
  final double reflectionAlpha;

  const CoverSpot(
    this.box, {
    this.radius = 0,
    this.circle = false,
    this.angle = 0,
    this.pixels = 0,
    this.mono = false,
    this.reflection = 0,
    this.reflectionGap = 2,
    this.reflectionAlpha = 0.3,
  });

  Map<String, Object?> toMap() => {
        'x': box.left,
        'y': box.top,
        'w': box.width,
        'h': box.height,
        'r': radius,
        'circle': circle,
        'angle': angle,
        'pixels': pixels,
        'mono': mono,
        'reflection': reflection,
        'reflectionGap': reflectionGap,
        'reflectionAlpha': reflectionAlpha,
      };
}

/// How a bar's picture follows its height: cut from the top of a full bar, or the whole bar squeezed
enum BarMode { crop, stretch }

typedef SpritePainter = void Function(Canvas canvas, Size size, bool peak);

/// Today's six four hour slices as bars in [area], each drawn from pieces the app paints: the full bar ([full], cut or
/// squeezed to its height), a [cap] on its top, and [empty] for a slice without plays. The busiest takes the peak's
/// pieces.
class BarSpot {
  final Rect area;
  final double gap;
  final BarMode mode;

  /// A bar's height in whole steps of this, as stacked blocks
  final double step;

  /// The lowest bar of a slice with plays
  final double minHeight;
  final double capHeight;
  final double emptyHeight;
  final SpritePainter full;
  final SpritePainter? cap;
  final void Function(Canvas canvas, Size size)? empty;

  const BarSpot({
    required this.area,
    this.gap = 6,
    this.mode = BarMode.crop,
    this.step = 0,
    this.minHeight = 6,
    this.capHeight = 0,
    this.emptyHeight = 3,
    required this.full,
    this.cap,
    this.empty,
  });

  static const slices = 6;

  double get barWidth => (area.width - gap * (slices - 1)) / slices;

  double get fullHeight => area.height - capHeight;

  /// The pieces in the sheet, side by side: full, peak, cap, peak cap, empty
  List<Rect?> get pieces {
    final w = barWidth;
    Rect at(int index, double height) => Rect.fromLTWH(index * (w + 4), 0, w, height);
    return [
      at(0, fullHeight),
      at(1, fullHeight),
      cap == null ? null : at(2, capHeight),
      cap == null ? null : at(3, capHeight),
      empty == null ? null : at(4, emptyHeight),
    ];
  }

  Size get sheetSize => Size(5 * (barWidth + 4), math.max(fullHeight, math.max(capHeight, emptyHeight)));

  void paintSheet(Canvas canvas) {
    final [full, peak, cap, peakCap, empty] = pieces;
    void piece(Rect? at, void Function(Canvas, Size) paint) {
      if (at == null) return;
      canvas.save();
      canvas.translate(at.left, at.top);
      canvas.clipRect(Offset.zero & at.size);
      paint(canvas, at.size);
      canvas.restore();
    }

    piece(full, (c, s) => this.full(c, s, false));
    piece(peak, (c, s) => this.full(c, s, true));
    piece(cap, (c, s) => this.cap!(c, s, false));
    piece(peakCap, (c, s) => this.cap!(c, s, true));
    piece(empty, (c, s) => this.empty!(c, s));
  }

  Map<String, Object?> toMap() {
    List<double>? rect(Rect? r) => r == null ? null : [r.left, r.top, r.width, r.height];
    final [full, peak, cap, peakCap, empty] = pieces;
    return {
      'x': area.left,
      'y': area.top,
      'w': area.width,
      'h': area.height,
      'gap': gap,
      'mode': mode.name,
      'step': step,
      'min': minHeight,
      'capH': capHeight,
      'emptyH': emptyHeight,
      'full': rect(full),
      'peak': rect(peak),
      'cap': rect(cap),
      'peakCap': rect(peakCap),
      'empty': rect(empty),
    };
  }
}

/// One widget in one layout at one size: its pictures' painters and where its cover, bars and words go
class Composition {
  final Size size;
  final void Function(Canvas canvas) chrome;
  final void Function(Canvas canvas)? top;
  final void Function(Canvas canvas)? live;
  final CoverSpot? cover;
  final BarSpot? bars;
  final List<TextSpot> texts;

  const Composition({
    required this.size,
    required this.chrome,
    this.top,
    this.live,
    this.cover,
    this.bars,
    required this.texts,
  });
}

/// A layout's widgets, made for the theme's brightness and the app's language
abstract class WidgetDesign {
  final bool dark;
  final String language;

  const WidgetDesign(this.dark, this.language);

  Composition compose(WidgetKind kind, Size size);

  /// A word of the chrome's own in the app's language
  String say(String en, String tr) => language == 'tr' ? tr : en;
}

/// The words and numbers a widget shows, for the previews and the tests: what WidgetPicture.kt takes from its state
class WidgetSample {
  final bool playing;
  final bool song;
  final Map<String, String> words;
  final List<int> slices;

  const WidgetSample({required this.playing, required this.song, required this.words, required this.slices});

  static WidgetSample of(String language, {bool playing = false, bool song = true, String title = 'Bring Me to Life'}) {
    final tr = language == 'tr';
    final state = song ? (playing ? (tr ? 'ŞU AN ÇALIYOR' : 'NOW PLAYING') : (tr ? 'SON ÇALAN' : 'LAST PLAYED')) : (tr ? 'BUGÜN' : 'TODAY');
    final clock = song && !playing ? '21:04' : '';
    return WidgetSample(
      playing: playing,
      song: song,
      slices: const [0, 2, 0, 5, 7, 4],
      words: {
        'caption': clock.isEmpty ? state : '$state · $clock',
        'state': state,
        'clock': clock,
        'title': song ? title : (tr ? 'Bugün henüz dinlemedin' : 'Nothing played yet today'),
        'artist': song ? 'Evanescence' : (tr ? 'Dün en çok Sonne çaldı' : "Yesterday's most played was Sonne"),
        'todayLabel': tr ? 'BUGÜN' : 'TODAY',
        'todayValue': tr ? '1 sa 12 dk' : '1 h 12 min',
        'todayPlays': tr ? '18 çalma' : '18 plays',
        'playsCount': '18',
        'streakLabel': tr ? 'SERİ' : 'STREAK',
        'streakValue': tr ? '27 gün' : '27 days',
        'streakCount': '27',
      },
    );
  }
}

String _cased(String text, TextCase textCase) => switch (textCase) {
      TextCase.none => text,
      TextCase.upper => text.toUpperCase(),
      TextCase.lower => text.toLowerCase(),
      TextCase.sentence => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1).toLowerCase(),
    };

double _width(String text, TextStyle style) {
  final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// [text] cut to [width] with an ellipsis, as WidgetPicture.kt cuts it
String _fit(String text, TextStyle style, double width) {
  if (_width(text, style) <= width) return text;
  var cut = text;
  while (cut.isNotEmpty && _width('${cut.trimRight()}…', style) > width) {
    cut = cut.substring(0, cut.length - 1);
  }
  return '${cut.trimRight()}…';
}

/// [text] on at most two lines of [width], word by word, the second cut with an ellipsis
List<String> _wrap(String text, TextStyle style, double width) {
  final words = text.split(' ');
  var first = '';
  var index = 0;
  while (index < words.length) {
    final next = first.isEmpty ? words[index] : '$first ${words[index]}';
    if (_width(next, style) > width && first.isNotEmpty) break;
    first = next;
    index++;
  }
  if (_width(first, style) > width) return [_fit(first, style, width)];
  final rest = words.skip(index).join(' ');
  return rest.isEmpty ? [first] : [first, _fit(rest, style, width)];
}

void _paintText(Canvas canvas, TextSpot spot, String raw) {
  final text = _cased(raw, spot.textCase);
  if (text.isEmpty) return;
  var size = spot.size;
  final floor = spot.min ?? spot.size;
  if (spot.cells == null && spot.lines == 1) {
    while (size > floor && _width(text, spot.styleAt(size, spot.color)) > spot.box.width) {
      size = math.max(floor, size - 0.5);
    }
  }
  final (base0, line0) = spot.metrics();
  final scale = size / spot.size;
  final base = base0 * scale + line0 * (1 - scale) / 2;
  final line = line0 * scale;
  canvas.save();
  if (spot.angle != 0) {
    final center = spot.box.center;
    canvas.translate(center.dx, center.dy);
    canvas.rotate(spot.angle * math.pi / 180);
    canvas.translate(-center.dx, -center.dy);
  }
  final cells = spot.cells;
  if (cells != null) {
    final count = ((spot.box.width + cells.gap) / (cells.width + cells.gap)).floor();
    final letters = text.toUpperCase().characters.toList();
    for (var k = 0; k < count; k++) {
      final cell = Rect.fromLTWH(spot.box.left + k * (cells.width + cells.gap), spot.box.top, cells.width, cells.height);
      final r = Radius.circular(cells.radius);
      canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTRB(cell.left, cell.top, cell.right, cell.center.dy), topLeft: r, topRight: r),
          Paint()..color = cells.top);
      canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTRB(cell.left, cell.center.dy, cell.right, cell.bottom), bottomLeft: r, bottomRight: r),
          Paint()..color = cells.bottom);
      if (k < letters.length) {
        final painter = TextPainter(text: TextSpan(text: letters[k], style: spot.styleAt(size, spot.color)), textDirection: TextDirection.ltr)
          ..layout();
        painter.paint(canvas, Offset(cell.center.dx - painter.width / 2, cell.top + (cells.height - line) / 2));
        painter.dispose();
      }
      canvas.drawRect(Rect.fromLTWH(cell.left, cell.center.dy - 0.5, cell.width, 1), Paint()..color = cells.split);
    }
    canvas.restore();
    return;
  }
  final style = spot.styleAt(size, spot.color);
  final rows = spot.lines > 1 ? _wrap(text, style, spot.box.width) : [_fit(text, style, spot.box.width)];
  for (final (index, row) in rows.indexed) {
    final width = _width(row, style);
    final x = switch (spot.align) {
      TextAlign.center => spot.box.left + (spot.box.width - width) / 2,
      TextAlign.right || TextAlign.end => spot.box.right - width,
      _ => spot.box.left,
    };
    final top = spot.box.top + base - base0 * scale + index * line;
    void draw(TextStyle style, [Offset shift = Offset.zero]) {
      final painter = TextPainter(text: TextSpan(text: row, style: style), textDirection: TextDirection.ltr)..layout();
      painter.paint(canvas, Offset(x, top) + shift);
      painter.dispose();
    }

    // A sharp shadow is the words again in its color, a soft one a glow under them
    for (final shadow in spot.shadows.take(2)) {
      if (shadow.blurRadius <= 0.5) {
        draw(style.copyWith(color: shadow.color), shadow.offset);
      } else {
        draw(style.copyWith(shadows: [shadow]));
      }
    }
    if (spot.stroke != null) {
      draw(style.copyWith(
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = spot.strokeWidth
          ..strokeJoin = StrokeJoin.round
          ..color = spot.stroke!,
        color: null,
      ));
    }
    final gradient = spot.gradient;
    if (gradient != null) {
      draw(style.copyWith(
        color: null,
        foreground: Paint()
          ..shader = ui.Gradient.linear(Offset(0, spot.box.top), Offset(0, spot.box.top + line), gradient,
              [for (var k = 0; k < gradient.length; k++) k / (gradient.length - 1)]),
      ));
    } else {
      draw(style);
    }
  }
  canvas.restore();
}

/// The cover as WidgetPicture.kt lays it: in big pixels, grey, turned, clipped, mirrored under itself
void paintCover(Canvas canvas, CoverSpot spot, ui.Image image) {
  final source = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
  final paint = Paint()..filterQuality = spot.pixels > 0 ? FilterQuality.none : FilterQuality.medium;
  if (spot.mono) {
    // Grey with more contrast, as a photocopy
    const k = 1.35, o = -0.175 * 255;
    paint.colorFilter = const ColorFilter.matrix([
      0.2126 * k, 0.7152 * k, 0.0722 * k, 0, o, //
      0.2126 * k, 0.7152 * k, 0.0722 * k, 0, o,
      0.2126 * k, 0.7152 * k, 0.0722 * k, 0, o,
      0, 0, 0, 1, 0,
    ]);
  }
  void draw(Rect box) {
    if (spot.pixels > 0) {
      // Drawn small, then that drawn big without smoothing
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawImageRect(image, source, Rect.fromLTWH(0, 0, spot.pixels.toDouble(), spot.pixels.toDouble()),
          Paint()..filterQuality = FilterQuality.medium);
      final small = recorder.endRecording().toImageSync(spot.pixels, spot.pixels);
      canvas.drawImageRect(small, Rect.fromLTWH(0, 0, spot.pixels.toDouble(), spot.pixels.toDouble()), box, paint);
      small.dispose();
    } else {
      canvas.drawImageRect(image, source, box, paint);
    }
  }

  canvas.save();
  if (spot.angle != 0) {
    final center = spot.box.center;
    canvas.translate(center.dx, center.dy);
    canvas.rotate(spot.angle * math.pi / 180);
    canvas.translate(-center.dx, -center.dy);
  }
  canvas.save();
  if (spot.circle) {
    canvas.clipPath(Path()..addOval(spot.box));
  } else {
    canvas.clipRRect(RRect.fromRectAndRadius(spot.box, Radius.circular(spot.radius)));
  }
  draw(spot.box);
  canvas.restore();
  if (spot.reflection > 0) {
    final top = spot.box.bottom + spot.reflectionGap;
    final area = Rect.fromLTWH(spot.box.left, top, spot.box.width, spot.reflection);
    canvas.saveLayer(area, Paint());
    canvas.clipRect(area);
    canvas.save();
    canvas.translate(0, top * 2 + spot.box.height);
    canvas.scale(1, -1);
    draw(Rect.fromLTWH(spot.box.left, top, spot.box.width, spot.box.height));
    canvas.restore();
    canvas.drawRect(
      area,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(area.topCenter, area.bottomCenter,
            [Colors.white.withValues(alpha: spot.reflectionAlpha), Colors.white.withValues(alpha: 0)]),
    );
    canvas.restore();
  }
  canvas.restore();
}

/// The bars as WidgetPicture.kt draws them from the pieces
void paintBars(Canvas canvas, BarSpot bars, List<int> slices) {
  final most = math.max(1, slices.fold(0, math.max));
  final w = bars.barWidth;
  final bottom = bars.area.bottom;
  for (final (index, count) in slices.indexed) {
    final x = bars.area.left + index * (w + bars.gap);
    if (count == 0) {
      final empty = bars.empty;
      if (empty == null) continue;
      canvas.save();
      canvas.translate(x, bottom - bars.emptyHeight);
      empty(canvas, Size(w, bars.emptyHeight));
      canvas.restore();
      continue;
    }
    final peak = count == most;
    var tall = bars.minHeight + (bars.fullHeight - bars.minHeight) * count / most;
    if (bars.step > 0) tall = math.max(bars.step, (tall / bars.step).round() * bars.step);
    tall = math.min(tall, bars.fullHeight);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(x, bottom - tall, w, tall));
    if (bars.mode == BarMode.crop) {
      canvas.translate(x, bottom - bars.fullHeight);
      bars.full(canvas, Size(w, bars.fullHeight), peak);
    } else {
      canvas.translate(x, bottom - tall);
      canvas.scale(1, tall / bars.fullHeight);
      bars.full(canvas, Size(w, bars.fullHeight), peak);
    }
    canvas.restore();
    final cap = bars.cap;
    if (cap != null) {
      canvas.save();
      canvas.translate(x, bottom - tall - bars.capHeight);
      canvas.clipRect(Offset.zero & Size(w, bars.capHeight));
      cap(canvas, Size(w, bars.capHeight), peak);
      canvas.restore();
    }
  }
}

/// The whole widget as the phone shows it: the chrome, the cover, what lies over it, the lights of a song playing,
/// the bars and the words
void paintComposition(Canvas canvas, Composition composition, WidgetSample sample, ui.Image? cover) {
  composition.chrome(canvas);
  final spot = composition.cover;
  if (spot != null && cover != null && sample.song) paintCover(canvas, spot, cover);
  composition.top?.call(canvas);
  if (sample.playing) composition.live?.call(canvas);
  final bars = composition.bars;
  if (bars != null) paintBars(canvas, bars, sample.slices);
  for (final text in composition.texts) {
    final word = sample.words[text.id] ?? '';
    final colored = sample.playing && text.active != null
        ? TextSpot(text.id, text.box, text.font, text.size, text.active!,
            spacing: text.spacing,
            align: text.align,
            shadows: text.shadows,
            stroke: text.stroke,
            strokeWidth: text.strokeWidth,
            gradient: text.gradient,
            min: text.min,
            lines: text.lines,
            textCase: text.textCase,
            angle: text.angle,
            cells: text.cells)
        : text;
    _paintText(canvas, colored, word);
  }
}
