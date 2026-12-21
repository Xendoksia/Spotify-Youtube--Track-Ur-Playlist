/// The note on top of Discover, as the desktop app's music/note.py (Premium step 12, decided 2026-12-05 without an
/// AI): a few lines on the last seven days, the most played artist, the songs heard for the first time, the part of
/// the day most played in and the change from the seven days before, with songs to go back to. It is worked out on
/// its day and stays until the next: without Premium once a week from Monday, with Premium every day (aiDays).
library;

import 'models.dart';
import 'stats.dart';

/// The days the note is about, before its day
const noteSpanDays = 7;

/// A weekly note comes on Mondays: days are counted from this one
final _firstMonday = DateTime(2026, 1, 5);
const _backSongs = 3;

/// Songs to go back to: played at least this many times but not in these days
const _backDays = 14;
const _backPlays = 3;

class Note {
  final DateTime day;
  final DateTime next;

  /// The first and the last of its days
  final DateTime start;
  final DateTime end;
  final int plays;
  final Ranked? top;
  final int fresh;

  /// The part of the day most played in (dayPart), null for an even spread
  final String? part;

  /// The percent more (or less, below 0) than the seven days before, null when those had no plays
  final int? change;
  final List<Ranked> back;

  const Note(this.day, this.next, this.start, this.end, this.plays, this.top, this.fresh, this.part, this.change,
      this.back);
}

/// The note's days since the first Monday, which picks each line's wording so the note does not read the same every
/// time (as the desktop app's music/note.py note_turn)
int noteTurn(DateTime day) => DateTime.utc(day.year, day.month, day.day)
    .difference(DateTime.utc(_firstMonday.year, _firstMonday.month, _firstMonday.day))
    .inDays;

/// The day the note showing was worked out: today with a daily note, the last Monday with a weekly one
DateTime noteDay(DateTime now, int every) {
  final today = DateTime(now.year, now.month, now.day);
  final since = DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(_firstMonday.year, _firstMonday.month, _firstMonday.day))
      .inDays;
  return DateTime(today.year, today.month, today.day - since % every);
}

/// The note, null without plays in its seven days
Note? weeklyNote(List<Play> all, int every, DateTime now) {
  final day = noteDay(now, every);
  final range = DateRange(DateTime(day.year, day.month, day.day - noteSpanDays), day);
  final before = DateRange(DateTime(day.year, day.month, day.day - 2 * noteSpanDays), range.start);
  final plays = all.where((p) => range.contains(p.playedAt)).toList();
  if (plays.isEmpty) return null;
  final earlier = all.where((p) => before.contains(p.playedAt)).length;
  final hours = List.filled(24, 0);
  for (final play in plays) {
    hours[play.playedAt.hour]++;
  }
  final top = topArtists(plays, limit: 1);
  return Note(
    day,
    DateTime(day.year, day.month, day.day + every),
    range.start,
    DateTime(day.year, day.month, day.day - 1),
    plays.length,
    top.isEmpty ? null : top.first,
    newTracks(all, range).length,
    dayPart(hours),
    earlier == 0 ? null : ((plays.length - earlier) * 100 / earlier).round(),
    [for (final found in forgotten(all, day, days: _backDays, minPlays: _backPlays, limit: _backSongs)) found.row],
  );
}
