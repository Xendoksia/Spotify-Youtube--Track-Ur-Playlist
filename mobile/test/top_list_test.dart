import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/screens/listening/top_list_screen.dart';
import 'package:playlist_tracker/state/app_controller.dart';
import 'package:playlist_tracker/state/data_store.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stats_test.dart' show play;

/// Songs played 30, 28, 26... times this year, one song each
List<Play> _plays(int songs) => [
  for (var index = 0; index < songs; index++)
    for (var i = 0; i < 30 - index * 2; i++) play('Artist $index', 'Song $index', DateTime(2026, 11, 1 + i % 28, 10)),
];

Future<void> _show(WidgetTester tester, int songs, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues({'LANGUAGE': 'en', ...prefs});
  final controller = AppController(Repository());
  await controller.load();
  final store = DataStore(controller.repository)
    ..loaded = true
    ..plays = _plays(songs);
  await tester.pumpWidget(
    AppScope(
      controller: controller,
      child: MaterialApp(
        theme: buildTheme(Brightness.dark),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: TopListScreen(store: store, kind: ListKind.tracks, period: Period.all, offset: 0),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(initializeDateFormatting);

  testWidgets('without Premium the first ten show and a lock names the rest', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await _show(tester, 14, {});
    expect(find.text('Song 0'), findsWidgets);
    expect(find.text('4 more songs open with Premium'), findsOneWidget);
    expect(find.text('The whole list, down to number 14'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with Premium the whole list shows without a lock', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await _show(tester, 14, {'ACCOUNT_PLAN': 'premium'});
    expect(find.text('Song 13'), findsOneWidget);
    expect(find.textContaining('open with Premium'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
