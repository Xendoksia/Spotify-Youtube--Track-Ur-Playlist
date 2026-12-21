/// The memory card at the top of the statistics and the day page it opens, as the desktop app's api/memories.py:
/// on a day a month, three, six or twelve months after another one with plays, that day comes back, and on the
/// day as long after the first play of an artist played since, that artist does. Both apps are checked against
/// the cases in tests/memories.json.
library;

import 'models.dart';
import 'stats.dart';

/// How many months back a day or a meeting comes back, nearest first
const memoryMonths = [1, 3, 6, 12];

/// An artist comes back only once played this often
const memoryArtistPlays = 5;
const dayArtists = 5;

/// The songs of a day listed before "more"
const dayOrderShown = 10;

/// The same day of the month that many months earlier, null when that month has no such day (31 March)
DateTime? monthsBack(DateTime day, int months) {
  final back = DateTime(day.year, day.month - months, day.day);
  return back.day == day.day ? back : null;
}

DateTime _date(DateTime moment) => DateTime(moment.year, moment.month, moment.day);

String clockText(DateTime moment) =>
    '${moment.hour.toString().padLeft(2, '0')}:${moment.minute.toString().padLeft(2, '0')}';

int _ms(List<Play> plays) => plays.fold<int>(0, (sum, play) => sum + play.msPlayed);

/// Most played first, then the one listened to longer, then the one played last, as the top lists order them
int _order(List<Play> a, List<Play> b) {
  if (a.length != b.length) return b.length.compareTo(a.length);
  final time = _ms(b).compareTo(_ms(a));
  return time != 0 ? time : b.last.playedAt.compareTo(a.last.playedAt);
}

/// The plays (oldest first) grouped by track, most played first
List<MapEntry<String, List<Play>>> orderedTracks(List<Play> plays) {
  final groups = <String, List<Play>>{};
  for (final play in plays) {
    groups.putIfAbsent(play.trackKey, () => []).add(play);
  }
  return groups.entries.toList()..sort((a, b) => _order(a.value, b.value));
}

/// The plays (oldest first) grouped by credited artist, most played first: (key, name, plays)
List<(String, String, List<Play>)> orderedArtists(List<Play> plays) {
  final groups = <String, (String, List<Play>)>{};
  for (final play in plays) {
    for (final name in credited(play.artist, soloArtistKeys)) {
      groups.putIfAbsent(textKey(name), () => (name, [])).$2.add(play);
    }
  }
  final sorted = groups.entries.toList()..sort((a, b) => _order(a.value.$2, b.value.$2));
  return [for (final entry in sorted) (entry.key, entry.value.$1, entry.value.$2)];
}

/// The words the memories are told in, from the app's texts, so a test can tell them in English
class MemoryTexts {
  final String Function(String key, [Map<String, Object> args]) t;
  final String Function(int value) number;

  /// January, as the desktop app's month_name
  final String Function(int month) monthName;

  const MemoryTexts({required this.t, required this.number, required this.monthName});

  String duration(int minutes) => minutes < 60
      ? t('minutes', {'minutes': minutes})
      : t('hours', {'hours': number(minutes ~/ 60), 'minutes': minutes % 60});

  String weekday(DateTime day) => t('memory.weekdays').split(',')[day.weekday - 1];

  /// "21 Kasım, Cumartesi", with the year when it is another one
  String dayText(DateTime day, DateTime today) =>
      '${day.day} ${monthName(day.month)}${day.year != today.year ? ' ${day.year}' : ''}, ${weekday(day)}';

  String fullDate(DateTime day) => '${day.day} ${monthName(day.month)} ${day.year}';
}

/// A day or an artist come back today
class Memory {
  /// "day" or "artist"
  final String kind;
  final int months;
  final String label;
  final String strip;
  final String date;
  final String title;
  final String text;
  final String action;

  /// The day come back, for its page
  final DateTime? day;

  /// The artist met, for its page and photo
  final String? artist;

  /// The covers of the day's three most played songs
  final List<Play> covers;

  const Memory({
    required this.kind,
    required this.months,
    required this.label,
    required this.strip,
    required this.date,
    required this.title,
    required this.text,
    required this.action,
    this.day,
    this.artist,
    this.covers = const [],
  });
}

Memory _dayMemory(DateTime day, int months, List<Play> plays, DateTime first, DateTime today, MemoryTexts texts) {
  final t = texts.t;
  final tracks = orderedTracks(plays);
  final begin = plays.first, end = plays.last;
  final words = [
    if (day == first) t('memory.day.first'),
    if (plays.length == 1)
      t('memory.day.one', {'first': begin.name, 'start': clockText(begin.playedAt)})
    else
      t('memory.day.text', {
        'first': begin.name,
        'start': clockText(begin.playedAt),
        'last': end.name,
        'end': clockText(end.playedAt),
      }),
    if (tracks.first.value.length > 1)
      t('memory.day.top', {'name': tracks.first.value.first.name, 'count': texts.number(tracks.first.value.length)}),
  ];
  return Memory(
    kind: 'day',
    months: months,
    label: t('memory.day.$months'),
    strip: t('memory.day.$months'),
    date: texts.dayText(day, today),
    title: t(plays.length == 1 ? 'memory.day.title_one' : 'memory.day.title', {
      'count': texts.number(plays.length),
      'time': texts.duration(_ms(plays) ~/ 60000),
    }),
    text: words.join(' '),
    action: t('memory.open_day'),
    day: day,
    covers: [for (final entry in tracks.take(3)) entry.value.first],
  );
}

