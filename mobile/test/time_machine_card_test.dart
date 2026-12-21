import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/screens/listening/time_machine_card.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layouts_test.dart' show dressPage, loadLayoutFonts;
import 'stats_test.dart' show play;

/// Plays over the last [months] months, two songs by each of a few artists, more of the first ones
List<Play> _plays(DateTime now, int months) {
  const artists = ['Motionless In White', 'Linkin Park', 'Evanescence', 'Three Days Grace', 'Metallica', 'Slipknot',
    'Bad Omens'];
  return [
    for (var month = 0; month < months; month++)
      for (final (index, artist) in artists.indexed)
        for (var count = 0; count < (index + month) % artists.length + 1; count++)
          play(artist, '$artist song ${count % 2 + 1}', DateTime(now.year, now.month - month, 1 + count, 8 + index * 2)),
  ];
}

Future<void> _pump(WidgetTester tester, String layout, Brightness brightness, List<Play> plays, GlobalKey shot) async {
  SharedPreferences.setMockInitialValues({'LANGUAGE': 'tr', 'ACCOUNT_PLAN': 'premium'});
  final controller = AppController(Repository());
  await controller.load();
  final store = DataStore(controller.repository)
    ..loaded = true
    ..plays = plays;
  rememberSoloArtists(plays);
  Widget content(Color peak, Color mid) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: TimeMachineCard(store: store, all: plays),
      );
  await tester.pumpWidget(AppScope(
    controller: controller,
    child: MaterialApp(
      theme: buildTheme(brightness),
      locale: const Locale('tr'),
      supportedLocales: const [Locale('en'), Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: RepaintBoundary(
          key: shot,
          child: layout == 'klasik' ? content(Colors.teal, Colors.orange) : dressPage(layout, brightness, content),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester, GlobalKey shot, String name) async {
  // TIME_MACHINE_SHOTS=<folder> saves the picture to look at
  final folder = Platform.environment['TIME_MACHINE_SHOTS'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final boundary = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await loadLayoutFonts();
  });

  const layouts = ['klasik', 'pixel', 'kaset', 'hifi', 'bilet', 'jukebox', 'fanzin', 'pano', 'tele', 'caz', 'synth',
    'plak', 'uzay', 'fantazi', 'kart', 'siber', 'buyu', 'manga', 'cini', 'ukiyo'];
  for (final layout in layouts) {
    for (final brightness in Brightness.values) {
      testWidgets('the time machine fits the $layout layout on a phone (${brightness.name})', (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 2600 * 2);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final shot = GlobalKey();
        // Two years and more: the years side by side
        await _pump(tester, layout, brightness, _plays(DateTime.now(), 26), shot);
        expect(tester.takeException(), isNull);
        // Set beside the year before, then each tab
        final chips = find.text('${DateTime.now().year - 1}');
        await tester.tap(chips.at(1));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _save(tester, shot, '$layout-${brightness.name}-years');
        for (final tab in ['Sanatçılar', 'Türler', 'Saatler']) {
          await tester.tap(find.text(tab));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: tab);
        }
        await _save(tester, shot, '$layout-${brightness.name}-hours');
      });
    }
  }

  testWidgets('the time machine goes by month before two years', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 2600 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final shot = GlobalKey();
    await _pump(tester, 'klasik', Brightness.light, _plays(DateTime.now(), 4), shot);
    expect(tester.takeException(), isNull);
    expect(find.text('Aylar boyu yanında olanlar'), findsOneWidget);
    await _save(tester, shot, 'months');
  });

  testWidgets('with one month the time machine waits for the second', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 1200 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final shot = GlobalKey();
    final now = DateTime.now();
    await _pump(tester, 'klasik', Brightness.dark, [play('Linkin Park', 'Numb', DateTime(now.year, now.month, 1, 9))], shot);
    expect(tester.takeException(), isNull);
    expect(find.text('Geçmişini içe aktar'), findsOneWidget);
    await _save(tester, shot, 'waiting');
  });
}
