/// A busy painting turned into an image once for its size, then only that image drawn. The phone draws with Impeller,
/// which keeps no cache of pictures (isComplex and willChange are only hints for the older renderer), so a ground of
/// a thousand strokes would be painted again on every frame of a scroll otherwise.
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

class PaintedOnce extends CustomPainter {
  final CustomPainter painter;

  /// What the painting depends on besides its size, compared by value
  final Object key;
  final double ratio;

  PaintedOnce(this.painter, {required this.key, required this.ratio});

  /// The images made so far, the oldest dropped past a few
  static final _images = <Object, ui.Image>{};

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final id = (key, size.width.round(), size.height.round(), ratio);
    var image = _images.remove(id);
    if (image == null) {
      final recorder = ui.PictureRecorder();
      final draw = Canvas(recorder)..scale(ratio);
      painter.paint(draw, size);
      final picture = recorder.endRecording();
      image = picture.toImageSync((size.width * ratio).ceil(), (size.height * ratio).ceil());
      picture.dispose();
      while (_images.length >= 8) {
        _images.remove(_images.keys.first)?.dispose();
      }
    }
    // Kept last, as the most recently used
    _images[id] = image;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(PaintedOnce old) => old.key != key || old.ratio != ratio;
}
