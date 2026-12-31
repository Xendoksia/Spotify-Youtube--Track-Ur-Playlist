import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/artwork.dart';
import '../../data/effects.dart';
import '../../data/genres.dart';
import '../../data/memories.dart';
import '../../data/messages.dart';
import '../../data/models.dart';
import '../../data/plan.dart';
import '../../data/mood.dart';
import '../../data/preview.dart';
import '../../data/moments.dart';
import '../../data/photo_credits.dart';
import '../../data/stats.dart';
import '../../data/years.dart';
import '../../l10n/strings.dart';
import '../../state/app_controller.dart';
import '../../state/data_store.dart';
import '../../theme/palette.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/format.dart';
import 'day_screen.dart';
import 'detail_screen.dart';
import 'genre_cards.dart' show capitalized;
import 'memory_card.dart' show memoryTexts;
import 'wrapped_analog.dart';
import 'wrapped_autumn.dart';
import 'wrapped_ends.dart';
import 'wrapped_newyear.dart';
import 'wrapped_spring.dart';
import 'wrapped_summer.dart';
import 'wrapped_scene.dart';
import 'wrapped_sky.dart';
import 'wrapped_stage.dart';
import 'wrapped_visuals.dart';
import '../../widgets/moments_card.dart' show momentTexts;
import 'share_screen.dart' show shareLastWeek, weekCardPeriod;

/// The summary of the month before is there only on the first day of a month from this hour to midnight, as in
/// the desktop app: the notification opens it, never the app by itself, and the next day it is gone
const wrappedFromHour = 10;

bool wrappedShowing(DateTime now) => now.day == 1 && now.hour >= wrappedFromHour;

/// A month in review, slide by slide, as the desktop app's monthly summary: time listened, the song and artist of
/// the month, the top five of each, discoveries, the busiest day and hour, genres and a closing summary
/// The month from which a year recording began in counts as its first year, as the desktop app's FIRST_YEAR_FROM
const firstYearFrom = 7;

/// One month of the year recording began, with its time and its number one song (WrappedData.months)
class FirstYearMonth {
  final DateTime month;
  final int minutes;
  final String song;
  final String artist;

  const FirstYearMonth(this.month, this.minutes, this.song, this.artist);
}

class WrappedData {
  static const top = 5;

  final DateRange range;
  final Summary summary;
  final List<Ranked> tracks;
  final List<Ranked> artists;
  final List<Discovered> discoveredTracks;
  final List<Discovered> discoveredArtists;

  /// Everything counts as new in the month recording began
  final bool firstMonth;
  final (DateTime, int)? busiest;
  final int daysListened;
  final List<int> hours;

  /// The five biggest genres with their share of the plays in percent (the classic slide shows three)
  final List<(String, int)> genres;

  /// The month (or year) before, to say how this one compares; null when nothing was recorded then
  final Summary? previous;

  /// Plays per day of the month (per month of a year) for the calendar of dots
  final List<int> calendar;

  /// The most played artists of each of the biggest genres, for their photos
  final Map<String, List<Ranked>> genreArtists;

  /// The top artist's and the runner-up's plays up to the end of each day of the month (each month of a year),
  /// for their race; empty without a runner-up
  final List<int> raceTop;
  final List<int> raceRunner;

  /// When the period's songs came out, for the music ID card
  final MusicAge age;

  /// A year's summary of the year recording began, in its second half (from firstYearFrom): told as the year the log
  /// began, with the day of the first play and the months side by side, as the desktop app's first_year
  final bool firstYear;
  final DateTime? met;
  final List<FirstYearMonth> months;

  WrappedData._(this.range, this.summary, this.tracks, this.artists, this.discoveredTracks, this.discoveredArtists,
      this.firstMonth, this.busiest, this.daysListened, this.hours, this.genres, this.previous,
      this.calendar, this.genreArtists, this.raceTop, this.raceRunner, this.age, this.firstYear, this.met, this.months);

  factory WrappedData.of(List<Play> all, DateRange range, {Map<String, int?> years = const {}}) {
    final plays = playsIn(all, range);
    final artists = topArtists(plays, limit: 1 << 30);
    final genres = <String, int>{};
    final genreArtists = <String, List<Ranked>>{};
    for (final artist in artists) {
      final genre = Genres.instance.mainGenre(artist.key);
      if (genre == null) continue;
      genres[genre] = (genres[genre] ?? 0) + artist.plays;
      final their = genreArtists.putIfAbsent(genre, () => []);
      if (their.length < 4) their.add(artist);
    }
    final days = <DateTime, int>{};
    for (final play in plays) {
      final day = DateTime(play.playedAt.year, play.playedAt.month, play.playedAt.day);
      days[day] = (days[day] ?? 0) + 1;
    }
    final busiest = days.entries.fold<MapEntry<DateTime, int>?>(
        null, (best, day) => best == null || day.value > best.value ? day : best);
    final first = all.isEmpty ? null : all.map((p) => p.playedAt).reduce((a, b) => a.isBefore(b) ? a : b);
    final year = isYear(range);
    final firstYear = year &&
        first != null &&
        !first.isBefore(DateTime(range.start.year, firstYearFrom)) &&
        first.isBefore(range.end);
    final months = <FirstYearMonth>[
      if (firstYear)
        for (var month = DateTime(first.year, first.month); month.isBefore(range.end); month = DateTime(month.year, month.month + 1))
          if (playsIn(all, DateRange(month, DateTime(month.year, month.month + 1))) case final inMonth when inMonth.isNotEmpty)
            if (topTracks(inMonth, limit: 1) case final top)
              FirstYearMonth(month, Summary.of(inMonth).minutes, top.isEmpty ? '' : top.first.title,
                  top.isEmpty ? '' : top.first.artist),
    ];
    final before = playsIn(
        all,
        year
            ? DateRange(DateTime(range.start.year - 1), range.start)
            : DateRange(DateTime(range.start.year, range.start.month - 1), range.start));
    final calendar = year
        ? [for (var m = 1; m <= 12; m++) plays.where((p) => p.playedAt.month == m).length]
        : [
            for (var d = 1; d <= DateTime(range.start.year, range.start.month + 1, 0).day; d++)
              days[DateTime(range.start.year, range.start.month, d)] ?? 0,
          ];
    final buckets = year ? 12 : calendar.length;
    List<int> running(String key) {
      final counts = List.filled(buckets, 0);
      for (final play in plays) {
        if (artistKeysOf(play).contains(key)) counts[(year ? play.playedAt.month : play.playedAt.day) - 1]++;
      }
      var total = 0;
      return [for (final count in counts) total += count];
    }

    return WrappedData._(
      range,
      Summary.of(plays),
      topTracks(plays, limit: top),
      artists.take(top).toList(),
      newTracks(all, range),
      newArtists(all, range),
      first != null && !first.isBefore(range.start),
      busiest == null ? null : (busiest.key, busiest.value),
      days.length,
      playsPerHour(plays),
      (genres.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .take(5)
          .map((e) => (e.key, share(e.value, plays.length)))
          .toList(),
      before.isEmpty ? null : Summary.of(before),
      calendar,
      genreArtists,
      artists.length > 1 ? running(artists[0].key) : const [],
      artists.length > 1 ? running(artists[1].key) : const [],
      MusicAge.of(plays, years),
      firstYear,
      firstYear ? first : null,
      months,
    );
  }
}

/// The summary's looks, one a month in turn and the same as the desktop app's (music/wrapped.py THEMES): every
/// slide but the first and the last takes the month's theme's design
const wrappedThemes = ['classic', 'stage', 'analog', 'sky'];

/// For checking the designs, a build made with --dart-define=WRAPPED_THEME=stage shows that theme every month
const _forcedTheme = String.fromEnvironment('WRAPPED_THEME');

/// The seasons' looks, each in place of the turn of wrappedThemes (as the desktop app's music/wrapped.py SEASONS):
/// the year's summary on New Year's Day always has the New Year's, and the months whose summaries open on the first
/// day of a season have that season's: March's on the first of April spring's, June's on the first of July summer's,
/// September's on the first of October autumn's
const yearTheme = 'newyear';
const seasonThemes = <int, String>{3: 'spring', 6: 'summer', 9: 'autumn'};
const wrappedSeasons = [yearTheme, 'spring', 'summer', 'autumn'];

int _turn(DateRange range) => isYear(range) ? range.start.year : range.start.year * 12 + range.start.month - 1;

/// A month's theme by its place in the calendar, or its season's, and a year's the New Year's
String themeOf(DateRange range) {
  if (wrappedThemes.contains(_forcedTheme) || wrappedSeasons.contains(_forcedTheme)) return _forcedTheme;
  if (isYear(range)) return yearTheme;
  return seasonThemes[range.start.month] ?? wrappedThemes[_turn(range) % wrappedThemes.length];
}

/// The sky theme's two looks, in turn each time the theme comes round (as the desktop app's music/wrapped.py
/// SKY_LOOKS): moonlit clouds that part on the first slide, then a sunrise over the first slide and the milky way
/// behind the rest
const skyLooks = ['moon', 'dawn'];

String skyLookOf(DateRange range) => skyLooks[(_turn(range) ~/ wrappedThemes.length) % skyLooks.length];

String _mainArtist(String artist) => textKey(credited(artist, const {}).first);

/// What the top songs tell, the first rule that holds, as the desktop app's tracks_story: a tie at the top, no
/// rival (the first at least half as much again as the second), first by a whisker (2 plays or fewer), or one
/// artist with three of the five
({String kind, int diff, String artist, int count})? tracksStory(List<Ranked> rows) {
  if (rows.length < 2) return null;
  final (first, second) = (rows[0].plays, rows[1].plays);
  if (first == second) return (kind: 'tie', diff: 0, artist: '', count: 0);
  if (first * 2 >= second * 3) return (kind: 'unrivalled', diff: first - second, artist: '', count: 0);
  if (first - second <= 2) return (kind: 'close', diff: first - second, artist: '', count: 0);
  final owners = <String, int>{};
  for (final row in rows.take(5)) {
    owners.update(_mainArtist(row.artist), (n) => n + 1, ifAbsent: () => 1);
  }
  final owner = owners.entries.reduce((a, b) => b.value > a.value ? b : a);
  if (owner.value < 3) return null;
  final artist = rows.firstWhere((row) => _mainArtist(row.artist) == owner.key).artist;
  return (kind: 'owned', diff: 0, artist: artist, count: owner.value);
}

/// What the top artists tell, as the desktop app's artists_story: a photo finish (the third within a tenth of the
/// first) or ahead by a mile (the first at least half as much again as the second)
({String kind, int diff})? artistsStory(List<Ranked> rows) {
  if (rows.length >= 3 && rows[2].plays * 10 >= rows[0].plays * 9) return (kind: 'photo', diff: rows[0].plays - rows[2].plays);
  if (rows.length >= 2 && rows[0].plays * 2 >= rows[1].plays * 3) return (kind: 'clear', diff: rows[0].plays - rows[1].plays);
  return null;
}

/// The places that share their plays with a neighbour
Set<int> tiesOf(List<Ranked> rows) => {
      for (var i = 0; i < rows.length; i++)
        if ((i > 0 && rows[i - 1].plays == rows[i].plays) || (i + 1 < rows.length && rows[i + 1].plays == rows[i].plays)) i,
    };

/// The word under a top artist, as the desktop app's artist_note: one song nearly all its plays (four in five,
/// from five plays), the most different songs of the five, else its song played most
(String, Map<String, Object>) artistNote(int plays, int songs, Ranked? best, bool widest) {
  if (best != null && plays >= 5 && best.plays * 5 >= plays * 4) return ('one_song', {'song': best.title, 'count': best.plays});
  if (widest) return ('widest', {'count': songs});
  return best == null ? ('', const {}) : ('best', {'song': best.title});
}

/// The longest run of hours without a play, from its first hour to the hour after its last, three at least (as
/// the desktop app's flat_run)
(int, int)? flatRun(List<int> hours) {
  (int, int)? best;
  int? start;
  for (var hour = 0; hour < 25; hour++) {
    final quiet = hour < 24 && hours[hour] == 0;
    if (quiet && start == null) start = hour;
    if (!quiet && start != null) {
      if (hour - start >= 3 && (best == null || hour - start > best.$2 - best.$1)) best = (start, hour);
      start = null;
    }
  }
  return best;
}

/// The part of the day with the most plays: night, morning, afternoon or evening, its first hour and its plays (as
/// the desktop app's day_part)
(String, int, int) busiestDayPart(List<int> hours) {
  const parts = [('night', 0), ('morning', 6), ('afternoon', 12), ('evening', 18)];
  int sum(int from) => hours.sublist(from, from + 6).fold(0, (a, b) => a + b);
  final best = parts.reduce((a, b) => sum(b.$2) > sum(a.$2) ? b : a);
  return (best.$1, best.$2, sum(best.$2));
}

/// The run of six hours with the most plays (not round midnight) and its plays (as the desktop app's busiest_window)
(int, int) busiestWindow(List<int> hours) {
  int sum(int from) => hours.sublist(from, from + 6).fold(0, (a, b) => a + b);
  final start = List.generate(19, (h) => h).reduce((a, b) => sum(b) > sum(a) ? b : a);
  return (start, sum(start));
}

/// How the top artist's lead went, from its and the runner-up's running totals, as the desktop app's
/// music/wrapped.py race: never behind, late (the runner-up was ahead most of the time) or lead (it was ahead most
/// of the time). A tie keeps the one ahead before
enum RaceKind { never, late, lead }

class RaceStory {
  final RaceKind kind;

  /// The day (month) it went ahead for good
  final int passed;

  /// How often the lead changed hands, and the days (months) the runner-up was ahead
  final int changes;
  final int runnerDays;
  final int diff;

  const RaceStory(this.kind, this.passed, this.changes, this.runnerDays, this.diff);
}

RaceStory raceOf(List<int> top, List<int> runner) {
  bool? topAhead;
  final leaders = <bool?>[];
  for (var i = 0; i < top.length; i++) {
    if (top[i] != runner[i]) topAhead = top[i] > runner[i];
    leaders.add(topAhead);
  }
  final runnerDays = leaders.where((l) => l == false).length;
  var changes = 0;
  for (var i = 1; i < leaders.length; i++) {
    if (leaders[i - 1] != null && leaders[i] != null && leaders[i - 1] != leaders[i]) changes++;
  }
  var passed = leaders.length - 1;
  if (leaders[passed] == true) {
    while (passed > 0 && leaders[passed - 1] == true) {
      passed--;
    }
  }
  final kind = runnerDays == 0
      ? RaceKind.never
      : runnerDays * 2 > leaders.length
          ? RaceKind.late
          : RaceKind.lead;
  return RaceStory(kind, passed, changes, runnerDays, top.last - runner.last);
}

/// A whole calendar year rather than a month
bool isYear(DateRange range) =>
    range.start.month == 1 && range.end.month == 1 && range.end.year == range.start.year + 1;

String _monthKey(DateTime month) => '${month.year}-${month.month.toString().padLeft(2, '0')}';

/// "2026" for a year, "2026-10" for a month, as WrappedNotice.kt
String _key(DateRange range) => isYear(range) ? '${range.start.year}' : _monthKey(range.start);

String _shownSetting(DateRange range) => isYear(range) ? 'WRAPPED_YEAR_SHOWN' : 'WRAPPED_SHOWN';

/// The phone's "your month in review is ready" notification (WrappedNotice.kt), sent on the first day of a month
/// while the app is closed, and in January one for the year. It is told here which months have plays; tapping it
/// opens the summary
class WrappedNotice {
  static const _channel = MethodChannel('playlist_tracker/wrapped');

  /// The month or year of a notification tapped while the app was open
  static final tapped = ValueNotifier<DateRange?>(null);

  /// The month ("2026-10") or year ("2026") of a notification
  static DateRange? range(Object? key) {
    final parts = key is String ? key.split('-').map(int.tryParse).toList() : const <int?>[];
    if (parts.isEmpty || parts.length > 2 || parts.contains(null)) return null;
    final start = DateTime(parts[0]!, parts.length == 2 ? parts[1]! : 1);
    return DateRange(start, parts.length == 2 ? DateTime(start.year, start.month + 1) : DateTime(start.year + 1));
  }

  /// Raised when a new release's notification (ReleaseNotice.kt) is tapped while the app is open, for the Feed
  static final feedTapped = ValueNotifier<int>(0);

  /// Raised when a friend's notification (SocialNotice.kt) is tapped while the app is open, for Friends
  static final friendsTapped = ValueNotifier<int>(0);

  /// Raised when the week in review's notification (WeekNotice.kt) is tapped while the app is open, for Discover
  static final discoverTapped = ValueNotifier<int>(0);

  static void listen() => _channel.setMethodCallHandler((call) async {
        if (call.method == 'tapped') tapped.value = range(call.arguments);
        if (call.method == 'feed') feedTapped.value++;
        if (call.method == 'friends') friendsTapped.value++;
        if (call.method == 'discover') discoverTapped.value++;
      });

