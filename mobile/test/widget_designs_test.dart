import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/widgets/home_widget/designs.dart';
import 'package:playlist_tracker/widgets/home_widget/spec.dart';

import 'layouts_test.dart' show loadLayoutFonts;

/// How far apart two colors' lightness is, as WCAG's contrast ratio
double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// The words that must read best: the song and the numbers
const _main = {'title', 'todayValue', 'streakValue'};

const _sizes = {
  WidgetKind.main: [Size(336, 168), Size(300, 140), Size(392, 184)],
  WidgetKind.today: [Size(168, 168), Size(150, 176), Size(184, 160)],
};

Future<ui.Image> _draw(Size size, void Function(Canvas canvas) paint, [double ratio = 1]) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(ratio);
  paint(canvas);
  return recorder.endRecording().toImage((size.width * ratio).ceil(), (size.height * ratio).ceil());
}

/// A stand-in cover: a sunset over dunes, in colors no layout owns
Future<ui.Image> _cover() => _draw(const Size(240, 240), (canvas) {
      const box = Rect.fromLTWH(0, 0, 240, 240);
      canvas.drawRect(
          box,
          Paint()
            ..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, const [Color(0xFF2B1055), Color(0xFFD7425E), Color(0xFFF7B267)],
                const [0, 0.55, 1]));
      canvas.drawCircle(const Offset(150, 120), 46, Paint()..color = const Color(0xFFFFE3A3));
      for (final (k, color) in [(0, const Color(0xFF6B2D5C)), (1, const Color(0xFF3E1F47)), (2, const Color(0xFF1B0F2E))]) {
        final y = 150.0 + k * 28;
        canvas.drawPath(
            Path()
              ..moveTo(0, y)
              ..quadraticBezierTo(80, y - 40 + k * 10, 160, y - 6)
              ..quadraticBezierTo(210, y + 8, 240, y - 18)
              ..lineTo(240, 240)
              ..lineTo(0, 240)
              ..close(),
            Paint()..color = color);
      }
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadLayoutFonts);

  final pubspec = File('pubspec.yaml').readAsStringSync();

  for (final layout in designedLayouts) {
    for (final dark in [false, true]) {
      final brightness = dark ? 'dark' : 'light';
      test('the $layout layout\'s widgets read well ($brightness)', () async {
        final design = widgetDesign(layout, dark, 'tr')!;
        for (final kind in WidgetKind.values) {
          for (final size in _sizes[kind]!) {
            final composition = design.compose(kind, size);
            final where = '$layout $brightness ${kind.name} ${size.width.round()}x${size.height.round()}';
            expect(composition.size, size);
            expect(composition.texts, isNotEmpty, reason: where);
            if (kind == WidgetKind.today) expect(composition.bars, isNotNull, reason: where);
            // The recipe the widget code reads
            for (final text in composition.texts) {
              expect(File(text.font.file).existsSync(), isTrue, reason: '$where ${text.id}: ${text.font.file}');
              expect(pubspec.contains(text.font.file), isTrue, reason: '$where ${text.id}: ${text.font.file} not in pubspec');
              if (text.angle.abs() < 45) {
                expect((Offset.zero & size).inflate(1).contains(text.box.topLeft), isTrue, reason: '$where ${text.id} starts outside');
                expect(text.box.right, lessThanOrEqualTo(size.width + 1), reason: '$where ${text.id} ends outside');
              }
              text.toMap();
            }
            composition.bars?.toMap();
            // The words stand on the chrome where it is whole, and read on it
            final image = await _draw(size, (canvas) {
              composition.chrome(canvas);
              composition.top?.call(canvas);
            });
            final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
            Color at(int x, int y) {
              final i = (y.clamp(0, image.height - 1) * image.width + x.clamp(0, image.width - 1)) * 4;
              return Color.fromARGB(pixels.getUint8(i + 3), pixels.getUint8(i), pixels.getUint8(i + 1), pixels.getUint8(i + 2));
            }

            for (final text in composition.texts) {
              final (_, line) = text.metrics();
              final box = Rect.fromLTWH(text.box.left, text.box.top, text.box.width, math.max(4, line * text.lines));
              final colors = [text.color, ?text.active, ...?text.gradient];
              final need = _main.contains(text.id) ? 4.0 : 2.6;
              var samples = 0, open = 0;
              final good = List.filled(colors.length, 0);
              final turn = text.angle * math.pi / 180;
              for (var y = box.top + 1; y < box.bottom - 1; y += 2) {
                for (var x = box.left + 1; x < box.right - 1; x += 3) {
                  // A turned word is looked for where it is drawn
                  final d = Offset(x, y) - box.center;
                  final p = box.center + Offset(d.dx * math.cos(turn) - d.dy * math.sin(turn), d.dx * math.sin(turn) + d.dy * math.cos(turn));
                  final under = at(p.dx.round(), p.dy.round());
                  samples++;
                  if (under.a < 0.98) open++;
                  for (final (index, color) in colors.indexed) {
                    final ink = text.stroke != null ? text.stroke! : under;
                    if (contrast(color, ink) >= (text.stroke != null ? 3.0 : need)) good[index]++;
                  }
                }
              }
              expect(open, 0, reason: '$where ${text.id} stands where the widget is see-through');
              for (final (index, count) in good.indexed) {
                expect(count / samples, greaterThanOrEqualTo(0.9),
                    reason: '$where ${text.id} in ${colors[index]}: ${(count / samples * 100).round()}% of it reads at $need:1');
              }
            }
            image.dispose();
          }
        }
      });
    }
  }

  // WIDGET_DESIGN_SHOTS=<folder> saves each widget as the phone draws it, to look at
  final folder = Platform.environment['WIDGET_DESIGN_SHOTS'];
  if (folder != null) {
    test('the widgets saved as pictures', () async {
      final cover = await _cover();
      Directory(folder).createSync(recursive: true);
      for (final layout in designedLayouts) {
        for (final dark in [false, true]) {
          final design = widgetDesign(layout, dark, 'tr')!;
          for (final (kind, size, name, sample) in [
            (WidgetKind.main, const Size(336, 168), 'main', WidgetSample.of('tr')),
            (WidgetKind.main, const Size(336, 168), 'playing', WidgetSample.of('tr', playing: true, title: 'Sweet Child O\' Mine - Remastered')),
            (WidgetKind.main, const Size(336, 168), 'empty', WidgetSample.of('tr', song: false)),
            (WidgetKind.today, const Size(168, 168), 'today', WidgetSample.of('tr')),
          ]) {
            final composition = design.compose(kind, size);
            final image = await _draw(size, (canvas) => paintComposition(canvas, composition, sample, cover), 2.5);
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$folder/$layout-${dark ? 'dark' : 'light'}-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          }
        }
      }
    });
  }
}