Memory _artistMemory(int months, String name, List<Play> plays, MemoryTexts texts) {
  final t = texts.t;
  final title = t('memory.met.title.$months', {'name': name});
  return Memory(
    kind: 'artist',
    months: months,
    label: t('memory.met.$months'),
    strip: title,
    date: texts.fullDate(plays.first.playedAt),
    title: title,
    text: t('memory.met.text', {
      'song': plays.first.name,
      'count': texts.number(plays.length),
      'top': orderedTracks(plays).first.value.first.name,
    }),
    action: t('memory.open_artist'),
    artist: name,
  );
}

/// Today's memories: the days come back, nearest first, then the artists met
List<Memory> memoriesOf(List<Play> all, DateTime now, MemoryTexts texts) {
  if (all.isEmpty) return const [];
  final today = _date(now);
  final plays = [...all]..sort((a, b) => a.playedAt.compareTo(b.playedAt));
  final first = _date(plays.first.playedAt);
  final byDay = <DateTime, List<Play>>{};
  for (final play in plays) {
    byDay.putIfAbsent(_date(play.playedAt), () => []).add(play);
  }
  final found = <Memory>[];
  for (final months in memoryMonths) {
    final day = monthsBack(today, months);
    if (day != null && byDay.containsKey(day)) found.add(_dayMemory(day, months, byDay[day]!, first, today, texts));
  }
  final artists = orderedArtists(plays);
  for (final months in memoryMonths) {
    final day = monthsBack(today, months);
    if (day == null) continue;
    for (final (_, name, group) in artists) {
      if (group.length >= memoryArtistPlays && _date(group.first.playedAt) == day) {
        found.add(_artistMemory(months, name, group, texts));
        break;
      }
    }
  }
  return found;
}

/// A song in the order the day played them: when, and on the first of several plays how many there were
class DayPlay {
  final Play play;
  final String time;
  final String? times;

  const DayPlay(this.play, this.time, this.times);
}

/// One day's page: its four numbers, its hours, its artists and its songs in the order they played
class DayPage {
  final String title;
  final String subtitle;
  final List<(String, String)> figures;
  final List<int> hours;
  final String hoursText;
  final List<Ranked> artists;
  final List<DayPlay> order;

  const DayPage(this.title, this.subtitle, this.figures, this.hours, this.hoursText, this.artists, this.order);

  factory DayPage.of(List<Play> all, DateTime day, int months, MemoryTexts texts) {
    final t = texts.t;
    final plays = all.where((play) => _date(play.playedAt) == _date(day)).toList()
      ..sort((a, b) => a.playedAt.compareTo(b.playedAt));
    final tracks = orderedTracks(plays);
    final artists = orderedArtists(plays);
    final times = {for (final entry in tracks) entry.key: entry.value.length};
    final hours = List.filled(24, 0);
    for (final play in plays) {
      hours[play.playedAt.hour]++;
    }
    var peak = 0;
    for (var hour = 1; hour < 24; hour++) {
      if (hours[hour] > hours[peak]) peak = hour;
    }
    final ago = memoryMonths.contains(months) ? t('memory.ago.$months') : '';
    final seen = <String>{};
    return DayPage(
      texts.fullDate(day),
      ago.isEmpty ? texts.weekday(day) : '${texts.weekday(day)} · $ago',
      [
        (t('day.figure.plays'), texts.number(plays.length)),
        (t('day.figure.time'), texts.duration(_ms(plays) ~/ 60000)),
        (t('day.figure.tracks'), texts.number(tracks.length)),
        (t('day.figure.artists'), texts.number(artists.length)),
      ],
      hours,
      plays.isEmpty
          ? ''
          : t('day.hours.text', {
              'start': clockText(plays.first.playedAt),
              'end': clockText(plays.last.playedAt),
              'hour': '${peak.toString().padLeft(2, '0')}:00',
              'count': texts.number(hours[peak]),
            }),
      [
        for (final (key, name, group) in artists.take(dayArtists))
          Ranked(key, name, '', group.length, _ms(group) ~/ 60000, artist: name),
      ],
      [
        for (final play in plays)
          () {
            final count = times[play.trackKey]!;
            final first = seen.add(play.trackKey);
            return DayPlay(
              play,
              clockText(play.playedAt),
              count > 1 && first ? t('day.times', {'count': texts.number(count)}) : null,
            );
          }(),
      ],
    );
  }
}
