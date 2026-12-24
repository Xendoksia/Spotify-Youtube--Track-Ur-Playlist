/// Recording health, as the desktop app's api/profile.py health: a device's plays on each of the last seven days,
/// and whether it went quiet, having sent plays on at least [healthActive] of the last [healthDays] days and none for
/// [healthQuietHours] hours.
library;

const healthDays = 28;
const healthActive = 20;
const healthQuietHours = 48;
const healthShownDays = 7;

/// The days a "did not listen" puts a quiet device's note away for
const healthSnoozeDays = 7;

({List<int> week, bool quiet}) recordingHealth(Iterable<DateTime> plays, DateTime now) {
  final since = now.subtract(const Duration(days: healthDays));
  final days = <DateTime, int>{};
  DateTime? last;
  for (final at in plays) {
    if (last == null || at.isAfter(last)) last = at;
    if (at.isBefore(since)) continue;
    final day = DateTime(at.year, at.month, at.day);
    days[day] = (days[day] ?? 0) + 1;
  }
  final week = [
    for (var back = healthShownDays - 1; back >= 0; back--) days[DateTime(now.year, now.month, now.day - back)] ?? 0,
  ];
  final quiet =
      days.length >= healthActive && last != null && now.difference(last) >= const Duration(hours: healthQuietHours);
  return (week: week, quiet: quiet);
}
