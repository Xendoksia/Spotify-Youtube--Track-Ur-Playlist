import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/ignored.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/play_cache.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/screens/play_menu.dart';
import 'package:playlist_tracker/state/app_controller.dart';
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

Play _play(String uid, String artist, String name) => Play.fromRow({
  'uid': uid,
  'device_id': 'phone',
  'played_at': '2026-12-01T10:00:00Z',
  'artist': artist,
  'name': name,
  'album': '',
  'ms_played': 200000,
});

void main() {
  final plays = [
    _play('1', 'Linkin Park', 'Numb'),
    _play('2', 'Rain Sounds', 'Rain'),
    _play('3', 'Rain Sounds', 'Thunder'),
  ];

  test('an artist or a song not counted leaves the statistics', () {
    expect(counted(plays, const []), plays);
    expect(counted(plays, const [Ignored('artist', 'rain sounds', 'Rain Sounds')]).map((p) => p.uid), ['1']);
    expect(counted(plays, const [Ignored('track', 'rain sounds|rain', 'Rain')]).map((p) => p.uid), ['1', '3']);
    expect(isIgnored(plays[1], const [Ignored('artist', 'rain sounds', '')]), isTrue);
    expect(isIgnored(plays[0], const [Ignored('artist', 'rain sounds', '')]), isFalse);
  });

  test('the saved list leaves out what is broken, as the desktop app reads it', () {
    final items = ignoredFrom([
      {'kind': 'artist', 'key': 'a', 'name': 'A'},
      {'kind': 'album', 'key': 'b'},
      'x',
      {'kind': 'track'},
      {'kind': 'track', 'key': 'a|b'},
    ]);
    expect(items.map((item) => item.key), ['a', 'a|b']);
    expect(items.last.name, 'a|b');
    expect(ignoredFrom(null), isEmpty);
    expect(jsonEncode(items.first.toJson()), '{"kind":"artist","key":"a","name":"A"}');
  });

  test('a play deleted on another device leaves the cache', () {
    final cache = PlayCache('u')
      ..merge([
        {'uid': '1', 'played_at': '2026-12-01T10:00:00Z', 'updated_at': '2026-12-01T10:00:00Z'},
        {'uid': '2', 'played_at': '2026-12-01T11:00:00Z', 'updated_at': '2026-12-01T11:00:00Z'},
      ]);
    cache.merge([
      {'uid': '1', 'played_at': '2026-12-01T10:00:00Z', 'updated_at': '2026-12-02T10:00:00Z', 'deleted_at': 'x'},
    ]);
    expect(cache.rows.keys, ['2']);
    expect(cache.newest, '2026-12-02T10:00:00Z');
  });

  for (final language in ['en', 'tr']) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('the page of what is not counted draws on a 360 wide phone ($language, x$scale)', (tester) async {
        await _loadRoboto();
        tester.view.physicalSize = const Size(360 * 3, 760 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          'LANGUAGE': language,
          ignoredSetting: jsonEncode([
            {'kind': 'artist', 'key': 'rain sounds', 'name': 'Rain Sounds'},
            {'kind': 'track', 'key': 'a|b', 'name': 'Mor ve Ötesi – Bir Derdim Var (Akustik Versiyon, Canlı Kayıt)'},
          ]),
        });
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
              builder: (context, child) =>
                  MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
              home: const IgnoredScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(ListTile), findsNWidgets(2));
      });
    }
  }
}
