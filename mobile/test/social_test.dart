import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/social.dart';
import 'package:playlist_tracker/screens/friends_screen.dart';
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

/// The database as the form sees it: "ali" is taken, saving answers what was sent
class _FakeSocial extends Social {
  final saved = <SocialProfile>[];

  @override
  Future<bool> free(String name) async => name != 'ali';

  @override
  Future<SocialProfile> save(SocialProfile profile) async {
    saved.add(profile);
    return profile;
  }
}

Future<_FakeSocial> _pump(WidgetTester tester, String language, {double scale = 1}) async {
  await _loadRoboto();
  tester.view.physicalSize = const Size(360 * 3, 760 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'LANGUAGE': language});
  final controller = AppController(Repository());
  await controller.load();
  final theme = buildTheme(Brightness.dark);
  final social = _FakeSocial();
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
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [SocialForm(first: true, accountName: 'Şükrü Öztürk', social: social, onSaved: (_) {})],
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  return social;
}

FilledButton _start(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton));

void main() {
  test('usernames follow the rules the database checks', () {
    expect(usernameProblem('deniz'), isNull);
    expect(usernameProblem('de.niz_92'), isNull);
    expect(usernameProblem('de'), 'short');
    expect(usernameProblem('a' * 21), 'long');
    expect(usernameProblem('şeyma'), 'chars');
    expect(usernameProblem('.deniz'), 'edge');
    expect(usernameProblem('deniz_'), 'edge');
    expect(usernameProblem('songlog'), 'reserved');
    expect(cleanUsername('  @Deniz '), 'deniz');
  });

  test('a suggestion spells Turkish letters the Latin way, as the desktop app', () {
    expect(suggestUsername('Deniz Kaya'), 'deniz');
    expect(suggestUsername('Şükrü Öztürk'), 'sukru');
    expect(suggestUsername('İlker'), 'ilker');
    expect(suggestUsername('Al'), '');
  });

  for (final language in ['tr', 'en']) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('the setup fits a 360 wide phone and checks the name ($language, x$scale)', (tester) async {
        final social = await _pump(tester, language, scale: scale);
        expect(tester.takeException(), isNull);
        final tr = language == 'tr';
        expect(find.text(tr ? 'Arkadaşlarınla dinle' : 'Listen with your friends'), findsOneWidget);
        // Made of the account's name, and free
        expect(find.text('sukru'), findsOneWidget);
        expect(find.text('Şükrü'), findsOneWidget);
        expect(find.text(tr ? 'Bu ad boşta' : 'This name is free'), findsOneWidget);
        expect(_start(tester).onPressed, isNotNull);

        await tester.enterText(find.widgetWithText(TextField, 'sukru'), 'ali');
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text(tr ? 'Bu ad alınmış' : 'This name is taken'), findsOneWidget);
        expect(_start(tester).onPressed, isNull);

        await tester.enterText(find.widgetWithText(TextField, 'ali'), 'De');
        await tester.pump();
        expect(find.text(tr ? 'En az 3 karakter olmalı' : 'At least 3 characters'), findsOneWidget);

        await tester.enterText(find.widgetWithText(TextField, 'De'), '@Deniz');
        await tester.pump(const Duration(milliseconds: 500));
        // Every switch starts on, one turned off is saved off
        await tester.scrollUntilVisible(find.byType(FilledButton), 200, scrollable: find.byType(Scrollable).first);
        final switches = find.byType(SwitchListTile);
        expect(switches, findsNWidgets(socialSwitches.length));
        await tester.tap(switches.at(2));
        await tester.pump();
        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        expect(social.saved.single.username, 'deniz');
        expect(social.saved.single.displayName, 'Şükrü');
        expect(social.saved.single.switches['share_stats'], isFalse);
        expect(social.saved.single.switches['share_now'], isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
