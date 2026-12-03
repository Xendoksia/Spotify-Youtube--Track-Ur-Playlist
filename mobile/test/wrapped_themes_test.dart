import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/genres.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/data/years.dart';
import 'package:playlist_tracker/screens/listening/wrapped_screen.dart';
import 'package:playlist_tracker/screens/listening/wrapped_stage.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stats_test.dart' show play;

/// A month of plays with something on every slide: five artists, a song played on many days, albums in editions,
/// genres and release years
List<Play> _month() {
  final plays = <Play>[];
  void add(String artist, String name, int times, {String album = 'Album', int from = 1}) {
    for (var i = 0; i < times; i++) {
      plays.add(play(artist, name, DateTime(2026, 11, from + (i * 3) % 28, 9 + (i * 5) % 14), album: album));
    }
  }

  add('Slipknot', 'Snuff', 12, album: 'All Hope Is Gone');
  // A song played only in the month's last days
  for (var day = 28; day <= 30; day++) {
    for (var i = 0; i < 4; i++) {
      plays.add(play('Linkin Park', 'Good Things Go', DateTime(2026, 11, day, 12 + i), album: 'From Zero (Deluxe Edition)'));
    }
  }
  add('Linkin Park', 'Lost', 6, album: 'Meteora (Bonus Edition)', from: 2);
  add('Linkin Park', 'Figure.09', 4, album: 'Meteora 20th Anniversary Edition', from: 3);
  add('Linkin Park', 'The Emptiness Machine', 3, album: 'From Zero', from: 4);
  add('Three Days Grace', 'Animal I Have Become', 7, from: 5);
  add('Evanescence', 'Lacrymosa', 5, from: 6);
  add('Metallica', 'One', 4, from: 7);
  add('Kurşuni Renkler', 'Yok Gibi', 4, from: 8);
  return plays;
}

Future<void> _show(WidgetTester tester, String theme, String language) async {
  SharedPreferences.setMockInitialValues({
    'LANGUAGE': language,
    'ARTIST_GENRES': jsonEncode({
      for (final (artist, genre) in [
        ('slipknot', 'nu metal'),
        ('linkin park', 'nu metal'),
        ('three days grace', 'alternative rock'),
        ('evanescence', 'gothic metal'),
        ('metallica', 'thrash metal'),
        ('kurşuni renkler', 'turkish rock'),
      ])
        artist: {'genres': [genre]},
    }),
  });
  await Genres.instance.load();
  final controller = AppController(Repository());
  await controller.load();
  final plays = _month();
  final store = DataStore(controller.repository)
    ..loaded = true
    ..plays = plays
    ..songYears = {for (final (i, p) in plays.indexed) yearKey(p.artist, p.name): 1995 + (i * 7) % 30};
  await tester.pumpWidget(AppScope(
    controller: controller,
    child: MaterialApp(
      theme: stageTheme(buildTheme(Brightness.dark)),
      locale: Locale(language),
      supportedLocales: const [Locale('en'), Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // The New Year's look is the year's summary's
      home: WrappedScreen(
          store: store,
          month: theme == yearTheme ? DateRange(DateTime(2026), DateTime(2027)) : DateRange(DateTime(2026, 11), DateTime(2026, 12)),
          theme: theme),
    ),
  ));
}

/// The phone's own fonts instead of the tests' square letters, so a text is as wide as on the phone: Roboto from
/// the Flutter SDK, the slides' Caveat hand and the newspaper's Playfair Display
Future<void> _loadFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT'];
  if (sdk != null) {
    final roboto = FontLoader('Roboto');
    for (final weight in ['light', 'regular', 'medium', 'bold', 'black']) {
      final file = File('$sdk/bin/cache/artifacts/material_fonts/roboto-$weight.ttf');
      if (file.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await roboto.load();
  }
  final caveat = FontLoader('Caveat')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Caveat.ttf').readAsBytesSync())));
  await caveat.load();
  final serif = FontLoader('Playfair Display')
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/PlayfairDisplay.ttf').readAsBytesSync())));
  await serif.load();
  final typewriter = FontLoader('Courier Prime')
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/CourierPrime-Regular.ttf').readAsBytesSync())))
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/CourierPrime-Bold.ttf').readAsBytesSync())));
  await typewriter.load();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await _loadFonts();
  });

  for (final theme in wrappedLooks) {
    testWidgets('the $theme summary draws all its slides on a phone', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      // The test phone's own size: 1080 by 2400 at 480 dpi, 360 wide
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await _show(tester, theme, theme.startsWith('sky') || theme == yearTheme ? 'tr' : 'en');
      // Each slide comes in and plays its effects, then a tap on the right turns to the next
      for (var slide = 0; slide < 11; slide++) {
        // The New Year's countdown takes its time
        for (var step = 0; step < (theme == yearTheme && slide == 0 ? 12 : 6); step++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(tester.takeException(), isNull, reason: '$theme slide $slide');
        await tester.tapAt(const Offset(350, 500));
        await tester.pump(const Duration(milliseconds: 400));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('holding the bell lists the themes and opens the last month in one', (tester) async {
    SharedPreferences.setMockInitialValues({'LANGUAGE': 'en'});
    final controller = AppController(Repository());
    await controller.load();
    final now = DateTime.now();
    final store = DataStore(controller.repository)
      ..loaded = true
      ..plays = [
        play('Artist', 'First song', now.subtract(const Duration(hours: 1))),
        play('Other', 'Second song', now.subtract(const Duration(hours: 2))),
      ];
    await tester.pumpWidget(AppScope(
      controller: controller,
      child: MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(appBar: AppBar(actions: [WrappedInboxButton(store: store)])),
      ),
    ));
    await tester.longPress(find.byType(WrappedInboxButton));
    await tester.pumpAndSettle();
    expect(find.text('Summary themes, for testing'), findsOneWidget);
    await tester.tap(find.text('Sky, sunrise'));
    for (var step = 0; step < 6; step++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.byType(WrappedScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
