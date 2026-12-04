/// Listening statistics of a period, counted the same way as the desktop app's listening.py: a play counts once,
/// its minutes are the time it was listened to.
library;

import 'models.dart';

/// What is worked out from all the plays, kept with that list until a load gives a new one, so a long history is
/// not gone through again by every card for every period
final _kept = Expando<Map<String, Object>>();

T _remember<T extends Object>(List<Play> all, String what, T Function() work) {
  final kept = _kept[all] ??= {};
  return (kept[what] ??= work()) as T;
}

/// The very first play of each track or (credited) artist
Map<String, DateTime> _firsts(List<Play> all, String what, List<String> Function(Play) keysOf) =>
    _remember(all, 'firsts $what', () {
      final firsts = <String, DateTime>{};
      for (final play in all) {
        for (final key in keysOf(play)) {
          final first = firsts[key];
          if (first == null || play.playedAt.isBefore(first)) firsts[key] = play.playedAt;
        }
      }
      return firsts;
    });

enum Period { week, month, year, all }

class DateRange {
  final DateTime start;
  final DateTime end;

  const DateRange(this.start, this.end);

  bool contains(DateTime moment) => !moment.isBefore(start) && moment.isBefore(end);
}

/// The local [start, end) of the current week (from Monday), month or year, or [offset] periods back from it
DateRange periodRange(Period period, int offset, DateTime now) {
  final day = DateTime(now.year, now.month, now.day);
  switch (period) {
    case Period.week:
      final start = DateTime(day.year, day.month, day.day - (day.weekday - 1) - 7 * offset);
      return DateRange(start, DateTime(start.year, start.month, start.day + 7));
    case Period.month:
      final start = DateTime(day.year, day.month - offset);
      return DateRange(start, DateTime(start.year, start.month + 1));
    case Period.year:
      final start = DateTime(day.year - offset);
      return DateRange(start, DateTime(start.year + 1));
    case Period.all:
      return DateRange(DateTime(2000), DateTime(day.year, day.month, day.day + 1));
  }
}

/// As many days as a range picked by hand, just before it: what it is compared with, as the desktop app's
/// period_range for "range:..." one back
DateRange before(DateRange range) {
  final days = DateTime.utc(
    range.end.year,
    range.end.month,
    range.end.day,
  ).difference(DateTime.utc(range.start.year, range.start.month, range.start.day)).inDays;
  return DateRange(DateTime(range.start.year, range.start.month, range.start.day - days), range.start);
}

/// The period a range picked by hand is drawn as, by its length, as the desktop app's shape: a week by the days
/// of the week, up to two months by day, longer by month
Period drawnAs(DateRange range) {
  final days = range.end.difference(range.start).inHours / 24;
  return days <= 7.5
      ? Period.week
      : days <= 62.5
      ? Period.month
      : Period.year;
}

List<Play> playsIn(List<Play> plays, DateRange range) => plays.where((p) => range.contains(p.playedAt)).toList();

/// How far back the statistics reach on a plan, as the desktop app's history_floor: the start of the day
/// [historyDays] ago (the free plan's last 12 months), null when they reach all the way
DateTime? historyFloor(int? historyDays, DateTime now) =>
    historyDays == null ? null : DateTime(now.year, now.month, now.day - historyDays);

/// The plays the plan's statistics reach
List<Play> withinReach(List<Play> plays, DateTime? floor) =>
    floor == null ? plays : plays.where((p) => !p.playedAt.isBefore(floor)).toList();

class Summary {
  final int plays;
  final int minutes;
  final int tracks;
  final int artists;

  const Summary(this.plays, this.minutes, this.tracks, this.artists);

  factory Summary.of(List<Play> plays) => Summary(
    plays.length,
    _minutes(plays),
    plays.map((p) => p.trackKey).toSet().length,
    // Artists as the rankings count them, a collaboration for the artists it credits
    plays.expand(artistKeysOf).toSet().length,
  );
}

int _ms(Iterable<Play> plays) => plays.fold<int>(0, (sum, p) => sum + p.msPlayed);
int _minutes(Iterable<Play> plays) => _ms(plays) ~/ 60000;

/// A row of a top list: a track, artist or album with how often and how long it was played
class Ranked {
  final String key;
  final String title;
  final String subtitle;
  final int plays;
  final int minutes;

  /// The artist and album of its first play, for its picture
  final String artist;
  final String album;

  const Ranked(this.key, this.title, this.subtitle, this.plays, this.minutes, {this.artist = '', this.album = ''});
}

String trackKeyOf(Play play) => play.trackKey;
String artistKeyOf(Play play) => play.artistKey;
String albumKeyOf(Play play) => '${play.artistKey}|${play.album.toLowerCase()}';

/// The artists heard on their own across all plays, which decides how a collaboration is credited (credited);
/// the store sets it whenever the plays load
Set<String> get soloArtistKeys => _soloArtistKeys;
Set<String> _soloArtistKeys = {};

set soloArtistKeys(Set<String> keys) {
  _soloArtistKeys = keys;
  _artistKeys.clear();
}

void rememberSoloArtists(List<Play> all) => soloArtistKeys = knownArtists(all.map((play) => play.artist));

/// The artists a play counts for: a collaboration's credited artists, else its own. Kept by artist line, as
/// a long history has the same lines many times
List<String> artistKeysOf(Play play) => _artistKeys[play.artist] ??= List.unmodifiable([
  for (final name in credited(play.artist, soloArtistKeys)) textKey(name),
]);

