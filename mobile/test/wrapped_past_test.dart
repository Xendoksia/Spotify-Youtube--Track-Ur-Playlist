import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/screens/listening/wrapped_screen.dart';
import 'package:playlist_tracker/screens/listening/wrapped_stage.dart';

Play play(DateTime at) => Play(
      uid: '$at',
      deviceId: 'pc',
      playedAt: at,
      artist: 'Band',
      name: 'Song',
      album: 'Album',
      msPlayed: 180000,
    );

String name(DateRange range) => isYear(range)
    ? '${range.start.year}'
    : '${range.start.year}-${range.start.month.toString().padLeft(2, '0')}';

void main() {
  // Plays in every month of 2026 but October, as the desktop app's tests/test_wrapped_days.py
  final plays = [
    for (var month = 1; month <= 12; month++)
      if (month != 10) play(DateTime(2026, month, 10, 20)),
  ];

  test('past summaries are the last three whose day is over', () {
    expect(pastSummaries(plays, DateTime(2027, 1, 2)).map(name), ['2026', '2026-12', '2026-11']);
    // On the first of January itself the year's and December's are still the day's
    expect(pastSummaries(plays, DateTime(2027, 1, 1, 12)).map(name), ['2026-11', '2026-09', '2026-08']);
  });

  test('a month without plays has no summary to open again', () {
    expect(pastSummaries([play(DateTime(2026, 11, 3))], DateTime(2026, 12, 4)).map(name), ['2026-11']);
    expect(pastSummaries(const [], DateTime(2026, 12, 4)), isEmpty);
  });

  testWidgets('a shared slide is twice as big with Premium', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const ui.Color(0xFF336699), ui.BlendMode.src);
      final slide = await recorder.endRecording().toImage(108, 192);
      for (final (scale, size) in [(1, (1080, 1920)), (2, (2160, 3840))]) {
        final bytes = await storyImage(slide, 200, 'November 2026', scale: scale, mark: scale == 1);
        final picture = await (await ui.instantiateImageCodec(bytes!)).getNextFrame();
        expect((picture.image.width, picture.image.height), size);
      }
    });
  });
}
