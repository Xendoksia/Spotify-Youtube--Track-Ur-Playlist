import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/sliding.dart';

void main() {
  testWidgets('the bottom bar draws with and without a color', (tester) async {
    final color = ValueNotifier<Color?>(null);
    final page = ValueNotifier(0);
    await tester.pumpWidget(MaterialApp(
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
    ));
    for (final step in [() => color.value = Colors.teal, () => page.value = 1, () => page.value = 0,
        () => color.value = null, () => page.value = 3, () => page.value = 0, () => color.value = Colors.red]) {
      step();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
