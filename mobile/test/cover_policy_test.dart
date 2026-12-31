import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/artwork.dart';
import 'package:playlist_tracker/data/cover_policy.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/shared_cache.dart';
import 'package:playlist_tracker/screens/listening/listening_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/artwork_image.dart';
import 'package:playlist_tracker/widgets/share_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens_test.dart' show noRefresh, pump;
import 'share_card_test.dart' show week;

/// app_flags and blocked_covers served as PostgREST serves them, with the headers each request came with
Future<(HttpServer, List<HttpHeaders>)> _database({required bool covers, List<String> blocked = const []}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final asked = <HttpHeaders>[];
  server.listen((request) async {
    asked.add(request.headers);
    final rows = request.uri.path.endsWith('/app_flags')
        ? [
            {'key': 'covers_enabled', 'enabled': covers},
          ]
        : [
            for (final key in blocked) {'key': key},
          ];
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(rows));
    await request.response.close();
  });
  return (server, asked);
}

/// A database client logged out, with the public key only
SupabaseClient _client(int port) => SupabaseClient('http://127.0.0.1:$port', 'sb_publishable_test',
    authOptions: const AuthClientOptions(autoRefreshToken: false));

Artwork _artwork(CoverPolicy policy) =>
    Artwork(fetch: (_) async => throw StateError('no catalog in tests'), shared: SharedCache(client: () => null), policy: policy);

void main() {
  setUpAll(() => initializeDateFormatting());
  tearDown(() => CoverPolicy.instance.set(covers: true));

  test('keys typed on the dashboard are folded as the apps fold them', () {
    expect(CoverPolicy.normal('cover:Linkin  Park|METEORA'), 'cover:linkin park|meteora');
    expect(CoverPolicy.normal('Release:ABC'), 'release:abc');
    expect(coverKeys('Linkin Park', 'Meteora (Deluxe)', 'Numb'),
        ['cover:linkin park|meteora', 'cover:linkin park|meteora (deluxe)']);
    expect(coverKeys('A', '', 'Song'), ['cover:a||song']);
  });

  test('covers off hide a cover kept on the phone, a blocked one hides only itself', () async {
    SharedPreferences.setMockInitialValues({
      'ARTWORK_VERSION': 3,
      'ARTWORK': jsonEncode({
        'cover:linkin park|meteora': 'https://coverartarchive.org/a.jpg',
        'cover:linkin park|hybrid theory': 'https://coverartarchive.org/b.jpg',
      }),
    });
    final policy = CoverPolicy(client: () => null);
    final artwork = _artwork(policy);
    expect(await artwork.cover('Linkin Park', 'Meteora', 'Numb'), 'https://coverartarchive.org/a.jpg');
    policy.set(covers: false);
    expect(await artwork.cover('Linkin Park', 'Meteora', 'Numb'), isNull);
    expect(await artwork.albumCover('Linkin Park', 'Hybrid Theory'), isNull);
    policy.set(covers: true, blocked: ['cover:linkin park|meteora']);
    expect(await artwork.cover('Linkin Park', 'Meteora', 'Numb'), isNull);
    expect(await artwork.albumCover('Linkin Park', 'Hybrid Theory'), 'https://coverartarchive.org/b.jpg');
    expect(policy.allowsRelease('1'), isTrue);
    policy.set(covers: true, blocked: ['release:1']);
    expect(policy.allowsRelease('1'), isFalse);
  });

  test('logged out the rules are read with the public key and kept for when the database cannot be reached', () async {
    // The real network, as the widget tests' binding answers every request with 400
    await HttpOverrides.runWithHttpOverrides(_readsLoggedOut, _RealNetwork());
  });

  test('never read, or without Supabase settings, covers show', () async {
    SharedPreferences.setMockInitialValues({});
    final policy = CoverPolicy(client: () => null);
    await policy.load();
    expect(await policy.refresh(), isFalse);
    expect(policy.coversOn, isTrue);
  });

  testWidgets('a picture turned off from afar gives its place to the initial', (tester) async {
    SharedPreferences.setMockInitialValues({});
    CoverPolicy.instance.set(covers: false);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: Column(children: [
          ArtworkImage.video(id: 'dQw4w9WgXcQ', name: 'Video'),
          ArtworkImage.cover(artist: 'Linkin Park', album: 'Meteora', name: 'Numb'),
        ]),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('V'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
  });

  testWidgets('the statistics draw to their end with covers off', (tester) async {
    CoverPolicy.instance.set(covers: false);
    await pump(tester, (store) => ListeningScreen(store: store, onRefresh: noRefresh));
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    for (var step = 0; step < 40; step++) {
      await tester.drag(scrollable, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  for (final design in shareDesigns) {
    testWidgets('the $design share card draws with covers off', (tester) async {
      tester.view.physicalSize = const Size(400 * 3, 720 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      CoverPolicy.instance.set(covers: false);
      SharedPreferences.setMockInitialValues({'LANGUAGE': 'en', 'ACCOUNT_PLAN': 'free'});
      final controller = AppController(Repository());
      await controller.load();
      await tester.pumpWidget(AppScope(
        controller: controller,
        child: MaterialApp(
          theme: buildTheme(Brightness.dark),
          supportedLocales: const [Locale('en'), Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: Center(child: ShareCard(data: week(), design: design))),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  }
}

/// The rules read from a database logged out, then kept for when it cannot be reached
Future<void> _readsLoggedOut() async {
  SharedPreferences.setMockInitialValues({});
  final (server, asked) = await _database(covers: false, blocked: ['cover:A|B']);
  final policy = CoverPolicy(client: () => _client(server.port));
  expect(await policy.refresh(), isTrue);
  expect(policy.coversOn, isFalse);
  expect(policy.allows(['cover:a|b']), isFalse);
  // No user's session went with the reads, only the public key
  for (final headers in asked) {
    expect(headers.value('apikey'), 'sb_publishable_test');
    expect(headers.value('authorization'), anyOf(isNull, 'Bearer sb_publishable_test'));
  }
  final port = server.port;
  await server.close(force: true);
  // Unreachable: the rules kept count, after a restart too
  expect(await CoverPolicy(client: () => _client(port)).refresh(), isNull);
  final restarted = CoverPolicy(client: () => null);
  await restarted.load();
  expect(restarted.coversOn, isFalse);
}

class _RealNetwork extends HttpOverrides {}