final _artistKeys = <String, List<String>>{};

/// The artists of a track's artist line, each with whether they have a page of their own (a collaboration's
/// artist heard nowhere else has none), as the desktop app's artist_links
List<(String name, bool page)> artistLinks(String artist) {
  final pages = {for (final name in credited(artist, soloArtistKeys)) textKey(name)};
  return [for (final part in creditParts(artist)) (part, pages.contains(textKey(part)))];
}

/// The plays grouped by key, most played first; ties go to the one listened to longer, then to the one played
/// last, as in the desktop app
List<MapEntry<String, List<Play>>> _ordered(List<Play> plays, String Function(Play) keyOf) =>
    _orderedBy(plays, (play) => [keyOf(play)]);

/// As [_ordered], a play counting for every key it has (a collaboration for each artist it credits)
List<MapEntry<String, List<Play>>> _orderedBy(List<Play> plays, List<String> Function(Play) keysOf) {
  final groups = <String, List<Play>>{};
  for (final play in plays) {
    for (final key in keysOf(play)) {
      groups.putIfAbsent(key, () => []).add(play);
    }
  }
  DateTime last(List<Play> group) => group.map((p) => p.playedAt).reduce((a, b) => a.isAfter(b) ? a : b);
  return groups.entries.toList()..sort((a, b) {
    if (a.value.length != b.value.length) return b.value.length.compareTo(a.value.length);
    final time = _ms(b.value).compareTo(_ms(a.value));
    return time != 0 ? time : last(b.value).compareTo(last(a.value));
  });
}

List<Ranked> _top(
  List<Play> plays,
  String Function(Play) keyOf,
  String Function(Play) title,
  String Function(Play) subtitle,
  int limit,
) => _ordered(plays, keyOf)
    .take(limit)
    .map(
      (e) => Ranked(
        e.key,
        title(e.value.first),
        subtitle(e.value.first),
        e.value.length,
        _minutes(e.value),
        artist: e.value.first.artist,
        album: e.value.first.album,
      ),
    )
    .toList();

List<Ranked> topTracks(List<Play> plays, {int limit = 10}) =>
    _top(plays, trackKeyOf, (p) => p.name, (p) => p.artist, limit);

/// A collaboration counts for the artists it credits, not as an artist of its own
List<Ranked> topArtists(List<Play> plays, {int limit = 10}) => _orderedBy(plays, artistKeysOf).take(limit).map((e) {
  final play = e.value.first;
  final name = credited(play.artist, soloArtistKeys).firstWhere((n) => textKey(n) == e.key, orElse: () => play.artist);
  return Ranked(e.key, name, '', e.value.length, _minutes(e.value), artist: name, album: play.album);
}).toList();

/// Plays without an album name are left out
List<Ranked> topAlbums(List<Play> plays, {int limit = 10}) =>
    _top(plays.where((p) => p.album.trim().isNotEmpty).toList(), albumKeyOf, (p) => p.album, (p) => p.artist, limit);

/// How a row's rank compares with the whole previous period
enum ChangeKind { up, down, same, fresh, back }

class RankChange {
  final ChangeKind kind;

  /// Places moved up or down
  final int count;

  const RankChange(this.kind, [this.count = 0]);
}

/// Returns change(key, rank), as the desktop app's _rank_changes: ▲▼ against the previous period's rank; one not
/// in the previous period is new (never heard before) or back. Songs heard before recording began look new too,
/// so new and back are only told apart once the whole previous period was recorded. Nothing for all time.
RankChange? Function(String key, int rank) rankChanges(
  List<Play> all,
  Period period,
  int offset,
  DateTime now,
  String Function(Play) keyOf, {
  DateRange? picked,
}) {
  if (period == Period.all && picked == null) return (_, _) => null;
  final range = picked ?? periodRange(period, offset, now);
  final previousRange = picked != null ? before(picked) : periodRange(period, offset + 1, now);
  // Artists are ranked by the artists collaborations credit, as topArtists ranks them
  List<String> keysOf(Play play) => keyOf == artistKeyOf ? artistKeysOf(play) : [keyOf(play)];
  final previous = {
    for (final (index, entry) in _orderedBy(playsIn(all, previousRange), keysOf).indexed) entry.key: index + 1,
  };
  // When each was first heard: one heard before the period comes back, any other is new
  final firsts = _firsts(
    all,
    keyOf == artistKeyOf
        ? 'artists'
        : keyOf == trackKeyOf
        ? 'tracks'
        : 'other $keyOf',
    keysOf,
  );
  final first = all.isEmpty
      ? null
      : _remember(all, 'first', () => all.map((p) => p.playedAt).reduce((a, b) => a.isBefore(b) ? a : b));
  final recordedBefore = first != null && !first.isAfter(previousRange.start);
  return (key, rank) {
    final before = previous[key];
    if (before == null) {
      if (!recordedBefore) return null;
      return RankChange(firsts[key]?.isBefore(range.start) ?? false ? ChangeKind.back : ChangeKind.fresh);
    }
    if (before == rank) return const RankChange(ChangeKind.same);
    return RankChange(before > rank ? ChangeKind.up : ChangeKind.down, (before - rank).abs());
  };
}

/// What a detail page shows: one track, artist or album
enum DetailKind { track, artist, album }

class DetailTarget {
  final DetailKind kind;
  final String key;

  /// The track's, artist's or album's name
  final String title;
  final String artist;
  final String album;

  const DetailTarget(this.kind, this.key, this.title, {this.artist = '', this.album = ''});

