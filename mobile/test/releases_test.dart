import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/discover.dart' show Deezer;
import 'package:playlist_tracker/data/listenbrainz.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/musicbrainz.dart';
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

Map<String, Object?> fresh(int id, String title, String date,
        {String kind = 'Album', String credit = 'Starset', List<String> artists = const ['starset-id']}) =>
    {
      'release_group_mbid': '$id',
      'release_mbid': 'r$id',
      'release_name': title,
      'release_date': date,
      'release_group_primary_type': kind,
      'artist_credit_name': credit,
      'artist_mbids': artists,
      'caa_id': id,
      'caa_release_mbid': 'r$id',
    };

/// ListenBrainz's fresh releases with Starset's, and MusicBrainz's songs of each release, counting the requests
class FakeFresh {
  final listed = [
    fresh(1, 'Revelations', '2026-12-04'),
    fresh(2, 'Voyager', '2026-11-13', kind: 'Single'),
    fresh(3, 'Other Single', '2026-11-20', kind: 'Single'),
    fresh(4, 'Old Album (Deluxe Edition)', '2026-11-10'),
    fresh(6, 'Next', '2027-03-19'),
    // Another edition of the album, later: one per release group, the earliest
    {...fresh(1, 'Revelations', '2026-12-11'), 'release_mbid': 'r1b'},
    // Not a release of its own kind, and a collaboration led by another artist
    fresh(7, 'Broadcast', '2026-12-01', kind: 'Broadcast'),
    fresh(8, 'Their Song', '2026-12-02', kind: 'Single', credit: 'Another feat. Starset', artists: ['another-id', 'starset-id']),
    // A same named artist, told apart only by its id
    fresh(9, "Same Name's Album", '2026-12-03', artists: ['other-starset-id']),
  ];
  final titles = {
    'r1': ['Voyager', 'Intro'],
    'r2': ['Voyager'],
    'r3': ['Other Single'],
    'r4': ['Monster'],
    'r9': ['Elsewhere'],
  };
  final asked = <String>[];

  ListenBrainz get client => ListenBrainz(
      fetch: (url) async {
        asked.add('fresh');
        return {'payload': {'releases': listed}};
      },
      musicBrainz: MusicBrainz(
          fetch: (url) async {
            final id = url.pathSegments.last;
            if (id == 'release-group') {
              // The search for the coming ones further ahead: one of Starset's, one of another artist
              asked.add('far ${url.queryParameters['query']}');
              return {
                'release-groups': [
                  {
                    'id': 'far1',
                    'title': 'Far Away',
                    'primary-type': 'Album',
                    'first-release-date': '2027-03-19',
                    'artist-credit': [
                      {'name': 'Starset', 'artist': {'id': 'starset-id'}},
                    ],
                  },
                  {
                    'id': 'far2',
                    'title': "Someone Else's",
                    'primary-type': 'Album',
                    'first-release-date': '2027-03-20',
                    'artist-credit': [
                      {'name': 'Someone Else', 'artist': {'id': 'else-id'}},
                    ],
                  },
                  // A month alone is not a day
                  {'id': 'far3', 'title': 'Someday', 'primary-type': 'Album', 'first-release-date': '2027-04'},
                ],
              };
            }
            asked.add(id);
            return {
              'media': [
                {'tracks': [for (final title in titles[id]!) {'title': title}]},
              ],
            };
          },
          gap: Duration.zero),
      gap: Duration.zero);
}

