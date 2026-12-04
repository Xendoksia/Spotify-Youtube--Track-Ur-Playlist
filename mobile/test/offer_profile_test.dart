import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/membership.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/screens/offer_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _iso(DateTime moment) => moment.toUtc().toIso8601String();

/// Roboto from the Flutter SDK, so a text is as wide as on the phone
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

void main() {
  setUpAll(() => initializeDateFormatting());

  // The same cases as the desktop app's tests/test_profile.py
  test('a yearly plan counts the days to its renewal and shows its trial', () {
    final now = DateTime.now();
    final view = membershipView({
      'premium_since': _iso(now.subtract(const Duration(days: 1))),
      'trial_until': _iso(now.add(const Duration(days: 2))),
      'premium_until': _iso(now.add(const Duration(days: 100))),
      'period': 'yearly',
      'source': 'google_play',
    }, now);
    expect((view.period, view.left, view.store), ('yearly', 100, 'Google Play'));
    expect([for (final stop in view.stops) (stop.kind, stop.done)],
        [(StopKind.since, true), (StopKind.trial, false), (StopKind.renew, false)]);
    expect(view.share, closeTo(100 / 101, 0.01));
  });

  test('a membership given by the owner has no end', () {
    final view = membershipView(
        {'premium_since': '2026-12-03 14:35:37.312106+00', 'premium_until': null, 'period': null, 'source': 'owner'},
        DateTime(2026, 12, 5));
    expect((view.period, view.left, view.share, view.store), (null, null, 1.0, null));
    expect([for (final stop in view.stops) (stop.kind, stop.date == null)], [(StopKind.since, false), (StopKind.until, true)]);
  });

  for (final language in ['tr', 'en']) {
    testWidgets('the offer page fits a phone in $language with a line marked', (tester) async {
      await _loadRoboto();
      tester.view.physicalSize = const Size(360 * 3, 800 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'LANGUAGE': language, 'ACCOUNT_PLAN': 'free'});
      final controller = AppController(Repository());
      await controller.load();
      await tester.pumpWidget(
        AppScope(
          controller: controller,
          child: MaterialApp(
            theme: buildTheme(Brightness.dark).copyWith(textTheme: buildTheme(Brightness.dark).textTheme.apply(fontFamily: 'Roboto')),
            locale: Locale(language),
            supportedLocales: const [Locale('en'), Locale('tr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const OfferScreen(feature: 'history'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Monthly picked in the Premium box
      await tester.tap(find.text(language == 'tr' ? 'Aylık' : 'Monthly'));
      await tester.pumpAndSettle();
      expect(find.text(language == 'tr' ? "Premium'a geç" : 'Get Premium'), findsOneWidget);
      await tester.drag(find.byType(Scrollable), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
