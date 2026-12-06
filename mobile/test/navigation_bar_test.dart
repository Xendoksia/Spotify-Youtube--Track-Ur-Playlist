import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/sliding.dart';

/// Roboto from the Flutter SDK, so a label is as wide as on the phone (as login_test.dart)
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
  testWidgets('the bottom bar draws with and without a color', (tester) async {
    final color = ValueNotifier<Color?>(null);
    final page = ValueNotifier(0);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(
          bottomNavigationBar: ListenableBuilder(
            listenable: Listenable.merge([color, page]),
            builder: (context, _) => SlidingNavigationBar(
              selected: page.value,
              color: page.value == 0 ? color.value : null,
              onSelected: (p) => page.value = p,
              items: const [
                BarItem(Icons.bar_chart_outlined, Icons.bar_chart, 'Stats'),
                BarItem(Icons.queue_music_outlined, Icons.queue_music, 'Lists'),
                BarItem(Icons.explore_outlined, Icons.explore, 'Discover'),
                BarItem(Icons.person_outline, Icons.person, 'Account'),
              ],
            ),
          ),
        ),
      ),
    );
    for (final step in [
      () => color.value = Colors.teal,
      () => page.value = 1,
      () => page.value = 0,
      () => color.value = null,
      () => page.value = 3,
      () => page.value = 0,
      () => color.value = Colors.red,
    ]) {
      step();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  // The five tabs of the app with Friends (2026-12-06), each label shown when its tab is chosen
  for (final labels in [
    ['İstatistik', 'Akış', 'Keşfet', 'Arkadaşlar', 'Hesap'],
    ['Statistics', 'Feed', 'Discover', 'Friends', 'Account'],
  ]) {
    for (final scale in [1.0, 1.15]) {
      testWidgets('five tabs fit a 360 wide phone (${labels.first}, x$scale)', (tester) async {
        await _loadRoboto();
        tester.view.physicalSize = const Size(360 * 3, 760 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final page = ValueNotifier(0);
        final theme = buildTheme(Brightness.dark);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              bottomNavigationBar: ValueListenableBuilder(
                valueListenable: page,
                builder: (context, selected, _) => SlidingNavigationBar(
                  selected: selected,
                  onSelected: (p) => page.value = p,
                  items: [
                    for (final (index, label) in labels.indexed)
                      BarItem(
                        [Icons.bar_chart, Icons.album, Icons.explore, Icons.group, Icons.person][index],
                        [Icons.bar_chart, Icons.album, Icons.explore, Icons.group, Icons.person][index],
                        label,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        for (var index = 0; index < labels.length; index++) {
          page.value = index;
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(labels[index]), findsOneWidget);
        }
      });
    }
  }
}
