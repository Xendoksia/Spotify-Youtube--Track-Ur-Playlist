// Play Store pictures of the phone app, the real pages drawn from the made up history of tools/demo_data.py (no
// real artist or cover anywhere). Not one of the tests: run on its own with the folder tools/store_shots.py exported
// shots.json into,
//   flutter test test_store/store_shots_test.dart --dart-define=SHOTS=<folder> --plain-name <shot>
// and the pictures land in <folder>/shots at 1080x2160. Run each shot on its own: a picture looked up at the end of
// one test is never found in the next. The share cards are left out, as their texts name no font and the tests draw
// such texts as boxes.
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
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/genres.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/mood.dart';
import 'package:playlist_tracker/data/now_playing.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/layouts/layouts.dart';
import 'package:playlist_tracker/data/years.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/screens/discover_screen.dart';
import 'package:playlist_tracker/screens/listening/listening_screen.dart';
import 'package:playlist_tracker/screens/listening/wrapped_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/l10n/strings.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/mini_player.dart';
import 'package:playlist_tracker/widgets/sliding.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    final out = File('$folder/shots/$name.png')..createSync(recursive: true);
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

Future<void> noRefresh() async {}

Widget _statistics(DataStore store, ValueNotifier<Mood?> mood) => ListeningScreen(store: store, onRefresh: noRefresh, mood: mood);

/// Last month on the statistics page, the one the demo fills
Future<void> _lastMonth(WidgetTester tester) async {
  await tester.tap(find.text('Ay'));
  await _settle(tester);
  await tester.tap(find.byIcon(Icons.chevron_left).first);
  await _settle(tester);
}

Future<void> _scroll(WidgetTester tester, double by) async {
  await tester.drag(find.byType(Scrollable).first, Offset(0, -by));
  await _settle(tester);
}

/// The page's own vertical list (not a row of chips or covers)
Finder _page() => find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

/// A picture every screen's height down the page, until it ends (at most [most])
Future<void> _down(WidgetTester tester, String name, {double by = 560, int most = 14}) async {
  for (var step = 1; step <= most; step++) {
    await _save(tester, '$name-${step.toString().padLeft(2, '0')}');
    final position = tester.state<ScrollableState>(_page()).position;
    if (position.pixels >= position.maxScrollExtent - 1) return;
    await tester.drag(_page(), Offset(0, -by));
    await _settle(tester);
  }
}

/// Taps [text] once it is scrolled into view
Future<void> _open(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 300, scrollable: _page());
  await _settle(tester);
  await tester.tap(target);
  await _settle(tester);
}

/// Every slide of a summary, each gone to at once and drawn before its own timer moves on (a tap would land on a star
/// or a row that takes it)
Future<void> _slides(WidgetTester tester, String name, DataStore store, DateRange range) async {
  Navigator.of(tester.element(find.byType(ListeningScreen)))
      .push(MaterialPageRoute<void>(builder: (_) => WrappedScreen(store: store, month: range)));
  await _settle(tester, step: const Duration(milliseconds: 60));
  final pages = tester.widget<PageView>(find.byType(PageView).first).controller!;
  final count = (pages.position.maxScrollExtent / pages.position.viewportDimension).round() + 1;
  for (var slide = 0; slide < count; slide++) {
    pages.jumpToPage(slide);
    await _settle(tester, step: const Duration(milliseconds: 60));
    await _save(tester, '$name-${(slide + 1).toString().padLeft(2, '0')}', settled: true);
  }
}

