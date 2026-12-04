import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/screens/listening/collage_card.dart';
import 'package:playlist_tracker/screens/listening/collages_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stats_test.dart' show play;

void main() {
  setUpAll(() => initializeDateFormatting());

  test('squarify gives every value its share of the box', () {
    final rects = squarify([51, 36, 32, 30, 27], 300, 300);
    expect(rects.length, 5);
    final total = rects.fold<double>(0, (sum, r) => sum + r.width * r.height);
    expect(total, closeTo(90000, 1));
    expect(rects[0].width * rects[0].height / total, closeTo(51 / 176, 0.001));
  });

  testWidgets('a saved collage gets the mark under it', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 300, 300), Paint()..color = Colors.red);
      final grid = await recorder.endRecording().toImage(300, 300);
      final bytes = await markedPicture(grid,
          note: 'Album collage · This week', background: Colors.black, text: Colors.white, muted: Colors.grey);
      final picture = await (await ui.instantiateImageCodec(bytes!)).getNextFrame();
      // 16 around the grid and 40 for the mark, three times over
      expect((picture.image.width, picture.image.height), (300 + 96, 300 + 48 + 120));
    });
  });

  testWidgets('every layout draws at a phone width without spilling over', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'LANGUAGE': 'en', 'ACCOUNT_PLAN': 'premium'});
    final controller = AppController(Repository());
    await controller.load();
    final now = DateTime.now();
    // Twenty albums, the first played most
    final store = DataStore(controller.repository)
      ..loaded = true
      ..plays = [
        for (var a = 0; a < 20; a++)
          for (var p = 0; p < 21 - a; p++)
            play('Artist $a', 'Song $a', now.subtract(Duration(minutes: a * 50 + p)), album: 'Album $a'),
      ];
    await tester.pumpWidget(
      AppScope(
        controller: controller,
        child: MaterialApp(
          theme: buildTheme(Brightness.dark),
          supportedLocales: const [Locale('en'), Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: CollagesScreen(store: store, period: Period.week, offset: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final layout in CollageLayout.values) {
      await tester.scrollUntilVisible(find.text(_name(layout)), 100, scrollable: find.byType(Scrollable).at(1));
      await tester.tap(find.text(_name(layout)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: layout.name);
    }
  });
}

String _name(CollageLayout layout) => switch (layout) {
  CollageLayout.podium => 'By place',
  CollageLayout.treemap => 'By plays',
  CollageLayout.shelf => 'Record shelf',
  CollageLayout.polaroid => 'Polaroids',
  CollageLayout.film => 'Film strip',
  CollageLayout.fan => 'Card fan',
  CollageLayout.orbit => 'Orbit',
  CollageLayout.spotlight => 'Number one up front',
};
