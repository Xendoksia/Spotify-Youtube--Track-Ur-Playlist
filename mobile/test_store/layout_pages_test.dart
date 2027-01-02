// The friends and account pages in every layout on the phone, drawn from the made up history of tools/demo_data.py
// with a made up account and friends answered in place of the account service (no phone, account or database
// touched), to look at how each layout dresses them. Not one of the tests: run on its own with the folder
// tools/store_shots.py exported shots.json into,
//   flutter test test_store/layout_pages_test.dart --dart-define=SHOTS=<folder> [--dart-define=LAYOUTS=pixel,kaset]
//   [--dart-define=THEME=light]
// and the pictures land in <folder>/layouts as <layout>-<page>.png.
// Outside test/, so the analyzer takes it for app code: the test-only helpers are meant here.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/genres.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/mood.dart';
import 'package:playlist_tracker/data/now_playing.dart';
import 'package:playlist_tracker/data/friends.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/years.dart';
import 'package:playlist_tracker/l10n/strings.dart';
import 'package:playlist_tracker/layouts/area.dart';
import 'package:playlist_tracker/layouts/layouts.dart';
import 'package:playlist_tracker/screens/account_data_screen.dart';
import 'package:playlist_tracker/screens/account_screen.dart';
import 'package:playlist_tracker/screens/discover_screen.dart';
import 'package:playlist_tracker/screens/friend_pages.dart';
import 'package:playlist_tracker/screens/friends_screen.dart';
import 'package:playlist_tracker/screens/photo_credits_screen.dart';
import 'package:playlist_tracker/screens/play_menu.dart';
import 'package:playlist_tracker/screens/recording_setup_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/mini_player.dart';
import 'package:playlist_tracker/widgets/sliding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const folder = String.fromEnvironment('SHOTS');

late Map<String, dynamic> demo;

Future<void> _loadFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT'];
  for (final name in ['Roboto']) {
    final roboto = FontLoader(name);
    for (final weight in ['light', 'regular', 'medium', 'bold', 'black']) {
      final file = File('$sdk/bin/cache/artifacts/material_fonts/roboto-$weight.ttf');
      if (file.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await roboto.load();
  }
  // The app's own fonts (the layouts', the share cards'), as pubspec.yaml lists them
  String? family;
  final files = <String, List<String>>{};
  for (final line in File('pubspec.yaml').readAsLinesSync()) {
    final name = RegExp(r'^\s+- family: (.+)$').firstMatch(line);
    if (name != null) family = name.group(1)!.trim();
    final asset = RegExp(r'^\s+- asset: (assets/fonts/.+)$').firstMatch(line);
    if (asset != null && family != null) (files[family] ??= []).add(asset.group(1)!.trim());
  }
  for (final MapEntry(:key, :value) in files.entries) {
    final loader = FontLoader(key);
    for (final file in value) {
      loader.addFont(Future.value(ByteData.sublistView(File(file).readAsBytesSync())));
    }
    await loader.load();
  }
  // The phone's system font has the trend arrows (▲ ▼) the SDK's Roboto lacks
  final symbols = FontLoader('Symbols')
    ..addFont(Future.value(ByteData.sublistView(File('C:/Windows/Fonts/seguisym.ttf').readAsBytesSync())));
  await symbols.load();
  final icons = FontLoader('MaterialIcons');
  final iconFile = File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFile.existsSync()) {
    icons.addFont(Future.value(ByteData.sublistView(iconFile.readAsBytesSync())));
    await icons.load();
  }
}

String _uri(String path) => 'file://${path.replaceAll('\\', '/')}';

/// What the app keeps between runs, filled with the demo's covers, photos and genres
Map<String, Object> _prefs() {
  final artwork = <String, Object>{
    for (final cover in (demo['covers'] as List).cast<Map<String, dynamic>>())
      (cover['album'] as String).isEmpty
          ? 'cover:${textKey(cover['artist'])}||${textKey(cover['name'])}'
          : 'cover:${textKey(cover['artist'])}|${textKey(cover['album'])}': _uri(cover['file']),
    for (final MapEntry(:key, :value) in (demo['photos'] as Map<String, dynamic>).entries)
      'artist:${textKey(key)}': _uri(value as String),
  };
  final genres = {
    for (final MapEntry(:key, :value) in (demo['genres'] as Map<String, dynamic>).entries)
      textKey(key): {'id': '', 'genres': value, 'source': 'wikidata'},
  };
  return {
    'LANGUAGE': 'tr',
    'THEME': 'dark',
    'ACCOUNT_PLAN': 'premium',
    'ARTWORK': jsonEncode(artwork),
    'ARTWORK_VERSION': 3,
    'ARTIST_GENRES': jsonEncode(genres),
  };
}

