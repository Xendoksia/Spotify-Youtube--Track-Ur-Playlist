import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/layouts/layouts.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/widget_look.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layouts_test.dart' show loadLayoutFonts;

/// How far apart two colors' lightness is, as WCAG's contrast ratio
double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await loadLayoutFonts();
  });

  // Every layout's ground and colors for the home screen widgets, in both brightnesses
  for (final (layout, brightness) in [for (final l in layoutIds) for (final b in Brightness.values) (l, b)]) {
    testWidgets('the home screen widget takes the $layout layout (${brightness.name})', (tester) async {
      SharedPreferences.setMockInitialValues({'LANGUAGE': 'tr'});
      final controller = AppController(Repository());
      await controller.load();
      final shot = GlobalKey();
      WidgetColors? colors;
      await tester.pumpWidget(AppScope(
        controller: controller,
        child: MaterialApp(
          theme: buildTheme(brightness),
          home: Scaffold(
            backgroundColor: Colors.transparent,
            body: Align(
              alignment: Alignment.topLeft,
              child: RepaintBoundary(
                key: shot,
                child: WidgetGround(layout: layout, size: widgetMainSize, colors: (found) => colors = found),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(colors, isNotNull);
      // The widget's words stand on its boxes and its captions too: readable on them
      expect(contrast(colors!.text, colors!.box), greaterThan(4.0), reason: 'text on box');
      expect(contrast(colors!.muted, colors!.box), greaterThan(2.5), reason: 'muted on box');
      // WIDGET_LOOK_SHOTS=<folder> saves each ground with the widget's words and boxes on it, to look at
      final folder = Platform.environment['WIDGET_LOOK_SHOTS'];
      if (folder != null) {
        final c = colors!;
        TextStyle style(Color color, double size, [FontWeight weight = FontWeight.w400]) =>
            TextStyle(color: color, fontSize: size, fontWeight: weight, fontFamily: 'Roboto');
        Widget box(String label, String value, Color valueColor) => Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: c.box, borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: style(c.muted, 10, FontWeight.w700)),
                  Text(value, style: style(valueColor, 15, FontWeight.w700)),
                ]),
              ),
            );
        await tester.pumpWidget(AppScope(
          controller: controller,
          child: MaterialApp(
            theme: buildTheme(brightness),
            home: Scaffold(
              backgroundColor: Colors.transparent,
              body: Align(
                alignment: Alignment.topLeft,
                child: RepaintBoundary(
                  key: shot,
                  child: Stack(children: [
                    WidgetGround(layout: layout, size: widgetMainSize),
                    SizedBox.fromSize(
                      size: widgetMainSize,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Container(width: 56, height: 56,
                                decoration: BoxDecoration(color: const Color(0xFF3F5248), borderRadius: BorderRadius.circular(12))),
                            const SizedBox(width: 12),
                            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('LAST PLAYED · 00:28', style: style(c.muted, 10, FontWeight.w700)),
                              Text('Sonne', style: style(c.text, 15, FontWeight.w700)),
                              Text('Rammstein', style: style(c.muted, 12)),
                            ]),
                          ]),
                          const Spacer(),
                          Row(children: [box('TODAY', '1 min', c.text), const SizedBox(width: 8), box('STREAK', '27 days', c.accent)]),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$folder/$layout-${brightness.name}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    });
  }
}
