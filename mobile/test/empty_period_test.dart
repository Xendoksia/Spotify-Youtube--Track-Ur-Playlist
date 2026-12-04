import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/mood.dart';
import 'package:playlist_tracker/screens/listening/listening_screen.dart';

import 'screens_test.dart' show pump, noRefresh;

void main() {
  setUpAll(() => initializeDateFormatting());
  for (final withHome in [false, true]) {
    testWidgets('a period without plays draws, also while the home screen holds the color ($withHome)', (tester) async {
      final mood = ValueNotifier<Mood?>(const Mood(200, 0.1));
      await pump(
        tester,
        (store) => ValueListenableBuilder<Mood?>(
          valueListenable: mood,
          builder: (context, _, _) => ListeningScreen(store: store, onRefresh: noRefresh, mood: withHome ? mood : null),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byIcon(Icons.chevron_left));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      expect(find.text('Plays'), findsOneWidget);
    });
  }
}
