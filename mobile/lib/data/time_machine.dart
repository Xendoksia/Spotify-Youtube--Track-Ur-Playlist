/// The time machine on the statistics' all time page, worked out as the desktop app's api/time_machine.py: the
/// years side by side, or the months while there are not two years of plays yet, a picked one's board beside
/// another one when asked, and the six artists played most with where each stood in every unit. Both apps are
/// checked against the cases in tests/time_machine.json.
library;

import 'models.dart';
import 'stats.dart';

enum TimeUnitKind { year, month }

/// Years go side by side once there are plays in two of them and the first is a year old, else months do
const timeMachineYearDays = 365;
const timeMachineRows = 5;
const timeMachineGenres = 5;
const timeMachineArtists = 6;
const timeMachineUnits = 6;

/// A rank in the matrix is told only within the top ten, below it the cell is an empty ring
const timeMachineRanks = 10;
const timeMachineTabs = ['songs', 'artists', 'genres', 'hours'];

/// One track's or artist's plays in a unit, ordered as the top lists order them
class Tally {
  final String key;
  final String name;
  final String artist;
  final String album;
  var plays = 0;
  var ms = 0;
  DateTime? last;
  final tracks = <String>{};

  Tally(this.key, this.name, {this.artist = '', this.album = ''});

  /// Most played first, then the one listened to longer, then the one played last
  static int order(Tally a, Tally b) {
    if (a.plays != b.plays) return b.plays.compareTo(a.plays);
    if (a.ms != b.ms) return b.ms.compareTo(a.ms);
    return b.last!.compareTo(a.last!);
  }
}

/// A year ("2025") or a month ("2026-11") with its plays; start and end are days written in UTC, so counting the
/// days between them is not thrown off by a clock change
class TimeUnit {
  final String key;
  final DateTime start;
  final DateTime end;
  var plays = 0;
  var ms = 0;
  final hours = List.filled(24, 0);
  final trackTallies = <String, Tally>{};
  final artistTallies = <String, Tally>{};
  var newArtists = 0;
  List<Tally>? _tracks;
  List<Tally>? _artists;

  TimeUnit(this.key, this.start, this.end);

  int get minutes => ms ~/ 60000;

  List<Tally> tracks() => _tracks ??= trackTallies.values.toList()..sort(Tally.order);

  List<Tally> artists() => _artists ??= artistTallies.values.toList()..sort(Tally.order);

  Map<String, int> trackRanks() => {for (final (index, row) in tracks().indexed) row.key: index + 1};

  Map<String, int> artistRanks() => {for (final (index, row) in artists().indexed) row.key: index + 1};

  /// The hour with the most plays, the earliest of equal ones
  int peak() {
    var best = 0;
    for (var hour = 1; hour < 24; hour++) {
      if (hours[hour] > hours[best]) best = hour;
    }
    return best;
  }

  bool holds(DateTime day) => !day.isBefore(start) && day.isBefore(end);
}

DateTime _day(DateTime moment) => DateTime.utc(moment.year, moment.month, moment.day);

(String, DateTime, DateTime) unitBounds(TimeUnitKind kind, DateTime day) => kind == TimeUnitKind.year
    ? ('${day.year}', DateTime.utc(day.year), DateTime.utc(day.year + 1))
    : ('${day.year}-${day.month.toString().padLeft(2, '0')}', DateTime.utc(day.year, day.month),
        DateTime.utc(day.year, day.month + 1));

/// Years once the plays fall in two of them and the first is a year old, else months
TimeUnitKind unitKind(DateTime first, DateTime last, DateTime today) =>
    first.year != last.year && _day(today).difference(_day(first)).inDays >= timeMachineYearDays
        ? TimeUnitKind.year
        : TimeUnitKind.month;

/// How many hours a's busiest hour is after b's, across midnight the short way (-12 to 11)
int peakShift(int a, int b) => (a - b + 12) % 24 - 12;

/// The units worked out from the plays, kept with that list for the day
final _kept = Expando<(DateTime, TimeUnitKind, List<TimeUnit>, DateTime?)>();

