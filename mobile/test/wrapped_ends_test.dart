import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/screens/listening/wrapped_ends.dart';

void main() {
  test('the star chart has the dim stars the desktop app draws', () {
    // The same as api/wrapped_ends.py dim_stars (tests/test_wrapped_ends.py)
    expect(dimStars(3), [(215.9, 112.2, 1.1, 0.35), (174.9, 166.9, 1.06, 0.47), (98.0, 132.8, 1.2, 0.38)]);
    expect(dimStars(500).length, chartDim);
    expect(dimStars(0), isEmpty);
  });
}