  factory DetailTarget.track(Play play) =>
      DetailTarget(DetailKind.track, play.trackKey, play.name, artist: play.artist, album: play.album);

  /// An artist by name; a collaboration's name, as a track gives it, stands for its first artist
  factory DetailTarget.artist(String artist) {
    final name = credited(artist, soloArtistKeys).first;
    return DetailTarget(DetailKind.artist, textKey(name), name, artist: name);
  }

  factory DetailTarget.album(String artist, String album) =>
      DetailTarget(DetailKind.album, '${textKey(artist)}|${album.toLowerCase()}', album, artist: artist, album: album);

  /// A row of a top list of this kind
  factory DetailTarget.ranked(DetailKind kind, Ranked row) => DetailTarget(
    kind,
    row.key,
    row.title,
    artist: row.artist,
    album: kind == DetailKind.album ? row.title : row.album,
  );

  String Function(Play) get keyOf => switch (kind) {
    DetailKind.track => trackKeyOf,
    DetailKind.artist => artistKeyOf,
    DetailKind.album => albumKeyOf,
  };

  /// Its plays; an artist's include the collaborations crediting them
  List<Play> playsIn(List<Play> plays) {
    if (kind != DetailKind.artist) return plays.where((p) => keyOf(p) == key).toList();
    final solo = knownArtists(plays.map((play) => play.artist));
    return plays
        .where((p) => p.artistKey == key || credited(p.artist, solo).any((name) => textKey(name) == key))
        .toList();
  }

  /// The tag of its picture flying to its page; [depth] is the page's place in the stack (1 = opened from the
  /// listening page), so a page's big picture never flies into a row of the page opened from it
  String hero(int depth) => heroTag(kind, key, depth);
}

String heroTag(DetailKind kind, String key, int depth) => '${kind.name}:$key@$depth';

/// The totals of a track, artist or album over all time
class Detail {
  final int plays;
  final int minutes;
  final DateTime first;
  final DateTime last;

  const Detail(this.plays, this.minutes, this.first, this.last);

  static Detail? of(List<Play> plays) {
    if (plays.isEmpty) return null;
    final times = plays.map((p) => p.playedAt);
    return Detail(
      plays.length,
      _minutes(plays),
      times.reduce((a, b) => a.isBefore(b) ? a : b),
      times.reduce((a, b) => a.isAfter(b) ? a : b),
    );
  }
}

/// A detail page's chart covers at least two weeks, so a track heard only lately does not fill it with two huge
/// columns, and goes by month when it would have more days than this; as in the desktop app
const detailMinDays = 14;
const detailDailyLimit = 62;

/// The plays of a detail page per day (daily: true) or per month, from its first play to today
(List<Bucket>, bool daily) detailBuckets(List<Play> plays, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final first = plays.map((p) => p.playedAt).fold(today, (a, b) => b.isBefore(a) ? b : a);
  var start = DateTime(first.year, first.month, first.day);
  final earliest = DateTime(today.year, today.month, today.day - (detailMinDays - 1));
  if (earliest.isBefore(start)) start = earliest;
  final end = DateTime(today.year, today.month, today.day + 1);
  final daily = end.difference(start).inDays <= detailDailyLimit;
  final starts = <DateTime>[
    if (daily)
      for (var d = start; d.isBefore(end); d = DateTime(d.year, d.month, d.day + 1)) d
    else
      for (var m = DateTime(start.year, start.month); m.isBefore(end); m = DateTime(m.year, m.month + 1)) m,
  ];
  return (
    [
      for (var i = 0; i < starts.length; i++)
        () {
          final range = DateRange(starts[i], i + 1 < starts.length ? starts[i + 1] : end);
          final inside = plays.where((p) => range.contains(p.playedAt));
          return Bucket(starts[i], _minutes(inside), inside.length);
        }(),
    ],
    daily,
  );
}

/// A track's place among all tracks at the end of a day or month, as the desktop app's detail.journey
class JourneyPoint {
  final DateTime start;

  /// Its place, null before its first play
  final int? rank;

  /// Its plays so far
  final int plays;

  const JourneyPoint(this.start, this.rank, this.plays);
}

/// The track's place among all tracks and its plays so far at the end of each day (or month, past
/// [detailDailyLimit] days) from its first play, ranked as [topTracks] ranks them
(List<JourneyPoint>, bool daily) journeyOf(List<Play> allPlays, String trackKey, DateTime now) {
  final mine = allPlays.where((p) => p.trackKey == trackKey);
  if (mine.isEmpty) return (const [], true);
  final first = mine.map((p) => p.playedAt).reduce((a, b) => b.isBefore(a) ? b : a);
  final start = DateTime(first.year, first.month, first.day);
  final end = DateTime(now.year, now.month, now.day + 1);
  final daily = end.difference(start).inDays <= detailDailyLimit;
  final starts = <DateTime>[
    if (daily)
      for (var d = start; d.isBefore(end); d = DateTime(d.year, d.month, d.day + 1)) d
    else
      for (var m = DateTime(start.year, start.month); m.isBefore(end); m = DateTime(m.year, m.month + 1)) m,
  ];
  final ordered = [...allPlays]..sort((a, b) => a.playedAt.compareTo(b.playedAt));
  // Per track: plays, milliseconds and last play so far, compared as _ordered orders them
  final tallies = <String, (int, int, DateTime)>{};
  bool ahead((int, int, DateTime) a, (int, int, DateTime) b) => a.$1 != b.$1
      ? a.$1 > b.$1
      : a.$2 != b.$2
      ? a.$2 > b.$2
      : a.$3.isAfter(b.$3);
  final points = <JourneyPoint>[];
  var index = 0;
  for (var i = 0; i < starts.length; i++) {
    final until = i + 1 < starts.length ? starts[i + 1] : end;
    while (index < ordered.length && ordered[index].playedAt.isBefore(until)) {
      final play = ordered[index++];
      final (count, ms, _) = tallies[play.trackKey] ?? (0, 0, play.playedAt);
      tallies[play.trackKey] = (count + 1, ms + play.msPlayed, play.playedAt);
    }
    final own = tallies[trackKey];
    points.add(
      own == null
          ? JourneyPoint(starts[i], null, 0)
          : JourneyPoint(starts[i], 1 + tallies.values.where((other) => ahead(other, own)).length, own.$1),
    );
  }
  return (points, daily);
}

