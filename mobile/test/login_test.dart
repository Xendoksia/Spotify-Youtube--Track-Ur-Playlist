import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/screens/login_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

Future<void> _pump(WidgetTester tester, String language, {Widget home = const LoginScreen()}) async {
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
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final language in ['tr', 'en']) {
    testWidgets('the login offers only Google on a 360 wide phone for now ($language)', (tester) async {
      await _pump(tester, language);
      expect(tester.takeException(), isNull);
      expect(find.text(language == 'tr' ? 'Google ile giriş yap' : 'Log in with Google'), findsOneWidget);
      // The e-mailed code comes back with a mail sender of the project's own (emailLoginShown)
      expect(find.byType(EmailLogin), emailLoginShown ? findsOneWidget : findsNothing);
    });

    testWidgets('the e-mailed code asks for an address and the ticked boxes ($language)', (tester) async {
      Future<Finder> pumpEmail({required bool enabled}) async {
        await _pump(tester, language, home: Scaffold(body: Center(child: EmailLogin(key: ValueKey(enabled), enabled: enabled))));
        return find.widgetWithText(OutlinedButton, language == 'tr' ? 'Bana kod gönder' : 'Send me a code');
      }

      // Nothing is sent before the terms and the consent are ticked (legal_test.dart checks the boxes)
      var send = await pumpEmail(enabled: false);
      await tester.enterText(find.byType(TextField), 'deniz@example');
      await tester.pump();
      expect(tester.widget<OutlinedButton>(send).onPressed, isNull);
      send = await pumpEmail(enabled: true);
      // No address, no code to send
      expect(tester.widget<OutlinedButton>(send).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'deniz@example');
      await tester.pump();
      await tester.tap(send);
      await tester.pump();
      // A wrong address is answered here, nothing is sent
      expect(find.text(language == 'tr' ? 'Geçerli bir e-posta adresi yaz' : 'Write a valid e-mail address'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