  /// Whether the app was opened from a friend's notification
  static Future<bool> takeFriends() async {
    try {
      return await _channel.invokeMethod<bool>('takeFriends') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Tell what is new with friends in a notification that opens Friends
  static Future<void> notifyFriend(String title, String text, String channel) async {
    try {
      await _channel.invokeMethod('notifyFriend', {'title': title, 'text': text, 'channel': channel});
    } on MissingPluginException {
      // Not on a phone (tests)
    }
  }

  /// A message from Songlog in a notification of its own channel, which opens the app where it was
  static Future<void> notifyMessage(String title, String text, String channel) async {
    try {
      await _channel.invokeMethod('notifyMessage', {'title': title, 'text': text, 'channel': channel});
    } on MissingPluginException {
      // Not on a phone (tests)
    }
  }

  /// Whether the app was opened from the week in review's notification
  static Future<bool> takeDiscover() async {
    try {
      return await _channel.invokeMethod<bool>('takeDiscover') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Whether the app was opened from a new release's notification
  static Future<bool> takeFeed() async {
    try {
      return await _channel.invokeMethod<bool>('takeFeed') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// The summary of the notification the app was opened from, marked as seen
  static Future<DateRange?> takeTapped() async {
    try {
      final summary = range(await _channel.invokeMethod<String>('takeTapped'));
      if (summary != null) {
        await (await SharedPreferences.getInstance()).setString(_shownSetting(summary), _key(summary));
      }
      return summary;
    } on MissingPluginException {
      return null;
    }
  }

  /// The months with plays since the start of the year before, for the notification to know whether there is a
  /// summary of last month or last year
  static Future<void> remember(List<Play> all, DateTime now) async {
    final since = periodRange(Period.year, 1, now).start;
    final months = {for (final play in all) if (!play.playedAt.isBefore(since)) _monthKey(play.playedAt)};
    await (await SharedPreferences.getInstance()).setString('PLAY_MONTHS', months.join(','));
  }

  /// The summary was seen in the app: its notification goes
  static Future<void> cancel(String key) async {
    try {
      await _channel.invokeMethod('cancel', key);
    } on MissingPluginException {
      // Not on Android
    }
  }

  /// Asked once, on Android 13 and later
  static Future<void> askPermission() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('NOTIFICATIONS_ASKED') ?? false) return;
    await prefs.setBool('NOTIFICATIONS_ASKED', true);
    try {
      await _channel.invokeMethod('askPermission');
    } on MissingPluginException {
      // Not on Android
    }
  }
}

/// How many summaries whose day is over the bell lists, and how far back they are looked for in months, as the
/// desktop app's music/wrapped.py PAST
const pastCount = 3;
const _pastMonths = 36;

/// The last summaries with plays whose day is over, newest first, the year's before the month's of the same day. A
/// summary's day is the one its period ends on
List<DateRange> pastSummaries(Iterable<Play> all, DateTime now, {int count = pastCount}) {
  final months = {for (final play in all) _monthKey(play.playedAt)};
  final today = DateTime(now.year, now.month, now.day);
  final found = <DateRange>[];
  for (var offset = 1; offset <= _pastMonths && found.length < count; offset++) {
    final month = periodRange(Period.month, offset, now);
    if (!month.end.isBefore(today)) continue;
    for (final (range, played) in [
      if (month.end.month == DateTime.january)
        (DateRange(DateTime(month.end.year - 1), DateTime(month.end.year)),
            months.any((key) => key.startsWith('${month.end.year - 1}-'))),
      (month, months.contains(_monthKey(month.start))),
    ]) {
      if (played && found.length < count) found.add(range);
    }
  }
  return found;
}

/// The summaries ready, behind the bell on the listening page for the rest of their day, seen or not: last month's
/// and in January last year's too, so one whose notification was missed or swiped away is still there and one seen
/// can be opened again until midnight. Besides the notification, this is the only way to a summary, to keep it
/// special
class WrappedInbox extends ChangeNotifier {
  static final instance = WrappedInbox._();

  WrappedInbox._();

  var items = const <DateRange>[];

  /// The last summaries whose day is over, under the day's: Premium opens them again (wrappedAgain), without it
  /// they show locked
  var past = const <DateRange>[];

  /// The keys of the items opened already, no longer new
  var _seen = const <String>{};

  bool isSeen(DateRange range) => _seen.contains(_key(range));

  int get unseen => items.where((item) => !isSeen(item)).length;

  Future<void> update(List<Play> all, DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    items = [
      if (wrappedShowing(now))
      for (final range in [
        if (now.month == DateTime.january) periodRange(Period.year, 1, now),
        periodRange(Period.month, 1, now),
      ])
        if (all.any((p) => range.contains(p.playedAt))) range,
    ];
    past = pastSummaries(all, now);
    _seen = {for (final item in items) if (prefs.getString(_shownSetting(item)) == _key(item)) _key(item)};
    notifyListeners();
  }

  /// Opened: no longer new in the box, and its notification off the phone's
  Future<void> seen(DateRange range) async {
    final key = _key(range);
    if (!items.any((item) => _key(item) == key) || _seen.contains(key)) return;
    _seen = {..._seen, key};
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(_shownSetting(range), key);
    await WrappedNotice.cancel(key);
  }
}

/// The bell on the listening page, with the number of summaries not seen yet
class WrappedInboxButton extends StatelessWidget {
  final DataStore store;

  const WrappedInboxButton({super.key, required this.store});

  String _name(BuildContext context, DateRange range) =>
      isYear(range) ? '${range.start.year}' : context.dateFormat('MMMM y').format(range.start);

  void _show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([WrappedInbox.instance, Messages.instance]),
            builder: (sheet, _) {
              final items = WrappedInbox.instance.items;
              final messages = Messages.instance.items;
              final past = WrappedInbox.instance.past;
              final again = AppScope.of(sheet).limits.wrappedAgain;
              final now = DateTime.now();
              final reach = withinReach(store.plays, historyFloor(AppScope.of(sheet).limits.historyDays, now));
              final memories = memoriesOf(reach, now, memoryTexts(context));
              final lastWeek = periodRange(Period.week, 1, now);
              final moments = momentsOf(reach, lastWeek);
              // Scrolls once the summaries and the memories are more than the sheet's height
              return SingleChildScrollView(
                child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(child: Text(context.t('inbox.title'), style: Theme.of(context).textTheme.titleLarge)),
                        // With memories, moments or past summaries below, no new one is said in a small line
                        if (items.isEmpty && (messages.isNotEmpty || memories.isNotEmpty || moments.isNotEmpty || past.isNotEmpty))
                          Text(context.t('inbox.empty'), style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
                      ],
                    ),
                  ),
                  if (items.isEmpty && messages.isEmpty && memories.isEmpty && moments.isEmpty && past.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      child: Text(context.t('inbox.empty'), style: TextStyle(color: Palette.of(context).muted)),
                    ),
                  // Messages from Songlog, sent from the admin panel (data/messages.dart)
                  for (final message in messages)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                      leading: Icon(Icons.mail_outline,
                          color: message.read ? Palette.of(context).muted : Palette.of(context).chart),
                      title: Text(message.title),
                      subtitle: Text(message.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                      onTap: () {
                        Messages.instance.read(message);
                        showMessage(sheet, message);
                      },
                    ),
                  if (messages.isNotEmpty && items.isNotEmpty) const Divider(indent: 24, endIndent: 24),
                  for (final range in items)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                      leading: Icon(Icons.auto_awesome,
                          color: WrappedInbox.instance.isSeen(range) ? Palette.of(context).muted : Palette.of(context).chart),
                      title: Text(context.t('wrapped.inbox.item', {'name': _name(context, range)})),
                      subtitle: Text(context.t(isYear(range) ? 'wrapped.inbox.detail.year' : 'wrapped.inbox.detail')),
                      onTap: () {
                        Navigator.of(sheet).pop();
                        openWrapped(context, store, range);
                      },
                    ),
                  // Today's memories, which stay here while the card is hidden for the day
                  if (memories.isNotEmpty) ...[
                    const Divider(indent: 24, endIndent: 24),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: Text(context.t('memory.inbox'),
                          style: TextStyle(color: Palette.of(context).muted, fontWeight: FontWeight.w600)),
                    ),
                    for (final memory in memories)
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                        leading: Icon(Icons.event, color: Palette.of(context).muted),
                        title: Text(memory.label),
                        subtitle: Text(memory.title),
                        onTap: () {
                          Navigator.of(sheet).pop();
                          if (memory.kind == 'day') {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => DayScreen(store: store, day: memory.day!, months: memory.months),
                            ));
                          } else {
                            openDetail(context, store, DetailTarget.artist(memory.artist!));
                          }
                        },
                      ),
                  ],
                  // Last week's moments, their share card a tap away
                  if (moments.isNotEmpty) ...[
                    const Divider(indent: 24, endIndent: 24),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: Text(context.t('moments.title'),
                          style: TextStyle(color: Palette.of(context).muted, fontWeight: FontWeight.w600)),
                    ),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                      leading: Icon(Icons.star_outline, color: Palette.of(context).muted),
                      title: Text(momentTexts(context, moments).first.title),
                      subtitle: Text(weekCardPeriod(context, lastWeek)),
                      onTap: () {
                        Navigator.of(sheet).pop();
                        shareLastWeek(context, reach, lastWeek);
                      },
                    ),
                  ],
                  if (past.isNotEmpty) ...[
                    const Divider(indent: 24, endIndent: 24),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: Text(context.t('wrapped.inbox.past'),
                          style: TextStyle(color: Palette.of(context).muted, fontWeight: FontWeight.w600)),
                    ),
                    for (final (order, range) in past.indexed)
                      if (order >= again)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                          leading: Icon(Icons.lock_outline, color: Palette.of(context).muted),
                          title: Text(context.t('wrapped.inbox.past_item', {'name': _name(context, range)}),
                              style: TextStyle(color: Palette.of(context).muted)),
                          subtitle: Text(context.t('wrapped.inbox.locked')),
                          onTap: () {
                            Navigator.of(sheet).pop();
                            openPremium('past');
                          },
                        )
                      else
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                          leading: Icon(Icons.history, color: Palette.of(context).muted),
                          title: Text(context.t('wrapped.inbox.past_item', {'name': _name(context, range)})),
                          subtitle: Text(context.t(isYear(range) ? 'wrapped.inbox.detail.year' : 'wrapped.inbox.detail')),
                          onTap: () {
                            Navigator.of(sheet).pop();
                            openWrapped(context, store, range);
                          },
                        ),
                  ],
                  const SizedBox(height: 8),
                ],
                ),
              );
            },
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([WrappedInbox.instance, Messages.instance]),
        builder: (context, _) {
          final count = WrappedInbox.instance.unseen + Messages.instance.unread;
          return IconButton(
            tooltip: context.t('inbox.title'),
            visualDensity: VisualDensity.compact,
            onPressed: () => _show(context),
            icon: Badge.count(
              count: count,
              isLabelVisible: count > 0,
              backgroundColor: Palette.of(context).chart,
              child: Icon(count > 0 ? Icons.notifications : Icons.notifications_none),
            ),
          );
        },
      );
}

/// A message from Songlog whole, opened from the bell
void showMessage(BuildContext context, Message message) => showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(message.title),
        content: SingleChildScrollView(child: Text(message.body, style: const TextStyle(height: 1.45))),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(), child: Text(context.t('messages.close'))),
        ],
      ),
    );

/// Opening a summary waiting in the box makes it no longer new. A month without plays has none (a notification of one is
/// not sent, but one could still be asked for)
void openWrapped(BuildContext context, DataStore store, DateRange month) {
  WrappedInbox.instance.seen(month);
  if (!store.plays.any((p) => month.contains(p.playedAt))) return;
  Navigator.of(context)
      .push(MaterialPageRoute(
          // The slides on their colored stage in white, whatever the app's theme: set above the screen so that every
          // slide's own lookups find it
          builder: (_) => Theme(
              data: stageTheme(buildTheme(Brightness.dark)), child: WrappedScreen(store: store, month: month)),
          fullscreenDialog: true));
}

class WrappedScreen extends StatefulWidget {
  final DataStore store;
  final DateRange month;

  /// A look to draw the summary in instead of its month's, only for the tests that draw every look (wrappedThemes,
  /// wrappedSeasons, 'sky2' the sky's second look)
  @visibleForTesting
  final String? theme;