/// The units with plays, oldest first, each with its plays counted, and the first play's day
(TimeUnitKind, List<TimeUnit>, DateTime?) timeUnits(List<Play> all, DateTime now) {
  final today = _day(now);
  final kept = _kept[all];
  if (kept != null && kept.$1 == today) return (kept.$2, kept.$3, kept.$4);
  final plays = [...all]..sort((a, b) => a.playedAt.compareTo(b.playedAt));
  if (plays.isEmpty) return (TimeUnitKind.month, const [], null);
  final kind = unitKind(plays.first.playedAt, plays.last.playedAt, now);
  final units = <String, TimeUnit>{};
  final heard = <String>{};
  final credits = <String, List<(String, String)>>{};
  for (final play in plays) {
    final (key, start, end) = unitBounds(kind, play.playedAt);
    final unit = units[key] ??= TimeUnit(key, start, end);
    unit.plays++;
    unit.ms += play.msPlayed;
    unit.hours[play.playedAt.hour]++;
    final track = unit.trackTallies[play.trackKey] ??= Tally(play.trackKey, play.name, artist: play.artist, album: play.album);
    track.plays++;
    track.ms += play.msPlayed;
    track.last = play.playedAt;
    for (final (key, part) in credits[play.artist] ??= [
      for (final part in credited(play.artist, soloArtistKeys)) (textKey(part), part),
    ]) {
      final tally = unit.artistTallies[key] ??= Tally(key, part);
      tally.plays++;
      tally.ms += play.msPlayed;
      tally.last = play.playedAt;
      tally.tracks.add(play.trackKey);
      if (heard.add(key)) unit.newArtists++;
    }
  }
  final result = units.values.toList();
  final first = _day(plays.first.playedAt);
  _kept[all] = (today, kind, result, first);
  return (kind, result, first);
}

/// The unit's days from its first play up to today
int unitDays(TimeUnit unit, DateTime first, DateTime today) {
  final end = _day(today).add(const Duration(days: 1));
  final from = unit.start.isAfter(first) ? unit.start : first;
  final to = unit.end.isBefore(end) ? unit.end : end;
  final days = to.difference(from).inDays;
  return days < 1 ? 1 : days;
}

int dailyMinutes(TimeUnit unit, DateTime first, DateTime today) => (unit.minutes / unitDays(unit, first, today)).round();

/// The words the card is told in, from the app's texts, so a test can tell it in English
class TimeMachineTexts {
  final String Function(String key, [Map<String, Object> args]) t;
  final String Function(int value) number;

  /// January or Jan, as the desktop app's month_name
  final String Function(int month, bool short) monthName;

  const TimeMachineTexts({required this.t, required this.number, required this.monthName});

  /// As the desktop app's duration_text: "53 h 39 min", "45 min"
  String duration(int minutes) => minutes < 60
      ? t('minutes', {'minutes': minutes})
      : t('hours', {'hours': number(minutes ~/ 60), 'minutes': minutes % 60});

  String percent(int value) => t('stats.percent', {'value': value});

  String hours(int minutes) => number((minutes / 60).round());

  String date(DateTime day) => '${day.day} ${monthName(day.month, false)} ${day.year}';
}

