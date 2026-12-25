import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'home_widget/designs.dart';
import 'home_widget/spec.dart';

/// The home screen widgets' sizes before the phone says how big they are, in logical pixels
const widgetMainSize = Size(336, 168);
const widgetTodaySize = Size(168, 168);

/// The look the widgets take in the layout chosen (WİDGET TEMA PLANI v2): for each widget size placed on the home
/// screen, the layout's chrome, the pictures over the cover and lit while a song plays and the bars' pieces as
/// picture files, with where the cover, the bars and each word go. Classic sends none and keeps the plain card the
/// widget code draws. Drawn only again when the layout, the brightness, the language or a widget's size changes.
class WidgetLook {
  final String key;
  final String layout;
  final List<Map<String, Object?>> designs;

  const WidgetLook(this.key, this.layout, this.designs);

  Map<String, Object?> toMap() => {'layout': layout, 'designs': designs};

  static WidgetLook? _last;
  static Future<WidgetLook?>? _drawing;

  /// The widgets' sizes to draw: the usual two, and each one placed on the home screen ([placed], as the widget code
  /// measures them)
  static List<(WidgetKind, Size)> sizesOf(List<Map<Object?, Object?>> placed) {
    final sizes = <(WidgetKind, Size)>[(WidgetKind.main, widgetMainSize), (WidgetKind.today, widgetTodaySize)];
    for (final size in placed) {
      final kind = size['kind'] == 'today' ? WidgetKind.today : WidgetKind.main;
      final w = (size['w'] as num?)?.toDouble() ?? 0, h = (size['h'] as num?)?.toDouble() ?? 0;
      if (w < 40 || h < 40) continue;
      final found = Size(w.roundToDouble(), h.roundToDouble());
      if (!sizes.any((known) => known.$1 == kind && known.$2 == found)) sizes.add((kind, found));
    }
    return sizes;
  }

  /// The look for [layout] in the current brightness and [language] at [sizes], drawn when it is not the one drawn last
  static Future<WidgetLook?> of(BuildContext context, String layout, String language, List<(WidgetKind, Size)> sizes) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Pictures as sharp as the screen, but no bigger than 2.5 pixels a point, as the launcher limits a widget's pictures
    final ratio = math.min(MediaQuery.devicePixelRatioOf(context), 2.5);
    final key = '$layout|$dark|$language|$ratio|${[for (final (kind, size) in sizes) '${kind.name}${size.width}x${size.height}'].join(',')}';
    final last = _last;
    if (last != null && last.key == key) return SynchronousFuture(last);
    return _drawing ??= _draw(key, layout, dark, language, sizes, ratio).then((look) {
      _drawing = null;
      _last = look;
      return look;
    }, onError: (Object _) {
      _drawing = null;
      return null;
    });
  }

  static Future<WidgetLook> _draw(String key, String layout, bool dark, String language, List<(WidgetKind, Size)> sizes, double ratio) async {
    final design = widgetDesign(layout, dark, language);
    if (design == null) return WidgetLook(key, layout, const []);
    final folder = Directory('${(await getApplicationSupportDirectory()).path}/widget');
    await folder.create(recursive: true);
    // A new name for each look, so the widget never keeps an old picture it read before
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final made = <String>{};
    Future<String> save(String name, Size size, void Function(Canvas canvas)? paint) async {
      if (paint == null) return '';
      final recorder = ui.PictureRecorder();
      paint(Canvas(recorder)..scale(ratio));
      final picture = recorder.endRecording();
      final image = await picture.toImage((size.width * ratio).ceil(), (size.height * ratio).ceil());
      picture.dispose();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('${folder.path}/$name-$stamp.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      made.add(file.path);
      return file.path;
    }

    final designs = <Map<String, Object?>>[];
    for (final (kind, size) in sizes) {
      final c = design.compose(kind, size);
      final name = '${kind.name}-${size.width.round()}x${size.height.round()}';
      final bars = c.bars;
      designs.add({
        'kind': kind.name,
        'w': size.width,
        'h': size.height,
        'ratio': ratio,
        'chrome': await save('$name-chrome', size, c.chrome),
        'top': await save('$name-top', size, c.top),
        'live': await save('$name-live', size, c.live),
        'sheet': bars == null ? '' : await save('$name-bars', bars.sheetSize, (canvas) => bars.paintSheet(canvas)),
        'cover': c.cover?.toMap(),
        'bars': bars?.toMap(),
        'texts': [for (final text in c.texts) text.toMap()],
      });
    }
    // The pictures of the looks before
    await for (final old in folder.list()) {
      if (old is File && !made.contains(old.path)) {
        try {
          await old.delete();
        } catch (_) {}
      }
    }
    return WidgetLook(key, layout, designs);
  }
}
