import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/account_data.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/screens/account_data_screen.dart';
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

/// Counts the deletions instead of reaching the server
class _FakeData extends AccountData {
  var deleted = 0;

  @override
  Future<void> delete() async => deleted++;
}

Future<_FakeData> _pump(WidgetTester tester, String language, {double scale = 1}) async {
  await _loadRoboto();
  tester.view.physicalSize = const Size(360 * 3, 760 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'LANGUAGE': language});
  final controller = AppController(Repository());
  await controller.load();
  final theme = buildTheme(Brightness.dark);
  final data = _FakeData();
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
        home: AccountDataScreen(data: data),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return data;
}

void main() {
  test('the copy is named after its day', () {
    expect(AccountData.fileName(DateTime(2026, 3, 7)), 'songlog-2026-03-07.json');
  });

  test('every table of the user is in the copy', () {
    expect(exportTables.keys, containsAll(['plays', 'settings', 'purchases', 'profiles', 'consents', 'blocks']));
    expect(exportTables['blocks'], 'blocker');
  });

  for (final language in ['en', 'tr']) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('the data page draws and asks twice before deleting ($language, x$scale)', (tester) async {
        final data = await _pump(tester, language, scale: scale);
        expect(tester.takeException(), isNull);
        final delete = find.byIcon(Icons.delete_forever_outlined);
        await tester.ensureVisible(delete);
        await tester.pumpAndSettle();
        await tester.tap(delete);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // The dialog's button sleeps until the box is ticked
        final confirm = find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton));
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
        // Cancel leaves the account as it was
        await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)));
        await tester.pumpAndSettle();
        expect(data.deleted, 0);
        expect(find.byType(AlertDialog), findsNothing);
      });
    }
  }
}
