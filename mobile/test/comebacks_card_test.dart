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
import 'package:playlist_tracker/screens/listening/discoveries.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layouts_test.dart' show dressPage, loadLayoutFonts;
import 'stats_test.dart' show play;

/// Songs played a few times, then left for a while, then played again, and one only forgotten
List<Play> _plays(DateTime now) {
  const artists = ['Motionless In White', 'Linkin Park', 'Evanescence', 'Three Days Grace', 'Asking Alexandria',
    'Bad Omens', 'Metallica'];
  return [
    for (final (index, artist) in artists.indexed) ...[
      for (var count = 0; count < 3 + index; count++)
        play(artist, '$artist song', DateTime(now.year - 1, 1 + index, 1 + count, 20)),
      for (var count = 0; count < 2 + index; count++)
        play(artist, '$artist song', DateTime(now.year, now.month, 1 + count, 21)),
    ],
    for (var count = 0; count < 4; count++) play('Slipknot', 'Snuff', DateTime(now.year - 1, 6, 1 + count, 18)),
  ];
}

Future<void> _pump(WidgetTester tester, String layout, Brightness brightness, GlobalKey shot) async {
  SharedPreferences.setMockInitialValues({'LANGUAGE': 'tr', 'ACCOUNT_PLAN': 'premium'});
  final controller = AppController(Repository());
  await controller.load();
  final now = DateTime.now();
  final plays = _plays(now);
  final store = DataStore(controller.repository)
    ..loaded = true
    ..plays = plays;
  rememberSoloArtists(plays);
  Widget content(Color peak, Color mid) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Discoveries(store: store, period: Period.all, range: periodRange(Period.all, 0, now), plays: plays),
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
  // COMEBACK_SHOTS=<folder> saves the picture to look at
  final folder = Platform.environment['COMEBACK_SHOTS'];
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
      testWidgets('the comebacks fit the $layout layout on a phone (${brightness.name})', (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 1400 * 2);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final shot = GlobalKey();
        await _pump(tester, layout, brightness, shot);
        expect(tester.takeException(), isNull);
        expect(find.text('Tümünü göster (7)'), findsOneWidget);
        await tester.tap(find.text('Tümünü göster (7)'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _save(tester, shot, '$layout-${brightness.name}-songs');
        await tester.tap(find.text('Sanatçılar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Unutulanlar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // The Jukebox layout draws the rows' names on its title strips
        if (layout != 'jukebox') expect(find.text('Snuff'), findsOneWidget);
      });
    }
  }
}
