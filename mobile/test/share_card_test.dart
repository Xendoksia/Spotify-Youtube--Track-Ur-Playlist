import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/stats.dart' show Ranked;
import 'package:playlist_tracker/screens/listening/listening_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/share_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show noRefresh, pump;

/// Roboto from the Flutter SDK, so a text is as wide as on the phone (as offer_profile_test.dart)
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

/// A long week, so the longest names show whether a design cuts them or runs over
ShareCardData week() => ShareCardData(
  caption: 'MY WEEK',
  period: '30 Nov – 6 Dec 2026',
  time: '7 h 23 min',
  hours: 7,
  plays: 130,
  tracks: 68,
  artists: 33,
  songs: [
    for (final (title, artist) in [
      ('Sad But True - Remastered 2021 With A Very Long Name', 'Metallica'),
      ('Lacrymosa', 'Evanescence'),
      ('Snuff', 'Slipknot'),
      ('Figure.09', 'Linkin Park'),
      ('Somebody Told Me', 'Motionless In White'),
    ])
      Ranked('$artist|$title', title, artist, 12, 40, artist: artist, album: 'Album'),
  ],
  topArtists: [
    for (final name in [
      'Linkin Park',
      'Evanescence',
      'Metallica',
      'Motionless In White',
      'Slipknot',
      'Three Days Grace',
      'Zero 9:36',
      'STARSET',
      'Asking Alexandria',
    ])
      Ranked(name.toLowerCase(), name, '', 10, 30, artist: name),
  ],
  mark: true,
);

void main() {
  setUpAll(() => initializeDateFormatting());

  for (final language in ['tr', 'en']) {
    for (final design in shareDesigns) {
      testWidgets('the $design card fits 360 x 640 ($language)', (tester) async {
        tester.view.physicalSize = const Size(400 * 3, 720 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({'LANGUAGE': language, 'ACCOUNT_PLAN': 'premium'});
        final controller = AppController(Repository());
        await controller.load();
        await tester.pumpWidget(
          AppScope(
            controller: controller,
            child: MaterialApp(
              theme: buildTheme(Brightness.dark),
              locale: Locale(language),
              supportedLocales: const [Locale('en'), Locale('tr')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: Center(
                  child: ShareCard(data: week(), design: design),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(ShareCard)), const Size(360, 640));
      });
    }
  }

  testWidgets('the statistics header keeps its buttons on a 360 wide phone', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pump(
      tester,
      (store) => ListeningScreen(store: store, onRefresh: noRefresh),
      language: 'tr',
    );
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.ios_share), findsOneWidget);
  });

  // Beside search and the bell the period buttons had ~47 px each, Week, Month and Year running into each other
  for (final (language, labels) in [
    ('en', ['Week', 'Month', 'Year', 'All']),
    ('tr', ['Hafta', 'Ay', 'Yıl', 'Tümü']),
  ]) {
    for (final scale in [1.0, 1.15, 1.3]) {
      testWidgets('the period buttons show their whole names on a 360 wide phone ($language, text x$scale)', (
        tester,
      ) async {
        await _loadRoboto();
        tester.view.physicalSize = const Size(360 * 3, 800 * 3);
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pump(
          tester,
          (store) => ListeningScreen(store: store, onRefresh: noRefresh),
          language: language,
          plan: 'free',
        );
        expect(tester.takeException(), isNull);
        for (final label in labels) {
          final text = find.text(label).first;
          final paragraph = tester.renderObject<RenderParagraph>(text);
          expect(
            paragraph.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(paragraph.size.width + 0.5),
            reason: label,
          );
        }
        for (final icon in [Icons.ios_share, Icons.search]) {
          expect(find.byIcon(icon), findsOneWidget);
        }
      });
    }
  }
}