/// Every artist with their plays, collaborations counted for each artist they credit, most played first
List<Ranked> creditedArtists(List<Play> plays) {
  final solo = knownArtists(plays.map((play) => play.artist));
  final names = <String, String>{};
  final counts = <String, int>{};
  final ms = <String, int>{};
  for (final play in plays) {
    for (final name in credited(play.artist, solo)) {
      final key = textKey(name);
      names.putIfAbsent(key, () => name);
      counts[key] = (counts[key] ?? 0) + 1;
      ms[key] = (ms[key] ?? 0) + play.msPlayed;
    }
  }
  return [
    for (final key in counts.keys) Ranked(key, names[key]!, '', counts[key]!, ms[key]! ~/ 60000, artist: names[key]!),
  ]..sort((a, b) => b.plays.compareTo(a.plays));
}

/// An artist's last days compared with as many days before them (the desktop app's detail.trend)
const trendDays = 7;

/// Plays of the last [trendDays] days and of as many days before them; [before] is null when the recording began
/// after those days started, so there is nothing to compare with
class RecentTrend {
  final int recent;
  final int? before;

  const RecentTrend(this.recent, this.before);
}

/// The trend of [plays], or null when neither span had any; [began] is the first play recorded at all
RecentTrend? trendOf(List<Play> plays, DateTime began, DateTime now) {
  final end = DateTime(now.year, now.month, now.day + 1);
  final middle = DateTime(end.year, end.month, end.day - trendDays);
  final start = DateTime(end.year, end.month, end.day - 2 * trendDays);
  final recent = plays.where((p) => !p.playedAt.isBefore(middle) && p.playedAt.isBefore(end)).length;
  final before = plays.where((p) => !p.playedAt.isBefore(start) && p.playedAt.isBefore(middle)).length;
  if (recent == 0 && before == 0) return null;
  final first = DateTime(began.year, began.month, began.day);
  return RecentTrend(recent, first.isAfter(start) ? null : before);
}

/// A track of an album's page: from Deezer's track list (with its length) and/or from the plays
class AlbumTrack {
  final String title;
  final int? lengthMs;
  final Ranked? played;

  const AlbumTrack(this.title, this.lengthMs, this.played);
}

/// The album's tracks in album order with their plays; tracks are the same apart from version notes. Played
/// tracks the list does not have (bonus tracks, other editions) come after. Without a list, the played ones.
List<AlbumTrack> albumTracks(List<Play> albumPlays, List<(String, int)>? tracklist) {
  String same(String title) => textKey(plainTitle(title));
  final left = topTracks(albumPlays, limit: 1 << 30);
  final rows = <AlbumTrack>[];
  for (final (title, ms) in tracklist ?? const <(String, int)>[]) {
    final match = left.where((r) => same(r.title) == same(title)).firstOrNull;
    if (match != null) left.remove(match);
    rows.add(AlbumTrack(title, ms, match));
  }
  return rows..addAll(left.map((r) => AlbumTrack(r.title, null, r)));
}

/// Drop version notes such as " - Remastered 2026" or " (Deluxe)" that other catalogs spell differently
String plainTitle(String name) {
  final plain = name.split(' - ').first.replaceAll(RegExp(r'\s*(\(.*?\)|\[.*?\])'), '').trim();
  return plain.isEmpty ? name : plain;
}

/// One bar of the listening chart
class Bucket {
  final DateTime start;
  final int minutes;
  final int plays;

  const Bucket(this.start, this.minutes, this.plays);
}

/// The period split into bars: the days of a week or month, the months of a year, the years of all time (from
/// the first play's year)
/// The previous period's bars, to stand beside the period's own by their place in it (the first day by the first
/// day): the previous week's or month's days, or the previous year's months. Null when the previous period has no
/// plays, as before the first ones were recorded.
List<Bucket>? previousBuckets(List<Play> all, Period period, int offset, DateTime now, {DateRange? picked}) {
  final range = picked != null ? before(picked) : periodRange(period, offset + 1, now);
  final plays = playsIn(all, range);
  return plays.isEmpty ? null : buckets(picked != null ? drawnAs(picked) : period, range, plays);
}