List<Play> _plays() => [
      for (final row in (demo['plays'] as List).cast<Map<String, dynamic>>())
        Play(
          uid: row['uid'],
          deviceId: 'phone',
          playedAt: DateTime.parse(row['played_at']).toLocal(),
          artist: row['artist'],
          name: row['name'],
          album: row['album'],
          msPlayed: row['ms_played'],
          source: 'android',
          app: 'spotify',
        ),
    ];

/// Lets the pictures on disk load: they decode outside the test's fake clock
Future<void> _settle(WidgetTester tester, {Duration step = const Duration(milliseconds: 400)}) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(step);
  }
}

Future<void> _save(WidgetTester tester, String name, {bool settled = false}) async {
  if (!settled) await _settle(tester);
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = File('$folder/layouts/$name.png')..createSync(recursive: true);
    out.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

ThemeData _theme(Brightness brightness) {
  final theme = buildTheme(brightness);
  return theme.copyWith(textTheme: theme.textTheme.apply(fontFamilyFallback: const ['Symbols']));
}

/// The home screen's frame as home_screen.dart builds it: the page behind the mini player and the floating bar
class _Shell extends StatelessWidget {
  final Widget page;
  final int tab;
  final DataStore store;
  final NowPlaying nowPlaying;
  final ValueNotifier<Mood?> mood;

  const _Shell({required this.page, required this.tab, required this.store, required this.nowPlaying, required this.mood});

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        body: SafeArea(bottom: false, child: page),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MiniPlayer(nowPlaying: nowPlaying, store: store),
            ValueListenableBuilder<Mood?>(
              valueListenable: mood,
              builder: (context, mood, _) => SlidingNavigationBar(
                selected: tab,
                color: tab == 0 ? mood?.color(Theme.of(context).brightness) : null,
                onSelected: (_) {},
                items: [
                  BarItem(Icons.bar_chart_outlined, Icons.bar_chart, context.t('nav.listening'), 'stats'),
                  BarItem(Icons.album_outlined, Icons.album, context.t('nav.releases'), 'disc'),
                  BarItem(Icons.explore_outlined, Icons.explore, context.t('nav.discover'), 'discover'),
                  BarItem(Icons.group_outlined, Icons.group, context.t('nav.friends'), 'friends'),
                  BarItem(Icons.person_outline, Icons.person, context.t('nav.account'), 'account'),
                ],
              ),
            ),
          ],
        ),
      );
}

/// The song the mini player shows as playing
const _playing = Song(
    title: 'Glass Orchard Lights', artist: 'Juniper Static', album: 'Glass Orchard', duration: 276000, position: 151000,
    playing: true, recorded: true);