  const WrappedScreen({super.key, required this.store, required this.month, this.theme});

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends State<WrappedScreen> with SingleTickerProviderStateMixin {
  /// How long a slide shows before the next comes by itself, unless held
  static const _slideTime = Duration(seconds: 15);

  /// The story bars and the buttons above the slides
  static const _headerHeight = 64.0;

  final _pages = PageController();

  /// Kept out of the state so that turning a page, halfway through the swipe, redraws only the bars above
  final _index = ValueNotifier(0);

  /// Fills the bar of the slide showing, then turns to the next
  late final _timer = AnimationController(vsync: this, duration: _slideTime)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _go(_index.value + 1);
    });

  /// Held down (or a page opened from a slide over it): the slide stays
  final _paused = ValueNotifier(false);

  /// Worked out once: going over every play again at each page turn made the swipes stutter
  late final _data = WrappedData.of(widget.store.plays, widget.month, years: widget.store.songYears);

  late final _year = isYear(widget.month);

  /// The month's color, from its song's cover, and the colors of the slides with a picture of their own
  double _baseHue = defaultHue;
  final _hues = <int, double>{};
  var _count = 0;

  /// The song's slide plays its 30 second preview, and the artist's slide the artist's song played most in the
  /// period, unless the sound is turned off
  var _sound = true;

  /// The new song played most that no slide before played, told of on the discoveries slide and played there
  Ranked? _bestNew;

  /// The song of each slide with one, by the slide's place, in the order build lays them out: the song of the
  /// period, the artist's song played most, the highest of the top songs, the second artist's song played most, the
  /// new song played most, the oldest song (the music ID card's) and a song of the biggest genre's artists, each one
  /// the slides before did not play
  late final _songs = () {
    final data = _data;
    final played = <(String, String)>{};
    (String, String)? first(Iterable<Ranked> tracks) {
      for (final track in tracks) {
        if (played.add((track.artist, track.title))) return (track.artist, track.title);
      }
      return null;
    }

    final plays = playsIn(widget.store.plays, widget.month);
    (String, String)? by(Ranked artist) =>
        first(topTracks(plays.where((p) => artistKeysOf(p).contains(artist.key)).toList(), limit: 10));
    final songs = <int, (String, String)?>{};
    var index = 1;
    if (data.tracks.isNotEmpty) songs[index++] = first([data.tracks.first]);
    if (data.artists.isNotEmpty) songs[index++] = by(data.artists.first);
    if (data.tracks.length > 1) songs[index++] = first(data.tracks);
    if (data.artists.length > 1) songs[index++] = data.artists.skip(1).map(by).nonNulls.firstOrNull;
    if (data.discoveredTracks.isNotEmpty) {
      _bestNew = data.discoveredTracks.map((found) => found.row).where((row) => !played.contains((row.artist, row.title))).firstOrNull;
      songs[index++] = _bestNew == null ? null : first([_bestNew!]);
    }
    if (data.summary.plays > 0) index++;
    // The oldest song, the music ID card's, or the oldest after it when a slide before played it (as the desktop
    // app's identity)
    if (data.age.oldest != null) {
      final years = widget.store.songYears;
      final dated = [
        for (final (i, track) in topTracks(plays, limit: 1 << 30).indexed)
          if (years[yearKey(track.artist, track.title)] case final int year) (i, track, year),
      ]..sort((a, b) => a.$3 != b.$3
          ? a.$3.compareTo(b.$3)
          : a.$2.plays != b.$2.plays
              ? b.$2.plays.compareTo(a.$2.plays)
              : a.$1.compareTo(b.$1));
      songs[index++] = first([for (final (_, track, _) in dated) track]);
    }
    // A song of the biggest genre's artists played most
    if (data.genres.isNotEmpty) {
      songs[index++] = (data.genreArtists[data.genres.first.$1] ?? const <Ranked>[]).map(by).nonNulls.firstOrNull;
    }
    // Looked up ahead, so each starts as its slide comes
    for (final song in songs.values.nonNulls) {
      Preview.instance.prefetch(song.$1, song.$2);
    }
    return songs;
  }();

  (String, String)? _songOf(int index) => _songs[index];

  void _playFor(int index) {
    final song = _sound ? _songOf(index) : null;
    if (song == null) {
      Preview.instance.stop();
    } else {
      // From as far into the slide as it has come, so turning the sound back on goes on where it was
      Preview.instance.play(song.$1, song.$2, from: _slideTime * _timer.value);
    }
    _playEffect(index);
  }

  /// The place of the rhythm slide, as build lays the slides out
  int get _rhythmIndex =>
      1 +
      [
        _data.tracks.isNotEmpty,
        _data.artists.isNotEmpty,
        _data.tracks.length > 1,
        _data.artists.length > 1,
        _data.discoveredTracks.isNotEmpty,
      ].where((shown) => shown).length;

  /// The analog theme's typewriter and the stage theme's pulse have sounds of their own (data/effects.dart),
  /// played with the sound on from as far into the slide as it has come
  void _playEffect(int index) {
    final effect = !_sound
        ? null
        : _newYear && index == 0
            ? (fireworksSamples([for (final burst in newYearBursts) burst.$4], riseMs), false)
            : _analog && index == 0
            ? (typingSamples([for (final line in _typewriterLines(context, _data)) line.text], typeMs, typeStartMs), false)
            : _stage && index == _rhythmIndex && _data.summary.plays > 0
                ? (heartbeatSamples(), true)
                : _newYear && index == _rhythmIndex && _data.summary.plays > 0
                    ? (crackleSamples(), true)
                    : _spring && index == 0
                        ? (springSamples(bloomOpenMs, bloomStepMs, bloomNumberMs), false)
                        // The sea under the summer's rising sun and at its tide
                        : _summer && (index == 0 || (index == _rhythmIndex && _data.summary.plays > 0))
                            ? (waveSamples(), true)
                            // The rain running down the autumn's window
                            : _autumn && index == _rhythmIndex && _data.summary.plays > 0
                                ? (rainSamples(), true)
                                : null;
    if (effect == null) {
      Effects.instance.stop();
    } else {
      Effects.instance.play(effect.$1, loop: effect.$2, offset: _slideTime * _timer.value);
    }
  }

  /// This month's look is the stage theme (themeOf): its slides between the first and the last are drawn as a
  /// concert's (wrapped_scene.dart)
  late final _stage = _look == 'stage';

  /// This month's look is the analog theme: a record shop's (wrapped_analog.dart)
  late final _analog = _look == 'analog';

  /// This month's look is the sky theme: a night sky's (wrapped_sky.dart)
  late final _sky = _look == 'sky';

  /// The year's look is the New Year's: a winter midnight's (wrapped_newyear.dart)
  late final _newYear = _look == yearTheme;

  /// March's look is the spring's: a fresh morning's (wrapped_spring.dart)
  late final _spring = _look == 'spring';

  /// June's look is the summer's: a day at the sea (wrapped_summer.dart)
  late final _summer = _look == 'summer';

  /// September's look is the autumn's: amber afternoons and rainy windows (wrapped_autumn.dart)
  late final _autumn = _look == 'autumn';

  late final _look = widget.theme == 'sky2'
      ? 'sky'
      : wrappedThemes.contains(widget.theme) || wrappedSeasons.contains(widget.theme)
          ? widget.theme!
          : themeOf(widget.month);

  /// The sky theme's look this time: its night behind every slide and its first slide (a test's 'sky' is the
  /// first, 'sky2' the second)
  late final _skyLook = widget.theme == 'sky2'
      ? skyLooks[1]
      : widget.theme == 'sky'
          ? skyLooks[0]
          : skyLookOf(widget.month);

  /// "November 2026", "2026"
  String _periodName(BuildContext context) =>
      _year ? '${widget.month.start.year}' : context.dateFormat('MMMM y').format(widget.month.start);

  /// The cover of an artist's song played most in the period
  Widget Function(double size)? _artistSongCover(String key) {
    final best = topTracks(playsIn(widget.store.plays, widget.month).where((p) => artistKeysOf(p).contains(key)).toList(), limit: 1).firstOrNull;
    if (best == null) return null;
    return (size) => ArtworkImage.cover(artist: best.artist, album: best.album, name: best.title, size: size, corner: 0);
  }

  String _upper(String text) => upperIn(AppScope.of(context).language, text);

  /// The year's wording of a text in a yearly summary: "Song of the year" for "Song of the month"
  String _of(String key) => _data.firstYear ? '$key.first' : _year ? '$key.year' : key;

  @override
  void initState() {
    super.initState();
    _songs;
    _timer.forward();
    // The first slide's effect, the typewriter's, starts with it
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _playEffect(0);
    });
    _readColors();
  }

  Future<void> _readColors() async {
    final data = _data;
    Future<double?> hueOf(Future<String?> url) async {
      final found = await url;
      return found == null ? null : (await moodOf(found))?.hue;
    }

    final track = data.tracks.isEmpty ? null : data.tracks.first;
    final artist = data.artists.isEmpty ? null : data.artists.first;
    final trackHue = track == null ? null : await hueOf(Artwork.instance.cover(track.artist, track.album, track.title));
    final artistHue = artist == null ? null : await hueOf(Artwork.instance.artistPhoto(artist.artist));
    if (!mounted) return;
    setState(() {
      _baseHue = trackHue ?? artistHue ?? defaultHue;
      // The song's and the artist's slides in their own picture's color (the second and third when there)
      if (track != null && trackHue != null) _hues[1] = trackHue;
      if (artist != null && artistHue != null) _hues[track == null ? 1 : 2] = artistHue;
    });
  }

  double _hue(int index) => _hues[index] ?? slideHue(_baseHue, index);

  /// Each slide's drawing, to turn the one showing into a picture to share
  final _slideKeys = <int, GlobalKey>{};

  /// The artists whose photos each slide shows (PhotoCreditScope), for the credit under its saved picture
  final _slideArtists = <int, Set<String>>{};

  /// Which slide each is ('intro', 'song', ...), as build lays them out
  var _kinds = const <String>[];
  var _sharing = false;

  /// Asks whether to save the slide showing to the gallery or share it, or every slide; the slide holds meanwhile
  Future<void> _chooseShare(String title) async {
    final wasPaused = _paused.value;
    _pause(true);
    final all = AppScope.read(context).limits.wrappedAll;
    final choice = await showModalBottomSheet<(bool, bool)>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download),
              title: Text(context.t('wrapped.share.save')),
              onTap: () => Navigator.of(sheet).pop((true, false)),
            ),
            ListTile(
              leading: const Icon(Icons.ios_share),
              title: Text(context.t('wrapped.share.send')),
              onTap: () => Navigator.of(sheet).pop((false, false)),
            ),
            // Every slide at once with Premium, a lock leading to it without
            ListTile(
              leading: Icon(all ? Icons.collections_outlined : Icons.lock_outline),
              title: Text(context.t('wrapped.share.save_all')),
              onTap: () => Navigator.of(sheet).pop((true, true)),
            ),
            ListTile(
              leading: Icon(all ? Icons.share_outlined : Icons.lock_outline),
              title: Text(context.t('wrapped.share.send_all')),
              onTap: () => Navigator.of(sheet).pop((false, true)),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice != null && choice.$2 && !all) {
      // The offer opens over the summary, which waits held until it is back
      openPremium('wrapped');
      return;
    }
    if (choice != null) await (choice.$2 ? _shareAll(title, save: choice.$1) : _share(title, save: choice.$1));
    if (mounted && !wasPaused) _pause(false);
  }

  void _tell(String key, [Map<String, Object> args = const {}]) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(key, args))));
  }

  /// The slide at [index] as a story picture, once it is drawn: 1080 x 1920, or twice that without Songlog's name
  /// with Premium
  Future<Uint8List?> _picture(int index, String title) async {
    final boundary = _slideKeys[index]?.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    final limits = AppScope.read(context).limits;
    final credit = await creditLineFor(_slideArtists[index] ?? const {}, context.t);
    if (!mounted) return null;
    final slide = await boundary.toImage(pixelRatio: 3.0 * limits.wrappedScale);
    // The first slide's wall of covers fills the whole picture
    final kind = _kinds[index];
    final bytes = await storyImage(slide, _hue(index), title,
        fill: index == 0 && !_analog && !_newYear && !_spring && !_summer && !_autumn,
        sky: _sky ? _skyLook : null,
        backdrop: _newYear
            ? (canvas, size) => paintNewYearSky(canvas, size, newYearBackdrops[kind]!.$1)
            : _spring
                ? (canvas, size) => paintSpringSky(canvas, size, springBackdrops[kind]!.$1)
                : _summer
                    ? (canvas, size) => paintSummerSky(canvas, size, summerBackdrops[kind]!.$1)
                    : _autumn
                        ? (canvas, size) => paintAutumnSky(canvas, size, autumnBackdrops[kind]!.$1)
                        : null,
        scale: limits.wrappedScale,
        mark: limits.wrappedMark,
        credit: credit);
    slide.dispose();
    return bytes;
  }

  String get _fileName => 'songlog-${_key(widget.month)}';

  /// The slide showing as a story picture, saved to the gallery or handed to the phone's share sheet
  Future<void> _share(String title, {required bool save}) async {
    if (_sharing) return;
    _sharing = true;
    try {
      final index = _index.value;
      final bytes = await _picture(index, title);
      if (bytes == null) return;
      final name = '$_fileName-${index + 1}';
      if (save) {
        try {
          if (!await Gal.hasPermission()) await Gal.requestPermission();
          await Gal.putImageBytes(bytes, name: name);
          _tell('wrapped.share.saved');
        } on GalException {
          _tell('wrapped.share.failed');
        }
      } else {
        await SharePlus.instance.share(ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: ['$name.png'],
        ));
      }
    } finally {
      _sharing = false;
    }
  }

  /// How long a slide is given to come in before it is taken as a picture, as the desktop app's story window waits
  static const _settleTime = Duration(milliseconds: 2600);

  /// Turning the slides by hand to take every one as a picture: their timer, songs and sounds wait
  var _turning = false;

  /// Every slide as a story picture: each is turned to and taken once it has come in, with how many are ready
  /// showing, then they go to the gallery or the share sheet together and the slide showing before comes back
  Future<void> _shareAll(String title, {required bool save}) async {
    if (_sharing) return;
    _sharing = true;
    _turning = true;
    final start = _index.value;
    final ready = ValueNotifier(0);
    final messenger = ScaffoldMessenger.of(context);
    final progress = messenger.showSnackBar(SnackBar(
      duration: const Duration(minutes: 5),
      content: ValueListenableBuilder(
        valueListenable: ready,
        builder: (context, done, _) => Text(context.t('wrapped.share.preparing', {'done': done, 'count': _count})),
      ),
    ));
    final pictures = <Uint8List>[];
    try {
      for (var index = 0; index < _count && mounted; index++) {
        _pages.jumpToPage(index);
        await Future<void>.delayed(_settleTime);
        if (!mounted) return;
        final bytes = await _picture(index, title);
        if (bytes != null) pictures.add(bytes);
        ready.value = index + 1;
      }
      progress.close();
      if (!mounted || pictures.isEmpty) return;
      _pages.jumpToPage(start);
      if (save) {
        try {
          if (!await Gal.hasPermission()) await Gal.requestPermission();
          for (final (index, bytes) in pictures.indexed) {
            await Gal.putImageBytes(bytes, name: '$_fileName-${index + 1}');
          }
          _tell('wrapped.share.saved_all', {'count': pictures.length});
        } on GalException {
          _tell('wrapped.share.failed');
        }
      } else {
        await SharePlus.instance.share(ShareParams(
          files: [for (final bytes in pictures) XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: [for (var index = 0; index < pictures.length; index++) '$_fileName-${index + 1}.png'],
        ));
      }
    } finally {
      _turning = false;
      _sharing = false;
      progress.close();
    }
  }

  void _go(int index) {
    if (index < 0 || index >= _count) return;
    _pages.animateToPage(index, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  void _pause(bool paused) {
    _paused.value = paused;
    // Held, the song waits too, and so does the sound
    Preview.instance.hold(paused);
    Effects.instance.hold(paused);
    if (paused) {
      _timer.stop();
    } else if (!_timer.isCompleted) {
      _timer.forward();
    }
  }

  @override
  void dispose() {
    Preview.instance.stop();
    Effects.instance.stop();
    _pages.dispose();
    _index.dispose();
    _timer.dispose();
    _paused.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final month = _year ? '${widget.month.start.year}' : context.dateFormat('MMMM y').format(widget.month.start);
    // Each slide comes in its own way, and knows which it is for the seasons' skies
    final slides = <(_Entrance, List<Widget> Function(), String)>[
      (_Entrance.zoom, () => _intro(context, data), 'intro'),
      if (data.months.isNotEmpty) (_Entrance.fromRight, () => _months(context, data), 'months'),
      if (data.tracks.isNotEmpty) (_Entrance.spin, () => _topTrack(context, data), 'song'),
      if (data.artists.isNotEmpty) (_Entrance.zoom, () => _topArtist(context, data), 'artist'),
      if (data.tracks.length > 1) (_Entrance.fromRight, () => _topTracks(context, data), 'tracks'),
      if (data.artists.length > 1) (_Entrance.fromLeft, () => _topArtists(context, data), 'artists'),
      if (data.discoveredTracks.isNotEmpty) (_Entrance.pop, () => _discoveries(context, data), 'discoveries'),
      if (data.summary.plays > 0) (_Entrance.rise, () => _rhythm(context, data), 'rhythm'),
      if (data.age.oldest != null) (_Entrance.spin, () => _identity(context, data, month), 'identity'),
      if (data.genres.isNotEmpty) (_Entrance.fromRight, () => _genres(context, data), 'genres'),
      if (data.summary.plays > 0) (_Entrance.zoom, () => _closing(context, data), 'closing'),
    ];
    _count = slides.length;
    _kinds = [for (final slide in slides) slide.$3];
    final muted = Colors.white.withValues(alpha: 0.72);
    // How far above and below the slides the screen goes: the status bar with the bars and buttons, the navigation bar
    final reach = MediaQuery.paddingOf(context).top + _headerHeight;
    final reachBelow = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              ValueListenableBuilder(
                valueListenable: _index,
                builder: (context, index, _) => _newYear
                    ? NewYearBackdrop(look: newYearBackdrops[_kinds[index]]!.$1, snow: newYearBackdrops[_kinds[index]]!.$2)
                    : _spring
                    ? SpringBackdrop(look: springBackdrops[_kinds[index]]!.$1, petals: springBackdrops[_kinds[index]]!.$2)
                    : _summer
                    ? SummerBackdrop(look: summerBackdrops[_kinds[index]]!.$1, glints: summerBackdrops[_kinds[index]]!.$2)
                    : _autumn
                    ? AutumnBackdrop(look: autumnBackdrops[_kinds[index]]!.$1, leaves: autumnBackdrops[_kinds[index]]!.$2)
                    : _sky
                        ? SkyBackdrop(look: _skyLook, moon: index != 0)
                        : StageBackdrop(hue: _hue(index)),
              ),
              Positioned.fill(
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: _headerHeight),
                    // A tap on the left third goes back and anywhere else on, as in stories, and holding keeps
                    // the slide. Pictures and rows that open a page take their own taps first
                    child: LayoutBuilder(
                      builder: (context, box) => GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTapUp: (tap) => _go(_index.value + (tap.localPosition.dx < box.maxWidth / 3 ? -1 : 1)),
                        onLongPressStart: (_) => _pause(true),
                        onLongPressEnd: (_) => _pause(false),
                        child: PageView.builder(
                          controller: _pages,
                          // The first slide's wall reaches up behind the bars
                          clipBehavior: Clip.none,
                          itemCount: slides.length,
                          onPageChanged: (index) {
                            _index.value = index;
                            // Turned to for its picture, the slide waits and stays quiet
                            if (_turning) return;
                            // The new slide runs again, even when the one before was held, and its sounds start
                            // from its beginning
                            _paused.value = false;
                            _timer.forward(from: 0);
                            _playFor(index);
                          },
                          // A slide shrinks and fades a little while it is swiped away
                          itemBuilder: (context, index) => AnimatedBuilder(
                            animation: _pages,
                            builder: (context, child) {
                              final page = _pages.hasClients && _pages.position.haveDimensions
                                  ? _pages.page!
                                  : _index.value.toDouble();
                              final away = (page - index).abs().clamp(0.0, 1.0);
                              return Opacity(
                                opacity: 1 - away * 0.6,
                                child: Transform.scale(scale: 1 - away * 0.12, child: child),
                              );
                            },
                            // Scaling and fading the slide reuses its last drawing instead of painting it again
                            // every frame
                            child: RepaintBoundary(
                              key: _slideKeys.putIfAbsent(index, GlobalKey.new),
                              // Whose photos the slide shows, for the credit under its saved picture
                              child: PhotoCreditScope(
                              artists: _slideArtists.putIfAbsent(index, () => <String>{}),
                              child: _Slide(
                              key: ValueKey(index),
                              entrance: slides[index].$1,
                              background: index == 0
                                  ? curtainThemes.contains(_look)
                                      ? const StageCurtain()
                                      : _sky
                                          ? SkyIntro(look: _skyLook)
                                          : _newYear
                                              ? const NewYearFireworks()
                                              : null
                                  : null,
                              reach: reach,
                              reachBelow: reachBelow,
                              child: slides[index].$2())),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Over the slides, so the first slide's wall of covers reaches the top of the screen behind it
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: _headerHeight,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                          child: ValueListenableBuilder(
                            valueListenable: _index,
                            builder: (context, index, _) => StoryBars(count: slides.length, index: index, progress: _timer),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 20, right: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(context.t('wrapped.title', {'month': month}),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
                              ),
                              ValueListenableBuilder(
                                valueListenable: _paused,
                                builder: (context, paused, _) => AnimatedOpacity(
                                  opacity: paused ? 1 : 0,
                                  duration: const Duration(milliseconds: 150),
                                  child: Icon(Icons.pause, color: muted, size: 20),
                                ),
                              ),
                              IconButton(
                                tooltip: context.t(_sound ? 'wrapped.sound_off' : 'wrapped.sound_on'),
                                icon: Icon(_sound ? Icons.volume_up : Icons.volume_off, color: Colors.white),
                                onPressed: () {
                                  setState(() => _sound = !_sound);
                                  _playFor(_index.value);
                                },
                              ),
                              IconButton(
                                tooltip: context.t('wrapped.share'),
                                icon: const Icon(Icons.ios_share, color: Colors.white),
                                onPressed: () => _chooseShare(context.t('wrapped.title', {'month': month})),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, color: Colors.white),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    );
  }

  // Building blocks

  Widget _caption(BuildContext context, String key, [Map<String, Object> args = const {}]) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(context.t(key, args),
            textAlign: TextAlign.center,
            style: TextStyle(
                // Gold on the New Year's night
                color: _newYear
                    ? _newYearCaption
                    : _spring
                        ? _springCaption
                        : _summer
                            ? _summerCaption
                            : _autumn
                                ? _autumnCaption
                                : Palette.of(context).added,
                fontWeight: FontWeight.w700,
                fontSize: 15,
                letterSpacing: 1.2)),
      );

  static final _newYearCaption = oklchColor(0.9, 0.09, 85);
  static final _springCaption = oklchColor(0.93, 0.07, 100);
  static final _summerCaption = oklchColor(0.95, 0.08, 95);
  static final _autumnCaption = oklchColor(0.92, 0.09, 80);

  Widget _big(BuildContext context, int value, String Function(int) text, {Color? color}) =>
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
        builder: (context, shown, _) => Text(text(shown.round()),
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .displaySmall
                ?.copyWith(fontWeight: FontWeight.w700, color: color ?? Palette.of(context).chart)),
      );

  Widget _heading(BuildContext context, String text) => Text(text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600));

  Widget _body(BuildContext context, String text, {bool muted = true, double top = 8}) => Padding(
        padding: EdgeInsets.only(top: top),
        child: Text(text,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: muted ? Palette.of(context).muted : null, fontWeight: FontWeight.w400)),
      );

  /// A page opened from a slide stops its clock until it is closed
  Future<void> _open(DetailTarget target) async {
    _pause(true);
    await openDetail(context, widget.store, target);
    if (mounted) _pause(false);
  }

  // Slides

  /// A small rounded label on the stage, such as "≈ 41 hours"
  Widget _chip(BuildContext context, String text, {IconData? icon}) => Center(
        child: Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: Colors.white), const SizedBox(width: 6)],
              Flexible(
                child: Text(text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );

  /// The analog intro's lines: the period's name, the minutes, the hours, the change and the counts
  List<({String text, double size, bool bold, bool gap})> _typewriterLines(BuildContext context, WrappedData data) {
    final (summary, hours, changeText, _, detail) = _introTexts(context, data);
    return [
      (text: _upper(_periodName(context)), size: 22, bold: true, gap: true),
      if (summary.minutes > 0) ...[
        (text: context.t('wrapped.minutes', {'minutes': context.number(summary.minutes)}), size: 30, bold: true, gap: false),
        (text: context.t('wrapped.intro.listened'), size: 20, bold: false, gap: true),
        if (hours >= 2) (text: context.t('wrapped.hours', {'hours': context.number(hours)}), size: 15, bold: false, gap: false),
      ] else
        (text: context.plays(summary.plays), size: 30, bold: true, gap: false),
      if (changeText != null) (text: changeText, size: 15, bold: false, gap: false),
      (text: detail, size: 15, bold: false, gap: false),
    ];
  }

  /// The intro's numbers in words: the summary, its hours, how it compares with the period before (and whether
  /// it is up) and its counts
  (Summary, int, String?, bool, String) _introTexts(BuildContext context, WrappedData data) {
    final summary = data.summary;
    final previous = data.previous;
    final hours = summary.minutes ~/ 60;
    final (now, before) =
        previous != null && summary.minutes > 0 && previous.minutes > 0
            ? (summary.minutes, previous.minutes)
            : (summary.plays, previous?.plays ?? 0);
    final change = before > 0 ? ((now - before) * 100 / before).round() : 0;
    final previousName = _year
        ? '${data.range.start.year - 1}'
        : context.dateFormat('MMMM').format(DateTime(data.range.start.year, data.range.start.month - 1));
    final changeText = before > 0 && change.abs() >= 1
        ? context.t('${change > 0 ? 'wrapped.change.up' : 'wrapped.change.down'}${_year ? '.year' : ''}',
            {'value': context.number(change.abs()), 'previous': previousName})
        : null;
    final detail = context.t('wrapped.intro.detail', {
      'plays': context.plays(summary.plays),
      'tracks': context.number(summary.tracks),
      'artists': context.number(summary.artists),
    });
    return (summary, hours, changeText, change > 0, detail);
  }

  List<Widget> _intro(BuildContext context, WrappedData data) {
    // How this month compares with the one before, by time listened (by plays when lengths are missing)
    final (summary, hours, changeText, up, detail) = _introTexts(context, data);
    if (_newYear) {
      // A countdown to the big number, fireworks going up as it ends (the slide's background), the rest after it
      final style = Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: nyGold);
      return [
        _year
            ? _caption(context, data.firstYear ? 'wrapped.intro.caption.first' : 'wrapped.intro.caption.year',
                {'year': '${data.range.start.year}'})
            : _caption(context, 'wrapped.intro.caption', {'month': context.dateFormat('MMMM').format(data.range.start)}),
        if (summary.minutes > 0)
          NyCountdown(value: summary.minutes, text: (m) => context.t('wrapped.minutes', {'minutes': context.number(m)}), style: style)
        else
          NyCountdown(value: summary.plays, text: context.plays, style: style),
        nyLater(
          countdownMs,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (summary.minutes > 0) ...[
                _body(context, context.t('wrapped.intro.listened'), muted: false),
                if (hours >= 2) _chip(context, context.t('wrapped.hours', {'hours': context.number(hours)}), icon: Icons.schedule),
              ],
              if (changeText != null) _chip(context, changeText, icon: up ? Icons.trending_up : Icons.trending_down),
              _body(context, detail, top: 20),
              if (data.met case final met?) _body(context, _metText(context, met)),
            ],
          ),
        ),
      ];
    }
    if (_autumn) {
      // A maple leaf drifting down onto the big number, the rest after it
      return [
        _year
            ? _caption(context, data.firstYear ? 'wrapped.intro.caption.first' : 'wrapped.intro.caption.year',
                {'year': '${data.range.start.year}'})
            : _caption(context, 'wrapped.intro.caption', {'month': context.dateFormat('MMMM').format(data.range.start)}),
        AuLeaf(
          value: summary.minutes > 0 ? summary.minutes : summary.plays,
          unit: context.t(summary.minutes > 0 ? 'wrapped.bloom.minutes' : 'wrapped.bloom.plays'),
          number: context.number,
        ),
        nyLater(
          leafMs,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (summary.minutes > 0) ...[
                _body(context, context.t('wrapped.leaf.listened'), muted: false),
                if (hours >= 2) _chip(context, context.t('wrapped.hours', {'hours': context.number(hours)}), icon: Icons.schedule),
              ],
              if (changeText != null) _chip(context, changeText, icon: up ? Icons.trending_up : Icons.trending_down),
              _body(context, detail, top: 20),
              if (data.met case final met?) _body(context, _metText(context, met)),
            ],
          ),
        ),
      ];
    }
    if (_summer) {
      // The sun rising from the sea on the big number, the rest after it
      return [
        _year
            ? _caption(context, data.firstYear ? 'wrapped.intro.caption.first' : 'wrapped.intro.caption.year',
                {'year': '${data.range.start.year}'})
            : _caption(context, 'wrapped.intro.caption', {'month': context.dateFormat('MMMM').format(data.range.start)}),
        SuSunrise(
          value: summary.minutes > 0 ? summary.minutes : summary.plays,
          unit: context.t(summary.minutes > 0 ? 'wrapped.bloom.minutes' : 'wrapped.bloom.plays'),
          number: context.number,
        ),
        nyLater(
          sunriseMs,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (summary.minutes > 0) ...[
                _body(context, context.t('wrapped.sunrise.listened'), muted: false),
                if (hours >= 2) _chip(context, context.t('wrapped.hours', {'hours': context.number(hours)}), icon: Icons.schedule),
              ],
              if (changeText != null) _chip(context, changeText, icon: up ? Icons.trending_up : Icons.trending_down),
              _body(context, detail, top: 20),
              if (data.met case final met?) _body(context, _metText(context, met)),
            ],
          ),
        ),
      ];
    }
    if (_spring) {
      // A bud opening on the big number, the rest after it, the line under it saying the month bloomed
      return [
        _year
            ? _caption(context, data.firstYear ? 'wrapped.intro.caption.first' : 'wrapped.intro.caption.year',
                {'year': '${data.range.start.year}'})
            : _caption(context, 'wrapped.intro.caption', {'month': context.dateFormat('MMMM').format(data.range.start)}),
        SpBloom(
          value: summary.minutes > 0 ? summary.minutes : summary.plays,
          unit: context.t(summary.minutes > 0 ? 'wrapped.bloom.minutes' : 'wrapped.bloom.plays'),
          number: context.number,
        ),
        nyLater(
          bloomMs,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (summary.minutes > 0) ...[
                _body(context, context.t('wrapped.bloom.listened'), muted: false),
                if (hours >= 2) _chip(context, context.t('wrapped.hours', {'hours': context.number(hours)}), icon: Icons.schedule),
              ],
              if (changeText != null) _chip(context, changeText, icon: up ? Icons.trending_up : Icons.trending_down),
              _body(context, detail, top: 20),
              if (data.met case final met?) _body(context, _metText(context, met)),
            ],
          ),
        ),
      ];
    }
    if (_analog) {
      // Typed out on a sheet coming up out of a typewriter, the same lines as the others' (api/wrapped_ends.py)
      return [
        _year
            ? _caption(context, data.firstYear ? 'wrapped.intro.caption.first' : 'wrapped.intro.caption.year',
                {'year': '${data.range.start.year}'})
            : _caption(context, 'wrapped.intro.caption', {'month': context.dateFormat('MMMM').format(data.range.start)}),
        EndTypewriter(lines: _typewriterLines(context, data)),
      ];
    }
    return [
      // On the stage behind the curtain, under the lit sign that carries the period's name
      if (curtainThemes.contains(_look))
        EndMarquee(sign: _upper(_periodName(context)), caption: _upper(context.t('wrapped.curtain.caption')))
      else if (_year)
        _caption(context, data.firstYear ? 'wrapped.intro.caption.first' : 'wrapped.intro.caption.year',
                {'year': '${data.range.start.year}'})
      else
        _caption(context, 'wrapped.intro.caption', {'month': context.dateFormat('MMMM').format(data.range.start)}),
      if (summary.minutes > 0) ...[
        _big(context, summary.minutes, (m) => context.t('wrapped.minutes', {'minutes': context.number(m)})),
        _body(context, context.t('wrapped.intro.listened'), muted: false),
        if (hours >= 2) _chip(context, context.t('wrapped.hours', {'hours': context.number(hours)}), icon: Icons.schedule),
      ] else
        _big(context, summary.plays, context.plays),
      if (changeText != null) _chip(context, changeText, icon: up ? Icons.trending_up : Icons.trending_down),
      _body(context, detail, top: 20),
      if (data.met case final met?) _body(context, _metText(context, met)),
    ];
  }

  /// The day recording began, on the first year's intro
  String _metText(BuildContext context, DateTime met) =>
      context.t('wrapped.first.met', {'date': '${met.day} ${context.dateFormat('MMMM').format(met)}'});

  /// The months of the year recording began side by side, each with its hours and its number one song, the last one
  /// picked out, as the desktop app's months slide
  List<Widget> _months(BuildContext context, WrappedData data) {
    final most = data.months.reduce((a, b) => b.minutes > a.minutes ? b : a);
    final columns = data.months.length > 2 ? 3 : 2;
    return [
      _caption(context, 'wrapped.first.months.caption'),
      LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth.clamp(0, columns == 3 ? 480 : 360) - 12 * (columns - 1)) / columns;
          return Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (index, month) in data.months.indexed)
                Container(
                  width: width,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: index == data.months.length - 1 ? Colors.white.withValues(alpha: 0.55) : Colors.transparent,
                        width: 2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.dateFormat('MMMM').format(month.month),
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(context.t('wrapped.first.months.hours', {'hours': context.number(month.minutes ~/ 60)}),
                          style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, height: 1.1)),
                      if (month.song.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(context.t('wrapped.first.months.top', {'song': month.song}),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 13)),
                      ],
                      if (month.artist.isNotEmpty)
                        Text(month.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      _body(
          context,
          context.t('wrapped.first.months.most',
              {'month': context.dateFormat('MMMM').format(most.month), 'time': context.minutes(most.minutes)}),
          muted: false,
          top: 20),
    ];
  }

  List<Widget> _topTrack(BuildContext context, WrappedData data) {
    final track = data.tracks.first;
    if (_autumn) {
      return [
        _caption(context, _of('wrapped.track.caption')),
        AuDrop(
          cover: (size) => ArtworkImage.cover(artist: track.artist, album: track.album, name: track.title, size: size, corner: 0),
          name: track.title,
          artist: track.artist,
          line: context.t('wrapped.drop.line', {'count': context.number(track.plays)}),
        ),
      ];
    }
    if (_summer) {
      return [
        _caption(context, _of('wrapped.track.caption')),
        SuShell(
          cover: (size) => ArtworkImage.cover(artist: track.artist, album: track.album, name: track.title, size: size, corner: 0),
          name: track.title,
          artist: track.artist,
          line: context.t('wrapped.shell.line', {'count': context.number(track.plays)}),
        ),
      ];
    }
    if (_spring) {
      return [
        _caption(context, _of('wrapped.track.caption')),
        SpEgg(
          cover: (size) => ArtworkImage.cover(artist: track.artist, album: track.album, name: track.title, size: size, corner: 0),
          name: track.title,
          artist: track.artist,
          line: context.t('wrapped.egg.line', {'count': context.number(track.plays)}),
        ),
      ];
    }
    if (_newYear) {
      return [
        _caption(context, _of('wrapped.track.caption')),
        NyMusicBox(
          cover: (size) => ArtworkImage.cover(artist: track.artist, album: track.album, name: track.title, size: size, corner: 0),
          pins: math.min(track.plays, musicboxPins),
          label: _upper(context.plays(track.plays)),
        ),
        _heading(context, track.title),
        _body(context, context.t('wrapped.musicbox.text', {'artist': track.artist, 'count': context.number(track.plays)}), top: 4),
      ];
    }
    if (_sky) {
      final start = data.range.start;
      final counts = List.filled(_year ? 12 : DateTime(start.year, start.month + 1, 0).day, 0);
      for (final play in playsIn(widget.store.plays, data.range)) {
        if (play.trackKey == track.key) counts[(_year ? play.playedAt.month : play.playedAt.day) - 1]++;
      }
      final most = List.generate(counts.length, (i) => i).reduce((a, b) => counts[b] > counts[a] ? b : a);
      final monday = DateTime(2024, 1, 1);
      return [
        _caption(context, _of('wrapped.track.caption')),
        SkyMoons(
          cover: (size) => ArtworkImage.cover(artist: track.artist, album: track.album, name: track.title, size: size, corner: 0),
          name: track.title,
          by: context.t('wrapped.moon.by', {'artist': track.artist, 'count': context.number(track.plays)}),
          title: context.t(_year ? 'wrapped.moon.title.year' : 'wrapped.moon.title', {'count': context.number(counts.where((n) => n > 0).length)}),
          text: context.t('wrapped.moon.text', {
            'date': _year
                ? context.dateFormat('MMMM').format(DateTime(start.year, most + 1))
                : context.dateFormat('d MMMM').format(DateTime(start.year, start.month, most + 1)),
            'count': context.number(counts[most]),
          }),
          columns: _year ? 6 : 7,
          blank: _year ? 0 : start.weekday - 1,
          headers: _year ? const [] : [for (var d = 0; d < 7; d++) context.dateFormat('EEEEE').format(monday.add(Duration(days: d)))],
          cells: [
            for (final (i, count) in counts.indexed)
              (
                label: _year ? context.dateFormat('MMM').format(DateTime(start.year, i + 1)) : '${i + 1}',
                count: count,
                value: count / counts[most],
              ),
          ],
          full: most,
        ),
      ];
    }
    if (_analog) {
      return [
        _caption(context, _of('wrapped.track.caption')),
        AnalogCassette(
          label: '${track.title}, ${track.artist}',
          side: _upper(context.t('wrapped.cassette.side')),
          period: _upper(_periodName(context)),
          counter: track.plays,
          counterLabel: _upper(context.t('wrapped.cassette.counter')),
        ),
        _heading(context, track.title),
        _body(context, track.artist, top: 4),
        _body(context, context.t('wrapped.cassette.rewound', {'count': context.number(track.plays)}), muted: false, top: 16),
        if (track.minutes > 0) _body(context, context.t('wrapped.cassette.time', {'time': context.minutes(track.minutes)}), top: 4),
      ];
    }
    if (_stage) {
      final plays = playsIn(widget.store.plays, data.range);
      final mine = plays.where((p) => p.trackKey == track.key).toList();
      final first = mine.map((p) => p.playedAt).reduce((a, b) => a.isBefore(b) ? a : b);
      final opened = !plays.any((p) => p.playedAt.isBefore(first));
      final date = context.dateFormat('d MMMM HH:mm').format(first);
      return [
        _caption(context, _of('wrapped.track.caption')),
        _heading(context, track.title),
        _body(context, track.artist, top: 4),
        ScenePolaroid(
          photo: (size) => ArtworkImage.cover(artist: track.artist, album: track.album, name: track.title, size: size, corner: 0),
          caption: context.t(_year ? 'wrapped.polaroid.caption.year' : 'wrapped.polaroid.caption', {'count': context.number(track.plays)}),
          notes: [
            context.t('wrapped.polaroid.days', {
              'count': context.number({for (final p in mine) DateTime(p.playedAt.year, p.playedAt.month, p.playedAt.day)}.length),
            }),
            if (track.minutes > 0) context.minutes(track.minutes),
            context.t(opened ? (_year ? 'wrapped.polaroid.opened.year' : 'wrapped.polaroid.opened') : 'wrapped.polaroid.first', {'date': date}),
          ],
        ),
      ];
    }
    return [
      _caption(context, _of('wrapped.track.caption')),
      Center(
        child: GestureDetector(
          onTap: () => _open(DetailTarget.ranked(DetailKind.track, track)),
          child: SpinningRecord(
            size: 190,
            cover: ArtworkImage.cover(
                artist: track.artist, album: track.album, name: track.title, size: 190, corner: 16),
            label: ArtworkImage.cover(artist: track.artist, album: track.album, name: track.title, size: 64),
          ),
        ),
      ),
      const SizedBox(height: 20),
      _heading(context, track.title),
      _body(context, track.artist, top: 4),
      _big(context, track.plays, (n) => context.t('wrapped.times', {'count': context.number(n)})),
      if (track.minutes > 0) _chip(context, context.t('wrapped.track.time', {'time': context.minutes(track.minutes)}),
          icon: Icons.headphones),
    ];
  }

  List<Widget> _topArtist(BuildContext context, WrappedData data) {
    final artist = data.artists.first;
    if (_autumn) {
      return [
        _caption(context, _of('wrapped.artist.caption')),
        AuMaple(
          photo: (size) => ArtworkImage.artist(artist: artist.artist, size: size, round: false),
          name: artist.title,
          leaves: math.min(artist.plays, mapleMost),
          line: context.t('wrapped.maple.line', {'count': context.number(artist.plays)}),
          note: _raceWords(context, data)?.$1 ?? '',
        ),
      ];
    }
    if (_summer) {
      return [
        _caption(context, _of('wrapped.artist.caption')),
        SuLighthouse(
          photo: (size) => ArtworkImage.artist(artist: artist.artist, size: size, round: false),
          name: artist.title,
          line: context.t('wrapped.lighthouse.line', {'count': context.number(artist.plays)}),
        ),
      ];
    }
    if (_spring) {
      return [
        _caption(context, _of('wrapped.artist.caption')),
        SpCherry(
          photo: (size) => ArtworkImage.artist(artist: artist.artist, size: size, round: false),
          name: artist.title,
          blooms: math.min(artist.plays, cherryMost),
          line: context.t('wrapped.cherry.line', {'count': context.number(artist.plays)}),
          note: _raceWords(context, data)?.$1 ?? '',
        ),
      ];
    }
    if (_newYear) {
      // What the card tells of the race with the runner-up, as the desktop app's greeting_kind
      final race = data.raceTop.isEmpty || data.raceTop.last == 0 ? null : raceOf(data.raceTop, data.raceRunner);
      final kind = race == null
          ? 'plain'
          : switch (race.kind) {
              RaceKind.never => 'never',
              RaceKind.late => race.passed == data.raceTop.length - 1 ? 'last' : 'late',
              RaceKind.lead => race.changes >= 2 ? 'swaps' : 'lead',
            };
      return [
        _caption(context, _of('wrapped.artist.caption')),
        NyGreeting(
          photo: (size) => ArtworkImage.artist(artist: artist.artist, size: size, round: false),
          dear: context.t('wrapped.greeting.dear', {'name': artist.title}),
          body: context.t('wrapped.greeting.$kind', {'count': context.number(artist.plays), 'changes': context.number(race?.changes ?? 0)}),
          foot: _upper('${context.t(_of('wrapped.artist.caption'))} · ${_periodName(context)}'),
        ),
      ];
    }
    if (_sky) {
      final songs = topTracks(playsIn(widget.store.plays, data.range).where((p) => artistKeysOf(p).contains(artist.key)).toList(),
          limit: flowerPetals);
      final albums = <String, int>{};
      final names = <String, String>{};
      for (final song in songs) {
        final album = albumTitle(song.album);
        if (album.isEmpty) continue;
        albums.update(album.toLowerCase(), (n) => n + song.plays, ifAbsent: () => song.plays);
        names.putIfAbsent(album.toLowerCase(), () => album);
      }
      // By plays, the first met of a tie first, as the desktop app's sort
      final met = albums.keys.toList();
      final colored = (List.of(met)
            ..sort((a, b) => albums[a] != albums[b] ? albums[b]!.compareTo(albums[a]!) : met.indexOf(a).compareTo(met.indexOf(b))))
          .take(flowerAlbums)
          .toList();
      int tone(Ranked song) => colored.indexOf(albumTitle(song.album).toLowerCase());
      final most = songs.isEmpty ? 1 : songs.first.plays;
      final ranks = {for (final (i, song) in songs.take(flowerNamed).indexed) song.key: i + 1};
      // Petals of an album together, the albums by their plays and the songs without a color last
      int place(Ranked song) => tone(song) >= 0 ? tone(song) : flowerAlbums;
      final ordered = List.of(songs)
        ..sort((a, b) => place(a) != place(b)
            ? place(a).compareTo(place(b))
            : a.plays != b.plays
                ? b.plays.compareTo(a.plays)
                : songs.indexOf(a).compareTo(songs.indexOf(b)));
      final total = songs.fold<int>(0, (n, song) => n + song.plays);
      return [
        _caption(context, _of('wrapped.artist.caption')),
        SkyFlower(
          photo: (size) => ArtworkImage.artist(artist: artist.artist, size: size),
          name: artist.title,
          title: songs.length == 1
              ? context.t('wrapped.flower.title.one')
              : context.t('wrapped.flower.title', {'count': context.number(songs.length)}),
          petals: [
            for (final song in ordered)
              (
                value: song.plays / most,
                tone: tone(song),
                rank: ranks[song.key] ?? 0,
              ),
          ],
          songs: [
            for (final (i, song) in songs.take(flowerNamed).indexed) (n: i + 1, title: song.title, plays: context.number(song.plays)),
          ],
          albums: [
            for (final (i, key) in colored.indexed) (names[key]!, i),
            if (colored.isNotEmpty && songs.any((song) => tone(song) < 0)) (context.t('wrapped.flower.other'), -1),
          ],
        ),
        if (colored.isNotEmpty && songs.length > 1)
          _body(
              context,
              context.t('wrapped.flower.album', {
                'album': names[colored.first]!,
                'count': context.number(albums[colored.first]!),
                'total': context.number(total),
              }),
              muted: false,
              top: 16),
      ];
    }
    if (_analog) {
      final mine = playsIn(widget.store.plays, data.range).where((p) => artistKeysOf(p).contains(artist.key)).toList();
      final best = topTracks(mine, limit: 1).firstOrNull;
      final race = _raceWords(context, data)?.$1;
      return [
        const SizedBox(height: 8),
        AnalogMagazine(
          photo: (size) => ArtworkImage.artist(artist: artist.artist, size: size, round: false),
          issue: _upper(_periodName(context)),
          badge: _upper(context.t(_of('wrapped.artist.caption'))),
          name: nameUpper(artist.title),
          lines: [
            (context.number(artist.plays), context.t(_year ? 'wrapped.magazine.plays.year' : 'wrapped.magazine.plays')),
            if (race != null) ('', race),
          ],
          foot: best == null
              ? ''
              : context.t('wrapped.magazine.songs', {
                  'count': context.number(mine.map((p) => p.trackKey).toSet().length),
                  'song': best.title,
                  'plays': context.number(best.plays),
                }),
        ),
      ];
    }
    if (_stage) {
      final songs = {
        for (final p in playsIn(widget.store.plays, data.range))
          if (artistKeysOf(p).contains(artist.key)) p.trackKey,
      }.length;
      final start = data.range.start;
      return [
        const SizedBox(height: 8),
        SceneTicket(
          photo: (size) => ArtworkImage.artist(artist: artist.artist, size: size, round: false),
          badge: _upper(context.t(_of('wrapped.artist.caption'))),
          tour: _upper(_year
              ? context.t('wrapped.ticket.tour.year', {'year': '${start.year}'})
              : context.t('wrapped.ticket.tour', {'month': context.dateFormat('MMMM').format(start), 'year': '${start.year}'})),
          name: nameUpper(artist.title),
          line: _raceWords(context, data)?.$1 ?? '',
          fields: [
            (_upper(context.t('wrapped.ticket.plays')), context.number(artist.plays)),
            (_upper(context.t('wrapped.ticket.songs')), context.number(songs)),
            (_upper(context.t('wrapped.ticket.place')), '1'),
          ],
        ),
      ];
    }
    final share = data.summary.plays == 0 ? 0.0 : artist.plays / data.summary.plays;
    return [
      _caption(context, _of('wrapped.artist.caption')),
      Center(
        child: GestureDetector(
          onTap: () => _open(DetailTarget.ranked(DetailKind.artist, artist)),
          // Smaller over the race
          child: data.raceTop.isEmpty
              ? ShareRing(share: share, size: 180, photo: ArtworkImage.artist(artist: artist.artist, size: 180))
              : ShareRing(share: share, size: 96, photo: ArtworkImage.artist(artist: artist.artist, size: 96)),
        ),
      ),
      _heading(context, artist.title),
      _body(context,
          [context.plays(artist.plays), if (artist.minutes > 0) context.minutes(artist.minutes)].join('  ·  '),
          muted: false),
      // Over the race a small line, so the slide fits a phone's screen without scrolling
      if (data.raceTop.isEmpty)
        _chip(context, context.t('wrapped.artist.share', {'value': context.number((share * 100).round())}),
            icon: Icons.pie_chart_outline)
      else
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(context.t('wrapped.artist.share', {'value': context.number((share * 100).round())}),
              textAlign: TextAlign.center, style: TextStyle(color: Palette.of(context).muted, fontSize: 13)),
        ),
      ..._race(context, data),
    ];
  }

  /// The top artist's race with the runner-up and what it tells: a late pass, never behind or the lead changing
  /// hands, as the desktop app's race_parts
  String _raceLabel(BuildContext context, WrappedData data, int index) {
    final start = data.range.start;
    return _year
        ? context.dateFormat('MMMM').format(DateTime(start.year, index + 1))
        : context.dateFormat('d MMMM').format(DateTime(start.year, start.month, index + 1));
  }

  /// What the race tells: its title and the sentence under it
  (String, String?)? _raceWords(BuildContext context, WrappedData data) {
    if (data.raceTop.isEmpty || data.raceTop.last == 0) return null;
    final top = data.artists[0];
    final runner = data.artists[1];
    final story = raceOf(data.raceTop, data.raceRunner);
    String label(int index) => _raceLabel(context, data, index);
    final period = _year ? '.year' : '';
    final names = {'top': top.title, 'runner': runner.title};
    final (title, sentence) = switch (story.kind) {
      RaceKind.late => (
          story.passed == data.raceTop.length - 1
              ? context.t('wrapped.race.title.late.last$period')
              : context.t('wrapped.race.title.late$period', {'date': label(story.passed)}),
          context.t('wrapped.race.text.late$period', names),
        ),
      RaceKind.never => (
          context.t('wrapped.race.title.never$period'),
          story.diff > 0 ? context.t('wrapped.race.text.never', {'runner': runner.title, 'plays': context.plays(story.diff)}) : null,
        ),
      RaceKind.lead => (
          story.changes >= 2
              ? context.t('wrapped.race.title.swaps', {'count': context.number(story.changes)})
              : context.t('wrapped.race.title.early'),
          context.t('wrapped.race.text.lead$period${story.runnerDays == 1 ? '.one' : ''}',
              {...names, 'count': context.number(story.runnerDays)}),
        ),
    };
    return (title, sentence);
  }

  List<Widget> _race(BuildContext context, WrappedData data) {
    final words = _raceWords(context, data);
    if (words == null) return const [];
    final (title, sentence) = words;
    final top = data.artists[0];
    final runner = data.artists[1];
    String label(int index) => _raceLabel(context, data, index);
    return [
      const SizedBox(height: 18),
      RaceChart(
        title: title,
        top: data.raceTop,
        runner: data.raceRunner,
        start: label(0),
        end: label(data.raceTop.length - 1),
        topLabel: '${top.title} ${context.number(top.plays)}',
        runnerLabel: '${runner.title} ${context.number(runner.plays)}',
      ),
      if (sentence != null) _body(context, sentence, top: 14),
    ];
  }

  /// What the top five tell over their podium: a bold line and a sentence under it
  Widget _story(BuildContext context, String title, String? text) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          children: [
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            if (text != null) _body(context, text, top: 4),
          ],
        ),
      );

  /// The top songs on steps as high as their plays, with what they tell (tracksStory), a tie badge and the share
  /// of all plays the five make, as the desktop app's
  List<Widget> _topTracks(BuildContext context, WrappedData data) {
    final rows = data.tracks;
    final story = tracksStory(rows);
    final ties = tiesOf(rows);
    final first = rows.first;
    final (title, text) = switch (story?.kind) {
      'unrivalled' => (
          context.t('wrapped.top.unrivalled', {'name': first.title}),
          context.t(_year ? 'wrapped.top.unrivalled.text.year' : 'wrapped.top.unrivalled.text', {
            'plays': context.plays(story!.diff),
            'days': context.number({
              for (final play in playsIn(widget.store.plays, data.range))
                if (play.trackKey == first.key) DateTime(play.playedAt.year, play.playedAt.month, play.playedAt.day),
            }.length),
          }),
        ),
      'close' => (context.t('wrapped.top.close'), context.t('wrapped.top.close.text', {'name': first.title, 'plays': context.plays(story!.diff)})),
      'tie' => (context.t('wrapped.top.tie'), context.t('wrapped.top.tie.text', {'name': first.title, 'other': rows[1].title})),
      'owned' => (context.t('wrapped.top.owned', {'artist': story!.artist}), context.t('wrapped.top.owned.text', {'count': context.number(story.count)})),
      _ => (null, null),
    };
    final total = data.summary.plays;
    if (_autumn) {
      return [
        _caption(context, 'wrapped.tracks.caption'),
        _body(context, context.t('wrapped.pumpkins.text'), top: 0),
        AuPumpkins(pumpkins: [
          for (final (i, row) in rows.take(5).indexed)
            (
              n: i + 1,
              title: row.title,
              plays: context.number(row.plays),
              cover: (size) => ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title, size: size, corner: 0),
              size: row.plays / rows.first.plays,
            ),
        ]),
        _body(context, context.t('wrapped.pumpkins.foot', {'name': rows.first.title, 'count': context.number(rows.first.plays)}),
            muted: false, top: 10),
      ];
    }
    if (_summer) {
      return [
        _caption(context, 'wrapped.tracks.caption'),
        _body(context, context.t('wrapped.cone.text'), top: 0),
        SuCone(scoops: [
          for (final (i, row) in rows.take(5).indexed)
            (
              n: i + 1,
              title: row.title,
              plays: context.number(row.plays),
              cover: (size) => ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title, size: size, corner: 0),
              size: row.plays / rows.first.plays,
            ),
        ]),
      ];
    }
    if (_spring) {
      final tied = ties.toList()..sort();
      return [
        _caption(context, 'wrapped.tracks.caption'),
        _story(context, context.t('wrapped.honey.title', {'name': first.title}), null),
        SpHoneycomb(cells: [
          for (final (i, row) in rows.take(5).indexed)
            (
              n: i + 1,
              title: row.title,
              plays: context.number(row.plays),
              cover: (size) => ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title, size: size, corner: 0),
            ),
        ]),
        if (tied.length >= 2)
          _body(context,
              context.t('wrapped.setlist.tie', {'first': rows[tied[0]].title, 'second': rows[tied[1]].title, 'count': context.number(rows[tied[0]].plays)}),
              muted: false, top: 12),
      ];
    }
    if (_newYear) {
      return [
        _caption(context, 'wrapped.tracks.caption'),
        NyAdvent(rows: [
          for (final (i, row) in rows.indexed)
            (
              n: i + 1,
              title: row.title,
              plays: context.number(row.plays),
              cover: (size) => ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title, size: size, corner: 0),
            ),
        ]),
        _body(context, context.t('wrapped.advent.text', {'name': first.title}), top: 14),
      ];
    }
    if (_sky) {
      final shown = rows.take(5).toList();
      final spots = bubbleSpots[shown.length]!;
      final sizes = bubbleSizes([for (final row in shown) row.plays]);
      return [
        _caption(context, 'wrapped.tracks.caption'),
        _story(context, title ?? context.t('wrapped.bubbles.title'), text ?? context.t('wrapped.bubbles.text')),
        SkyBubbles(
          bubbles: [
            for (final (i, row) in shown.indexed)
              (
                n: i + 1,
                title: row.title,
                artist: row.artist,
                plays: context.number(row.plays),
                cover: (size) => ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title, size: size, corner: 0),
                size: sizes[i],
                x: spots[i].$1,
                y: spots[i].$2,
              ),
          ],
          ties: [
            for (var i = 0; i + 1 < shown.length; i++)
              if (shown[i].plays == shown[i + 1].plays)
                (((spots[i].$1 + spots[i + 1].$1) / 2).roundToDouble(), ((spots[i].$2 + spots[i + 1].$2) / 2).roundToDouble()),
          ],
        ),
      ];
    }
    if (_analog) {
      final tied = ties.toList()..sort();
      return [
        _caption(context, 'wrapped.tracks.caption'),
        _story(context, context.t('wrapped.jukebox.title', {'code': 'A1'}), null),
        AnalogJukebox(rows: [
          for (final (i, row) in rows.indexed) (code: 'A${i + 1}', title: nameUpper(row.title), artist: row.artist, plays: context.number(row.plays)),
        ]),
        if (tied.length >= 2)
          _body(context,
              context.t('wrapped.setlist.tie', {'first': rows[tied[0]].title, 'second': rows[tied[1]].title, 'count': context.number(rows[tied[0]].plays)}),
              top: 14),
      ];
    }
    if (_stage) {
      final tied = ties.toList()..sort();
      final note = tied.length >= 2
          ? context.t('wrapped.setlist.tie', {'first': rows[tied[0]].title, 'second': rows[tied[1]].title, 'count': context.number(rows[tied[0]].plays)})
          : story?.kind == 'unrivalled'
              ? context.t('wrapped.top.unrivalled', {'name': first.title})
              : '';
      return [
        _caption(context, 'wrapped.tracks.caption'),
        SceneSetlist(
          title: _upper(context.t('wrapped.setlist.title')),
          period: _upper(_year ? '${data.range.start.year}' : context.dateFormat('MMMM y').format(data.range.start)),
          note: note,
          rows: [for (final row in rows) (title: nameUpper(row.title), artist: row.artist, plays: row.plays, tally: row.plays <= 60)],
        ),
      ];
    }
    return [
      _caption(context, 'wrapped.tracks.caption'),
      if (title != null) _story(context, title, text),
      Podium(entries: [
        for (final (i, row) in rows.indexed)
          PodiumEntry(
            title: row.title,
            subtitle: row.artist,
            value: context.plays(row.plays),
            plays: row.plays,
            badge: ties.contains(i) ? context.t('wrapped.top.tie.badge') : null,
            picture: (size) => ArtworkImage.cover(artist: row.artist, album: row.album, name: row.title, size: size),
            onTap: () => _open(DetailTarget.ranked(DetailKind.track, row)),
          ),
      ]),
      if (total > 0)
        _body(context,
            context.t('wrapped.top.share', {'value': context.number((rows.fold<int>(0, (n, row) => n + row.plays) * 100 / total).round())}),
            top: 12),
    ];
  }

  /// The top artists on their podium with what they tell (artistsStory), how far behind the first the second and
  /// third are and a word under each (artistNote), as the desktop app's artists_parts
  List<Widget> _topArtists(BuildContext context, WrappedData data) {
    final rows = data.artists;
    final story = artistsStory(rows);
    final plays = playsIn(widget.store.plays, data.range);
    final of = [for (final row in rows) plays.where((p) => artistKeysOf(p).contains(row.key)).toList()];
    final songs = [for (final mine in of) mine.map((p) => p.trackKey).toSet().length];
    final most = songs.reduce(math.max);
    final widest = songs.where((n) => n == most).length == 1 ? songs.indexOf(most) : -1;
    String note(int i) {
      final best = topTracks(of[i], limit: 1).firstOrNull;
      final (kind, args) = artistNote(rows[i].plays, songs[i], best, i == widest);
      if (kind.isEmpty) return '';
      return context.t('wrapped.artists.$kind', {for (final MapEntry(:key, :value) in args.entries) key: value is int ? context.number(value) : value});
    }

    if (_autumn) {
      // How close the top three books are, else how far the first is from the second (as the desktop app's shelf_fact)
      final gap = rows[0].plays - rows[1].plays;
      final fact = rows.length >= 3 && rows[2].plays * 10 >= rows[0].plays * 9
          ? context.t('wrapped.shelf.close', {'plays': context.plays(rows[0].plays - rows[2].plays)})
          : gap == 0
              ? context.t('wrapped.shelf.tie', {'first': rows[0].title, 'second': rows[1].title})
              : context.t('wrapped.lights.gap', {'first': rows[0].title, 'second': rows[1].title, 'plays': context.plays(gap)});
      return [
        _caption(context, 'wrapped.artists.caption'),
        _body(context, context.t('wrapped.books.text'), top: 0),
        AuBooks(books: [
          for (final row in rows.take(5))
            (
              name: row.title,
              plays: context.number(row.plays),
              photo: (double size) => ArtworkImage.artist(artist: row.artist, size: size, round: false),
              height: row.plays / rows.first.plays,
            ),
        ]),
        _body(context, fact, muted: false, top: 10),
      ];
    }
    if (_summer) {
      // How close the top three are, else how far the first is from the second (as the desktop app's lights_fact)
      final gap = rows[0].plays - rows[1].plays;
      final fact = rows.length >= 3 && rows[2].plays * 10 >= rows[0].plays * 9
          ? context.t('wrapped.lights.close', {'plays': context.plays(rows[0].plays - rows[2].plays)})
          : gap == 0
              ? context.t('wrapped.lights.tie', {'first': rows[0].title, 'second': rows[1].title})
              : context.t('wrapped.lights.gap', {'first': rows[0].title, 'second': rows[1].title, 'plays': context.plays(gap)});
      return [
        _caption(context, 'wrapped.artists.caption'),
        _body(context, context.t('wrapped.fireflies.text'), top: 0),
        SuFireflies(flies: [
          for (final row in rows.take(5))
            (
              name: row.title,
              plays: context.number(row.plays),
              photo: (double size) => ArtworkImage.artist(artist: row.artist, size: size, round: false),
              glow: row.plays / rows.first.plays,
            ),
        ]),
        _body(context, fact, muted: false, top: 10),
      ];
    }
    if (_spring) {
      // How close the top three fly, else how far the first is above the second (as the desktop app's kites_fact)
      final gap = rows[0].plays - rows[1].plays;
      final fact = rows.length >= 3 && rows[2].plays * 10 >= rows[0].plays * 9
          ? context.t('wrapped.kites.close', {'plays': context.plays(rows[0].plays - rows[2].plays)})
          : gap == 0
              ? context.t('wrapped.kites.tie', {'first': rows[0].title, 'second': rows[1].title})
              : context.t('wrapped.lights.gap', {'first': rows[0].title, 'second': rows[1].title, 'plays': context.plays(gap)});
      return [
        _caption(context, 'wrapped.artists.caption'),
        _body(context, context.t('wrapped.kites.text'), top: 0),
        SpKites(kites: [
          for (final row in rows)
            (
              name: row.title,
              plays: context.number(row.plays),
              photo: (double size) => ArtworkImage.artist(artist: row.artist, size: size, round: false),
              height: row.plays / rows.first.plays,
            ),
        ]),
        _body(context, fact, muted: false, top: 10),
      ];
    }
    if (_newYear) {
      // How close the top three are, else how far the first is from the second (as the desktop app's lights_fact)
      final gap = rows[0].plays - rows[1].plays;
      final fact = rows.length >= 3 && rows[2].plays * 10 >= rows[0].plays * 9
          ? context.t('wrapped.lights.close', {'plays': context.plays(rows[0].plays - rows[2].plays)})
          : gap == 0
              ? context.t('wrapped.lights.tie', {'first': rows[0].title, 'second': rows[1].title})
              : context.t('wrapped.lights.gap', {'first': rows[0].title, 'second': rows[1].title, 'plays': context.plays(gap)});
      return [
        _caption(context, 'wrapped.artists.caption'),
        NyLights(bulbs: [
          for (final row in rows)
            (
              name: row.title,
              plays: context.number(row.plays),
              photo: (double size) => ArtworkImage.artist(artist: row.artist, size: size, round: false),
              glow: row.plays / rows.first.plays,
            ),
        ]),
        _body(context, context.t('wrapped.lights.text'), top: 0),
        _body(context, fact, muted: false, top: 10),
      ];
    }
    if (_sky) {
      final first = rows.first;
      final near = first.plays - rows[1].plays;
      return [
        _caption(context, 'wrapped.artists.caption'),
        _story(context, context.t('wrapped.orbit.title', {'name': first.title}), context.t('wrapped.orbit.text')),
        SkyOrbit(
          photo: (size) => ArtworkImage.artist(artist: first.artist, size: size),
          planets: [
            for (final (i, row) in rows.skip(1).take(4).indexed)
              (
                photo: (double size) => ArtworkImage.artist(artist: row.artist, size: size),
                name: row.title,
                radius: orbitRadius(first.plays - row.plays),
                x: orbitSpot(i, first.plays - row.plays).$1,
                y: orbitSpot(i, first.plays - row.plays).$2,
                gap: first.plays > row.plays
                    ? context.t('wrapped.artists.behind', {'count': context.number(first.plays - row.plays)})
                    : context.t('wrapped.orbit.level'),
              ),
          ],
        ),
        _body(
            context,
            near == 0
                ? context.t('wrapped.orbit.tie', {'name': rows[1].title})
                : context.t('wrapped.orbit.near', {'name': rows[1].title, 'plays': context.plays(near)}),
            muted: false,
            top: 16),
      ];
    }
    if (_analog) {
      String? foot;
      for (final (i, row) in rows.indexed) {
        final (kind, args) = artistNote(row.plays, songs[i], topTracks(of[i], limit: 1).firstOrNull, false);
        if (kind == 'one_song') {
          foot = context.t('wrapped.shelf.one_song', {'artist': row.title, 'song': args['song']!, 'count': context.number(args['count'] as int)});
          break;
        }
      }
      final most = math.max(1, rows.first.plays);
      return [
        _caption(context, 'wrapped.artists.caption'),
        _story(context, context.t('wrapped.shelf.title', {'name': rows.first.title}), context.t('wrapped.shelf.text')),
        AnalogShelf(
          photo: (size) => ArtworkImage.artist(artist: rows.first.artist, size: size, round: false),
          spines: [for (final row in rows) (name: nameUpper(row.title), plays: context.number(row.plays), width: row.plays / most)],
        ),
        if (story?.kind == 'photo') _body(context, context.t('wrapped.artists.photo.text', {'plays': context.plays(story!.diff)}), muted: false, top: 14),
        if (foot != null) _body(context, foot, top: story?.kind == 'photo' ? 6 : 14),
      ];
    }
    if (_stage) {
      final start = data.range.start;
      final last = DateTime(start.year, start.month + 1, 0).day;
      final others = data.summary.artists - rows.length;
      return [
        _caption(context, 'wrapped.artists.caption'),
        SceneFestival(
          dates: _upper(_year ? '${start.year}' : '1 – $last ${context.dateFormat('MMMM').format(start)} ${start.year}'),
          name: _upper(context.t('wrapped.festival.name')),
          stage: _upper(context.t('wrapped.festival.stage', {'plays': context.plays(rows.first.plays)})),
          artists: [for (final row in rows) nameUpper(row.title)],
          more: others > 0 ? _upper(context.t('wrapped.festival.more', {'count': context.number(others)})) : '',
          line: story == null
              ? ''
              : context.t(story.kind == 'photo' ? 'wrapped.artists.photo.text' : 'wrapped.artists.clear.text', {'plays': context.plays(story.diff)}),
        ),
      ];
    }
    return [
      _caption(context, 'wrapped.artists.caption'),
      if (story != null)
        story.kind == 'photo'
            ? _story(context, context.t('wrapped.artists.photo'), context.t('wrapped.artists.photo.text', {'plays': context.plays(story.diff)}))
            : _story(context, context.t('wrapped.artists.clear', {'name': rows.first.title}),
                context.t('wrapped.artists.clear.text', {'plays': context.plays(story.diff)})),
      Podium(entries: [
        for (final (i, row) in rows.indexed)
          PodiumEntry(
            title: row.title,
            subtitle: '',
            value: context.plays(row.plays),
            plays: row.plays,
            note: note(i),
            gap: i > 0 && i < 3 && rows[0].plays > row.plays
                ? context.t('wrapped.artists.behind', {'count': context.number(rows[0].plays - row.plays)})
                : null,
            picture: (size) => ArtworkImage.artist(artist: row.artist, size: size),
            onTap: () => _open(DetailTarget.ranked(DetailKind.artist, row)),
          ),
      ]),
    ];
  }

  /// The new artists as a constellation in the order they were met, the artist of the new song played most
  /// bright among them, as the desktop app's discoveries slide
  List<Widget> _discoveries(BuildContext context, WrappedData data) {
    final artists = data.discoveredArtists;
    final best = _bestNew;
    final first = data.discoveredTracks.where((found) => found.row == best).firstOrNull;
    final met = best == null ? const <String>{} : {for (final name in credited(best.artist, soloArtistKeys)) textKey(name)};
    final bright = artists.where((found) => met.contains(found.row.key)).firstOrNull ?? artists.firstOrNull;
    var shown = artists.take(7).toList();
    if (bright != null && !shown.contains(bright)) shown = [...shown.take(6), bright];
    shown.sort((a, b) => a.at.compareTo(b.at));
    if (_autumn && bright != null) {
      final named = shown.take(acornsNamed).toList();
      return [
        _caption(context, 'wrapped.discoveries.caption'),
        _story(context, context.t('wrapped.acorns.title', {'count': context.number(artists.length)}), null),
        AuAcorns(
          small: math.min(artists.length - named.length, acornsSmall),
          acorns: [for (final found in named) (name: found.row.title, gold: found == bright)],
          foot: best != null && best.plays > 1
              ? context.t(_year ? 'wrapped.acorns.foot.year' : 'wrapped.acorns.foot',
                  {'artist': bright.row.title, 'song': best.title, 'count': context.number(best.plays)})
              : '',
        ),
        _body(context, context.t('wrapped.new_tracks.and', {'count': context.number(data.discoveredTracks.length)}), top: 8),
      ];
    }
    if (_summer && bright != null) {
      final named = shown.take(fishNamed).toList();
      return [
        _caption(context, 'wrapped.discoveries.caption'),
        _story(context, context.t('wrapped.fish.title', {'count': context.number(artists.length)}), null),
        SuSchool(
          small: math.min(artists.length - named.length, fishSmall),
          fish: [for (final found in named) (name: found.row.title, gold: found == bright)],
          foot: best != null && best.plays > 1
              ? context.t(_year ? 'wrapped.fish.foot.year' : 'wrapped.fish.foot',
                  {'artist': bright.row.title, 'song': best.title, 'count': context.number(best.plays)})
              : '',
        ),
        _body(context, context.t('wrapped.new_tracks.and', {'count': context.number(data.discoveredTracks.length)}), top: 8),
      ];
    }
    if (_spring && bright != null) {
      final named = shown.take(fliesNamed).toList();
      return [
        _caption(context, 'wrapped.discoveries.caption'),
        _story(context, context.t('wrapped.flies.title', {'count': context.number(artists.length)}), null),
        SpButterflies(
          small: math.min(artists.length - named.length, fliesSmall),
          flies: [for (final found in named) (name: found.row.title, gold: found == bright)],
          foot: best != null && best.plays > 1
              ? context.t(_year ? 'wrapped.flies.foot.year' : 'wrapped.flies.foot',
                  {'artist': bright.row.title, 'song': best.title, 'count': context.number(best.plays)})
              : '',
        ),
        _body(context, context.t('wrapped.new_tracks.and', {'count': context.number(data.discoveredTracks.length)}), top: 8),
      ];
    }
    if (_newYear && bright != null) {
      final named = shown.take(snowNamed).toList();
      return [
        _caption(context, 'wrapped.discoveries.caption'),
        _story(context, context.t('wrapped.snow.title', {'count': context.number(artists.length)}), null),
        NySnowflakes(
          small: math.min(artists.length - named.length, snowSmall),
          flakes: [for (final found in named) (name: found.row.title, gold: found == bright)],
          foot: best != null && best.plays > 1
              ? context.t(_year ? 'wrapped.snow.foot.year' : 'wrapped.snow.foot',
                  {'artist': bright.row.title, 'song': best.title, 'count': context.number(best.plays)})
              : '',
        ),
        _body(context, context.t('wrapped.new_tracks.and', {'count': context.number(data.discoveredTracks.length)}), top: 8),
      ];
    }
    if (_sky) {
      var planted = data.discoveredTracks.take(gardenFlowers).toList();
      if (first != null && !planted.contains(first)) planted = [...planted.take(gardenFlowers - 1), first];
      planted.sort((a, b) => a.at.compareTo(b.at));
      final most = planted.map((found) => found.row.plays).reduce(math.max);
      return [
        _caption(context, 'wrapped.discoveries.caption'),
        _story(context, context.t('wrapped.garden.title', {'count': context.number(data.discoveredTracks.length)}),
            context.t('wrapped.garden.text')),
        SkyGarden(flowers: [
          for (final found in planted)
            (
              cover: (size) => ArtworkImage.cover(artist: found.row.artist, album: found.row.album, name: found.row.title, size: size, corner: 0),
              plays: context.number(found.row.plays),
              date: context.dateFormat('d MMM').format(found.at),
              height: found.row.plays / most,
              bright: found == first,
            ),
        ]),
        if (best != null && first != null && best.plays > 1)
          _body(
              context,
              context.t('wrapped.garden.foot', {
                'song': best.title,
                'date': context.dateFormat('d MMMM').format(first.at),
                'count': context.number(best.plays),
              }),
              muted: false,
              top: 16),
        if (artists.isNotEmpty) _body(context, context.t('wrapped.garden.artists', {'count': context.number(artists.length)}), top: 4),
      ];
    }
    if (_analog && bright != null) {
      return [
        _caption(context, 'wrapped.discoveries.caption'),
        _story(context, context.t('wrapped.passport.title', {'count': context.number(artists.length)}), null),
        AnalogPassport(
          page: _upper(context.t('wrapped.passport.page', {'period': _periodName(context)})),
          stamps: [
            for (final (i, found) in shown.indexed)
              (
                name: nameUpper(found.row.title),
                shape: found == bright ? 'big' : (i.isEven ? 'circle' : 'rect'),
                label: _upper(found == bright
                    ? context.t(_year ? 'wrapped.cards.badge.year' : 'wrapped.cards.badge')
                    : context.t(i.isEven ? 'wrapped.passport.entry' : 'wrapped.passport.new')),
                date: _upper([
                  context.dateFormat('dd MMM y').format(found.at),
                  if (found == bright && best != null) context.t('wrapped.cards.song', {'song': best.title, 'count': context.number(best.plays)}),
                ].join(' · ')),
              ),
          ],
        ),
        _body(context, context.t('wrapped.new_tracks.and', {'count': context.number(data.discoveredTracks.length)}), muted: false, top: 12),
      ];
    }
    if (_stage && bright != null) {
      final day = context.dateFormat('d MMMM');
      return [
        _caption(context, 'wrapped.discoveries.caption'),
        _story(context, context.t('wrapped.cards.title', {'count': context.number(artists.length)}),
            context.t(_year ? 'wrapped.cards.text.year' : 'wrapped.cards.text')),
        SceneCards(
          front: CollectCard(
            name: nameUpper(bright.row.title),
            badge: _upper(context.t(_year ? 'wrapped.cards.badge.year' : 'wrapped.cards.badge')),
            picture: best == null
                ? (size) => ArtworkImage.artist(artist: bright.row.artist, size: size, round: false)
                : (size) => ArtworkImage.cover(artist: best.artist, album: best.album, name: best.title, size: size, corner: 0),
            lines: [
              context.t('wrapped.cards.met', {'date': day.format(bright.at)}),
              [
                context.plays(bright.row.plays),
                if (best != null) context.t('wrapped.cards.song', {'song': best.title, 'count': context.number(best.plays)}),
              ].join(', '),
            ],
          ),
          back: [
            for (final found in artists.where((a) => a != bright).take(4))
              CollectCard(
                name: nameUpper(found.row.title),
                picture: (size) => ArtworkImage.artist(artist: found.row.artist, size: size, round: false),
                lines: ['${day.format(found.at)}  ·  ${context.plays(found.row.plays)}'],
              ),
          ],
        ),
        _body(context, context.t('wrapped.new_tracks.and', {'count': context.number(data.discoveredTracks.length)}), muted: false, top: 8),
      ];
    }
    return [
      _caption(context, 'wrapped.discoveries.caption'),
      if (shown.isNotEmpty) ...[
        ConstellationBubbles(stars: [
          for (final found in shown)
            ConstellationStar(
              date: context.dateFormat('d MMMM').format(found.at),
              bright: found == bright,
              picture: (size) => GestureDetector(
                onTap: () => _open(DetailTarget.ranked(DetailKind.artist, found.row)),
                child: ArtworkImage.artist(artist: found.row.artist, size: size),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        _big(context, artists.length, (n) => context.t('wrapped.new_artists.big', {'count': context.number(n)})),
        _body(context, context.t('wrapped.new_tracks.and', {'count': context.number(data.discoveredTracks.length)}),
            muted: false, top: 4),
      ] else
        _big(context, data.discoveredTracks.length, (n) => context.t('wrapped.new_tracks', {'count': context.number(n)})),
      if (best != null && first != null && best.plays > 1)
        _body(
            context,
            context.t(_of('wrapped.discover.met'), {
              'track': best.title,
              'date': context.dateFormat('d MMMM').format(first.at),
              'count': context.number(best.plays),
            }),
            muted: false,
            top: 16),
      if (data.firstMonth) _body(context, context.t('stats.discoveries.first_period'), top: 12),
    ];
  }

  /// The period's music age as an ID card, the oldest song's cover as its photo, as the desktop app's identity
  List<Widget> _identity(BuildContext context, WrappedData data, String month) {
    final age = data.age;
    final oldest = age.oldest!;
    final start = data.range.start;
    final columns = age.columns.where((column) => column.plays > 0).toList();
    String percent(int plays) => context.t('stats.percent', {'value': context.number(shareOf(plays, age.found))});
    final years = (start.year - age.median!).clamp(0, 9999);
    if (_autumn) {
      final most = columns.map((column) => column.plays).reduce(math.max);
      return [
        _caption(context, 'wrapped.identity.caption'),
        _story(context, context.t('wrapped.library.title', {'year': '${age.median}'}), null),
        AuLibrary(
          heading: _upper(context.t('wrapped.library.heading')),
          year: age.median!,
          text: context.t('wrapped.library.text', {'age': context.number(years)}),
          columns: [
            for (final key in ['wrapped.library.decade', 'wrapped.library.borrowed', 'wrapped.library.stamp']) _upper(context.t(key)),
          ],
          rows: [
            for (final column in columns)
              (label: context.t(decadeKey(column.decade)), share: percent(column.plays), value: column.plays / most, top: column.top),
          ],
        ),
      ];
    }
    if (_summer) {
      final most = columns.map((column) => column.plays).reduce(math.max);
      return [
        _caption(context, 'wrapped.identity.caption'),
        _story(context, context.t('wrapped.bottle.title', {'year': '${age.median}'}), null),
        SuBottle(
          dear: context.t('wrapped.bottle.dear'),
          text: context.t('wrapped.bottle.text', {'year': '${age.median}', 'age': context.number(years)}),
          year: age.median!,
          bars: [
            for (final column in columns)
              (label: context.t(decadeKey(column.decade)), share: percent(column.plays), value: column.plays / most, top: column.top),
          ],
        ),
      ];
    }
    if (_spring) {
      final most = columns.map((column) => column.plays).reduce(math.max);
      return [
        _caption(context, 'wrapped.identity.caption'),
        _story(context, context.t('wrapped.seeds.title', {'year': '${age.median}'}), null),
        SpSeeds(
          brand: _upper(context.t('wrapped.seeds.brand')),
          label: context.t('wrapped.seeds.label'),
          year: age.median!,
          harvest: context.t('wrapped.seeds.harvest', {'age': context.number(years)}),
          rows: [
            for (final column in columns)
              (
                label: context.t(decadeKey(column.decade)),
                share: percent(column.plays),
                seeds: math.max(1, (seedRow * column.plays / most).round()),
                top: column.top,
              ),
          ],
          foot: context.t('wrapped.seeds.foot'),
        ),
        _body(context, context.t('wrapped.seeds.text', {'decade': context.t(decadeKey(age.topDecade, of: true))}), muted: false, top: 16),
      ];
    }
    if (_newYear) {
      final most = columns.map((column) => column.plays).reduce(math.max);
      return [
        _caption(context, 'wrapped.identity.caption'),
        _story(context, context.t('wrapped.postcard.title'), null),
        NyPostcard(
          hello: context.t('wrapped.postcard.hello', {'year': '${age.median}'}),
          bars: [
            for (final column in columns)
              (label: context.t(decadeKey(column.decade)), share: percent(column.plays), value: column.plays / most, top: column.top),
          ],
          year: age.median!,
          stamp: _upper(context.t('wrapped.postcard.stamp')),
          ageLabel: _upper(context.t('wrapped.postcard.age')),
          age: years,
        ),
        _body(context, context.t('wrapped.postcard.foot', {'decade': context.t(decadeKey(age.topDecade, of: true))}), muted: false, top: 16),
      ];
    }
    if (_sky) {
      // The decades played most, the oldest first in a tie, then from the oldest up
      final tiers = (List.of(columns)..sort((a, b) => a.plays != b.plays ? b.plays.compareTo(a.plays) : a.decade.compareTo(b.decade)))
          .take(cakeTiers)
          .toList();
      final top = tiers.first;
      tiers.sort((a, b) => a.decade.compareTo(b.decade));
      return [
        _caption(context, 'wrapped.identity.caption'),
        _story(context, context.t('wrapped.cake.title', {'age': context.number(years)}), null),
        SkyCake(age: years, tiers: [
          for (final column in tiers)
            (label: context.t(decadeKey(column.decade)), share: percent(column.plays), value: column.plays / age.found, top: column == top),
        ]),
        _body(context, context.t('wrapped.cake.text', {'decade': context.t(decadeKey(top.decade))}), muted: false, top: 16),
        _body(context, context.t('wrapped.cake.born', {'year': '${age.median}'}), top: 4),
      ];
    }
    if (_analog) {
      final top = columns.reduce((a, b) => b.plays > a.plays ? b : a);
      final decades = columns.map((c) => c.decade).toList();
      return [
        _caption(context, 'wrapped.identity.caption'),
        _story(context, context.t('wrapped.radio.title', {'year': '${age.median}'}),
            context.t('wrapped.radio.text', {'decade': context.t(decadeKey(top.decade)), 'value': context.number(shareOf(top.plays, age.found))})),
        AnalogRadio(
          display: _upper(context.t('wrapped.radio.age', {'age': '$years'})),
          born: age.median!,
          first: decades.reduce(math.min) - 5,
          last: math.max(decades.reduce(math.max) + 10, age.median! + 5),
          segments: [for (final column in columns) (column.decade, column.plays / age.found)],
        ),
      ];
    }
    if (_stage) {
      return [
        _caption(context, 'wrapped.identity.caption'),
        const SizedBox(height: 8),
        SceneReceipt(
          shop: _upper(context.t('wrapped.receipt.shop')),
          head: _upper(context.t('wrapped.receipt.head', {'period': month, 'number': context.number(data.summary.plays)})),
          lines: [for (final column in columns) (_upper(context.t(decadeKey(column.decade))), percent(column.plays))],
          totals: [
            (_upper(context.t('wrapped.receipt.born')), '${age.median}'),
            (_upper(context.t('wrapped.receipt.oldest')), '${age.oldestYear}'),
          ],
          ageLabel: _upper(context.t('wrapped.receipt.age')),
          age: years,
          thanks: _upper(context.t('wrapped.receipt.thanks')),
        ),
        _body(context, context.t('wrapped.receipt.oldest_song', {'song': oldest.title, 'year': '${age.oldestYear}'}), top: 18),
      ];
    }
    return [
      _caption(context, 'wrapped.identity.caption'),
      const SizedBox(height: 8),
      Center(
        child: SizedBox(
          width: 330,
          child: MusicIdCard(
            photo: (width, height) => SizedBox(
              width: width,
              height: height,
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: ArtworkImage.cover(
                    artist: oldest.artist, album: oldest.album, name: oldest.title, size: height, corner: 0),
              ),
            ),
            period: month,
            ageLabel: context.t('wrapped.identity.age'),
            age: years,
            bornLabel: context.t('wrapped.identity.born'),
            born: age.median!,
            decadeLabel: context.t('wrapped.identity.decade'),
            decade: context.t(decadeKey(age.topDecade)),
            segments: [
              for (final column in columns)
                IdSegment(context.t(decadeKey(column.decade)), percent(column.plays), column.plays / age.found,
                    column.top),
            ],
            code: '<<SONGLOG<<${start.year}${start.month.toString().padLeft(2, '0')}<<$years<<${age.median}<<<<',
          ),
        ),
      ),
      _body(context, context.t(_year ? 'wrapped.identity.text.year' : 'wrapped.identity.text', {'year': '${age.median}'}),
          muted: false, top: 34),
    ];
  }

  List<Widget> _rhythm(BuildContext context, WrappedData data) {
    final hours = data.hours;
    final peak = List.generate(24, (h) => h).reduce((a, b) => hours[b] > hours[a] ? b : a);
    String hour(int h) => '${(h % 24).toString().padLeft(2, '0')}:00';
    if (_autumn) {
      final total = hours.fold<int>(0, (a, b) => a + b);
      return [
        _caption(context, 'wrapped.rhythm.caption'),
        _story(context, context.t('wrapped.window.title', {'hour': hour(peak)}), null),
        AuWindow(hours: hours, peak: peak),
        _body(context, context.t('wrapped.window.text'), top: 10),
        if (total > 0)
          _body(context, context.t('wrapped.eq.night', {'value': context.number((hours.take(6).fold<int>(0, (a, b) => a + b) * 100 / total).round())}),
              muted: false, top: 6),
      ];
    }
    if (_summer) {
      final total = hours.fold<int>(0, (a, b) => a + b);
      return [
        _caption(context, 'wrapped.rhythm.caption'),
        _story(context, context.t('wrapped.tide.title', {'hour': hour(peak)}), null),
        SuTide(hours: hours),
        _body(context, context.t('wrapped.tide.text'), top: 10),
        if (total > 0)
          _body(context, context.t('wrapped.eq.night', {'value': context.number((hours.take(6).fold<int>(0, (a, b) => a + b) * 100 / total).round())}),
              muted: false, top: 6),
      ];
    }
    if (_spring) {
      final total = hours.fold<int>(0, (a, b) => a + b);
      final (part, from, plays) = busiestDayPart(hours);
      return [
        _caption(context, 'wrapped.rhythm.caption'),
        _story(context, context.t('wrapped.eq.title.$part'), null),
        SpSundial(hours: hours, peak: peak),
        _body(context, context.t('wrapped.sundial.text', {'hour': hour(peak)}), muted: false, top: 12),
        if (total > 0)
          _body(context,
              context.t('wrapped.eq.text', {'value': context.number((plays * 100 / total).round()), 'start': hour(from), 'end': hour(from + 6), 'peak': hour(peak)}),
              top: 4),
      ];
    }
    if (_newYear) {
      return [
        _caption(context, 'wrapped.rhythm.caption'),
        _story(context, context.t('wrapped.fire.title', {'hour': hour(peak)}), null),
        NyFireplace(hours: hours),
        _body(context, context.t('wrapped.fire.text'), top: 10),
      ];
    }
    if (_sky) {
      final total = hours.fold<int>(0, (a, b) => a + b);
      final (part, from, plays) = busiestDayPart(hours);
      final (busiest, busiestPlays) = data.busiest!;
      final counts = data.calendar;
      return [
        _caption(context, 'wrapped.rhythm.caption'),
        _story(
            context,
            context.t('wrapped.eq.title.$part'),
            total > 0
                ? context.t('wrapped.eq.text', {'value': context.number((plays * 100 / total).round()), 'start': hour(from), 'end': hour(from + 6), 'peak': hour(peak)})
                : null),
        SkyClock(
          hours: hours,
          peak: peak,
          counts: counts,
          columns: _year ? 6 : 7,
          blank: _year ? 0 : data.range.start.weekday - 1,
          busiest: List.generate(counts.length, (i) => i).reduce((a, b) => counts[b] > counts[a] ? b : a),
        ),
        _body(
            context,
            context.t('wrapped.busiest', {
              'day': context.dateFormat(_year ? 'd MMMM' : 'd MMMM, EEEE').format(busiest),
              'plays': context.plays(busiestPlays),
            }),
            muted: false,
            top: 16),
      ];
    }
    if (_analog) {
      final total = hours.fold<int>(0, (a, b) => a + b);
      final (part, from, plays) = busiestDayPart(hours);
      return [
        _caption(context, 'wrapped.rhythm.caption'),
        _story(context, context.t('wrapped.eq.title.$part'), null),
        AnalogEqualizer(hours: hours, peak: peak, from: from),
        if (total > 0) ...[
          _body(context,
              context.t('wrapped.eq.text', {'value': context.number((plays * 100 / total).round()), 'start': hour(from), 'end': hour(from + 6), 'peak': hour(peak)}),
              muted: false, top: 16),
          if (part != 'night')
            _body(context, context.t('wrapped.eq.night', {'value': context.number((hours.take(6).fold<int>(0, (a, b) => a + b) * 100 / total).round())}), top: 4),
        ],
      ];
    }
    if (_stage) {
      final flat = flatRun(hours);
      final total = hours.fold<int>(0, (a, b) => a + b);
      final (from, plays) = busiestWindow(hours);
      return [
        _caption(context, 'wrapped.rhythm.caption'),
        _story(context, context.t('wrapped.pulse.title', {'hour': hour(peak)}), null),
        ScenePulse(hours: hours, peak: peak),
        if (flat != null) _body(context, context.t('wrapped.pulse.flat', {'start': hour(flat.$1), 'end': hour(flat.$2)}), muted: false, top: 16),
        if (total > 0)
          _body(context,
              context.t('wrapped.pulse.window', {'value': context.number((plays * 100 / total).round()), 'start': hour(from), 'end': hour(from + 6)})),
      ];
    }
    final now = DateTime.now();
    // A period gone by has all its days, one still going those up to today (rounded, a day of a clock change
    // having 23 or 25 hours)
    final over = !data.range.end.isAfter(now);
    final days = over
        ? (data.range.end.difference(data.range.start).inHours / 24).round()
        : now.difference(data.range.start).inDays + 1;
    final (busiest, busiestPlays) = data.busiest!;
    // Monday first, as the statistics' calendar
    final monday = DateTime(2024, 1, 1);
    final headers = _year
        ? const <String>[]
        : [for (var d = 0; d < 7; d++) context.dateFormat('EEEEE').format(monday.add(Duration(days: d)))];
    return [
      _caption(context, 'wrapped.rhythm.caption'),
      Center(
        child: HourClock(
          hours: hours,
          size: 240,
          center: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(hour(peak),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(context.t('wrapped.peak_hour.short'),
                  style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: DotCalendar(
          counts: data.calendar,
          columns: _year ? 6 : 7,
          blank: _year ? 0 : data.range.start.weekday - 1,
          headers: headers,
        ),
      ),
      _body(
          context,
          context.t('wrapped.busiest', {
            'day': context.dateFormat(_year ? 'd MMMM' : 'd MMMM, EEEE').format(busiest),
            'plays': context.plays(busiestPlays),
          }),
          muted: false,
          top: 14),
      _body(
          context,
          context.t('wrapped.days_listened', {
            'active': context.number(data.daysListened),
            'days': context.number(days < data.daysListened ? data.daysListened : days),
          }),
          top: 6),
    ];
  }

  List<Widget> _genres(BuildContext context, WrappedData data) {
    final (name, percent) = data.genres.first;
    String share(int value) => context.t('stats.percent', {'value': value});
    if (_autumn) {
      final shown = data.genres.take(scarfStripesMost).toList();
      final total = shown.fold<int>(0, (sum, genre) => sum + genre.$2);
      final leaders = data.genreArtists[name] ?? const <Ranked>[];
      return [
        _caption(context, 'wrapped.genres.caption'),
        _story(context, context.t('wrapped.scarf.title', {'genre': capitalized(name)}), null),
        AuScarf(stripes: [
          for (final (genre, value) in shown) (name: capitalized(genre), share: share(value), size: total == 0 ? 0 : value / total),
        ]),
        if (leaders.isNotEmpty) _body(context, context.t('wrapped.scarf.text', {'artist': leaders.first.title}), top: 12),
      ];
    }
    if (_summer) {
      final shown = data.genres.take(standTubs).toList();
      final leaders = data.genreArtists[name] ?? const <Ranked>[];
      return [
        _caption(context, 'wrapped.genres.caption'),
        SuStand(
          board: context.t('wrapped.stand.board'),
          genre: capitalized(name),
          share: context.t('wrapped.stand.share', {'value': context.number(percent)}),
          tubs: [for (final (genre, value) in shown) (name: capitalized(genre), share: share(value), size: value / shown.first.$2)],
        ),
        if (leaders.isNotEmpty) _body(context, context.t('wrapped.stand.text', {'artist': leaders.first.title}), top: 12),
      ];
    }
    if (_spring) {
      final shown = data.genres.take(4).toList();
      final total = shown.fold<int>(0, (sum, genre) => sum + genre.$2);
      return [
        _caption(context, 'wrapped.genres.caption'),
        _story(context, context.t('wrapped.bouquet.title', {'genre': capitalized(name)}), null),
        SpBouquet(genres: [
          for (final (genre, value) in shown)
            (name: capitalized(genre), share: share(value), stems: math.max(1, (bouquetStemsMost * (total == 0 ? 0 : value / total)).round())),
        ]),
      ];
    }
    if (_newYear) {
      final shown = data.genres.take(cookieLayers).toList();
      final total = shown.fold<int>(0, (sum, genre) => sum + genre.$2);
      return [
        _caption(context, 'wrapped.genres.caption'),
        _story(context, context.t('wrapped.cookies.title', {'genre': capitalized(name)}), null),
        NyCookies(layers: [
          for (final (genre, value) in shown) (name: capitalized(genre), share: share(value), value: total == 0 ? 0.0 : value / total),
        ]),
      ];
    }
    if (_sky) {
      final shown = data.genres.take(5).toList();
      final kinds = weathersOf([for (final (genre, _) in shown) genreFamily(genre)]);
      WeatherReport report(int i) => (
            icon: kinds[i],
            name: capitalized(shown[i].$1),
            share: share(shown[i].$2),
            word: capitalized(context.t('wrapped.weather.${kinds[i]}')),
          );
      return [
        _caption(context, 'wrapped.genres.caption'),
        _story(context, context.t(_year ? 'wrapped.weather.title.year' : 'wrapped.weather.title'), null),
        SkyWeather(main: report(0), say: context.t('wrapped.weather.say.${kinds.first}'), others: [for (var i = 1; i < shown.length; i++) report(i)]),
        _body(context, context.t(_year ? 'wrapped.weather.total.year' : 'wrapped.weather.total', {'weather': context.t('wrapped.weather.${kinds.first}')}),
            top: 16),
      ];
    }
    if (_analog) {
      final leaders = data.genreArtists[name] ?? const <Ranked>[];
      return [
        _caption(context, 'wrapped.genres.caption'),
        _story(context, context.t('wrapped.crates.title', {'genre': capitalized(name)}),
            leaders.isEmpty ? null : context.t('wrapped.crates.text', {'value': context.number(percent), 'artist': leaders.first.title})),
        AnalogCrates(crates: [
          for (final (genre, value) in data.genres.take(4))
            (
              name: nameUpper(capitalized(genre)),
              share: share(value),
              value: value,
              covers: [for (final artist in (data.genreArtists[genre] ?? const <Ranked>[]).take(3)) _artistSongCover(artist.key)].nonNulls.toList(),
            ),
        ]),
      ];
    }
    if (_stage) {
      return [
        _caption(context, 'wrapped.genres.caption'),
        _story(context, context.t(_year ? 'wrapped.mixer.title.year' : 'wrapped.mixer.title'),
            context.t('wrapped.mixer.text', {'genre': capitalized(name), 'value': context.number(percent)})),
        SceneMixer(channels: [for (final (genre, value) in data.genres) (capitalized(genre), value, share(value))]),
        _body(
            context,
            context.t('wrapped.mixer.total', {
              'count': context.number(data.genres.length),
              'value': context.number(data.genres.fold<int>(0, (a, g) => a + g.$2)),
            }),
            top: 14),
      ];
    }
    return [
      _caption(context, 'wrapped.genres.caption'),
      GenreSpotlight(
        name: capitalized(name),
        share: context.t('wrapped.genre.share', {'value': share(percent)}),
        message: context.t(genreMessage(name, data.genres.length > 1 ? data.genres[1].$1 : null)),
        photos: [
          for (final artist in data.genreArtists[name] ?? const <Ranked>[])
            (size) => GestureDetector(
                  onTap: () => _open(DetailTarget.ranked(DetailKind.artist, artist)),
                  child: ArtworkImage.artist(artist: artist.artist, size: size),
                ),
        ],
        others: [
          for (final (other, value) in data.genres.skip(1).take(2)) (capitalized(other), value, share(value)),
        ],
      ),
    ];
  }

  /// The period on one card in the theme's own way (api/wrapped_ends.py): a record's back sleeve, a backstage
  /// pass, a newspaper's front page or a star chart
  List<Widget> _closing(BuildContext context, WrappedData data) {
    final summary = data.summary;
    if (data.artists.isEmpty) return const [];
    final genre = data.genres.isEmpty ? null : capitalized(data.genres.first.$1);
    final line = [
      context.plays(summary.plays),
      context.t('wrapped.poster.tracks', {'count': context.number(summary.tracks)}),
      context.t('wrapped.poster.artists', {'count': context.number(summary.artists)}),
    ].join('  ·  ');
    EndRow song(Ranked row) => (
          name: row.title,
          artist: row.subtitle,
          plays: context.number(row.plays),
          open: () => _open(DetailTarget.ranked(DetailKind.track, row)),
        );
    EndRow artist(Ranked row) =>
        (name: row.title, artist: '', plays: context.number(row.plays), open: () => _open(DetailTarget.ranked(DetailKind.artist, row)));
    Widget Function(double size) photo(Ranked row) =>
        (size) => ArtworkImage.artist(artist: row.artist, size: size, round: false);
    final star = data.artists.first;
    final start = data.range.start;
    final minutes = summary.minutes > 0
        ? context.t('wrapped.pass.time', {'minutes': context.number(summary.minutes)})
        : context.plays(summary.plays);
    if (_autumn) {
      return [
        AuLetter(
          title: context.t('wrapped.letter.title', {'month': context.dateFormat('MMMM').format(start)}),
          artistsTitle: _upper(context.t('wrapped.finale.artists')),
          songsTitle: _upper(context.t('wrapped.finale.songs')),
          artists: [for (final row in data.artists) artist(row)],
          songs: [for (final row in data.tracks) song(row)],
          minutesCaption: _upper(context.t('wrapped.bloom.minutes')),
          minutes: summary.minutes > 0 ? context.number(summary.minutes) : context.plays(summary.plays),
          genreCaption: _upper(context.t(_of('wrapped.genre'))),
          genre: genre ?? '',
          line: line,
        ),
      ];
    }
    if (_summer) {
      return [
        SuVacation(
          from: context.t('wrapped.vacation.from', {'month': context.dateFormat('MMMM').format(start)}),
          love: context.t('wrapped.vacation.love'),
          artistsTitle: _upper(context.t('wrapped.finale.artists')),
          songsTitle: _upper(context.t('wrapped.finale.songs')),
          artists: [for (final row in data.artists) artist(row)],
          songs: [for (final row in data.tracks) song(row)],
          minutesCaption: _upper(context.t('wrapped.bloom.minutes')),
          minutes: summary.minutes > 0 ? context.number(summary.minutes) : context.plays(summary.plays),
          genreCaption: _upper(context.t(_of('wrapped.genre'))),
          genre: genre ?? '',
          line: line,
        ),
      ];
    }
    if (_spring) {
      return [
        SpPopup(
          title: context.t('wrapped.popup.title'),
          period: _upper(context.t('wrapped.popup.period', {'period': _periodName(context)})),
          artistsTitle: _upper(context.t('wrapped.finale.artists')),
          songsTitle: _upper(context.t('wrapped.finale.songs')),
          artists: [for (final row in data.artists) artist(row)],
          songs: [for (final row in data.tracks) song(row)],
          minutesCaption: _upper(context.t('wrapped.poster.minutes')),
          minutes: summary.minutes > 0 ? context.number(summary.minutes) : context.plays(summary.plays),
          genreCaption: _upper(context.t(_of('wrapped.genre'))),
          genre: genre ?? '',
          line: line,
        ),
      ];
    }
    if (_newYear) {
      return [
        NyFinale(
          year: '${start.year + 1}',
          text: context.t('wrapped.finale.text', {'year': '${start.year}'}),
          artistsTitle: _upper(context.t('wrapped.finale.artists')),
          songsTitle: _upper(context.t('wrapped.finale.songs')),
          artists: [for (final row in data.artists) artist(row)],
          songs: [for (final row in data.tracks) song(row)],
          minutesCaption: context.t('wrapped.poster.minutes'),
          minutes: summary.minutes > 0 ? context.number(summary.minutes) : context.plays(summary.plays),
          genreCaption: context.t(_of('wrapped.genre')),
          genre: genre ?? '',
          line: line,
        ),
      ];
    }
    if (_stage) {
      return [
        EndPass(
          head: _upper(context.t('wrapped.pass.head')),
          tour: _upper(_year
              ? context.t('wrapped.ticket.tour.year', {'year': '${start.year}'})
              : context.t('wrapped.ticket.tour', {'month': context.dateFormat('MMMM').format(start), 'year': '${start.year}'})),
          badge: _upper(context.t('wrapped.pass.badge')),
          starLabel: _upper(context.t('wrapped.pass.star')),
          starPhoto: photo(star),
          starName: star.title,
          starPlays: context.plays(star.plays),
          openStar: () => _open(DetailTarget.ranked(DetailKind.artist, star)),
          lineupLabel: _upper(context.t('wrapped.pass.lineup')),
          lineup: [for (final row in data.artists.skip(1)) (photo(row), artist(row))],
          setlistLabel: _upper(context.t('wrapped.pass.setlist')),
          setlist: [for (final row in data.tracks) song(row)],
          minutesLabel: _upper(context.t('wrapped.pass.minutes')),
          minutes: minutes,
          genre: genre == null ? '' : nameUpper(genre),
          line: line,
        ),
      ];
    }
    if (_analog) {
      final race = data.raceTop.isEmpty || data.raceTop.last == 0 ? null : raceOf(data.raceTop, data.raceRunner);
      final period = _year ? '.year' : '';
      final name = {'name': star.title};
      final headline = race == null
          ? context.t('wrapped.news.top$period', name)
          : switch (race.kind) {
              RaceKind.late => race.passed == data.raceTop.length - 1
                  ? context.t('wrapped.news.late.last$period', name)
                  : context.t('wrapped.news.late', name),
              RaceKind.never => context.t('wrapped.news.never$period', name),
              RaceKind.lead => race.changes >= 2 ? context.t('wrapped.news.swaps', name) : context.t('wrapped.news.early', name),
            };
      final sentence = _raceWords(context, data)?.$2;
      return [
        EndNewspaper(
          name: context.t('wrapped.news.name'),
          date: _upper(context.dateFormat('d MMMM y').format(data.range.end)),
          issue: _upper(context.t('wrapped.news.issue', {'period': _periodName(context)})),
          price: summary.minutes > 0 ? _upper(context.t('wrapped.news.price', {'minutes': context.number(summary.minutes)})) : '',
          headline: headline,
          photo: photo(star),
          openPhoto: () => _open(DetailTarget.ranked(DetailKind.artist, star)),
          caption: sentence == null || sentence.isEmpty ? context.plays(star.plays) : sentence,
          songsTitle: _upper(context.t('wrapped.news.songs')),
          artistsTitle: _upper(context.t('wrapped.news.artists')),
          songs: [for (final row in data.tracks) song(row)],
          artists: [for (final row in data.artists) artist(row)],
          numberTitle: _upper(context.t(_year ? 'wrapped.news.number.year' : 'wrapped.news.number')),
          number: minutes,
          weatherTitle: _upper(context.t('wrapped.news.weather')),
          weather: genre ?? '',
          weatherText: genre == null
              ? ''
              : context.t('wrapped.genre.share', {'value': context.t('stats.percent', {'value': data.genres.first.$2})}),
          line: line,
        ),
      ];
    }
    if (_sky) {
      return [
        EndStarMap(
          title: _upper(context.t('wrapped.stars.title', {'period': _periodName(context)})),
          text: context.t('wrapped.stars.text', {'count': context.number(summary.artists)}),
          stars: [
            for (final row in data.artists)
              (
                name: row.title,
                plays: context.plays(row.plays),
                size: ((3 + 5 * row.plays / star.plays) * 10).round() / 10,
                open: () => _open(DetailTarget.ranked(DetailKind.artist, row)),
              ),
          ],
          dim: summary.artists - data.artists.length,
          songsTitle: _upper(context.t('wrapped.stars.songs')),
          songs: [for (final row in data.tracks) song(row)],
          minutesCaption: context.t('wrapped.poster.minutes'),
          minutes: summary.minutes,
          number: context.number,
          genreCaption: context.t(_of('wrapped.genre')),
          genre: genre ?? '',
        ),
      ];
    }
    return [
      EndSleeve(
        label: _upper(context.t('wrapped.sleeve.label')),
        code: _year
            ? 'SL-${start.year}'
            : 'SL-${(start.year % 100).toString().padLeft(2, '0')}${start.month.toString().padLeft(2, '0')}',
        title: _upper(_periodName(context)).split(' '),
        line: line,
        aTitle: _upper(context.t('wrapped.sleeve.a')),
        bTitle: _upper(context.t('wrapped.sleeve.b')),
        a: [for (final row in data.tracks) song(row)],
        b: [for (final row in data.artists) artist(row)],
        notes: [
          if (summary.minutes > 0) (context.t('wrapped.sleeve.time'), context.minutes(summary.minutes)),
          if (genre != null) (context.t('wrapped.sleeve.genre'), genre),
        ],
      ),
    ];
  }
}

/// How a slide's parts come in
enum _Entrance { rise, zoom, spin, fromLeft, fromRight, pop }

/// A slide's parts come in one after another when it first shows, each slide in its own way
class _Slide extends StatefulWidget {
  final _Entrance entrance;
  final List<Widget> child;

  /// Behind the slide's parts, filling it and reaching [reach] higher, up behind the bars, and [reachBelow] lower, to
  /// the bottom of the screen (the first slide's wall of covers)
  final Widget? background;
  final double reach;
  final double reachBelow;

  const _Slide(
      {super.key, required this.entrance, required this.child, this.background, this.reach = 0, this.reachBelow = 0});

  @override
  State<_Slide> createState() => _SlideState();
}

class _SlideState extends State<_Slide> with SingleTickerProviderStateMixin {
  static const _part = 520;
  static const _step = 120;

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    final total = _part + _step * (widget.child.length - 1).clamp(0, 20);
    _controller = AnimationController(vsync: this, duration: Duration(milliseconds: total))..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _enter(Widget part, int index) {
    final total = _controller.duration!.inMilliseconds;
    final start = (index * _step / total).clamp(0.0, 1.0);
    final end = ((index * _step + _part) / total).clamp(0.0, 1.0);
    Animation<double> curve(Curve curve) =>
        CurvedAnimation(parent: _controller, curve: Interval(start, end, curve: curve));
    Widget slide(Offset from) => SlideTransition(
        position: Tween(begin: from, end: Offset.zero).animate(curve(Curves.easeOutCubic)), child: part);
    Widget scale(double from, Curve how, Widget child) =>
        ScaleTransition(scale: Tween(begin: from, end: 1.0).animate(curve(how)), child: child);
    final moved = switch (widget.entrance) {
      _Entrance.rise => slide(const Offset(0, 0.25)),
      _Entrance.fromLeft => slide(const Offset(-0.35, 0)),
      _Entrance.fromRight => slide(const Offset(0.35, 0)),
      _Entrance.zoom => scale(0.6, Curves.easeOutBack, part),
      _Entrance.pop => scale(0.3, Curves.elasticOut, part),
      // The caption drops in, the picture turns in, the rest rises
      _Entrance.spin => index == 1
          ? RotationTransition(
              turns: Tween(begin: -0.08, end: 0.0).animate(curve(Curves.easeOutBack)),
              child: scale(0.5, Curves.easeOutBack, part))
          : slide(Offset(0, index == 0 ? -0.4 : 0.25)),
    };
    return FadeTransition(opacity: curve(Curves.easeOut), child: moved);
  }

  @override
  Widget build(BuildContext context) {
    final parts = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final (index, part) in widget.child.indexed) _enter(part, index)],
        ),
      ),
    );
    final background = widget.background;
    if (background == null) return parts;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -widget.reach,
          left: 0,
          right: 0,
          bottom: -widget.reachBelow,
          child: FadeTransition(opacity: CurvedAnimation(parent: _controller, curve: Curves.easeOut), child: background),
        ),
        parts,
      ],
    );
  }
}
