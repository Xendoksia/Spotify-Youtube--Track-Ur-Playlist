import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/memories.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/mood.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/layouts/area.dart';
import 'package:playlist_tracker/layouts/layouts.dart';
import 'package:playlist_tracker/screens/listening/day_screen.dart';
import 'package:playlist_tracker/screens/listening/listening_chart.dart';
import 'package:playlist_tracker/screens/listening/memory_card.dart';
import 'package:playlist_tracker/screens/listening/wrapped_screen.dart' show WrappedInboxButton;
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layouts_test.dart' show loadLayoutFonts;
import 'stats_test.dart' show play;

/// A day a month ago with a dozen songs (Artist 1 met that day with five of them), and an artist met three months
/// ago and played often since
List<Play> _plays(DateTime now) {
  final month = monthsBack(DateTime(now.year, now.month, now.day), 1)!;
  final met = monthsBack(DateTime(now.year, now.month, now.day), 3)!;
  const songs = ['The Black', 'Snuff', 'Lacrymosa', 'Somebody Told Me', 'Snuff', 'Numb', 'Sign Of Life', 'Snuff',
    'Let It Die', 'One', 'Animal I Have Become', 'Just Pretend'];
  return [
    for (final (index, song) in songs.indexed)
      play('Artist ${songs.indexOf(song) % 4}', song, month.add(Duration(hours: 15, minutes: index * 7))),
    for (var count = 0; count < 6; count++)
      play('Güneş', count < 4 ? 'Seni İstemiyorum' : 'Sen Varsan', met.add(Duration(days: count * 9, hours: 12))),
  ];
}

Future<DataStore> _pump(WidgetTester tester, String layout, Brightness brightness, GlobalKey shot,
    Widget Function(DataStore store) screen) async {
  SharedPreferences.setMockInitialValues({'LANGUAGE': 'tr', 'ACCOUNT_PLAN': 'premium', layoutSetting: layout});
  final controller = AppController(Repository());
  await controller.load();
  final plays = _plays(DateTime.now());
  final store = DataStore(controller.repository)
    ..loaded = true
    ..plays = plays;
  rememberSoloArtists(plays);
  await tester.pumpWidget(AppScope(
    controller: controller,
    child: MaterialApp(
      theme: buildTheme(brightness),
      locale: const Locale('tr'),
      supportedLocales: const [Locale('en'), Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: RepaintBoundary(key: shot, child: screen(store)),
    ),
  ));
  await tester.pumpAndSettle();
  return store;
}

Future<void> _save(WidgetTester tester, GlobalKey shot, String name) async {
  // MEMORY_SHOTS=<folder> saves the picture to look at
  final folder = Platform.environment['MEMORY_SHOTS'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final boundary = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// The memory card on the statistics' ground, as the listening screen dresses it
Widget _statistics(DataStore store) => LayoutWash(
      mood: ValueNotifier<Mood?>(null),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(padding: const EdgeInsets.all(16), children: [MemoryCard(store: store, all: store.plays)]),
      ),
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await loadLayoutFonts();
  });

  // On a day whose date a month or three months back does not exist (the 31st, March 29-31) the app finds no memories,
  // as monthsBack says, so the cards these tests open are not there
  final today = DateTime.now();
  final noMemories = monthsBack(today, 1) == null || monthsBack(today, 3) == null;

  const layouts = ['klasik', 'pixel', 'kaset', 'hifi', 'bilet', 'jukebox', 'fanzin', 'pano', 'tele', 'caz', 'synth',
    'plak', 'uzay', 'fantazi', 'kart', 'siber', 'buyu', 'manga', 'cini', 'ukiyo'];
  for (final layout in layouts) {
    for (final brightness in Brightness.values) {
      testWidgets('the memory card fits the $layout layout on a phone (${brightness.name})', (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 900 * 2);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final shot = GlobalKey();
        await _pump(tester, layout, brightness, shot, _statistics);
        expect(tester.takeException(), isNull);
        expect(find.text('Bugün 4 anın var'), findsOneWidget);
        await tester.tap(find.text('Kartı aç'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // The layouts draw the card's title in their own letters, the position beside it stays plain text
        expect(find.text('1 / 4'), findsOneWidget);
        await _save(tester, shot, '$layout-${brightness.name}-day');
        for (final next in ['2 / 4', '3 / 4', '4 / 4']) {
          await tester.tap(find.byIcon(Icons.chevron_right));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(next), findsOneWidget);
        }
        expect(find.text('Güneş ile 3 ay'), findsOneWidget);
        await _save(tester, shot, '$layout-${brightness.name}-artist');
        await tester.tap(find.text('Bugünlük gizle'));
        await tester.pumpAndSettle();
        expect(find.text('Bugünün anıları gizlendi. Zil kutusunda duruyorlar.'), findsOneWidget);
        await tester.tap(find.text('Geri al'));
        await tester.pumpAndSettle();
        expect(find.text('Kartı aç'), findsOneWidget);
      }, skip: noMemories);

      testWidgets('the day page fits the $layout layout on a phone (${brightness.name})', (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 1600 * 2);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final shot = GlobalKey();
        final now = DateTime.now();
        final day = monthsBack(DateTime(now.year, now.month, now.day), 1)!;
        await _pump(tester, layout, brightness, shot, (store) => DayScreen(store: store, day: day, months: 1));
        expect(tester.takeException(), isNull);
        expect(find.byType(ListeningChart), findsOneWidget);
        expect(find.text('o gün 3 kez'), findsOneWidget);
        await tester.tap(find.text('2 şarkı daha'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _save(tester, shot, '$layout-${brightness.name}-page');
      }, skip: noMemories);
    }
  }

  testWidgets("the bell's box keeps the day's memories", (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await _pump(tester, 'klasik', Brightness.light, GlobalKey(),
        (store) => Scaffold(body: Center(child: WrappedInboxButton(store: store))));
    await tester.tap(find.byType(WrappedInboxButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Anılar'), findsOneWidget);
    expect(find.text('Bir ay önce bugün'), findsOneWidget);
    expect(find.text('Güneş ile 3 ay'), findsOneWidget);
    await tester.tap(find.text('Bir ay önce bugün'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('o gün 3 kez'), findsOneWidget);
  }, skip: noMemories);
}