Future<DataStore> _app(WidgetTester tester, Widget Function(DataStore, ValueNotifier<Mood?>) page,
    {int tab = 0, Map<String, Object> prefs = const {}, ThemeMode theme = ThemeMode.dark}) async {
  tester.view
    ..physicalSize = const Size(1080, 2160)
    ..devicePixelRatio = 3
    // The status bar's 24 dp, which the framing draws into
    ..padding = const FakeViewPadding(top: 72)
    ..viewPadding = const FakeViewPadding(top: 72);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({..._prefs(), ...prefs});
  final controller = AppController(Repository());
  await controller.load();
  await Genres.instance.load();
  final store = DataStore(controller.repository)
    ..loaded = true
    ..allPlays = _plays()
    ..songYears = {
      for (final song in (demo['years'] as List).cast<Map<String, dynamic>>())
        yearKey(song['artist'], song['name']): song['year'] as int,
    };
  store.plays = store.allPlays;
  final nowPlaying = NowPlaying()
    ..hasAccess = true
    ..song = Song(
        title: _playing.title, artist: _playing.artist, album: _playing.album, duration: _playing.duration,
        position: _playing.position, positionAt: DateTime.now(), playing: true, recorded: true);
  final mood = ValueNotifier<Mood?>(null);
  await tester.pumpWidget(RepaintBoundary(
    key: const ValueKey('shot'),
    child: AppScope(
      controller: controller,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: theme,
        locale: const Locale('tr'),
        supportedLocales: const [Locale('en'), Locale('tr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: _Shell(page: page(store, mood), tab: tab, store: store, nowPlaying: nowPlaying, mood: mood),
      ),
    ),
  ));
  await _settle(tester);
  addTearDown(() => tester.pumpWidget(const SizedBox()));
  return store;
}


const _layouts = String.fromEnvironment('LAYOUTS');
const _themeName = String.fromEnvironment('THEME', defaultValue: 'dark');

/// The account's and the friends' other screens too (--dart-define=EXTRA=true)
const _extra = bool.fromEnvironment('EXTRA');

const _me = '26c9c4ba-0000-4000-8000-000000000000';

typedef _Song = ({String name, String artist, String album});

/// The demo's most played artists and songs, for the friends' covers and photos
late List<String> _artists;
late List<_Song> _songs;

void _pickNames() {
  final artists = <String, int>{};
  final songs = <String, (_Song, int)>{};
  for (final row in (demo['plays'] as List).cast<Map<String, dynamic>>()) {
    artists.update(row['artist'] as String, (n) => n + 1, ifAbsent: () => 1);
    final key = '${row['artist']}|${row['name']}';
    final old = songs[key];
    songs[key] = ((name: row['name'] as String, artist: row['artist'] as String, album: row['album'] as String? ?? ''),
        (old?.$2 ?? 0) + 1);
  }
  _artists = (artists.entries.toList()..sort((a, b) => b.value - a.value)).map((e) => e.key).toList();
  _songs = (songs.values.toList()..sort((a, b) => b.$2 - a.$2)).map((e) => e.$1).toList();
}

String _iso(Duration ago) => DateTime.now().subtract(ago).toUtc().toIso8601String();

_Song _song(int i) => _songs[i % _songs.length];
String _artist(int i) => _artists[i % _artists.length];

const _people = [('f1', 'ayse', 'Ayşe Kaya'), ('f2', 'mert', 'Mert Demir'), ('f3', 'zeynep', 'Zeynep Ak'),
  ('f4', 'can', 'Can Tan'), ('f5', 'elif', 'Elif Su')];

Map<String, Object?> _profile(String username, String name) => {'username': username, 'display_name': name,
  'share_now': true, 'share_recent': true, 'share_stats': true, 'share_board': true, 'discoverable': true};

/// The account service's answers, by the table or function asked
Object? _answer(http.Request request) {
  switch (request.url.path.split('/').last) {
    case 'profiles':
      final id = request.url.queryParameters['user_id']?.replaceFirst('eq.', '');
      if (id == _me) return _profile('deniz', 'Deniz K.');
      final person = _people.firstWhere((p) => p.$1 == id, orElse: () => _people.first);
      return _profile(person.$2, person.$3);
    case 'friends_overview':
      return [
        for (final (i, person) in _people.indexed)
          {
            'user_id': person.$1, 'username': person.$2, 'display_name': person.$3,
            'score': [86, 71, 54, 38, null][i], 'shared': [24, 17, 9, 4, 0][i],
            'top_shared': [_artist(i), _artist(i + 1)],
            'now_at': i < 2 ? _iso(const Duration(minutes: 1)) : null,
            'now_name': i < 2 ? _song(i + 2).name : null, 'now_artist': i < 2 ? _song(i + 2).artist : null,
            'now_album': i < 2 ? _song(i + 2).album : null,
            'last_name': _song(i + 2).name, 'last_artist': _song(i + 2).artist, 'last_album': _song(i + 2).album,
            'last_at': _iso(Duration(hours: [0, 2, 20, 70, 170][i])),
          },
      ];
    case 'social_list':
      return [
        for (final person in _people)
          {'user_id': person.$1, 'username': person.$2, 'display_name': person.$3, 'state': 'friend',
            'since': '2026-12-06T10:00:00Z'},
        {'user_id': 'r1', 'username': 'deniz_b', 'display_name': 'Deniz B.', 'state': 'received',
          'since': _iso(const Duration(days: 1))},
      ];
    case 'week_board':
      return [
        {'user_id': 'f1', 'display_name': 'Ayşe Kaya', 'ms': 51600000, 'me': false},
        {'user_id': _me, 'display_name': 'Deniz K.', 'ms': 39900000, 'me': true},
        {'user_id': 'f2', 'display_name': 'Mert Demir', 'ms': 31680000, 'me': false},
        {'user_id': 'f3', 'display_name': 'Zeynep Ak', 'ms': 18120000, 'me': false},
        {'user_id': 'f4', 'display_name': 'Can Tan', 'ms': 9600000, 'me': false},
      ];
    case 'friends_week_top':
      return {
        'track': {'name': _song(0).name, 'artist': _song(0).artist, 'plays': 41, 'people': 3},
        'artist': {'name': _artist(0), 'plays': 96, 'people': 4},
      };
    case 'reactions':
      return [
        {'id': 2, 'from_user': 'f1', 'kind': 'fire', 'name': _song(1).name, 'artist': _song(1).artist,
          'created_at': _iso(const Duration(hours: 1))},
        {'id': 1, 'from_user': 'f2', 'kind': 'same', 'name': _song(3).name, 'artist': _song(3).artist,
          'created_at': _iso(const Duration(days: 1))},
        {'id': 0, 'from_user': 'f3', 'kind': 'heart', 'name': _song(5).name, 'artist': _song(5).artist,
          'created_at': _iso(const Duration(days: 2))},
        {'id': -1, 'from_user': 'f4', 'kind': 'fire', 'name': _song(2).name, 'artist': _song(2).artist,
          'created_at': _iso(const Duration(days: 3))},
        {'id': -2, 'from_user': 'f1', 'kind': 'heart', 'name': _song(7).name, 'artist': _song(7).artist,
          'created_at': _iso(const Duration(days: 5))},
      ];
    case 'social_snapshots':
      return [
        {
          'period': 'month', 'period_key': '', 'data': {
            'ms': 165600000, 'plays': 742, 'artist_count': 21,
            'artists': [for (var i = 0; i < 6; i++) {'n': _artist(i), 'k': _artist(i).toLowerCase(), 'p': 60 - i * 8}],
            'tracks': [
              for (var i = 0; i < 6; i++)
                {'n': _song(i).name, 'a': _song(i).artist, 'k': '${_song(i).artist}|${_song(i).name}'.toLowerCase(),
                  'p': 44 - i * 6},
            ],
          },
        },
        {
          'period': 'recent', 'period_key': '', 'data': {
            'plays': [
              for (var i = 0; i < 5; i++)
                {'n': _song(i + 3).name, 'a': _song(i + 3).artist, 'al': _song(i + 3).album,
                  'at': _iso(Duration(minutes: 8 + i * 17))},
            ],
          },
        },
        {
          'period': 'all', 'period_key': '', 'data': {
            'tracks': [for (var i = 0; i < 14; i++) {'n': _song(i + 6).name, 'a': _song(i + 6).artist, 'k': 'x$i', 'p': 30 - i}],
          },
        },
      ];
    case 'now_playing':
      return {'name': _song(2).name, 'artist': _song(2).artist, 'album': _song(2).album,
        'updated_at': _iso(const Duration(minutes: 1))};
    case 'compare_with':
      return {'score': 86, 'shared': 24, 'top_shared': [_artist(0), _artist(1)]};
    case 'compare_detail':
      return {
        'score': 86, 'shared': 24, 'only_me': 61, 'only_them': 44,
        'me': {'ms': 39900000, 'plays': 211, 'artists': 18},
        'them': {'ms': 51600000, 'plays': 264, 'artists': 12},
        'artists': [for (var i = 0; i < 4; i++) {'n': _artist(i), 'me': 40 - i * 8, 'them': 30 - i * 4}],
        'tracks': [for (var i = 0; i < 3; i++) {'n': _song(i).name, 'a': _song(i).artist, 'me': 40 - i * 6, 'them': 30 - i * 5}],
        'only_me_names': [for (var i = 4; i < 7; i++) _artist(i)],
        'only_them_names': [for (var i = 1; i < 4; i++) _artist(i)],
      };
    case 'match_history':
      return [for (final score in [52, 60, 58, 71, 69, 77, 80, 86]) {'score': score}];
    case 'entitlements':
      return {'premium_since': '2026-12-03T10:00:00Z', 'premium_until': '2027-12-03T10:00:00Z', 'period': 'year',
        'trial_until': null, 'source': 'google_play'};
  }
  return [];
}

String _jwt(int exp) {
  String part(Object value) => base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': _me, 'exp': exp, 'role': 'authenticated'})}.c2ln';
}

http.Response? _log(http.Request request) {
  if (const bool.fromEnvironment('LOG')) debugPrint('ASK ${request.method} ${request.url}');
  return null;
}

/// The made up account: the service answered by [_answer], a session that never runs out
Future<void> _account() async {
  await Supabase.initialize(
    url: 'http://account.invalid',
    publishableKey: 'preview',
    httpClient: MockClient((request) async => _log(request) ?? http.Response.bytes(utf8.encode(jsonEncode(_answer(request))), 200,
        headers: {'content-type': 'application/json; charset=utf-8'}, request: request)),
    authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(), detectSessionInUri: false, autoRefreshToken: false),
  );
  final exp = DateTime.now().add(const Duration(days: 3650)).millisecondsSinceEpoch ~/ 1000;
  await Supabase.instance.client.auth.recoverSession(jsonEncode({
    'access_token': _jwt(exp), 'expires_in': 3600, 'expires_at': exp, 'refresh_token': 'preview',
    'token_type': 'bearer',
    'user': {'id': _me, 'aud': 'authenticated', 'email': 'deniz@ornek.example', 'app_metadata': {'provider': 'google'},
      'user_metadata': {'full_name': 'Deniz K.'}, 'created_at': '2025-11-05T10:00:00Z'},
  }));
}

