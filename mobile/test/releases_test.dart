import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/discover.dart' show Deezer;
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/releases.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/screens/releases_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stats_test.dart' show play;

final _today = DateTime(2026, 12, 5, 12);

List<Play> plays(String artist, List<String> songs, int times) => [
  for (var i = 0; i < times; i++) play(artist, songs[i % songs.length], DateTime(2026, 11, 1 + i, 10)),
];

Map<String, Object?> release(int id, String title, String date, [String kind = 'album']) =>
    {'id': id, 'title': title, 'release_date': date, 'record_type': kind, 'cover_big': 'https://cdn/$id.jpg'};

/// A fake Deezer: Starset's releases, and each release's songs
Deezer fakeDeezer() => Deezer((url) async {
  if (url.path.endsWith('/search/artist')) {
    return {'data': [{'id': 100, 'name': 'Starset', 'nb_fan': 10}]};
  }
  if (url.path.endsWith('/albums')) {
    return {
      'data': [
        release(1, 'Revelations', '2026-12-04'),
        release(2, 'Voyager', '2026-11-13', 'single'),
        release(3, 'Other Single', '2026-11-20', 'single'),
        release(4, 'Old Album (Deluxe Edition)', '2026-11-10'),
        release(5, 'Too Old', '2026-10-01', 'single'),
        release(6, 'Next', '2027-03-19'),
      ],
    };
  }
  final tracks = {
    '1': ['Voyager', 'Intro'],
    '2': ['Voyager'],
    '3': ['Other Single'],
    '4': ['Monster'],
  }[url.pathSegments[1]];
  return {'data': [for (final title in tracks ?? const []) {'title': title}]};
});

void main() {
  setUpAll(() => initializeDateFormatting());

  test('an artist counts from five plays of two songs, as on the desktop', () {
    final all = [
      ...plays('Starset', ['Monster', 'Ricochet'], 5),
      ...plays('Once Only', ['Same'], 9),
      ...plays('Few', ['One', 'Two'], 4),
    ];
    final followed = followedArtists(all);
    expect(followed.map((a) => a.name), ['Starset']);
    expect(followed.single.rank, 2);
  });

  test('versions of earlier records are told apart', () {
    for (final title in ['The Open Door (Deluxe Edition)', 'Lithium (Remastered 2026)', 'From Zero: A Cappellas']) {
      expect(isVersion(title), isTrue, reason: title);
    }
    for (final title in ['Unshatter Film Soundtrack (Live in São Paulo)', 'Through The White']) {
      expect(isVersion(title), isFalse, reason: title);
    }
  });

  test('singles on an album go into it, versions stay apart and heard comes from the songs', () async {
    SharedPreferences.setMockInitialValues({});
    final all = plays('Starset', ['Monster', 'Voyager'], 6);
    final artists = followedArtists(all);
    final cache = ReleaseCache({});
    expect(await refreshReleases(cache, artists, _today, deezer: fakeDeezer()), isTrue);
    final found = releasesOf(cache, artists, all, _today);
    expect(found.out.map((r) => r.title), ['Revelations', 'Other Single']);
    expect(found.out.first.singles, 1);
    expect(found.out.first.songs, 2);
    expect(found.out.first.heard, isTrue);
    expect(found.out.last.heard, isFalse);
    expect(found.versions.map((r) => r.title), ['Old Album (Deluxe Edition)']);
    expect(found.coming.map((r) => r.title), ['Next']);
    // Kept for a day
    expect(await refreshReleases(cache, artists, _today, deezer: fakeDeezer()), isFalse);

    // The background check is told the artists' Deezer ids with Premium only
    await rememberAlertArtists(cache, artists, on: true);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString(alertArtistsSetting)!), [
      {'id': 100, 'name': 'Starset'},
    ]);
    await rememberAlertArtists(cache, artists, on: false);
    expect(jsonDecode(prefs.getString(alertArtistsSetting)!), isEmpty);
  });

  for (final language in ['tr', 'en']) {
    for (final view in ['list', 'calendar']) {
      testWidgets('the feed fits a 360 wide phone ($language, $view)', (tester) async {
        tester.view.physicalSize = const Size(360 * 3, 800 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final now = DateTime.now();
        String day(int offset) => isoDay(now.add(Duration(days: offset)));
        final at = now.millisecondsSinceEpoch;
        SharedPreferences.setMockInitialValues({
          'LANGUAGE': language,
          'ACCOUNT_PLAN': 'premium',
          'RELEASES_VIEW': view,
          'RELEASES_CACHE': jsonEncode({
            'starset': {
              'at': at,
              'releases': [
                {'id': '1', 'title': 'A Very Long Album Title That Goes On And On', 'type': 'album', 'date': day(-1),
                  'tracks': ['Monster', 'Intro'], 'cover': null},
                {'id': '2', 'title': 'Single Out Last Week', 'type': 'single', 'date': day(-9),
                  'tracks': ['Single Out Last Week'], 'cover': null},
                {'id': '3', 'title': 'Coming Album', 'type': 'album', 'date': day(20), 'tracks': [], 'cover': null},
              ],
            },
          }),
        });
        final controller = AppController(Repository());
        await controller.load();
        final store = DataStore(controller.repository)
          ..loaded = true
          ..plays = [
            for (var i = 0; i < 6; i++)
              play('Starset', i.isEven ? 'Monster' : 'Ricochet', now.subtract(Duration(days: i + 1))),
          ];
        await tester.pumpWidget(AppScope(
          controller: controller,
          child: MaterialApp(
            theme: buildTheme(Brightness.dark),
            locale: Locale(language),
            supportedLocales: const [Locale('en'), Locale('tr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(body: ReleasesScreen(store: store, onRefresh: () async {}, active: true)),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        expect(find.text(language == 'tr' ? 'Akış' : 'Feed'), findsOneWidget);
        if (view == 'list') {
          await tester.scrollUntilVisible(find.textContaining('Coming Album'), 300,
              scrollable: find.byType(Scrollable).first);
          await tester.scrollUntilVisible(find.textContaining('Single Out Last Week'), 300,
              scrollable: find.byType(Scrollable).first);
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