List<Bucket> buckets(Period period, DateRange range, List<Play> plays) {
  final starts = <DateTime>[];
  switch (period) {
    case Period.week:
    case Period.month:
      for (var d = range.start; d.isBefore(range.end); d = DateTime(d.year, d.month, d.day + 1)) {
        starts.add(d);
      }
    case Period.year:
      // A year's months, or those of a range of days picked by hand
      for (
        var m = DateTime(range.start.year, range.start.month);
        m.isBefore(range.end);
        m = DateTime(m.year, m.month + 1)
      ) {
        starts.add(m);
      }
    case Period.all:
      final first = plays.isEmpty ? range.end.year : plays.map((p) => p.playedAt.year).reduce((a, b) => a < b ? a : b);
      for (var y = first; y <= range.end.subtract(const Duration(days: 1)).year; y++) {
        starts.add(DateTime(y));
      }
  }
  return [
    for (var i = 0; i < starts.length; i++)
      () {
        final bucket = DateRange(starts[i], i + 1 < starts.length ? starts[i + 1] : range.end);
        final inside = plays.where((p) => bucket.contains(p.playedAt));
        return Bucket(starts[i], _minutes(inside), inside.length);
      }(),
  ];
}

/// How a tile's trend line is split: by day, month or year
enum TrendUnit { day, month, year }

/// The tiles' values per day, month or year of the period up to now, for their trend lines
class Trend {
  final TrendUnit unit;
  final List<DateTime> starts;
  final List<Summary> values;

  const Trend(this.unit, this.starts, this.values);
}

/// As the desktop app's trend_points: days for a week, a month or under two months, else months, years past three
/// years. All time starts at the first play.
Trend trend(Period period, DateRange range, List<Play> plays, DateTime now) {
  var start = range.start;
  if (period == Period.all && plays.isNotEmpty) {
    final first = plays.map((p) => p.playedAt).reduce((a, b) => a.isBefore(b) ? a : b);
    start = DateTime(first.year, first.month, first.day);
  }
  final last = (now.isBefore(range.end) ? now : range.end).subtract(const Duration(seconds: 1));
  final starts = <DateTime>[];
  TrendUnit unit;
  if (period == Period.week || period == Period.month || last.difference(start).inDays < 62) {
    unit = TrendUnit.day;
    for (var d = start; !d.isAfter(last); d = DateTime(d.year, d.month, d.day + 1)) {
      starts.add(d);
    }
  } else {
    unit = TrendUnit.month;
    for (var m = DateTime(start.year, start.month); !m.isAfter(last); m = DateTime(m.year, m.month + 1)) {
      starts.add(m);
    }
    if (starts.length > 36) {
      unit = TrendUnit.year;
      starts
        ..clear()
        ..addAll([for (var y = start.year; y <= last.year; y++) DateTime(y)]);
    }
  }
  final groups = List.generate(starts.length, (_) => <Play>[]);
  for (final play in plays) {
    if (play.playedAt.isBefore(start) || play.playedAt.isAfter(last)) continue;
    final at = play.playedAt;
    final index = switch (unit) {
      // Rounded, as days across a clock change are 23 or 25 hours long
      TrendUnit.day => (DateTime(at.year, at.month, at.day).difference(start).inHours / 24).round(),
      TrendUnit.month => (at.year - start.year) * 12 + at.month - start.month,
      TrendUnit.year => at.year - start.year,
    };
    if (index >= 0 && index < groups.length) groups[index].add(play);
  }
  return Trend(unit, starts, [for (final group in groups) Summary.of(group)]);
}

/// The latest plays grouped by their local day, newest first
List<MapEntry<DateTime, List<Play>>> byDay(List<Play> plays, {int limit = 50}) {
  final days = <DateTime, List<Play>>{};
  final latest = [...plays]..sort((a, b) => b.playedAt.compareTo(a.playedAt));
  for (final play in latest.take(limit)) {
    days.putIfAbsent(DateTime(play.playedAt.year, play.playedAt.month, play.playedAt.day), () => []).add(play);
  }
  return days.entries.toList();
}