String _sentence(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

String _capitalized(String name) => name.isEmpty ? name : name[0].toUpperCase() + name.substring(1);

String _hourText(int hour) => '${hour.toString().padLeft(2, '0')}:00';

/// How a unit is named: on the strip and the chips, in a sentence ("2025 yılında", "Kasım ayında") and in the
/// matrix's narrow columns
class _Names {
  final TimeUnitKind kind;
  final TimeMachineTexts texts;

  /// Months are named without their year while all of them are in one
  final bool oneYear;

  _Names(this.kind, this.texts, List<TimeUnit> units) : oneYear = {for (final unit in units) unit.start.year}.length == 1;

  String label(TimeUnit unit) {
    if (kind == TimeUnitKind.year) return unit.key;
    final name = texts.monthName(unit.start.month, false);
    return oneYear ? name : '$name ${unit.start.year}';
  }

  String short(TimeUnit unit) => kind == TimeUnitKind.year ? unit.key : texts.monthName(unit.start.month, true);

  /// "in" ("2025 yılında", "in 2025") or "against" ("2025 yılına göre", "against 2025")
  String phrase(String which, TimeUnit unit) => texts.t('stats.time_machine.$which.${kind.name}', {'unit': label(unit)});
}

/// A unit on the strip, newest first
class StripUnit {
  final String key;
  final String label;
  final String hours;
  final Tally song;
  final String artist;
  final String genre;
  final bool current;

  const StripUnit(this.key, this.label, this.hours, this.song, this.artist, this.genre, this.current);
}

/// A number beside the other unit's, with the change
class CompareRow {
  final String label;
  final String a;
  final String b;
  final String diff;

  /// "up", "down" or "same"
  final String kind;

  const CompareRow(this.label, this.a, this.b, this.diff, this.kind);
}

/// A top list row with its place in the other unit
class BoardRow {
  final Ranked row;
  final RankChange? change;

  const BoardRow(this.row, this.change);
}

class GenreBar {
  final String label;

  /// Each genre's share by its series (0-4), and the rest (-1)
  final List<(int, double)> parts;

  const GenreBar(this.label, this.parts);
}

class GenreEntry {
  final int series;
  final String name;
  final String share;
  final String? delta;
  final String kind;

  const GenreEntry(this.series, this.name, this.share, this.delta, this.kind);
}

class TimeMachineBoard {
  final String title;
  final String note;
  final List<(String, String)> figures;
  final List<String>? head;
  final List<CompareRow>? rows;
  final String? sentence;
  final List<BoardRow> songs;
  final String? songsDrop;
  final List<BoardRow> artists;
  final String? artistsDrop;
  final List<GenreBar> genreBars;
  final List<GenreEntry> genreLegend;
  final String genreText;

  /// Plays per hour of the day, and the other unit's beside them
  final List<int> hours;
  final List<int>? otherHours;
  final (String, String)? hourLegend;
  final String hourText;

  const TimeMachineBoard({
    required this.title,
    required this.note,
    required this.figures,
    required this.head,
    required this.rows,
    required this.sentence,
    required this.songs,
    required this.songsDrop,
    required this.artists,
    required this.artistsDrop,
    required this.genreBars,
    required this.genreLegend,
    required this.genreText,
    required this.hours,
    required this.otherHours,
    required this.hourLegend,
    required this.hourText,
  });
}

class MatrixHead {
  final String key;
  final String label;
  final bool selected;
  final bool compared;

  const MatrixHead(this.key, this.label, this.selected, this.compared);
}

class MatrixRow {
  final String key;
  final String name;

  /// The place in each unit within the top ten, else null
  final List<int?> ranks;

  const MatrixRow(this.key, this.name, this.ranks);
}

class TimeMachineMatrix {
  final String title;
  final String summary;
  final List<MatrixHead> heads;
  final List<MatrixRow> rows;
  final String text;

  const TimeMachineMatrix(this.title, this.summary, this.heads, this.rows, this.text);
}

/// Before there are two months: when the recording began and when the second month opens
class TimeMachineWait {
  final String text;
  final double progress;
  final String days;

  const TimeMachineWait(this.text, this.progress, this.days);
}

class TimeMachine {
  final TimeUnitKind kind;
  final String summary;
  final TimeMachineWait? waiting;
  final List<StripUnit> units;
  final String? pick;
  final String? compare;
  final TimeMachineBoard? board;
  final TimeMachineMatrix? matrix;

  const TimeMachine({
    required this.kind,
    this.summary = '',
    this.waiting,
    this.units = const [],
    this.pick,
    this.compare,
    this.board,
    this.matrix,
  });

  /// The card for all time from the plays the plan reaches: the units, the picked one's board (beside the compared
  /// one when there is) and the matrix; with fewer than two units only what it waits for
  factory TimeMachine.of(
    List<Play> all,
    DateTime now, {
    String? pick,
    String? compare,
    required String? Function(String artistKey) genreOf,
    required TimeMachineTexts texts,
  }) {
    final today = _day(now);
    final (kind, units, first) = timeUnits(all, now);
    final t = texts.t;
    if (units.length < 2) return TimeMachine(kind: kind, waiting: _waiting(first, today, texts));
    final names = _Names(kind, texts, units);
    final chosen = units.where((unit) => unit.key == pick).firstOrNull ?? units.last;
    var other = units.where((unit) => unit.key == compare).firstOrNull;
    if (identical(other, chosen)) other = null;
    final total = units.fold<int>(0, (sum, unit) => sum + unit.minutes);
    final current = chosen.holds(today);
    final note = other != null
        ? t('stats.time_machine.note.compare')
        : current
        ? t('stats.time_machine.note.current', {'day': texts.number(today.difference(chosen.start).inDays + 1)})
        : t('stats.time_machine.note.top', {'artist': chosen.artists().first.name});
    final compared = other == null ? null : _compare(chosen, other, names, first!, today, texts);
    final (genreBars, genreLegend, genreText) = _genres(chosen, other, names, genreOf, texts);
    final (songs, songsDrop) = _rows(chosen, other, names, texts, artists: false);
    final (artists, artistsDrop) = _rows(chosen, other, names, texts, artists: true);
    return TimeMachine(
      kind: kind,
      summary: t('stats.time_machine.summary.${kind.name}', {
        'count': texts.number(units.length),
        'hours': texts.hours(total),
      }),
      units: [
        for (final unit in units.reversed)
          () {
            final genres = _genrePlays(unit, genreOf);
            var genre = genres.isEmpty ? '' : _capitalized(_topGenres(genres, 1).first);
            final now = unit.holds(today);
            if (now) {
              genre = genre.isEmpty
                  ? t('stats.time_machine.ongoing')
                  : t('stats.time_machine.ongoing.genre', {'genre': genre});
            }
            return StripUnit(
              unit.key,
              names.label(unit),
              t('stats.time_machine.hours_short', {'hours': texts.hours(unit.minutes)}),
              unit.tracks().first,
              unit.artists().first.name,
              genre,
              now,
            );
          }(),
      ],
      pick: chosen.key,
      compare: other?.key,
      board: TimeMachineBoard(
        title: other != null
            ? t('stats.time_machine.pair', {'a': names.label(chosen), 'b': names.label(other)})
            : names.label(chosen),
        note: note,
        figures: [
          (t('stats.time_machine.figure.time'), texts.duration(chosen.minutes)),
          (t('stats.time_machine.figure.plays'), texts.number(chosen.plays)),
          (t('stats.time_machine.figure.tracks'), texts.number(chosen.trackTallies.length)),
          (
            t(identical(chosen, units.first) ? 'stats.time_machine.figure.new_all' : 'stats.time_machine.figure.new'),
            texts.number(chosen.newArtists),
          ),
        ],
        head: compared?.$1,
        rows: compared?.$2,
        sentence: compared?.$3,
        songs: songs,
        songsDrop: songsDrop,
        artists: artists,
        artistsDrop: artistsDrop,
        genreBars: genreBars,
        genreLegend: genreLegend,
        genreText: genreText,
        hours: chosen.hours,
        otherHours: other?.hours,
        hourLegend: other == null ? null : (names.label(chosen), names.label(other)),
        hourText: _hourSentence(chosen, other, names, first!, today, texts),
      ),
      matrix: _matrix(units, chosen, other, names, texts),
    );
  }

  static TimeMachineWait _waiting(DateTime? first, DateTime today, TimeMachineTexts texts) {
    final (_, start, end) = unitBounds(TimeUnitKind.month, today);
    final began = first ?? today;
    final total = end.difference(start).inDays;
    final done = today.difference(start).inDays;
    return TimeMachineWait(
      texts.t('stats.time_machine.wait', {'date': texts.date(began), 'next': texts.date(end)}),
      done / total,
      texts.t('stats.time_machine.wait.days', {'done': texts.number(done + 1), 'total': texts.number(total)}),
    );
  }

  static Map<String, int> _genrePlays(TimeUnit unit, String? Function(String) genreOf) {
    final found = <String, int>{};
    for (final tally in unit.artistTallies.values) {
      final genre = genreOf(tally.key);
      if (genre != null) found[genre] = (found[genre] ?? 0) + tally.plays;
    }
    return found;
  }

  static List<String> _topGenres(Map<String, int> plays, int count) {
    final sorted = plays.entries.toList()
      ..sort((a, b) => a.value != b.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return [for (final entry in sorted.take(count)) entry.key];
  }

  static (String, String) _diff(int a, int b, TimeMachineTexts texts) {
    if (b == 0) return (texts.t('stats.time_machine.diff.none'), 'same');
    final change = ((a - b) * 100 / b).round();
    final sign = change > 0
        ? '+'
        : change < 0
        ? '−'
        : '';
    return ('$sign${texts.percent(change.abs())}', change > 0 ? 'up' : change < 0 ? 'down' : 'same');
  }

  static (List<String>, List<CompareRow>, String) _compare(
    TimeUnit unit,
    TimeUnit other,
    _Names names,
    DateTime first,
    DateTime today,
    TimeMachineTexts texts,
  ) {
    final t = texts.t;
    CompareRow row(String name, String aText, String bText, int a, int b) {
      final (diff, kind) = _diff(a, b, texts);
      return CompareRow(t('stats.time_machine.row.$name'), aText, bText, diff, kind);
    }

    final aDaily = dailyMinutes(unit, first, today), bDaily = dailyMinutes(other, first, today);
    final shift = peakShift(unit.peak(), other.peak());
    final rows = [
      row('time', texts.duration(unit.minutes), texts.duration(other.minutes), unit.minutes, other.minutes),
      row('plays', texts.number(unit.plays), texts.number(other.plays), unit.plays, other.plays),
      row('tracks', texts.number(unit.trackTallies.length), texts.number(other.trackTallies.length),
          unit.trackTallies.length, other.trackTallies.length),
      row('artists', texts.number(unit.artistTallies.length), texts.number(other.artistTallies.length),
          unit.artistTallies.length, other.artistTallies.length),
      row('new', texts.number(unit.newArtists), texts.number(other.newArtists), unit.newArtists, other.newArtists),
      row('daily', texts.duration(aDaily), texts.duration(bDaily), aDaily, bDaily),
      CompareRow(
        t('stats.time_machine.row.peak'),
        _hourText(unit.peak()),
        _hourText(other.peak()),
        shift == 0
            ? t('stats.time_machine.peak.same')
            : t('stats.time_machine.peak.${shift > 0 ? 'later' : 'earlier'}', {'hours': texts.number(shift.abs())}),
        'same',
      ),
    ];
    final gap = ((unit.minutes - other.minutes).abs() / 60).round();
    final which = gap == 0
        ? 'even'
        : unit.minutes > other.minutes
        ? 'more'
        : 'less';
    final words = [
      t('stats.time_machine.compare.$which', {
        'in_a': names.phrase('in', unit),
        'than_b': names.phrase('than', other),
        'as_b': names.phrase('as', other),
        'hours': texts.number(gap),
      }),
    ];
    final topA = unit.artists().first, topB = other.artists().first;
    words.add(topA.key == topB.key
        ? t('stats.time_machine.compare.top_same', {'artist': topA.name})
        : t('stats.time_machine.compare.top', {
            'in_a': names.phrase('in', unit),
            'in_b': names.phrase('in', other),
            'a': topA.name,
            'b': topB.name,
          }));
    return (
      [names.label(unit), names.label(other), t('stats.time_machine.diff')],
      rows,
      words.map(_sentence).join(' '),
    );
  }

  /// The unit's top five songs or artists, each with its place in the other unit, and the other unit's top five
  /// not among them
  static (List<BoardRow>, String?) _rows(
    TimeUnit unit,
    TimeUnit? other,
    _Names names,
    TimeMachineTexts texts, {
    required bool artists,
  }) {
    final t = texts.t;
    final mine = artists ? unit.artists() : unit.tracks();
    final ranks = other == null ? const <String, int>{} : (artists ? other.artistRanks() : other.trackRanks());
    final otherName = other == null ? '' : names.short(other);
    String place(int? before) => before != null
        ? t('stats.time_machine.rank', {'unit': otherName, 'rank': texts.number(before)})
        : t('stats.time_machine.rank.none', {'unit': otherName});
    final rows = <BoardRow>[];
    for (final (index, tally) in mine.take(timeMachineRows).indexed) {
      final rank = index + 1;
      final tracks = tally.tracks.length;
      final tracksText = tracks == 1
          ? t('stats.different_tracks_one')
          : t('stats.different_tracks', {'count': texts.number(tracks)});
      var subtitle = artists ? tracksText : tally.artist;
      RankChange? change;
      if (other != null) {
        final before = ranks[tally.key];
        subtitle = artists ? place(before) : '${tally.artist}  ·  ${place(before)}';
        if (before == null) {
          change = other.start.isBefore(unit.start) ? const RankChange(ChangeKind.fresh) : null;
        } else if (before == rank) {
          change = const RankChange(ChangeKind.same);
        } else {
          change = RankChange(before > rank ? ChangeKind.up : ChangeKind.down, (before - rank).abs());
        }
      }
      rows.add(BoardRow(
        Ranked(tally.key, tally.name, subtitle, tally.plays, tally.ms ~/ 60000,
            artist: artists ? tally.name : tally.artist, album: tally.album),
        change,
      ));
    }
    String? drop;
    if (other != null) {
      final shown = {for (final tally in mine.take(timeMachineRows)) tally.key};
      final left = [
        for (final tally in (artists ? other.artists() : other.tracks()).take(timeMachineRows))
          if (!shown.contains(tally.key)) tally.name,
      ];
      if (left.isNotEmpty) {
        drop = _sentence(t('stats.time_machine.drop', {'within': names.phrase('in', other), 'names': left.join(', ')}));
      }
    }
    return (rows, drop);
  }

  /// The unit's biggest genres and the rest as a bar, beside the other unit's bar of the same genres, with each
  /// genre's share and its change in points
  static (List<GenreBar>, List<GenreEntry>, String) _genres(
    TimeUnit unit,
    TimeUnit? other,
    _Names names,
    String? Function(String) genreOf,
    TimeMachineTexts texts,
  ) {
    final t = texts.t;
    final mine = _genrePlays(unit, genreOf);
    if (mine.isEmpty) return (const <GenreBar>[], const <GenreEntry>[], '');
    final chosen = _topGenres(mine, timeMachineGenres);
    final theirs = other == null ? const <String, int>{} : _genrePlays(other, genreOf);
    GenreBar bar(TimeUnit source, Map<String, int> plays) {
      final known = plays.values.fold<int>(0, (a, b) => a + b);
      final shares = [for (final name in chosen) known == 0 ? 0.0 : (plays[name] ?? 0) / known];
      final rest = known == 0 ? 0.0 : 1 - shares.fold<double>(0, (a, b) => a + b);
      return GenreBar(names.short(source), [
        for (final (index, share) in shares.indexed) (index, share),
        if (rest > 0.0005) (-1, rest),
      ]);
    }

    final bars = [bar(unit, mine), if (other != null && theirs.isNotEmpty) bar(other, theirs)];
    final knownMine = mine.values.fold<int>(0, (a, b) => a + b);
    final knownTheirs = theirs.values.fold<int>(0, (a, b) => a + b);
    final both = other != null && theirs.isNotEmpty;
    final legend = <GenreEntry>[];
    (int, String)? up, down;
    for (final (index, name) in chosen.indexed) {
      final share = (100 * mine[name]! / knownMine).round();
      if (!both) {
        legend.add(GenreEntry(index, _capitalized(name), texts.percent(share), null, 'same'));
        continue;
      }
      final delta = share - (100 * (theirs[name] ?? 0) / knownTheirs).round();
      if (up == null || delta > up.$1) up = (delta, name);
      if (down == null || delta < down.$1) down = (delta, name);
      legend.add(GenreEntry(
        index,
        _capitalized(name),
        texts.percent(share),
        delta > 0
            ? '+$delta'
            : delta < 0
            ? '−${-delta}'
            : '0',
        delta > 0
            ? 'up'
            : delta < 0
            ? 'down'
            : 'same',
      ));
    }
    if (!both) {
      return (
        bars,
        legend,
        t('stats.time_machine.genres.top', {
          'genre': _capitalized(chosen.first),
          'percent': texts.percent((100 * mine[chosen.first]! / knownMine).round()),
        }),
      );
    }
    final against = names.phrase('against', other);
    final String text;
    if (up!.$1 > 0 && down!.$1 < 0) {
      text = t('stats.time_machine.genres.both', {
        'against': against,
        'up': _capitalized(up.$2),
        'up_points': texts.number(up.$1),
        'down': _capitalized(down.$2),
        'down_points': texts.number(-down.$1),
      });
    } else if (up.$1 > 0) {
      text = t('stats.time_machine.genres.up', {'against': against, 'up': _capitalized(up.$2), 'up_points': texts.number(up.$1)});
    } else if (down!.$1 < 0) {
      text = t('stats.time_machine.genres.down', {
        'against': against,
        'down': _capitalized(down.$2),
        'down_points': texts.number(-down.$1),
      });
    } else {
      text = t('stats.time_machine.genres.same', {'against': against});
    }
    return (bars, legend, _sentence(text));
  }

  static String _hourSentence(
    TimeUnit unit,
    TimeUnit? other,
    _Names names,
    DateTime first,
    DateTime today,
    TimeMachineTexts texts,
  ) {
    final t = texts.t;
    final peak = unit.peak();
    if (other == null) {
      return _sentence(t('stats.time_machine.hours.one', {
        'hour': _hourText(peak),
        'daily': texts.duration(dailyMinutes(unit, first, today)),
      }));
    }
    final otherPeak = other.peak();
    return _sentence(peak == otherPeak
        ? t('stats.time_machine.hours.same', {'hour': _hourText(peak)})
        : t('stats.time_machine.hours.both', {
            'in_a': names.phrase('in', unit),
            'in_b': names.phrase('in', other),
            'a': _hourText(peak),
            'b': _hourText(otherPeak),
          }));
  }

  /// The six artists played most, and where each stood in each of the last six units
  static TimeMachineMatrix _matrix(
    List<TimeUnit> units,
    TimeUnit pick,
    TimeUnit? other,
    _Names names,
    TimeMachineTexts texts,
  ) {
    final shown = units.length > timeMachineUnits ? units.sublist(units.length - timeMachineUnits) : units;
    final totals = <String, Tally>{};
    for (final unit in units) {
      for (final tally in unit.artistTallies.values) {
        final total = totals[tally.key] ??= Tally(tally.key, tally.name);
        total.plays += tally.plays;
        total.ms += tally.ms;
        if (total.last == null || tally.last!.isAfter(total.last!)) total.last = tally.last;
      }
    }
    final artists = (totals.values.toList()..sort(Tally.order)).take(timeMachineArtists).toList();
    final ranks = [for (final unit in shown) unit.artistRanks()];
    final rows = [
      for (final artist in artists)
        MatrixRow(artist.key, artist.name, [
          for (final unitRanks in ranks)
            if (unitRanks[artist.key] case final rank? when rank <= timeMachineRanks) rank else null,
        ]),
    ];
    return TimeMachineMatrix(
      texts.t('stats.time_machine.matrix.${names.kind.name}'),
      texts.t('stats.time_machine.matrix.summary.${names.kind.name}'),
      [
        for (final unit in shown)
          MatrixHead(unit.key, names.short(unit), identical(unit, pick), identical(unit, other)),
      ],
      rows,
      _matrixSentences(artists, shown, ranks, names, texts).join(' '),
    );
  }

  /// One artist in the top three (else the top ten) of every unit, and one that climbed to number one
  static List<String> _matrixSentences(
    List<Tally> artists,
    List<TimeUnit> shown,
    List<Map<String, int>> ranks,
    _Names names,
    TimeMachineTexts texts,
  ) {
    final words = <String>[];
    final count = shown.length;
    Tally? steady;
    for (final (limit, level) in const [(3, 'three'), (timeMachineRanks, 'ten')]) {
      for (final artist in artists) {
        final places = [for (final unitRanks in ranks) unitRanks[artist.key]];
        if (places.every((place) => place != null && place <= limit)) {
          steady = artist;
          words.add(texts.t('stats.time_machine.matrix.steady.$level.${count == 2 ? 'two' : 'many'}.${names.kind.name}', {
            'name': artist.name,
            'count': texts.number(count),
          }));
          break;
        }
      }
      if (steady != null) break;
    }
    // The longest climb to number one: from the lowest place (outside the top ten counts as below it) to the top later
    (int, Tally, int, int?)? best;
    for (final artist in artists) {
      if (identical(artist, steady)) continue;
      final places = [for (final unitRanks in ranks) unitRanks[artist.key]];
      for (var top = 1; top < count; top++) {
        if (places[top] != 1) continue;
        for (var low = 0; low < top; low++) {
          final place = places[low];
          final depth = place != null && place <= timeMachineRanks ? place : timeMachineRanks + 1;
          if (depth > 1 && (best == null || depth > best.$1)) best = (depth, artist, low, place);
        }
      }
    }
    if (best case (final depth, final artist, final low, final place)) {
      // These begin with the artist's name, written as it is
      words.add(depth > timeMachineRanks
          ? texts.t('stats.time_machine.matrix.rise.away', {'name': artist.name, 'within': names.phrase('in', shown[low])})
          : texts.t('stats.time_machine.matrix.rise', {
              'name': artist.name,
              'within': names.phrase('in', shown[low]),
              'rank': texts.number(place!),
            }));
    }
    return words;
  }
}
