import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/mood.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/layouts/pixel.dart';
import 'package:playlist_tracker/screens/listening/listening_chart.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/cards.dart';
import 'package:playlist_tracker/widgets/hour_clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The layout's letters as on the phone, so a text is as wide there
Future<void> _loadFonts() async {
  final pixel = FontLoader(pixelFont);
  for (final weight in ['400', '600', '700']) {
    pixel.addFont(Future.value(ByteData.sublistView(File('assets/fonts/PixelifySans-$weight.ttf').readAsBytesSync())));
  }
  await pixel.load();
}

const _hours = [10, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 19, 29, 28, 10, 33, 81, 68, 39, 5, 33, 15, 5];
const _days = [24, 48, 4, 32, 47, 1, 20, 12, 15, 41, 54, 80, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

/// The statistics' top in a layout at the phone's width: tiles, the number one, a list, the days and the hours
Widget _page(PixelColors colors) {
  final rows = [
    const Ranked('a', 'Glass Harbor', 'Velvet Static', 15, 45),
    const Ranked('b', 'Ember Lines', 'Northern Arcs', 14, 44),
    const Ranked('c', 'Quiet Engines', 'Juniper Lane', 12, 31),
  ];
  return PixelPage(
    colors: colors,
    child: Builder(
      builder: (context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: StatTile.count(label: 'Çalma', count: 378, format: (v) => '$v', note: '▼ %3  önceki aya göre')),
              const SizedBox(width: 10),
              Expanded(child: StatTile.count(label: 'Farklı şarkı', count: 165, format: (v) => '$v', note: '▲ %17  önceki aya göre')),
            ],
          ),
          const SizedBox(height: 12),
          HeroCard(
            caption: 'En çok dinlenen şarkı',
            title: 'Slow Orbit',
            subtitle: 'Kestrel Bay',
            detail: '20 çalma · 1 sa 19 dk',
            change: const RankChange(ChangeKind.up, 5),
            image: Container(width: 84, height: 84, color: colors.peak),
            onTap: () {},
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Diğer favori şarkılar',
            child: RankedList(rows: rows, firstRank: 2, colors: (colors.peak, colors.mid)),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Günlere göre çalma',
            child: ListeningChart(
              period: Period.month,
              buckets: [for (final (i, d) in _days.indexed) Bucket(DateTime(2026, 12, i + 1), d * 3, d)],
              plays: true,
              values: true,
            ),
          ),
          const SizedBox(height: 12),
          const SectionCard(title: 'Günün saatleri', child: HourClock(hours: _hours)),
        ],
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await _loadFonts();
  });

  for (final brightness in Brightness.values) {
    testWidgets('the pixel layout draws the statistics on a phone (${brightness.name})', (tester) async {
      SharedPreferences.setMockInitialValues({'LANGUAGE': 'tr'});
      final controller = AppController(Repository());
      await controller.load();
      tester.view.physicalSize = const Size(360 * 2, 1500 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final colors = PixelColors.from(const Mood(195.7, 0.1), brightness);
      final shot = GlobalKey();
      await tester.pumpWidget(AppScope(
        controller: controller,
        child: MaterialApp(
          theme: buildTheme(brightness),
          locale: const Locale('tr'),
          supportedLocales: const [Locale('en'), Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: RepaintBoundary(key: shot, child: _page(colors))),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // LAYOUT_SHOTS=<folder> saves the picture to look at
      final folder = Platform.environment['LAYOUT_SHOTS'];
      if (folder != null) {
        await tester.runAsync(() async {
          final boundary = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$folder/pixel-${brightness.name}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    });
  }
}
