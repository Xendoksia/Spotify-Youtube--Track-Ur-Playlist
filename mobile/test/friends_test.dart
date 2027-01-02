import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/friends.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/social.dart';
import 'package:playlist_tracker/screens/friend_pages.dart';
import 'package:playlist_tracker/screens/friends_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Roboto from the Flutter SDK, so a text is as wide as on the phone (as login_test.dart)
Future<void> _loadRoboto() async {
  final sdk = Platform.environment['FLUTTER_ROOT'];
  if (sdk == null) return;
  final roboto = FontLoader('Roboto');
  for (final weight in ['regular', 'medium', 'bold']) {
    final file = File('$sdk/bin/cache/artifacts/material_fonts/roboto-$weight.ttf');
    if (file.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await roboto.load();
}

const _me = SocialProfile(username: 'deniz', displayName: 'Deniz', switches: {});

FriendRow _friend(String id, String name, int? score, {bool live = false}) => FriendRow(
  id: id,
  username: name.toLowerCase(),
  displayName: name,
  score: score,
  shared: 41,
  topShared: const ['Evanescence', 'Linkin Park', 'Motionless In White', 'Metallica'],
  song: (name: 'Through Fire & Ashes (Extended Version)', artist: 'Within Temptation', album: 'Single'),
  live: live,
  playedAt: live ? null : DateTime.now().subtract(const Duration(hours: 2)),
);

final _overview = FriendsOverview(
  [_friend('a', 'Ece', 87, live: true), _friend('b', 'Mertcan Yıldırım', 74), _friend('c', 'Zeynep', null)],
  [(const Person(id: 'r', username: 'selin.k', displayName: 'Selin Karaca'), DateTime.now())],
  const [Person(id: 's', username: 'ecemm', displayName: 'ecem')],
  board: const [
    BoardRow(id: 'b', displayName: 'Mertcan Yıldırım', ms: 12 * 3600000, me: false),
    BoardRow(id: 'me', displayName: 'Deniz', ms: 593 * 60000, me: true),
    BoardRow(id: 'a', displayName: 'Ece', ms: 461 * 60000, me: false),
    BoardRow(id: 'z', displayName: 'Zeynep Karadeniz', ms: 150 * 60000, me: false),
  ],
  weekTop: (
    song: (name: 'Sad But True (Remastered 2021)', artist: 'Metallica', album: ''),
    songPlays: 31,
    songPeople: 3,
    artist: 'Motionless In White',
    artistPlays: 58,
    artistPeople: 4,
  ),
  reactions: [Reaction(id: 1, from: 'a', kind: 'same', song: 'Through Fire & Ashes', at: DateTime.now())],
  names: const {'a': 'Ece'},
);

/// The database as the pages see it
class _FakeFriends extends Friends {
  @override
  Future<FriendPage?> page(String id, String period, DateTime now) async => FriendPage(
    person: const Person(id: 'a', username: 'ecee', displayName: 'Ece'),
    since: DateTime(2026, 11, 12),
    now: (name: 'Lacrymosa', artist: 'Evanescence', album: 'The Open Door'),
    match: const {
      'score': 87,
      'shared': 41,
      'top_shared': ['Evanescence', 'Linkin Park'],
    },
    statsHidden: false,
    summary: {
      'ms': 461 * 60000,
      'plays': 142,
      'artist_count': 38,
      'artists': [
        for (final name in ['Evanescence', 'Within Temptation', 'Linkin Park', 'Motionless In White', 'Metallica'])
          {'k': name.toLowerCase(), 'n': name, 'p': 10},
      ],
      'tracks': [
        for (final name in ['Lacrymosa', 'Through Fire & Ashes', 'Figure.09', 'Sad But True', 'The Open Door'])
          {'k': 'x|${name.toLowerCase()}', 'n': name, 'a': 'Evanescence', 'p': 7},
      ],
    },
    recent: [
      {'n': 'Lacrymosa', 'a': 'Evanescence', 'al': 'The Open Door', 'at': '2026-12-06T10:00:00Z'},
    ],
    allTracks: [
      {'k': 'y|bring me to life', 'n': 'Bring Me To Life', 'a': 'Evanescence', 'p': 30},
    ],
  );

  @override
  Future<Map<String, dynamic>?> compare(String id, String period, DateTime now) async => {
    'score': 87,
    'shared': 41,
    'only_me': 18,
    'only_them': 22,
    'me': {'ms': 593 * 60000, 'plays': 174, 'artists': 42},
    'them': {'ms': 461 * 60000, 'plays': 142, 'artists': 38},
    'artists': [
      {'n': 'Evanescence', 'me': 24, 'them': 31},
      {'n': 'Motionless In White', 'me': 13, 'them': 8},
    ],
    'tracks': [
      {'n': 'Lacrymosa', 'a': 'Evanescence', 'me': 7, 'them': 14},
      {'n': 'Sad But True', 'a': 'Metallica', 'me': 14, 'them': 6},
    ],
    'only_me_names': ['Slipknot', 'Three Days Grace', 'Zero 9:36'],
    'only_them_names': ['Within Temptation', 'Nightwish', 'Amaranthe'],
  };

  @override
  Future<List<int?>> matchLine(String id, DateTime now) async => [null, 71, 68, 74, 76, 74, 82, 87];

  final reacted = <String>[];

  @override
  Future<List<String>> sentTo(String id, String key) async => ['heart'];

  @override
  Future<List<String>> react(String id, String kind, FriendSong song) async {
    reacted.add('$kind ${songKey(song)}');
    return [kind];
  }
}

Future<void> _pump(WidgetTester tester, String language, double scale, Widget home) async {
  await _loadRoboto();
  tester.view.physicalSize = const Size(360 * 3, 760 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'LANGUAGE': language});
  final controller = AppController(Repository());
  await controller.load();
  final theme = buildTheme(Brightness.dark);
  await tester.pumpWidget(
    AppScope(
      controller: controller,
      child: MaterialApp(
        theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
        locale: Locale(language),
        supportedLocales: const [Locale('en'), Locale('tr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

/// Scrolls the page to its end, a screen at a time, so every part is laid out
Future<void> _scrollThrough(WidgetTester tester) async {
  for (var step = 0; step < 12; step++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('a score reads high, good, some or low as on the desktop app', () {
    expect(
      [
        for (final score in [null, 12, 30, 50, 74, 75, 100]) matchBand(score),
      ],
      ['low', 'low', 'some', 'good', 'good', 'high', 'high'],
    );
  });

  test('a song told in the last 10 minutes is live, else the last play shows', () {
    final now = DateTime.parse('2026-12-06T12:00:00Z');
    Map<String, dynamic> row(String? at) => {
      'user_id': 'a',
      'username': 'ece',
      'display_name': 'Ece',
      'score': 87,
      'shared': 3,
      'top_shared': ['Evanescence'],
      'now_name': 'Snuff',
      'now_artist': 'Slipknot',
      'now_album': 'All Hope',
      'now_at': at,
      'last_name': 'Lacrymosa',
      'last_artist': 'Evanescence',
      'last_at': '2026-12-06T10:00:00Z',
    };
    final live = FriendRow.fromRow(row('2026-12-06T11:55:00+00:00'), now);
    expect([live.live, live.song?.name, live.playedAt], [true, 'Snuff', null]);
    final old = FriendRow.fromRow(row('2026-12-06T11:40:00+00:00'), now);
    expect([old.live, old.song?.name], [false, 'Lacrymosa']);
    expect(_overview.best?.displayName, 'Ece');
    expect(_overview.taken, 4);
  });

  testWidgets('notices read as sentences in both languages', (tester) async {
    for (final language in ['en', 'tr']) {
      await _pump(tester, language, 1, const SizedBox());
      final context = tester.element(find.byType(SizedBox).first);
      final en = language == 'en';
      expect(
        noticeText(context, ('request', 'Ece', '')),
        en ? 'Ece wants to add you as a friend' : 'Ece seni arkadaş olarak eklemek istiyor',
      );
      expect(
        noticeText(context, ('fire', 'Ece', 'Snuff')),
        en ? 'Ece sent a fire for Snuff' : 'Ece, Snuff için ateş yolladı',
      );
      expect(
        noticeText(context, ('reactions', '4', '')),
        en ? '4 new reactions from your friends' : 'Arkadaşlarından 4 yeni tepki var',
      );
      expect(noticeText(context, ('accepted', '', '')), contains(en ? 'Someone' : 'Biri'));
    }
  });

  test('the side list puts who plays now first, then who played last', () {
    FriendRow friend(String id, {bool live = false, String? at}) => FriendRow(
      id: id,
      username: id,
      displayName: id,
      score: null,
      shared: 0,
      topShared: const [],
      song: null,
      live: live,
      playedAt: at == null ? null : DateTime.parse(at),
    );
    final sorted = byLastPlayed([
      friend('none'),
      friend('old', at: '2026-12-01T10:00:00Z'),
      friend('live', live: true),
      friend('new', at: '2026-12-06T10:00:00Z'),
    ]);
    expect([for (final f in sorted) f.id], ['live', 'new', 'old', 'none']);
  });

  test('a song key is the desktop app track key', () {
    expect(songKey((name: 'Numb  ', artist: 'Linkin Park', album: '')), 'linkin park|numb');
  });

  test('period keys name the current period as the summaries are sent', () {
    final now = DateTime(2026, 12, 9, 12);
    expect([for (final period in friendPeriods) periodKey(period, now)], ['2026-W50', '2026-12', '2026', 'all']);
    expect(lastWeeks(now).first, '2026-W43');
    expect(lastWeeks(now).last, '2026-W50');
  });

  for (final language in ['tr', 'en']) {
    for (final scale in [1.0, 1.3]) {
      final tag = '$language, x$scale';

      testWidgets('the tab shows the best match and the friends on a 360 wide phone ($tag)', (tester) async {
        await _pump(
          tester,
          language,
          scale,
          Scaffold(
            body: ListView(
              children: [FriendsHome(profile: _me, overview: _overview, open: (_) {})],
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('87'), findsWidgets);
        expect(find.text('Mertcan Yıldırım'), findsWidgets);
        await _scrollThrough(tester);
        expect(tester.takeException(), isNull);
        // The podium, the week's song and artist and the reactions are under the friends
        expect(find.byType(Podium), findsOneWidget);
        expect(find.byType(WeekCards), findsOneWidget);
        expect(find.byType(ReactionStrip), findsOneWidget);
        // The covers the strip looked up are kept by Artwork two seconds later
        await tester.pump(const Duration(seconds: 3));
      });

      testWidgets('the side list shows every friend and opens one ($tag)', (tester) async {
        FriendRow? opened;
        await _pump(
          tester,
          language,
          scale,
          Scaffold(
            body: FriendsPanel(friends: _overview.friends, open: (friend) => opened = friend),
          ),
        );
        expect(tester.takeException(), isNull);
        for (final friend in _overview.friends) {
          expect(find.text(friend.displayName), findsWidgets);
        }
        await tester.tap(find.text(_overview.friends.first.displayName).last);
        expect(opened?.id, _overview.friends.first.id);
      });

      testWidgets('last week\'s podium and top are named so ($tag)', (tester) async {
        final lastWeek = FriendsOverview(
          _overview.friends,
          _overview.incoming,
          _overview.sent,
          board: _overview.board,
          weekTop: _overview.weekTop,
          lastWeek: true,
          names: _overview.names,
        );
        await _pump(
          tester,
          language,
          scale,
          Scaffold(
            body: ListView(
              children: [FriendsHome(profile: _me, overview: lastWeek, open: (_) {})],
            ),
          ),
        );
        await _scrollThrough(tester);
        expect(tester.takeException(), isNull);
        final podium = language == 'tr' ? 'GEÇEN HAFTANIN KÜRSÜSÜ' : 'LAST WEEK\'S PODIUM';
        final song = language == 'tr' ? 'GEÇEN HAFTANIN ŞARKISI' : 'LAST WEEK\'S SONG';
        expect(find.text(podium), findsOneWidget);
        expect(find.text(song), findsOneWidget);
      });

      testWidgets('adding friends shows the search and the own username ($tag)', (tester) async {
        await _pump(
          tester,
          language,
          scale,
          AddFriendsScreen(username: 'deniz', overview: _overview, full: false, friends: _FakeFriends()),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(TextField), findsOneWidget);
        expect(find.text('Selin Karaca'), findsNothing);
        await _scrollThrough(tester);
        expect(find.text('@deniz'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the requests page lists requests both ways ($tag)', (tester) async {
        await _pump(
          tester,
          language,
          scale,
          AddFriendsScreen(
            username: 'deniz',
            overview: _overview,
            full: false,
            friends: _FakeFriends(),
            requests: true,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(TextField), findsNothing);
        expect(find.text('Selin Karaca'), findsOneWidget);
        await _scrollThrough(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the requests page says when there are none ($tag)', (tester) async {
        await _pump(
          tester,
          language,
          scale,
          AddFriendsScreen(
            username: 'deniz',
            overview: const FriendsOverview([], [], []),
            full: false,
            friends: _FakeFriends(),
            requests: true,
          ),
        );
        expect(find.textContaining(language == 'tr' ? 'Şu an istek yok' : 'No requests right now'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a friend page draws every part ($tag)', (tester) async {
        final friends = _FakeFriends();
        await _pump(tester, language, scale, FriendScreen(id: 'a', store: DataStore(Repository()), friends: friends));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('Ece'), findsWidgets);
        // A reaction to the song playing now goes with its key
        await tester.tap(find.text('\u{1F525}'));
        await tester.pump();
        expect(friends.reacted, ['fire evanescence|lacrymosa']);
        await _scrollThrough(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the compare page draws every part ($tag)', (tester) async {
        await _pump(tester, language, scale, CompareScreen(id: 'a', name: 'Ece', friends: _FakeFriends()));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('41'), findsOneWidget);
        await _scrollThrough(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
