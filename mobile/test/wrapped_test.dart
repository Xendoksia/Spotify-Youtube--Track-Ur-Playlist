import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/screens/listening/wrapped_screen.dart';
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
