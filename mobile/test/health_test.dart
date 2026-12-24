import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/health.dart';

/// The same cases as the desktop app's tests/test_health.py
final now = DateTime(2026, 12, 24, 18);

/// Two plays a day from [firstBack] days ago to [lastBack] days ago, at the same hour as now
List<DateTime> daily(int firstBack, int lastBack) => [
      for (var back = lastBack; back <= firstBack; back++) ...[
        DateTime(now.year, now.month, now.day - back, 12),
        DateTime(now.year, now.month, now.day - back, 13),
      ],
    ];

void main() {
  test('the week, oldest first', () {
    final found = recordingHealth([
      for (var i = 0; i < 5; i++) DateTime(2026, 12, 24, 9 + i),
      DateTime(2026, 12, 18, 10),
    ], now);
    expect(found.week, [1, 0, 0, 0, 0, 0, 5]);
    expect(found.quiet, isFalse);
  });

  test('a phone quiet for two days after weeks of plays', () {
    expect(recordingHealth(daily(27, 3), now).quiet, isTrue);
  });

  test('not quiet when it played lately', () {
    expect(recordingHealth([...daily(27, 1), now.subtract(const Duration(hours: 5))], now).quiet, isFalse);
  });

  test('not quiet when it seldom played', () {
    expect(recordingHealth(daily(12, 3), now).quiet, isFalse);
  });
}
