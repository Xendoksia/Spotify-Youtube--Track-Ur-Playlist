import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/legal.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/screens/legal_screen.dart';
import 'package:playlist_tracker/screens/login_screen.dart';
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

Future<void> _pump(WidgetTester tester, String language, Widget home, {double scale = 1}) async {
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
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: home,
      ),
    ),
  );
  await _settle(tester);
}

/// Lets the asset reads finish, which take real time, then draws what they brought
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tapBox(WidgetTester tester, Finder box) async {
  await tester.ensureVisible(box);
  await tester.pump();
  await tester.tap(box);
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the app carries the same texts as the repository', () {
    for (final document in legalDocuments) {
      expect(
        File('assets/legal/$document.json').readAsStringSync(),
        File('../legal/$document.json').readAsStringSync(),
        reason: '$document.json differs from ../legal',
      );
    }
  });

  test('every text has both languages with the same sections and no semicolons in Turkish', () {
    for (final document in legalDocuments) {
      final json = jsonDecode(File('../legal/$document.json').readAsStringSync()) as Map<String, dynamic>;
      expect(json['version'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}(\.\d+)?$')));
      final tr = LegalText.fromJson(json, 'tr');
      final en = LegalText.fromJson(json, 'en');
      expect(tr.sections.length, en.sections.length, reason: document);
      for (final section in tr.sections) {
        expect(section.paragraphs.join(' '), isNot(contains(';')), reason: '$document: ${section.heading}');
      }
    }
  });

  test('a text counts as agreed only at its current version', () {
    const versions = {'terms': '2026-12-09', 'transfer': '2026-12-09', 'privacy': '2026-12-09'};
    expect(missingConsents(versions, []), legalDocuments);
    expect(
      missingConsents(versions, [
        {'document': 'terms', 'version': '2026-12-09'},
        {'document': 'transfer', 'version': '2026-11-01'},
        {'document': 'privacy', 'version': '2026-12-09'},
      ]),
      ['transfer'],
    );
    expect(
      missingConsents(versions, [for (final document in legalDocuments) {'document': document, 'version': '2026-12-09'}]),
      isEmpty,
    );
  });

  for (final language in ['en', 'tr']) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('the login screen asks for both boxes before logging in ($language, x$scale)', (tester) async {
        await _pump(tester, language, const LoginScreen(), scale: scale);
        expect(tester.takeException(), isNull);
        FilledButton google() => tester.widget<FilledButton>(find.byType(FilledButton).first);
        OutlinedButton code() => tester.widget<OutlinedButton>(find.byType(OutlinedButton));
        expect(google().onPressed, isNull);
        // The e-mailed code only while the login shows it (emailLoginShown)
        if (emailLoginShown) {
          await tester.enterText(find.byType(TextField), 'a@b.co');
          await tester.pump();
          expect(code().onPressed, isNull);
        }
        await _tapBox(tester, find.byType(Checkbox).first);
        expect(google().onPressed, isNull);
        await _tapBox(tester, find.byType(Checkbox).last);
        expect(google().onPressed, isNotNull);
        if (emailLoginShown) expect(code().onPressed, isNotNull);
        final prefs = await SharedPreferences.getInstance();
        final pending = jsonDecode(prefs.getString(consentPendingSetting)!) as Map<String, dynamic>;
        expect((pending['versions'] as Map).keys, containsAll(legalDocuments));
        expect(pending['language'], language);
        await _tapBox(tester, find.byType(Checkbox).first);
        expect(google().onPressed, isNull);
        expect(prefs.getString(consentPendingSetting), isNull);
      });

      testWidgets('each text opens and draws ($language, x$scale)', (tester) async {
        for (final document in legalDocuments) {
          await _pump(tester, language, LegalScreen(key: ValueKey(document), document: document), scale: scale);
          expect(tester.takeException(), isNull);
          final text = LegalText.fromJson(
            jsonDecode(File('../legal/$document.json').readAsStringSync()) as Map<String, dynamic>,
            language,
          );
          expect(find.text(text.title), findsOneWidget);
        }
      });
    }
  }
}