void main() {
  setUpAll(() => initializeDateFormatting());

  group('without Deezer', () {
    test('the same releases come from ListenBrainz in one list, their songs once each', () async {
      SharedPreferences.setMockInitialValues({});
      final all = plays('Starset', ['Monster', 'Voyager'], 6);
      final artists = followedArtists(all);
      final cache = ReleaseCache({});
      final fake = FakeFresh();
      expect(await refreshReleases(cache, artists, _today, listenBrainz: fake.client, ids: {}), isTrue);
      final found = releasesOf(cache, artists, all, _today);
      // The same named artist's album is taken by name, as no id is known
      expect(found.out.map((r) => r.title), ['Revelations', "Same Name's Album", 'Other Single']);
      expect(found.out.first.singles, 1);
      expect(found.out.first.songs, 2);
      expect(found.out.first.heard, isTrue);
      expect(found.out.first.cover, 'https://coverartarchive.org/release/r1/1-500.jpg');
      expect(found.versions.map((r) => r.title), ['Old Album (Deluxe Edition)']);
      expect(found.coming.map((r) => r.title), ['Next']);
      expect(fake.asked..sort(), ['fresh', 'r1', 'r2', 'r3', 'r4', 'r9']);
      // Kept for a day
      expect(await refreshReleases(cache, artists, _today, listenBrainz: fake.client, ids: {}), isFalse);
      // A day later the list is asked for again, the songs kept
      fake.asked.clear();
      await refreshReleases(cache, artists, _today.add(const Duration(days: 1)), listenBrainz: fake.client, ids: {});
      expect(fake.asked, ['fresh']);

      // The background check is told the names, and the ids known, with Premium only
      await rememberAlertArtists(cache, artists, on: true, ids: {});
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString(alertArtistsSetting)!), [
        {'name': 'Starset'},
      ]);
      await rememberAlertArtists(cache, artists, on: true, ids: {artists.single.key: 'starset-id'});
      expect(jsonDecode(prefs.getString(alertArtistsSetting)!), [
        {'name': 'Starset', 'mbid': 'starset-id'},
      ]);
      await rememberAlertArtists(cache, artists, on: false);
      expect(jsonDecode(prefs.getString(alertArtistsSetting)!), isEmpty);
    });

    test("an artist whose id is known takes only its own releases", () async {
      SharedPreferences.setMockInitialValues({});
      final all = plays('Starset', ['Monster', 'Voyager'], 6);
      final artists = followedArtists(all);
      final cache = ReleaseCache({});
      await refreshReleases(cache, artists, _today, listenBrainz: FakeFresh().client, ids: {artists.single.key: 'starset-id'});
      expect(releasesOf(cache, artists, all, _today).out.map((r) => r.title), ['Revelations', 'Other Single']);
    });

    test("a release two artists share is the first one's, as on the desktop", () async {
      SharedPreferences.setMockInitialValues({});
      final all = plays('Starset', ['Monster', 'Voyager'], 6);
      final artists = followedArtists(all);
      final cache = ReleaseCache({});
      final fake = FakeFresh()
        ..listed.add(fresh(10, 'Together', '2026-12-03', kind: 'Single', credit: 'Starset & Sega Bodega'))
        ..titles['r10'] = ['Together'];
      await refreshReleases(cache, artists, _today, listenBrainz: fake.client, ids: {});
      expect(releasesOf(cache, artists, all, _today).out.map((r) => r.title), contains('Together'));
      expect(leadNames('Simon & Garfunkel'), ['simon & garfunkel', 'simon']);
      expect(leadNames('Another feat. Starset'), ['another']);
    });

    test('with Premium the coming ones further ahead come from MusicBrainz, once a day', () async {
      SharedPreferences.setMockInitialValues({});
      final all = plays('Starset', ['Monster', 'Voyager'], 6);
      final artists = followedArtists(all);
      final cache = ReleaseCache({});
      final fake = FakeFresh();
      expect(releasesStale(cache, artists, _today, ahead: 150, useDeezer: false), isTrue);
      await refreshReleases(cache, artists, _today, listenBrainz: fake.client, ids: {}, ahead: 150);
      final far = fake.asked.where((a) => a.startsWith('far')).toList();
      // One search, by name as no id is known, from the 31st day to the 150th
      expect(far, [
        'far firstreleasedate:[2027-01-05 TO 2027-05-04] AND (artistname:"Starset") '
            'AND (primarytype:album OR primarytype:ep OR primarytype:single)',
      ]);
      expect(releasesOf(cache, artists, all, _today, useDeezer: false).coming.map((r) => r.title), ['Next', 'Far Away']);
      expect(releasesStale(cache, artists, _today, ahead: 150, useDeezer: false), isFalse);
      // Kept with the rest
      final again = await ReleaseCache.load();
      expect(releasesOf(again, artists, all, _today, useDeezer: false).coming.map((r) => r.title), ['Next', 'Far Away']);
      // Without Premium no search is made
      final free = FakeFresh();
      await refreshReleases(ReleaseCache({}), artists, _today, listenBrainz: free.client, ids: {});
      expect(free.asked.where((a) => a.startsWith('far')), isEmpty);
    });

    test('a list that could not be asked for leaves the kept ones and is tried again', () async {
      SharedPreferences.setMockInitialValues({});
      final artists = followedArtists(plays('Starset', ['Monster', 'Voyager'], 6));
      final cache = ReleaseCache({});
      final offline = ListenBrainz(fetch: (url) async => throw const SocketExceptionLike(), gap: Duration.zero);
      expect(await refreshReleases(cache, artists, _today, listenBrainz: offline, ids: {}), isFalse);
      expect(cache.stale(artists.single.key, _today), isTrue);
    });
  });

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
    expect(await refreshReleases(cache, artists, _today, deezer: fakeDeezer(), useDeezer: true), isTrue);
    final found = releasesOf(cache, artists, all, _today);
    expect(found.out.map((r) => r.title), ['Revelations', 'Other Single']);
    expect(found.out.first.singles, 1);
    expect(found.out.first.songs, 2);
    expect(found.out.first.heard, isTrue);
    expect(found.out.last.heard, isFalse);
    expect(found.versions.map((r) => r.title), ['Old Album (Deluxe Edition)']);
    expect(found.coming.map((r) => r.title), ['Next']);
    // Kept for a day
    expect(await refreshReleases(cache, artists, _today, deezer: fakeDeezer(), useDeezer: true), isFalse);

    // The background check is told the artists' Deezer ids with Premium only
    await rememberAlertArtists(cache, artists, on: true, useDeezer: true);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString(alertArtistsSetting)!), [
      {'id': 100, 'name': 'Starset'},
    ]);
    await rememberAlertArtists(cache, artists, on: false, useDeezer: true);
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

class SocketExceptionLike implements Exception {
  const SocketExceptionLike();
}