/// The demo's Discover answer as the phone keeps it (discover.dart), worked out just now
Map<String, Object> _discover() {
  final saved = Map<String, dynamic>.of(demo['discover'] as Map<String, dynamic>)
    ..['at'] = DateTime.now().millisecondsSinceEpoch
    ..['model'] = 6;
  return {'DISCOVER': jsonEncode(saved)};
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await _loadFonts();
    demo = jsonDecode(File('$folder/shots.json').readAsStringSync()) as Map<String, dynamic>;
    // The phone's side of the channels: no player and no recorder here, the pages answer for themselves
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockStreamHandler(
        const EventChannel('playlist_tracker/now_playing/events'), MockStreamHandler.inline(onListen: (_, _) {}));
    messenger.setMockMethodCallHandler(const MethodChannel('playlist_tracker/now_playing'), (call) async {
      return call.method == 'hasAccess' ? true : null;
    });
    final temp = Directory('$folder/temp')..createSync(recursive: true);
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => temp.path);
  });

  testWidgets('statistics', (tester) async {
    await _app(tester, _statistics);
    await _lastMonth(tester);
    await _save(tester, '01-statistics');
    await _scroll(tester, 1000);
    await _save(tester, '01b-statistics-lists');
  });

  testWidgets('track', (tester) async {
    await _app(tester, _statistics);
    await _lastMonth(tester);
    await tester.tap(find.text('Glass Orchard Lights').first);
    await _settle(tester);
    await _save(tester, '02-track');
    // From the hours of the day down, a page's screen at a time
    for (final (step, by) in [(1, 630.0), (2, 560.0), (3, 560.0)]) {
      await _scroll(tester, by);
      await _save(tester, '02-track-$step');
    }
  });

  testWidgets('year', (tester) async {
    await _app(tester, _statistics);
    await tester.tap(find.text('Yıl'));
    await _settle(tester);
    await tester.tap(find.byIcon(Icons.chevron_left).first);
    await _settle(tester);
    for (final step in [1, 2, 3, 4, 5, 6]) {
      await _scroll(tester, 650);
      await _save(tester, '03-year-$step');
    }
  });

  testWidgets('summary', (tester) async {
    final store = await _app(tester, _statistics);
    Navigator.of(tester.element(find.byType(ListeningScreen)))
        .push(MaterialPageRoute<void>(builder: (_) => WrappedScreen(store: store, month: DateRange(DateTime(2026, 12), DateTime(2027)))));
    await _settle(tester);
    for (final step in [1, 2, 3, 4, 5, 6, 7, 8]) {
      await _save(tester, '04-summary-$step');
      await tester.tapAt(const Offset(320, 400));
      await _settle(tester);
    }
  });

  testWidgets('discover', (tester) async {
    await _app(tester, (store, _) => DiscoverScreen(store: store, onRefresh: noRefresh, active: true),
        tab: 2, prefs: _discover());
    await _save(tester, '05-discover');
    await _scroll(tester, 900);
    await _save(tester, '05b-discover');
  });

  for (final layout in ['synth', 'kaset', 'siber', 'ukiyo']) {
    testWidgets('layout $layout', (tester) async {
      await _app(tester, _statistics, prefs: {'LAYOUT': layout});
      await _lastMonth(tester);
      await _save(tester, '07-layout-$layout');
    });
  }

  // More pictures to pick from (the whole statistics pages, the detail pages, the summaries, every layout)
  testWidgets('page week', (tester) async {
    await _app(tester, _statistics);
    await _down(tester, '10-week');
  });

  testWidgets('page month', (tester) async {
    await _app(tester, _statistics);
    await _lastMonth(tester);
    await _down(tester, '11-month', most: 24);
  });

  testWidgets('page year', (tester) async {
    await _app(tester, _statistics);
    await tester.tap(find.text('Yıl'));
    await _settle(tester);
    await tester.tap(find.byIcon(Icons.chevron_left).first);
    await _settle(tester);
    await _down(tester, '12-year', most: 24);
  });

  testWidgets('page all', (tester) async {
    await _app(tester, _statistics);
    await tester.tap(find.text('Tümü'));
    await _settle(tester);
    await _down(tester, '13-all', most: 24);
  });

  testWidgets('page artist', (tester) async {
    await _app(tester, _statistics);
    await _lastMonth(tester);
    // The top artist's card (its name is also under the top track)
    await _open(tester, find.text('8 farklı şarkı').first);
    await _down(tester, '14-artist');
  });

  testWidgets('page album', (tester) async {
    await _app(tester, _statistics);
    await _lastMonth(tester);
    await tester.tap(find.text('Glass Orchard Lights').first);
    await _settle(tester);
    await _open(tester, find.text('Albümü aç'));
    await _down(tester, '15-album');
  });

  testWidgets('page top list', (tester) async {
    await _app(tester, _statistics);
    await _lastMonth(tester);
    // The first "see the whole list" is under the top tracks, two screens down
    await tester.drag(_page(), const Offset(0, -1100));
    await _settle(tester);
    await tester.tap(find.text('Tüm listeyi gör').first);
    await _settle(tester);
    await _down(tester, '16-toplist', most: 3);
  });

  testWidgets('slides month', (tester) async {
    final store = await _app(tester, _statistics);
    await _slides(tester, '17-summary', store, DateRange(DateTime(2026, 12), DateTime(2027)));
  });

  testWidgets('slides year', (tester) async {
    final store = await _app(tester, _statistics);
    await _slides(tester, '18-yearsummary', store, DateRange(DateTime(2026), DateTime(2027)));
  });

  testWidgets('page light', (tester) async {
    await _app(tester, _statistics, theme: ThemeMode.light);
    await _lastMonth(tester);
    await _down(tester, '19-light', most: 4);
  });

  for (final layout in readyLayouts.where((name) => name != classicLayout)) {
    testWidgets('every layout $layout', (tester) async {
      await _app(tester, _statistics, prefs: {'LAYOUT': layout});
      await _lastMonth(tester);
      await _down(tester, '20-layout-$layout', most: 2, by: 900);
    });
  }
}