/// The front screen's vertical list (the last one found is on the route on top)
Finder _scroller() => find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;

Future<void> _down(WidgetTester tester, double by) async {
  await tester.drag(_scroller(), Offset(0, -by));
  await _settle(tester);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await _loadFonts();
    demo = jsonDecode(File('$folder/shots.json').readAsStringSync()) as Map<String, dynamic>;
    _pickNames();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockStreamHandler(
        const EventChannel('playlist_tracker/now_playing/events'), MockStreamHandler.inline(onListen: (_, _) {}));
    messenger.setMockMethodCallHandler(const MethodChannel('playlist_tracker/now_playing'), (call) async {
      return call.method == 'hasAccess' ? true : null;
    });
    final temp = Directory('$folder/temp')..createSync(recursive: true);
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => temp.path);
    SharedPreferences.setMockInitialValues({});
    await _account();
  });

  testWidgets('layout pages', (tester) async {
    final layouts = _layouts.isEmpty ? layoutIds : _layouts.split(',');
    final mode = _themeName == 'light' ? ThemeMode.light : ThemeMode.dark;
    for (final layout in layouts) {
      final prefs = {layoutSetting: layout, planSetting: 'premium'};
      await _app(tester, (store, mood) => LayoutWash(mood: mood, child: AccountScreen(store: store, nowPlaying: NowPlaying())),
          tab: 4, prefs: prefs, theme: mode);
      await _save(tester, '$layout-account-1');
      await _down(tester, 900);
      await _save(tester, '$layout-account-2');
      final store = await _app(tester, (store, mood) => LayoutWash(mood: mood, child: FriendsScreen(store: store, active: true)),
          tab: 3, prefs: prefs, theme: mode);
      await _save(tester, '$layout-friends-1');
      await _down(tester, 900);
      await _save(tester, '$layout-friends-2');
      // Down to the reactions strip at the foot
      await _down(tester, 900);
      await _save(tester, '$layout-friends-3');
      final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
      navigator.push(MaterialPageRoute<void>(builder: (_) => LayoutScreen(child: FriendScreen(id: 'f1', store: store))));
      await _settle(tester);
      await _save(tester, '$layout-friend-1');
      await _down(tester, 900);
      await _save(tester, '$layout-friend-2');
      navigator.push(MaterialPageRoute<void>(builder: (_) => const LayoutScreen(child: CompareScreen(id: 'f1', name: 'Ayşe Kaya'))));
      await _settle(tester);
      await _save(tester, '$layout-compare-1');
      await _down(tester, 900);
      await _save(tester, '$layout-compare-2');
      navigator.push(MaterialPageRoute<void>(builder: (_) => const LayoutScreen(child: SocialSettingsScreen())));
      await _settle(tester);
      await _save(tester, '$layout-form');
      if (_extra) {
        final overview = await tester.runAsync(() => Friends().overview());
        // Opened as the app opens them (account_screen.dart), the all-ground ones with ground: true
        for (final (name, screen, ground) in [
          ('requests', AddFriendsScreen(username: 'deniz', overview: overview!, full: false, requests: true), false),
          ('add', AddFriendsScreen(username: 'deniz', overview: overview, full: false), false),
          ('data', const AccountDataScreen(), false),
          ('credits', PhotoCreditsScreen(store: store), true),
          ('ignored', const IgnoredScreen(), true),
          ('hidden', const HiddenScreen(), true),
          ('setup', RecordingSetupScreen(store: store, nowPlaying: NowPlaying(), ownId: 'phone'), true),
        ]) {
          navigator.push(MaterialPageRoute<void>(builder: (_) => LayoutScreen(ground: ground, child: screen)));
          await _settle(tester);
          await _save(tester, '$layout-$name');
        }
      }
      await tester.pumpWidget(const SizedBox());
    }
  }, timeout: const Timeout(Duration(minutes: 60)));
}