/// How many plays each device recorded, most first; plays without a device name count as "unknown"
List<MapEntry<String, int>> playsPerDevice(List<Play> plays) {
  final counts = <String, int>{};
  for (final play in plays) {
    final name = play.deviceName ?? '';
    counts[name] = (counts[name] ?? 0) + 1;
  }
  return counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

/// A playlist's latest changes: when they were found and how many of each kind (the first check left out)
class LatestChanges {
  final DateTime at;
  final Map<EventKind, int> counts;

  const LatestChanges(this.at, this.counts);
}

LatestChanges? latestChanges(Iterable<PlaylistEvent> events) {
  final changes = events.where((e) => e.kind != EventKind.initial).toList();
  if (changes.isEmpty) return null;
  final at = changes.map((e) => e.checkedAt).reduce((a, b) => a.isAfter(b) ? a : b);
  final counts = <EventKind, int>{};
  for (final event in changes.where((e) => e.checkedAt == at)) {
    counts[event.kind] = (counts[event.kind] ?? 0) + 1;
  }
  return LatestChanges(at, counts);
}

/// A playlist's most recently added tracks still in it, one per album (or per video without albums), newest first,
/// for its card's covers, as the desktop app's history.latest_tracks
List<PlaylistEvent> newestTracks(Iterable<PlaylistEvent> events, {int count = 4}) {
  final newest = [...events]..sort((a, b) => b.checkedAt.compareTo(a.checkedAt));
  // Removed later than (or as) any adding seen after it in this walk
  final removed = <String>{};
  final covers = <String>{};
  final result = <PlaylistEvent>[];
  for (final event in newest) {
    final track = event.uri.isNotEmpty ? event.uri : '${textKey(event.artist)}|${textKey(event.name)}';
    if (event.kind == EventKind.removed) {
      removed.add(track);
      continue;
    }
    if (event.kind != EventKind.added || removed.contains(track)) continue;
    final cover = '${textKey(event.artist)}|${event.album.isNotEmpty ? textKey(event.album) : track}';
    if (!covers.add(cover)) continue;
    result.add(event);
    if (result.length == count) break;
  }
  return result;
}

/// How many days a playlist card's chart of changes covers
const activityDays = 30;

/// One day of a playlist card's chart: the tracks added and removed that day
class DayChanges {
  final DateTime day;
  final int added;
  final int removed;

  const DayChanges(this.day, this.added, this.removed);
}

/// A playlist's tracks added and removed per day over the last 30 days, oldest first, or null when nothing changed
List<DayChanges>? dailyChanges(Iterable<PlaylistEvent> events, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final first = DateTime(today.year, today.month, today.day - (activityDays - 1));
  final added = List.filled(activityDays, 0);
  final removed = List.filled(activityDays, 0);
  var any = false;
  for (final event in events) {
    if (event.kind != EventKind.added && event.kind != EventKind.removed) continue;
    final at = event.checkedAt;
    final index = (DateTime(at.year, at.month, at.day).difference(first).inHours / 24).round();
    if (index < 0 || index >= activityDays) continue;
    (event.kind == EventKind.added ? added : removed)[index]++;
    any = true;
  }
  if (!any) return null;
  return [
    for (var i = 0; i < activityDays; i++)
      DayChanges(DateTime(first.year, first.month, first.day + i), added[i], removed[i]),
  ];
}

/// The summary of the previous period to compare with, as the desktop app's tiles: while the current period
/// still runs, only the same stretch of the previous one. Nothing for all time.
Summary? previousSummary(List<Play> all, Period period, int offset, DateTime now, {DateRange? picked}) {
  if (period == Period.all && picked == null) return null;
  final range = picked ?? periodRange(period, offset, now);
  final previous = picked != null ? before(picked) : periodRange(period, offset + 1, now);
  var end = previous.end;
  if (offset == 0) {
    final stretch = previous.start.add(now.difference(range.start));
    if (stretch.isBefore(end)) end = stretch;
  }
  return Summary.of(playsIn(all, DateRange(previous.start, end)));
}

/// The change from before to now in whole percent, or null with nothing before to compare with
int? percentChange(int now, int before) => before == 0 ? null : ((now - before) * 100 / before).round();

/// Plays per local hour of the day, 0-23
List<int> playsPerHour(List<Play> plays) {
  final hours = List.filled(24, 0);
  for (final play in plays) {
    hours[play.playedAt.hour]++;
  }
  return hours;
}

/// The most days in a row among [days] (their times of day do not count)
int longestRun(Iterable<DateTime> days) {
  final sorted = {for (final day in days) DateTime(day.year, day.month, day.day)}.toList()..sort();
  var longest = 0, run = 0;
  DateTime? last;
  for (final day in sorted) {
    run = last != null && DateTime(last.year, last.month, last.day + 1) == day ? run + 1 : 1;
    last = day;
    if (run > longest) longest = run;
  }
  return longest;
}

/// The local day with the most of [plays] (the latest of equal ones) and its plays, null without plays
(DateTime, int)? bestDay(List<Play> plays) {
  final counts = <DateTime, int>{};
  for (final play in plays) {
    final day = DateTime(play.playedAt.year, play.playedAt.month, play.playedAt.day);
    counts[day] = (counts[day] ?? 0) + 1;
  }
  (DateTime, int)? best;
  for (final MapEntry(key: day, value: count) in counts.entries) {
    if (best == null || count > best.$2 || (count == best.$2 && day.isAfter(best.$1))) best = (day, count);
  }
  return best;
}

/// Plays per day of the week, Monday first
List<int> playsPerWeekday(List<Play> plays) {
  final days = List.filled(7, 0);
  for (final play in plays) {
    days[play.playedAt.weekday - 1]++;
  }
  return days;
}

/// The parts of the day, six hours each from midnight, as the desktop app's day_part
const dayParts = ['night', 'morning', 'afternoon', 'evening'];

/// The part of the day with the most of [hours]' plays, or two parts side by side when they are close
/// ("afternoon_evening"), or null when nothing has a clear lead, so an even spread is not called "mostly". It never
/// leaves out the part of the most played hour, which the curve shows. As the desktop app's day_part.
String? dayPart(List<int> hours) {
  final parts = [
    for (var start = 0; start < 24; start += 6) hours.sublist(start, start + 6).fold<int>(0, (a, b) => a + b),
  ];
  final total = parts.fold<int>(0, (a, b) => a + b);
  if (total == 0) return null;
  var best = 0;
  for (var part = 1; part < 4; part++) {
    if (parts[part] > parts[best]) best = part;
  }
  var peakHour = 0;
  for (var hour = 1; hour < 24; hour++) {
    if (hours[hour] > hours[peakHour]) peakHour = hour;
  }
  final peak = peakHour ~/ 6;
  final before = (best + 3) % 4, after = (best + 1) % 4;
  final neighbour = parts[after] > parts[before] ? after : before;
  if (peak != best && peak != neighbour) return null;
  final both = (parts[best] + parts[neighbour]) / total;
  if ((parts[neighbour] >= parts[best] * 0.6 && both >= 0.6) || peak == neighbour) {
    // In the day's order, the evening before the night
    final (first, second) = neighbour == after ? (best, neighbour) : (neighbour, best);
    return both >= 0.6 ? '${dayParts[first]}_${dayParts[second]}' : null;
  }
  return parts[best] / total >= 0.4 ? dayParts[best] : null;
}

/// A track or artist heard for the first time ever in a period, or one not played lately
class Discovered {
  final Ranked row;

  /// Its very first play (a discovery) or its last one (forgotten)
  final DateTime at;

  /// An artist's different tracks in the period
  final int tracks;

  const Discovered(this.row, this.at, {this.tracks = 0});
}

DateTime _latest(Iterable<Play> plays) => plays.map((p) => p.playedAt).reduce((a, b) => a.isAfter(b) ? a : b);

/// Tracks or artists whose very first recorded play falls in the period, most played in it first, as the desktop
/// app's new_tracks / new_artists
List<Discovered> _firstHeard(
  List<Play> all,
  DateRange range,
  String what,
  List<String> Function(Play) keysOf,
  Ranked Function(String key, List<Play> plays) row,
) {
  final firsts = _firsts(all, what, keysOf);
  final heard = <String, List<Play>>{};
  for (final play in playsIn(all, range)) {
    for (final key in keysOf(play)) {
      if (range.contains(firsts[key]!)) heard.putIfAbsent(key, () => []).add(play);
    }
  }
  final found = <Discovered>[];
  final ms = <String, int>{};
  heard.forEach((key, inside) {
    ms[key] = _ms(inside);
    found.add(Discovered(row(key, inside), firsts[key]!, tracks: inside.map((p) => p.trackKey).toSet().length));
  });
  return found..sort((a, b) {
    if (a.row.plays != b.row.plays) return b.row.plays.compareTo(a.row.plays);
    final time = ms[b.row.key]!.compareTo(ms[a.row.key]!);
    return time != 0 ? time : b.at.compareTo(a.at);
  });
}

List<Discovered> newTracks(List<Play> all, DateRange range) => _firstHeard(
  all,
  range,
  'tracks',
  (play) => [play.trackKey],
  (key, plays) => Ranked(
    key,
    plays.first.name,
    plays.first.artist,
    plays.length,
    _minutes(plays),
    artist: plays.first.artist,
    album: plays.first.album,
  ),
);

/// A collaboration counts for the artists it credits, not as an artist of its own
List<Discovered> newArtists(List<Play> all, DateRange range) =>
    _firstHeard(all, range, 'artists', artistKeysOf, (key, plays) {
      final name = credited(
        plays.first.artist,
        soloArtistKeys,
      ).firstWhere((n) => textKey(n) == key, orElse: () => plays.first.artist);
      return Ranked(key, name, '', plays.length, _minutes(plays), artist: name);
    });

/// Tracks played at least [minPlays] times but not once in the last [days] days, most played first
List<Discovered> forgotten(List<Play> all, DateTime now, {int days = 30, int minPlays = 3, int limit = 10}) {
  final since = now.subtract(Duration(days: days));
  final found = <Discovered>[];
  for (final MapEntry(:key, value: plays) in _ordered(all, trackKeyOf)) {
    if (plays.length < minPlays) break;
    final last = _latest(plays);
    if (!last.isBefore(since)) continue;
    found.add(
      Discovered(
        Ranked(
          key,
          plays.first.name,
          plays.first.artist,
          plays.length,
          _minutes(plays),
          artist: plays.first.artist,
          album: plays.first.album,
        ),
        last,
      ),
    );
  }
  return found.take(limit).toList();
}

/// How varied a period's listening was, as the desktop app's listening.diversity: its plays, different tracks and
/// artists, the plays of its five most played artists and the plays of tracks heard for the first time in it
class Diversity {
  final int plays;
  final int tracks;
  final int artists;
  final int top5;
  final int fresh;

  const Diversity(this.plays, this.tracks, this.artists, this.top5, this.fresh);

  factory Diversity.of(List<Play> all, DateRange range) {
    final plays = playsIn(all, range);
    final top5 = _orderedBy(plays, artistKeysOf).take(5).fold<int>(0, (sum, e) => sum + e.value.length);
    final firsts = _firsts(all, 'tracks', (play) => [play.trackKey]);
    final fresh = plays.where((p) => range.contains(firsts[p.trackKey]!)).length;
    final summary = Summary.of(plays);
    return Diversity(plays.length, summary.tracks, summary.artists, top5, fresh);
  }
}

/// part of whole in whole percent, 0 of nothing
int share(int part, int whole) => whole == 0 ? 0 : (100 * part / whole).round();

/// Counts worth marking: of all plays, of one artist's plays and of one track's plays (listening.py)
const totalSteps = [100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000];
const artistSteps = [10, 25, 50, 100, 250, 500, 1000];
const trackSteps = [10, 25, 50, 100, 250];

enum MilestoneKind { total, artist, track, met, start }

class Milestone {
  final MilestoneKind kind;
  final DateTime at;
  final int count;
  final String name;
  final String artist;
  final String key;

  const Milestone(this.kind, this.at, this.count, {this.name = '', this.artist = '', this.key = ''});
}

/// Every milestone so far, newest first, as the desktop app's listening.milestones: the 100th play, an artist's
/// 25th play, a track's 10th play, the day an artist who now has 10 plays was first heard, the start of recording
List<Milestone> milestones(List<Play> all) => _remember(all, 'milestones', () => _milestones(all));

List<Milestone> _milestones(List<Play> all) {
  final plays = [...all]..sort((a, b) => a.playedAt.compareTo(b.playedAt));
  final found = <Milestone>[];
  if (plays.isNotEmpty) found.add(Milestone(MilestoneKind.start, plays.first.playedAt, 0));
  final artistPlays = <String, int>{};
  final trackPlays = <String, int>{};
  final firstHeard = <String, Play>{};
  for (final (index, play) in plays.indexed) {
    if (totalSteps.contains(index + 1)) found.add(Milestone(MilestoneKind.total, play.playedAt, index + 1));
    final artist = artistPlays[play.artistKey] = (artistPlays[play.artistKey] ?? 0) + 1;
    if (artist == 1) firstHeard[play.artistKey] = play;
    if (artistSteps.contains(artist)) {
      found.add(Milestone(MilestoneKind.artist, play.playedAt, artist, name: play.artist, key: play.artistKey));
    }
    final track = trackPlays[play.trackKey] = (trackPlays[play.trackKey] ?? 0) + 1;
    if (trackSteps.contains(track)) {
      found.add(
        Milestone(MilestoneKind.track, play.playedAt, track, name: play.name, artist: play.artist, key: play.trackKey),
      );
    }
  }
  firstHeard.forEach((key, play) {
    final count = artistPlays[key]!;
    if (count >= artistSteps.first) {
      found.add(Milestone(MilestoneKind.met, play.playedAt, count, name: play.artist, key: key));
    }
  });
  return found..sort((a, b) => b.at.compareTo(a.at));
}

/// The next count of all plays worth marking and how many plays are left to it
(int, int)? nextTotalStep(int plays) {
  for (final step in totalSteps) {
    if (step > plays) return (step, step - plays);
  }
  return null;
}

/// The same moment a year earlier (29 February becomes the 28th)
DateTime yearBack(DateTime moment) {
  final back = DateTime(moment.year - 1, moment.month, moment.day, moment.hour, moment.minute);
  return back.month == moment.month ? back : DateTime(moment.year - 1, moment.month, 28, moment.hour, moment.minute);
}

/// The month of [now] a year earlier, which the "this time last year" card looks back at
DateRange yearAgoMonth(DateTime now) =>
    DateRange(DateTime(now.year - 1, now.month), DateTime(now.year - 1, now.month + 1));

/// The days in a row at which a streak earns its next title, in the manner of its genre (Level 1 at 3 days)
const streakLevels = [3, 7, 14, 21, 30, 50, 100, 365];

/// Where a run of [days] stands on the ladder of levels, counted in stops: 0 at the first stop (and before it),
/// 2.5 halfway from the third to the fourth, the last stop's index at the highest
double streakPlace(int days) {
  final level = streakLevel(days);
  if (level == 0) return 0;
  if (level == streakLevels.length) return streakLevels.length - 1.0;
  final from = streakLevels[level - 1];
  return level - 1 + (days - from) / (streakLevels[level] - from);
}

/// The level a run of [days] has reached, 0 before the first
int streakLevel(int days) => streakLevels.where((step) => days >= step).length;

/// The days at which the next level comes, or null at the highest
int? streakNextLevel(int days) {
  for (final step in streakLevels) {
    if (step > days) return step;
  }
  return null;
}

/// Days in a row with at least one play, as the desktop app's listening.streak
class Streak {
  /// Up to today, or up to yesterday while today has no play yet (the streak is not lost until the day ends)
  final int current;

  /// Today already has a play
  final bool today;

  /// The longest run of all, the current one included
  final int longest;

  /// The longest run that ended before the current one began
  final int before;

  /// The current run's first day
  final DateTime? start;

  /// The last 14 days, oldest first: whether each had a play
  final List<bool> recent;

  const Streak(this.current, this.today, this.longest, this.before, this.start, this.recent);

  /// Today the current run first went past every earlier one (only once there was an earlier one worth beating)
  bool get record => today && before >= 3 && current == before + 1;

  /// Today the run earned its next title
  bool get levelUp => today && streakLevels.contains(current);

  /// Whether the card marks today: a new title or a new record
  bool get special => record || levelUp;
}

DateTime _day(DateTime moment) => DateTime(moment.year, moment.month, moment.day);

/// The run of [days] going on now: up to today, or up to yesterday while today is not among them yet
({int current, bool today, DateTime? start}) currentRun(Set<DateTime> days, DateTime now) {
  final today = _day(now);
  final played = days.contains(today);
  var day = played ? today : DateTime(today.year, today.month, today.day - 1);
  var current = 0;
  while (days.contains(day)) {
    current++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return (current: current, today: played, start: current == 0 ? null : DateTime(day.year, day.month, day.day + 1));
}

Streak streakOf(List<Play> all, DateTime now) {
  // By the day's number first: making a date of every play is slow on a long history
  final days = _remember(all, 'days', () {
    final numbers = {
      for (final play in all) play.playedAt.year * 10000 + play.playedAt.month * 100 + play.playedAt.day,
    };
    return {for (final n in numbers) DateTime(n ~/ 10000, n ~/ 100 % 100, n % 100)};
  });
  final today = _day(now);
  final (:current, today: played, :start) = currentRun(days, now);
  // Every run of days in order, to find the longest and the longest before the current one
  var longest = 0, before = 0, run = 0;
  DateTime? last;
  for (final day in days.toList()..sort()) {
    run = last != null && DateTime(last.year, last.month, last.day + 1) == day ? run + 1 : 1;
    last = day;
    if (run > longest) longest = run;
    if (start == null || day.isBefore(start)) {
      if (run > before) before = run;
    }
  }
  return Streak(current, played, longest, before, start, [
    for (var back = 13; back >= 0; back--) days.contains(DateTime(today.year, today.month, today.day - back)),
  ]);
}
