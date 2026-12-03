import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/effects.dart';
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

  test('the sound effects are made the same each time and fit a WAV file', () {
    final typing = typingSamples(['KASIM 2026', '3.219 dakika'], 38, 400);
    // 22 letters a step apart from 0.4 s, and 1.2 s more for the bell to fade
    expect(typing.length, ((400 + 22 * 38 + 1200) / 1000 * 22050).ceil());
    expect(typing.every((s) => s >= -1 && s <= 1), isTrue);
    expect(typing.sublist(0, 8000).every((s) => s == 0), isTrue);
    expect(typingSamples(['A'], 38, 400), typingSamples(['A'], 38, 400));
    final beat = heartbeatSamples();
    expect(beat.length, (0.92 * 22050).round());
    expect(beat.map((s) => s.abs()).reduce((a, b) => a > b ? a : b), greaterThan(0.3));
    expect(wavOf(beat).length, 44 + beat.length * 2);
  });

  test('the New Year fire and fireworks sound the same as on the desktop app', () {
    // The same samples as effects.ts gives
    final fire = crackleSamples();
    expect(fire.length, 4 * 22050);
    expect([for (final s in fire.sublist(5000, 5004)) s.toStringAsFixed(6)], ['0.016454', '0.021904', '0.026467', '0.027231']);
    final fireworks = fireworksSamples([3000, 3200, 3350, 3700, 3900, 4300, 4500, 4900], 600);
    expect(fireworks.length, (7.5 * 22050).ceil());
    expect([for (final s in fireworks.sublist(80000, 80004)) s.toStringAsFixed(6)], ['0.438995', '0.451761', '0.416199', '0.407746']);
    // Silent until the first rocket goes up at three seconds
    expect(fireworks.sublist(0, 3 * 22050).every((s) => s == 0), isTrue);
  });

  test('the spring morning sounds the same as on the desktop app', () {
    final morning = springSamples(400, 80, 1300);
    expect(morning.length, 5 * 22050);
    expect([for (final s in morning.sublist(9000, 9004)) s.toStringAsFixed(6)], ['0.045616', '-0.082804', '-0.202595', '-0.247422']);
  });

  test('the summer sea sounds the same as on the desktop app', () {
    final sea = waveSamples();
    expect(sea.length, 8 * 22050);
    expect([for (final s in sea.sublist(30000, 30004)) s.toStringAsFixed(6)], ['0.022075', '-0.060934', '-0.019762', '-0.005442']);
  });

  test('the autumn rain sounds the same as on the desktop app', () {
    final rain = rainSamples();
    expect(rain.length, 6 * 22050);
    expect([for (final s in rain.sublist(30000, 30004)) s.toStringAsFixed(6)], ['0.214401', '-0.126657', '0.170296', '0.089139']);
  });
}
