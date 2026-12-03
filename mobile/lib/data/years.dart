/// The "music age" of a period's plays, as the desktop app's sections.music_age: the median release year, the
/// plays' shares by decade and each decade's most played song. The years themselves are found by the desktop app
/// (music/years.py) and read from the account (song_years), so both apps show the same.
library;

import 'models.dart';
import 'stats.dart';

/// The same song under its versions' names, as the desktop app's years.song_key: the main artist and the title
/// without version notes
String yearKey(String artist, String name) => '${_fold(creditParts(artist).first)}|${_fold(plainTitle(name))}';

/// As Python's casefold, which makes the dotted capital İ an i with a combining dot above, where Dart's
/// toLowerCase gives something else; "SENİ GÖRDÜĞÜM AN" must give the desktop app's key
String _fold(String text) => textKey(text.replaceAll('İ', 'i̇'));

class DecadeColumn {
  final int decade;
  final int plays;

  /// Of the highest decade's plays, 0 to 1
  final double height;
  final bool top;

  const DecadeColumn(this.decade, this.plays, this.height, this.top);
}

class DecadeSong {
  final int decade;
  final Ranked track;
  final int year;
  final bool top;

  const DecadeSong(this.decade, this.track, this.year, this.top);
}

class MusicAge {
  /// The period's plays and those whose song's year is known
  final int total;
  final int found;
  final int? median;
  final int topDecade;
  final int topPlays;
  final Ranked? oldest;
  final int? oldestYear;
  final List<DecadeColumn> columns;
  final List<DecadeSong> songs;

  const MusicAge({
    required this.total,
    required this.found,
    this.median,
    this.topDecade = 0,
    this.topPlays = 0,
    this.oldest,
    this.oldestYear,
    this.columns = const [],
    this.songs = const [],
  });

  static MusicAge of(List<Play> plays, Map<String, int?> years) {
    final tracks = topTracks(plays, limit: 1 << 30);
    final total = tracks.fold<int>(0, (sum, track) => sum + track.plays);
    final dated = [
      for (final track in tracks)
        if (years[yearKey(track.artist, track.title)] case final int year) (track, year),
    ];
    final found = dated.fold<int>(0, (sum, item) => sum + item.$1.plays);
    if (found == 0) return MusicAge(total: total, found: 0);
    final byDecade = <int, int>{};
    final best = <int, (Ranked, int)>{};
    for (final (track, year) in dated) {
      final decade = year ~/ 10 * 10;
      byDecade[decade] = (byDecade[decade] ?? 0) + track.plays;
      if (!best.containsKey(decade) || track.plays > best[decade]!.$1.plays) best[decade] = (track, year);
    }
    final playYears = [
      for (final (track, year) in dated)
        for (var i = 0; i < track.plays; i++) year,
    ]..sort();
    // The first of the highest, as Python's max
    var top = byDecade.keys.reduce((a, b) => a < b ? a : b);
    for (final decade in (byDecade.keys.toList()..sort())) {
      if (byDecade[decade]! > byDecade[top]!) top = decade;
    }
    final highest = byDecade[top]!;
    var oldest = dated.first;
    for (final item in dated) {
      if (item.$2 < oldest.$2 || (item.$2 == oldest.$2 && item.$1.plays > oldest.$1.plays)) oldest = item;
    }
    final first = byDecade.keys.reduce((a, b) => a < b ? a : b);
    final last = byDecade.keys.reduce((a, b) => a > b ? a : b);
    return MusicAge(
      total: total,
      found: found,
      median: playYears[playYears.length ~/ 2],
      topDecade: top,
      topPlays: highest,
      oldest: oldest.$1,
      oldestYear: oldest.$2,
      columns: [
        for (var decade = first; decade <= last; decade += 10)
          DecadeColumn(decade, byDecade[decade] ?? 0, (byDecade[decade] ?? 0) / highest, decade == top),
      ],
      songs: [
        for (final decade in (best.keys.toList()..sort())) DecadeSong(decade, best[decade]!.$1, best[decade]!.$2, decade == top),
      ],
    );
  }
}

/// The share of [part] in [whole], rounded, as the desktop app's share
int shareOf(int part, int whole) => whole == 0 ? 0 : (100 * part / whole).round();

/// The text key of a decade's name ("80s", "2000s"; "80'ler", "2000'ler" in Turkish); of: as in "songs of the
/// 80s" ("80'lerin", "2010'ların")
String decadeKey(int decade, {bool of = false}) =>
    'stats.age.decade${of ? '_of' : ''}.${decade < 2000 ? decade % 100 : decade}';

/// Which of the card's texts speak of the period, as the desktop app's age_when: "this_month", "that_week", "all"
String ageWhen(Period period, int offset, {bool picked = false}) => picked
    ? 'this_range'
    : period == Period.all
    ? 'all'
    : '${offset == 0 ? 'this' : 'that'}_${period.name}';
