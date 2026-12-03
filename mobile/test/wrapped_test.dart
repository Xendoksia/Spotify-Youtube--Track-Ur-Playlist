import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/screens/listening/wrapped_scene.dart';
import 'package:playlist_tracker/screens/listening/wrapped_screen.dart';
import 'package:playlist_tracker/screens/listening/wrapped_sky.dart';
import 'package:shared_preferences/shared_preferences.dart';

Play play(String artist, String name, DateTime at) => Play(
      uid: '$artist|$name|$at',
      deviceId: 'pc',
      playedAt: at,
      artist: artist,
      name: name,
      album: 'Album',
      msPlayed: 180000,
    );

void main() {
  // The box turns the phone's notification off through a platform channel
  TestWidgetsFlutterBinding.ensureInitialized();
  final october = [
    play('Old', 'Song', DateTime(2026, 10, 3, 20)),
  ];
  final november = [
    play('Band', 'One', DateTime(2026, 11, 2, 21)),
    play('Band', 'One', DateTime(2026, 11, 2, 21, 30)),
    play('Band', 'Two', DateTime(2026, 11, 5, 9)),
    play('Old', 'Song', DateTime(2026, 11, 7, 21)),
  ];
  final month = periodRange(Period.month, 0, DateTime(2026, 11, 20));

  test('the month in review counts the month\'s plays, its busiest day and hour and what was new', () {
    final data = WrappedData.of([...october, ...november], month);
    expect(data.summary.plays, 4);
    expect(data.summary.minutes, 12);
    expect(data.tracks.first.title, 'One');
    expect(data.artists.first.title, 'Band');
    expect(data.busiest, (DateTime(2026, 11, 2), 2));
    expect(data.daysListened, 3);
    expect(data.hours[21], 3);
    expect(data.discoveredTracks.map((d) => d.row.title), ['One', 'Two']);
    expect(data.discoveredArtists.map((d) => d.row.title), ['Band']);
    expect(data.firstMonth, isFalse);
    expect(WrappedData.of(november, month).firstMonth, isTrue);
  });

  test('the race of the top two artists runs day by day and tells how the lead went', () {
    final data = WrappedData.of([...october, ...november, play('Old', 'Other', DateTime(2026, 11, 30, 10))], month);
    expect(data.artists.map((a) => a.title), ['Band', 'Old']);
    expect(data.raceTop.length, 30);
    expect((data.raceTop[0], data.raceTop[1], data.raceTop[4], data.raceTop.last), (0, 2, 3, 3));
    expect((data.raceRunner[6], data.raceRunner.last), (1, 2));
    // November 2026: Three Days Grace ahead nearly all month, Linkin Park on top only on the 30th
    final late = raceOf([3, 5, 9, 20, 30, 76, 85], [3, 10, 16, 35, 50, 83, 84]);
    expect((late.kind, late.passed, late.diff), (RaceKind.late, 6, 1));
    final never = raceOf([0, 2, 5, 9], [0, 1, 3, 4]);
    expect((never.kind, never.runnerDays, never.diff), (RaceKind.never, 0, 5));
    final tie = raceOf([1, 3, 4, 6, 8], [2, 3, 5, 5, 6]);
    expect((tie.kind, tie.passed, tie.changes, tie.runnerDays), (RaceKind.late, 3, 1, 3));
    final swaps = raceOf([2, 2, 5, 5, 9, 12], [1, 4, 4, 7, 7, 8]);
    expect((swaps.kind, swaps.changes, swaps.passed), (RaceKind.lead, 4, 4));
  });

  test('the music ID card comes from the years of the songs', () {
    final data = WrappedData.of(november, month, years: {'band|one': 2015, 'band|two': 2015, 'old|song': 1990});
    expect((data.age.median, data.age.topDecade, data.age.oldest?.title), (2015, 2010, 'Song'));
    expect(WrappedData.of(november, month).age.median, isNull);
  });

  test('the theme turns month by month as on the desktop', () {
    String month(int y, int m) => themeOf(DateRange(DateTime(y, m), DateTime(y, m + 1)));
    expect([month(2026, 8), month(2026, 10), month(2026, 11), month(2026, 12)], ['sky', 'stage', 'analog', 'sky']);
    // September, whose summary opens on the first of October, has the autumn's look
    expect(month(2026, 9), 'autumn');
    // The year's summary always has the New Year's look
    expect(themeOf(DateRange(DateTime(2026), DateTime(2027))), 'newyear');
    expect(themeOf(DateRange(DateTime(2027), DateTime(2028))), 'newyear');
  });

  test('every year has the same themes as on the desktop', () {
    // The turn of four comes back to its start every year, the seasons in place of their months (the user's table of
    // 2026-12-03, as the desktop app's test_every_year_has_the_same_themes)
    const table = ['classic', 'stage', 'spring', 'sky', 'classic', 'summer', 'analog', 'sky', 'autumn', 'stage', 'analog', 'sky'];
    for (final year in [2026, 2027, 2030]) {
      expect([for (var m = 1; m <= 12; m++) themeOf(DateRange(DateTime(year, m), DateTime(year, m + 1)))], table);
    }
  });

  test('the top five tell what the desktop app tells', () {
    List<Ranked> rows(List<int> plays, [List<String>? artists]) => [
          for (final (i, p) in plays.indexed)
            Ranked('k$i', 'S$i', '', p, 0, artist: (artists ?? ['A', 'B', 'C', 'D', 'E'])[i]),
        ];
    final unrivalled = tracksStory(rows([46, 26, 19, 19, 17]))!;
    expect((unrivalled.kind, unrivalled.diff), ('unrivalled', 20));
    expect(tracksStory(rows([20, 19, 10]))!.kind, 'close');
    expect(tracksStory(rows([20, 20, 10]))!.kind, 'tie');
    final owned = tracksStory(rows([20, 15, 12, 11, 9], ['X', 'X, Y', 'Z', 'X', 'W']))!;
    expect((owned.kind, owned.count, owned.artist), ('owned', 3, 'X'));
    expect(tracksStory(rows([20, 15, 12, 11, 9])), isNull);
    expect(tiesOf(rows([46, 26, 19, 19, 17])), {2, 3});
    final photo = artistsStory(rows([85, 84, 79, 68, 48]))!;
    expect((photo.kind, photo.diff), ('photo', 6));
    expect(artistsStory(rows([90, 50, 40]))!.kind, 'clear');
    expect(artistsStory(rows([90, 80, 40])), isNull);
    final snuff = Ranked('s', 'Snuff', '', 46, 0);
    final love = artistNote(48, 3, snuff, false);
    expect((love.$1, love.$2['song'], love.$2['count']), ('one_song', 'Snuff', 46));
    expect(artistNote(84, 24, Ranked('g', 'Gone Forever', '', 7, 0), true).$1, 'widest');
    final best = artistNote(79, 13, Ranked('s', 'Sign Of Life', '', 26, 0), false);
    expect((best.$1, best.$2['song']), ('best', 'Sign Of Life'));
  });

  test('the stage theme reads the hours and writes capitals as the desktop app', () {
    const hours = [14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 12, 32, 124, 91, 66, 45, 108, 151, 142, 120, 15, 8, 19, 9];
    expect(flatRun(hours), (1, 10));
    expect(flatRun(List.filled(24, 1)), isNull);
    expect(busiestWindow(hours), (14, 632));
    expect(busiestDayPart(hours), ('afternoon', 12, 585));
    expect(busiestDayPart([...List.filled(6, 5), ...List.filled(18, 0)]), ('night', 0, 30));
    // The sky theme's rules, the same numbers as the desktop app's tests (test_wrapped_scene.py)
    expect(bubbleSizes([46, 26, 19, 19, 17]), [170.0, 127.8, 109.3, 109.3, 103.3]);
    expect(bubbleSizes([10, 10]), [147.1, 147.1]);
    expect(orbitRadius(0), 92.0);
    expect(orbitRadius(1), 108.0);
    expect(orbitRadius(500), 176.0);
    expect(orbitSpot(0, 1), (283.3, 177.0));
    expect(weathersOf(['metal', 'metal', 'rock', 'metal', 'metal']), ['storm', 'rain', 'wind', 'fog', 'lightning']);
    expect(weathersOf(['latin', 'latin', 'latin']), ['hot', 'sun', 'hot']);
    expect(albumTitle('Meteora (Bonus Edition)'), 'Meteora');
    expect(albumTitle('Meteora 20th Anniversary Edition'), 'Meteora');
    expect(albumTitle('From Zero (Deluxe Edition)'), 'From Zero');
    expect(albumTitle('One - Remastered'), 'One');
    expect(albumTitle('(Untitled)'), '(Untitled)');
    expect(nameUpper('Linkin Park'), 'LINKIN PARK');
    expect(nameUpper('Kurşuni Renkler'), 'KURŞUNİ RENKLER');
    expect(upperIn('tr', 'teşekkürler, yine bekleriz'), 'TEŞEKKÜRLER, YİNE BEKLERİZ');
    expect(upperIn('en', 'main stage'), 'MAIN STAGE');
  });

  test('a summary is there only on the first day of a month from 10:00, never at midnight', () {
    expect(wrappedShowing(DateTime(2026, 12, 1, 0, 5)), isFalse);
    expect(wrappedShowing(DateTime(2026, 12, 1, 9, 59)), isFalse);
    expect(wrappedShowing(DateTime(2026, 12, 1, 10)), isTrue);
    expect(wrappedShowing(DateTime(2026, 12, 1, 23, 59)), isTrue);
    expect(wrappedShowing(DateTime(2026, 12, 2, 10)), isFalse);
  });

  test('the box keeps a summary for the rest of its day, new until it is opened', () async {
    SharedPreferences.setMockInitialValues({});
    final inbox = WrappedInbox.instance;
    final december = [play('Band', 'One', DateTime(2026, 12, 20, 21))];
    final all = [...october, ...november, ...december];
    await inbox.update(all, DateTime(2026, 12, 1, 0, 30));
    expect(inbox.items, isEmpty);
    await inbox.update(all, DateTime(2026, 12, 1, 10));
    expect(inbox.items.map((r) => r.start), [DateTime(2026, 11)]);
    await inbox.update(all, DateTime(2026, 12, 2, 0, 1));
    expect(inbox.items, isEmpty);
    // In January the year's first, then its last month
    await inbox.update(all, DateTime(2027, 1, 1, 11));
    expect(inbox.items.map((r) => (r.start, isYear(r))), [(DateTime(2026), true), (DateTime(2026, 12), false)]);
    expect(WrappedData.of(all, inbox.items.first).summary.plays, 6);
    expect(inbox.unseen, 2);
    await inbox.seen(inbox.items.first);
    expect(inbox.items.length, 2);
    expect((inbox.isSeen(inbox.items.first), inbox.unseen), (true, 1));
    await inbox.update(all, DateTime(2027, 1, 1, 23, 59));
    expect((inbox.items.length, inbox.unseen), (2, 1));
    // Opening another month's summary leaves the box as it is
    await inbox.seen(periodRange(Period.month, 0, DateTime(2026, 11, 3)));
    expect(inbox.unseen, 1);
    // Gone the next day, seen or not
    await inbox.update(all, DateTime(2027, 1, 2, 0, 1));
    expect(inbox.items, isEmpty);
    // A month without plays has none
    await inbox.update(all, DateTime(2027, 2, 1, 10));
    expect(inbox.items, isEmpty);
  });

  test('a notification names a month or a year', () {
    expect(WrappedNotice.range('2026-10')?.start, DateTime(2026, 10));
    expect(WrappedNotice.range('2026-12')?.end, DateTime(2027));
    final year = WrappedNotice.range('2026')!;
    expect((year.start, year.end, isYear(year)), (DateTime(2026), DateTime(2027), true));
    expect(WrappedNotice.range('x'), isNull);
  });

  test('the notification is told which months since the start of last year have plays', () async {
    SharedPreferences.setMockInitialValues({});
    await WrappedNotice.remember([...october, ...november], DateTime(2026, 11, 20));
    expect((await SharedPreferences.getInstance()).getString('PLAY_MONTHS'), '2026-10,2026-11');
    await WrappedNotice.remember([...october, ...november], DateTime(2028, 1, 1));
    expect((await SharedPreferences.getInstance()).getString('PLAY_MONTHS'), '');
  });
}
