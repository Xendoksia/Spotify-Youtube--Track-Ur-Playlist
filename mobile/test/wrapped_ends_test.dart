import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/screens/listening/wrapped_screen.dart';
import 'package:playlist_tracker/screens/listening/wrapped_ends.dart';

void main() {
  test('the star chart has the dim stars the desktop app draws', () {
    // The same as api/wrapped_ends.py dim_stars (tests/test_wrapped_ends.py)
    expect(dimStars(3), [(215.9, 112.2, 1.1, 0.35), (174.9, 166.9, 1.06, 0.47), (98.0, 132.8, 1.2, 0.38)]);
    expect(dimStars(500).length, chartDim);
    expect(dimStars(0), isEmpty);
  });

  test('the sky theme takes its other look each time it comes round', () {
    // As the desktop app's music/wrapped.py sky_look (tests/test_wrapped_ends.py)
    DateRange month(int year, int m) => DateRange(DateTime(year, m), DateTime(year, m + 1));
    expect(themeOf(month(2026, 12)), 'sky');
    expect([for (final (y, m) in [(2026, 12), (2027, 4), (2027, 8), (2027, 12)]) skyLookOf(month(y, m))], ['moon', 'dawn', 'moon', 'dawn']);
  });

  test('the star fields are the same as the desktop app', () {
    // WrappedEnds.tsx skyStars gives the same for seed 41
    final first = skyStars(2, 41).first;
    expect((first.x * 1e6).round(), 556062);
  });
}
