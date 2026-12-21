/// The songs and artists come back to, as the desktop app's music/comebacks.py and api/sections.py comeback_part:
/// played at least three times, then not once for thirty days, then again at least twice, as a single play after a
/// break may be chance. Each is told by its longest such break, the longest breaks first. Both apps are checked
/// against the cases in tests/comebacks.json.
library;

import 'models.dart';
import 'stats.dart';

const comebackMinBefore = 3;
const comebackGap = Duration(days: 30);
const comebackMinAfter = 2;

/// The comebacks shown before "show all", the faint dots of the plays before the break, and at most this many full
/// dots after it
const comebacksShown = 5;
const comebackBeforeDots = 5;
int comebackAfterDots(bool artists) => artists ? 6 : 9;

class Comeback {
  final String key;
  final String name;

  /// The artist and album of its first play, for its picture
  final String artist;
  final String album;
  final int before;
  final int after;
  final DateTime left;
  final DateTime back;

  const Comeback(this.key, this.name, this.artist, this.album, this.before, this.after, this.left, this.back);

  Duration get gap => back.difference(left);

  int get days => gap.inDays;

  /// Whole calendar months from the last play before the break to the first one after
  int get months {
    final months = (back.year - left.year) * 12 + back.month - left.month;
    return back.day < left.day ? months - 1 : months;
  }
}

/// The longest break that counts in one song's or artist's plays (oldest first): (index of the first play after it)
int? _longestBreak(List<DateTime> times) {
  int? best;
  Duration? longest;
  for (var index = comebackMinBefore; index <= times.length - comebackMinAfter; index++) {
    final gap = times[index].difference(times[index - 1]);
    if (gap >= comebackGap && (longest == null || gap > longest)) {
      best = index;
      longest = gap;
    }
  }
  return best;
}

/// What was found in a list of plays, kept with it until a load gives a new one
final _kept = Expando<Map<bool, List<Comeback>>>();

/// The songs (or artists, a collaboration for the artists it credits) come back to, the longest break first
List<Comeback> comebacks(List<Play> all, {required bool artists}) =>
    (_kept[all] ??= {})[artists] ??= _comebacks(all, artists: artists);

List<Comeback> _comebacks(List<Play> all, {required bool artists}) {
  final plays = [...all]..sort((a, b) => a.playedAt.compareTo(b.playedAt));
  final found = <String, (String, String, String, List<DateTime>)>{};
  for (final play in plays) {
    if (artists) {
      for (final part in credited(play.artist, soloArtistKeys)) {
        found.putIfAbsent(textKey(part), () => (part, part, '', [])).$4.add(play.playedAt);
      }
    } else {
      found.putIfAbsent(play.trackKey, () => (play.name, play.artist, play.album, [])).$4.add(play.playedAt);
    }
  }
  final result = <Comeback>[];
  found.forEach((key, entry) {
    final (name, artist, album, times) = entry;
    final index = _longestBreak(times);
    if (index != null) {
      result.add(Comeback(key, name, artist, album, index, times.length - index, times[index - 1], times[index]));
    }
  });
  return result
    ..sort((a, b) {
      final gap = b.gap.compareTo(a.gap);
      if (gap != 0) return gap;
      final back = b.back.compareTo(a.back);
      return back != 0 ? back : a.key.compareTo(b.key);
    });
}

/// The words a comeback is told in, from the app's texts, so a test can tell them in English
class ComebackTexts {
  final String Function(String key, [Map<String, Object> args]) t;
  final String Function(int value) number;

  const ComebackTexts({required this.t, required this.number});

  /// How many came back this year (else in all), and the longest break's name
  String story(List<Comeback> found, DateTime now, {required bool artists}) {
    if (found.isEmpty) return '';
    final thisYear = found.where((item) => item.back.year == now.year).length;
    return t('stats.comeback.story.${artists ? 'artists' : 'songs'}.${thisYear > 0 ? 'year' : 'all'}', {
      'count': number(thisYear > 0 ? thisYear : found.length),
      'name': found.first.name,
    });
  }

  /// The break as days under two months, else as years and months
  String gap(Comeback item) {
    if (item.days < 60) return t('stats.comeback.gap.days', {'days': number(item.days)});
    final years = item.months ~/ 12, months = item.months % 12;
    if (years > 0 && months > 0) return t('stats.comeback.gap.both', {'years': number(years), 'months': number(months)});
    return years > 0
        ? t('stats.comeback.gap.years', {'years': number(years)})
        : t('stats.comeback.gap.months', {'months': number(months)});
  }

  /// When the comeback began: its day this year ("3 Kasım'da döndün"), else its year
  String back(Comeback item, DateTime now) => item.back.year != now.year
      ? t('stats.comeback.back.year', {'year': item.back.year})
      : t('stats.comeback.back.day', {
          'day': item.back.day,
          'month': t('stats.comeback.months').split(',')[item.back.month - 1],
        });

  String subtitle(Comeback item, DateTime now, {required bool artists}) =>
      artists ? back(item, now) : '${item.artist}  ·  ${back(item, now)}';

  String after(Comeback item) => t('stats.comeback.after', {'count': number(item.after)});
}
