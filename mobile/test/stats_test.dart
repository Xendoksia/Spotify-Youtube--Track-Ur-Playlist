import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/stats.dart';

Play play(String artist, String name, DateTime at, {int minutes = 3, String album = 'Album', String? device}) => Play(
  uid: '$artist|$name|$at',
  deviceId: device ?? 'pc',
  deviceName: device,
  playedAt: at,
  artist: artist,
  name: name,
  album: album,
  msPlayed: minutes * 60000,
);

void main() {
  test('a track climbs among all tracks as it is played', () {
    Play play(String name, String at) => Play(
      uid: 'u',
      deviceId: 'd',
      playedAt: DateTime.parse(at),
      artist: 'A',
      name: name,
      album: '',
      msPlayed: 200000,
    );
    final plays = [
      play('One', '2026-11-02 10:00'),
      play('One', '2026-11-02 11:00'),
      play('Two', '2026-11-03 10:00'),
      play('Two', '2026-11-04 10:00'),
      play('Two', '2026-11-04 11:00'),
    ];
    final (points, daily) = journeyOf(plays, plays[2].trackKey, DateTime(2026, 11, 4, 20));
    expect(daily, isTrue);
    expect([for (final p in points) (p.rank, p.plays)], [(2, 1), (1, 3)]);
  });

  test('a play both the computer and the phone recorded counts once, keeping the computer play', () {
    Play at(String uid, String source, String name, int minute) => Play(
      uid: uid,
      deviceId: source,
      playedAt: DateTime(2026, 11, 21, 12, minute),
      artist: 'Band',
      name: name,
      album: '',
      msPlayed: 200000,
      source: source,
    );
    final plays = [
      at('phone', 'android', 'Song', 1),
      at('pc', 'local', 'Song', 0),
      // Too far apart (more than the length plus three minutes): two plays
      at('later', 'android', 'Song', 20),
      // Another song at the same time, and the same song twice on one device
      at('other', 'android', 'Other', 0),
      at('again', 'local', 'Song', 2),
    ];
    expect(withoutDuplicates(plays).map((p) => p.uid), ['pc', 'later', 'other', 'again']);
  });

  group('keys', () {
    test('case and spacing do not make a different track', () {
      expect(play('The  Band', 'Song', DateTime(2026)).trackKey, play('the band', 'SONG ', DateTime(2026)).trackKey);
    });

    test('times are written like the desktop app writes them', () {
      expect(utcStamp(DateTime.utc(2026, 11, 7, 9, 5, 3, 397, 814)), '2026-11-07T09:05:03.397814Z');
      expect(utcStamp(DateTime.utc(2026, 1, 2)), '2026-01-02T00:00:00.000000Z');
    });
  });

  group('periods', () {
    final now = DateTime(2026, 11, 7, 15, 30); // a Saturday

    test('a week starts on Monday', () {
      final range = periodRange(Period.week, 0, now);
      expect(range.start, DateTime(2026, 11, 2));
      expect(range.end, DateTime(2026, 11, 9));
      expect(periodRange(Period.week, 1, now).start, DateTime(2026, 10, 26));
    });

    test('without Premium the statistics reach the last 12 months, with it all the way', () {
      expect(historyFloor(null, now), isNull);
      final floor = historyFloor(365, now)!;
      expect(floor, DateTime(2025, 11, 7));
      final plays = [
        play('A', 'Old', DateTime(2025, 11, 6, 23)),
        play('A', 'Kept', DateTime(2025, 11, 7, 9)),
        play('A', 'New', DateTime(2026, 11, 1)),
      ];
      expect(withinReach(plays, floor).map((p) => p.name), ['Kept', 'New']);
      expect(withinReach(plays, null), hasLength(3));
    });

    test('days picked by hand compare with as many days before and are drawn by their length', () {
      final picked = DateRange(DateTime(2026, 11, 4), DateTime(2026, 11, 21));
      final previous = before(picked);
      expect(previous.start, DateTime(2026, 10, 18));
      expect(previous.end, DateTime(2026, 11, 4));
      expect(drawnAs(DateRange(DateTime(2026, 11, 24), DateTime(2026, 11, 28))), Period.week);
      expect(drawnAs(picked), Period.month);
      expect(drawnAs(DateRange(DateTime(2026, 6, 1), DateTime(2026, 12, 1))), Period.year);
      // Its months, not the whole year's
      expect(buckets(Period.year, DateRange(DateTime(2026, 6, 1), DateTime(2026, 12, 1)), []).length, 6);
    });

    test('months go back across years', () {
      final range = periodRange(Period.month, 11, now);
      expect(range.start, DateTime(2025, 12));
      expect(range.end, DateTime(2026, 1));
    });

    test('a year and all time', () {
      expect(periodRange(Period.year, 1, now).start, DateTime(2025));
      expect(periodRange(Period.all, 0, now).end, DateTime(2026, 11, 8));
    });
  });

  group('statistics', () {
    final plays = [
      play('A', 'One', DateTime(2026, 11, 2, 10)),
      play('a', 'one', DateTime(2026, 11, 3, 10)),
      play('B', 'Two', DateTime(2026, 11, 4, 10), minutes: 4, album: ''),
      play('C', 'Three', DateTime(2026, 11, 5, 10)),
    ];

    test('the summary counts plays, minutes and different tracks and artists', () {
      final summary = Summary.of(plays);
      expect([summary.plays, summary.minutes, summary.tracks, summary.artists], [4, 13, 3, 3]);
    });

    test('top lists order by plays, then by listening time, then by the latest play', () {
      expect(topTracks(plays).map((r) => (r.title, r.plays)), [('One', 2), ('Two', 1), ('Three', 1)]);
      expect(topArtists(plays, limit: 2).map((r) => r.title), ['A', 'B']);
      final even = [...plays, play('D', 'Four', DateTime(2026, 11, 1, 10), minutes: 4)];
      expect(topTracks(even).map((r) => r.title), ['One', 'Two', 'Four', 'Three']);
    });

    test('plays without an album are left out of the top albums', () {
      expect(topAlbums(plays).map((r) => r.subtitle), ['A', 'C']);
    });

    test('a week has a bar for each day', () {
      final range = periodRange(Period.week, 0, DateTime(2026, 11, 7));
      final bars = buckets(Period.week, range, plays);
      expect(bars.length, 7);
      expect(bars.map((b) => b.minutes), [3, 3, 4, 3, 0, 0, 0]);
    });

    test('a year has a bar for each month and all time one for each year', () {
      final now = DateTime(2026, 11, 7);
      expect(buckets(Period.year, periodRange(Period.year, 0, now), plays).length, 12);
      final years = buckets(Period.all, periodRange(Period.all, 0, now), [
        ...plays,
        play('D', 'Old', DateTime(2024, 5)),
      ]);
      expect(years.map((b) => b.start.year), [2024, 2025, 2026]);
    });

    test('recent plays are grouped by day, newest first', () {
      final days = byDay([...plays, play('D', 'Late', DateTime(2026, 11, 5, 22))]);
      expect(days.first.key, DateTime(2026, 11, 5));
      expect(days.first.value.map((p) => p.name), ['Late', 'Three']);
    });

    test('plays are counted per device', () {
      final counts = playsPerDevice([...plays, play('D', 'Phone', DateTime(2026), device: 'Pixel')]);
      expect(counts.first, isA<MapEntry<String, int>>().having((e) => e.value, 'plays', 4));
      expect(counts.last.key, 'Pixel');
    });
  });

  group('rank changes', () {
    final now = DateTime(2026, 11, 20);

    test('compare with the whole previous month', () {
      final all = [
        play('A', 'One', DateTime(2026, 9, 5)),
        play('A', 'Two', DateTime(2026, 10, 1)),
        play('A', 'Two', DateTime(2026, 10, 2)),
        play('A', 'One', DateTime(2026, 10, 3)),
        play('A', 'One', DateTime(2026, 11, 1)),
        play('A', 'One', DateTime(2026, 11, 2)),
        play('A', 'Two', DateTime(2026, 11, 3)),
        play('A', 'Old', DateTime(2026, 11, 4)),
        play('A', 'New', DateTime(2026, 11, 5)),
      ];
      final change = rankChanges(all, Period.month, 0, now, trackKeyOf);
      final key = play('A', 'One', now).trackKey;
      expect(change(key, 1)!.kind, ChangeKind.up);
      expect(change(key, 1)!.count, 1);
      expect(change(play('A', 'Two', now).trackKey, 2)!.kind, ChangeKind.down);
      expect(change(play('A', 'New', now).trackKey, 3)!.kind, ChangeKind.fresh);
    });

    test('one heard before the previous period is back', () {
      final all = [
        play('A', 'Old', DateTime(2026, 9, 5)),
        play('A', 'Other', DateTime(2026, 10, 5)),
        play('A', 'Old', DateTime(2026, 11, 5)),
      ];
      final change = rankChanges(all, Period.month, 0, now, trackKeyOf);
      expect(change(play('A', 'Old', now).trackKey, 1)!.kind, ChangeKind.back);
    });

    test('new and back are not told apart before the previous period was recorded in full', () {
      final all = [play('A', 'Other', DateTime(2026, 10, 15)), play('A', 'One', DateTime(2026, 11, 5))];
      final change = rankChanges(all, Period.month, 0, now, trackKeyOf);
      expect(change(play('A', 'One', now).trackKey, 1), isNull);
    });

    test('same place, and nothing for all time', () {
      final all = [play('A', 'One', DateTime(2026, 10, 1)), play('A', 'One', DateTime(2026, 11, 1))];
      expect(
        rankChanges(all, Period.month, 0, now, trackKeyOf)(play('A', 'One', now).trackKey, 1)!.kind,
        ChangeKind.same,
      );
      expect(rankChanges(all, Period.all, 0, now, trackKeyOf)(play('A', 'One', now).trackKey, 1), isNull);
    });
  });

  group('detail pages', () {
    test('a target finds its own plays, case and spacing aside', () {
      final all = [
        play('Band', 'One', DateTime(2026, 11, 1), album: 'Record'),
        play('band ', 'ONE', DateTime(2026, 11, 2), album: 'record'),
        play('Band', 'Two', DateTime(2026, 11, 3), album: 'Record'),
        play('Other', 'One', DateTime(2026, 11, 4), album: 'Record'),
      ];
      expect(DetailTarget.track(all.first).playsIn(all), hasLength(2));
      expect(DetailTarget.artist('BAND').playsIn(all), hasLength(3));
      expect(DetailTarget.album('Band', 'Record').playsIn(all), hasLength(3));
      final top = topAlbums(all).first;
      expect(DetailTarget.ranked(DetailKind.album, top).playsIn(all), hasLength(3));
    });

    test('totals over all time', () {
      final detail = Detail.of([
        play('A', 'One', DateTime(2026, 11, 3), minutes: 4),
        play('A', 'One', DateTime(2026, 11, 1), minutes: 2),
      ])!;
      expect(
        (detail.plays, detail.minutes, detail.first, detail.last),
        (2, 6, DateTime(2026, 11, 1), DateTime(2026, 11, 3)),
      );
      expect(Detail.of([]), isNull);
    });

    test('the chart covers at least two weeks by day, and goes by month after 62 days', () {
      final now = DateTime(2026, 11, 8, 12);
      final (recent, daily) = detailBuckets([play('A', 'One', DateTime(2026, 11, 7))], now);
      expect(daily, isTrue);
      expect(recent, hasLength(14));
      expect(recent.last.start, DateTime(2026, 11, 8));
      expect(recent[recent.length - 2].plays, 1);
      final (old, byDay) = detailBuckets([play('A', 'One', DateTime(2026, 6, 15))], now);
      expect(byDay, isFalse);
      expect(old.first.start, DateTime(2026, 6));
      expect(old, hasLength(6));
      expect(old.first.plays, 1);
    });

    test("an album's tracks follow the track list, version notes aside, and unlisted played ones come after", () {
      final plays = [
        play('A', 'Two - Remastered', DateTime(2026, 11, 1)),
        play('A', 'Two - Remastered', DateTime(2026, 11, 2)),
        play('A', 'Bonus', DateTime(2026, 11, 3)),
      ];
      final rows = albumTracks(plays, [('One', 180000), ('Two', 200000)]);
      expect(rows.map((r) => (r.title, r.played?.plays)), [('One', null), ('Two', 2), ('Bonus', 1)]);
      expect(albumTracks(plays, null).map((r) => r.title), ['Two - Remastered', 'Bonus']);
    });
  });

  group('comparing periods', () {
    test('a running month is compared with the same stretch of the previous one', () {
      final now = DateTime(2026, 11, 8, 12);
      final plays = [
        play('A', 'One', DateTime(2026, 11, 2)),
        play('A', 'One', DateTime(2026, 10, 3)),
        play('A', 'Two', DateTime(2026, 10, 5)),
        play('B', 'Late', DateTime(2026, 10, 20)),
      ];
      final before = previousSummary(plays, Period.month, 0, now)!;
      expect((before.plays, before.tracks, before.artists), (2, 2, 1));
      expect(previousSummary(plays, Period.month, 1, now)!.plays, 0);
      expect(previousSummary(plays, Period.all, 0, now), isNull);
    });

    test('the change is in whole percent, none without anything before', () {
      expect(percentChange(150, 100), 50);
      expect(percentChange(2, 3), -33);
      expect(percentChange(5, 0), isNull);
    });

    test('plays are counted by their local hour', () {
      final hours = playsPerHour([
        play('A', 'One', DateTime(2026, 11, 2, 9, 30)),
        play('A', 'One', DateTime(2026, 11, 3, 9, 5)),
        play('A', 'One', DateTime(2026, 11, 3, 23, 59)),
      ]);
      expect((hours.length, hours[9], hours[23], hours[0]), (24, 2, 1, 0));
    });
  });

  group('discoveries', () {
    final plays = [
      play('A', 'Old', DateTime(2026, 10, 1)),
      play('A', 'Old', DateTime(2026, 11, 3)),
      play('A', 'New', DateTime(2026, 11, 4)),
      play('B', 'Fresh', DateTime(2026, 11, 5)),
      play('B', 'Fresh', DateTime(2026, 11, 6)),
    ];
    final november = DateRange(DateTime(2026, 11), DateTime(2026, 12));

    test('only what was first heard in the period is new, most played first', () {
      expect(newTracks(plays, november).map((d) => (d.row.title, d.row.plays)), [('Fresh', 2), ('New', 1)]);
      final artists = newArtists(plays, november);
      expect(artists.map((d) => (d.row.title, d.tracks, d.at)), [('B', 1, DateTime(2026, 11, 5))]);
    });

    test('forgotten tracks were played often but not lately', () {
      final often = [
        for (var day = 1; day <= 4; day++) play('C', 'Loved', DateTime(2026, 9, day)),
        for (var day = 1; day <= 2; day++) play('C', 'Liked', DateTime(2026, 9, day)),
        for (var day = 1; day <= 3; day++) play('C', 'Recent', DateTime(2026, 11, day)),
      ];
      final rows = forgotten(often, DateTime(2026, 11, 8));
      expect(rows.map((d) => (d.row.title, d.row.plays, d.at)), [('Loved', 4, DateTime(2026, 9, 4))]);
    });
  });

  group('diversity and milestones', () {
    test('the top five artists, different tracks and new tracks are counted', () {
      final plays = [
        play('A', 'Old', DateTime(2026, 10, 1)),
        play('A', 'Old', DateTime(2026, 11, 2)),
        play('A', 'New', DateTime(2026, 11, 3)),
        for (final artist in ['B', 'C', 'D', 'E', 'F']) play(artist, 'Song', DateTime(2026, 11, 4)),
      ];
      final d = Diversity.of(plays, DateRange(DateTime(2026, 11), DateTime(2026, 12)));
      expect((d.plays, d.tracks, d.artists, d.top5, d.fresh), (7, 7, 6, 6, 6));
      expect(share(6, 7), 86);
    });

    test('counts worth marking are found in the order they were reached, newest first', () {
      final plays = [
        for (var i = 0; i < 100; i++)
          play(i < 10 ? 'A' : 'B$i', i < 10 ? 'Hit' : 'Song$i', DateTime(2026, 11, 1, 0, i)),
      ];
      final found = milestones(plays);
      expect(found.first.kind, MilestoneKind.total);
      expect(found.first.count, 100);
      final kinds = found.map((m) => (m.kind, m.count)).toSet();
      expect(
        kinds,
        containsAll([
          (MilestoneKind.artist, 10),
          (MilestoneKind.track, 10),
          (MilestoneKind.met, 10),
          (MilestoneKind.start, 0),
        ]),
      );
      expect(nextTotalStep(100), (250, 150));
      expect(yearBack(DateTime(2028, 2, 29)), DateTime(2027, 2, 28));
    });

    test('the highlights of a track page: most days in a row, best day and days of the week', () {
      expect(
        longestRun([
          for (final d in [1, 2, 3, 5, 6, 9]) DateTime(2026, 11, d, 20),
        ]),
        3,
      );
      expect(longestRun([DateTime(2026, 12, 31, 23), DateTime(2027, 1, 1, 1)]), 2);
      final plays = [
        play('A', 'Song', DateTime(2026, 11, 2, 9)),
        play('A', 'Song', DateTime(2026, 11, 2, 21)),
        play('A', 'Song', DateTime(2026, 11, 7, 9)),
        play('A', 'Song', DateTime(2026, 11, 8, 9)),
        play('A', 'Song', DateTime(2026, 11, 8, 10)),
      ];
      expect(bestDay(plays), (DateTime(2026, 11, 8), 2));
      expect(playsPerWeekday(plays), [2, 0, 0, 0, 0, 1, 2]);
      expect(bestDay([]), isNull);
    });

    test('the part of the day with most plays, none for an even spread', () {
      List<int> hours(Map<int, int> counts) => [for (var hour = 0; hour < 24; hour++) counts[hour] ?? 0];
      expect(dayPart(hours({18: 5, 20: 3, 9: 1})), 'evening');
      expect(dayPart(hours({0: 2, 5: 2, 6: 1})), 'night');
      expect(dayPart(hours({1: 1, 7: 1, 13: 1, 19: 1})), isNull);
      expect(dayPart(List.filled(24, 0)), isNull);
      // Two close parts side by side, the most played hour never left out (as the desktop's tests)
      final snuff = {10: 1, 11: 2, 12: 5, 13: 4, 14: 1, 15: 3, 16: 5, 17: 5, 18: 8, 19: 9, 21: 1, 22: 1, 23: 1};
      expect(dayPart(hours(snuff)), 'afternoon_evening');
      expect(dayPart(hours({1: 4, 22: 3})), 'evening_night');
      expect(dayPart(hours({7: 2, 8: 2, 9: 2, 13: 4})), 'morning_afternoon');
      expect(dayPart(hours({7: 2, 8: 2, 9: 2, 20: 4})), isNull);
    });

    test('this time last year is the same month a year back', () {
      final month = yearAgoMonth(DateTime(2026, 11, 22, 15, 30));
      expect((month.start, month.end), (DateTime(2025, 11), DateTime(2025, 12)));
      expect(month.contains(DateTime(2025, 11, 30, 23, 59)), isTrue);
      expect(month.contains(DateTime(2025, 12)), isFalse);
      expect(yearAgoMonth(DateTime(2026, 12, 5)).end, DateTime(2026));
    });
  });

  group('trend', () {
    test('a month is split into its days up to today', () {
      final now = DateTime(2026, 11, 16, 12);
      final range = periodRange(Period.month, 0, now);
      final plays = [
        play('A', 'One', DateTime(2026, 11, 1, 9)),
        play('A', 'Two', DateTime(2026, 11, 1, 23)),
        play('B', 'Three', DateTime(2026, 11, 16, 8)),
      ];
      final days = trend(Period.month, range, plays, now);
      expect(days.unit, TrendUnit.day);
      expect(days.starts.length, 16);
      expect(days.values.first.plays, 2);
      expect(days.values.first.tracks, 2);
      expect(days.values.last.artists, 1);
      expect(days.values[5].plays, 0);
    });

    test('all time goes by month from the first play, by year past three years', () {
      final now = DateTime(2026, 11, 16);
      final range = periodRange(Period.all, 0, now);
      final months = trend(Period.all, range, [play('A', 'One', DateTime(2026, 3, 5))], now);
      expect(months.unit, TrendUnit.month);
      expect(months.starts.first, DateTime(2026, 3));
      expect(months.starts.length, 9);
      final years = trend(Period.all, range, [play('A', 'One', DateTime(2021, 3, 5))], now);
      expect(years.unit, TrendUnit.year);
      expect(years.starts.length, 6);
      expect(years.values.first.plays, 1);
    });
  });

  test('an artist in capitals takes the spelling of its other plays and deluxe editions count as the album', () {
    final at = DateTime(2026, 12, 12);
    final shown = sameNames([
      play('Linkin Park', 'Faint', at, album: 'Meteora (Bonus Edition)'),
      play('Linkin Park', 'Numb', at, album: 'Meteora 20th Anniversary Edition'),
      play('LINKIN PARK', 'Faint', at, album: 'Meteora (Deluxe Edition)'),
      play('AC/DC', 'Thunderstruck', at, album: 'The Razors Edge'),
    ]);
    expect(shown.map((p) => '${p.artist}|${p.album}'), [
      'Linkin Park|Meteora',
      'Linkin Park|Meteora 20th Anniversary Edition',
      'Linkin Park|Meteora',
      'AC/DC|The Razors Edge',
    ]);
  });

  test('a single counts under its album from the plays or the tracklist, an album under its first artist', () {
    final at = DateTime(2026, 12, 12);
    var n = 0;
    List<Play> many(String artist, String name, String album, int count) =>
        [for (var i = 0; i < count; i++) play(artist, name, at.add(Duration(seconds: n++)), album: album)];
    final plays = <Play>[
      ...many('Linkin Park', 'The Emptiness Machine', 'The Emptiness Machine', 2),
      ...many('Linkin Park', 'Heavy Is the Crown', 'Heavy Is the Crown', 1),
      ...many('Linkin Park', 'Heavy Is the Crown', 'From Zero', 2),
      ...many('Linkin Park', 'Good Things Go', 'From Zero', 3),
      ...many('Linkin Park', 'Numb', '', 1),
      ...many('Linkin Park', 'Numb', 'Meteora', 1),
      ...many('Linkin Park', 'Crawling - Linkin Park', '', 1),
      ...many('Linkin Park', 'One Step Closer', 'Hybrid Theory', 1),
      ...many('Linkin Park', 'Faint', 'Meteora 20th Anniversary Edition', 5),
      ...many('Motionless In White', 'Disguise', 'Disguise', 1),
      ...many('Motionless In White', 'Another Life', 'Disguise', 4),
      ...many('Motionless In White, Skylar Grey', 'R.I.P. (feat. Skylar Grey)', 'R.I.P. (feat. Skylar Grey)', 2),
      ...many('Motionless In White', 'Werewolf', 'Decades', 1),
      ...many('Evanescence', 'Like You - Remastered 2026', 'Lithium (Remastered 2026)', 2),
      ...many('Evanescence', 'Lithium - Remastered 2026', 'Lithium (Remastered 2026)', 1),
      ...many('Evanescence', "Call Me When You're Sober", 'The Open Door', 2),
    ];
    const tracks = {
      ('Linkin Park', 'From Zero'): ['The Emptiness Machine', 'Good Things Go', 'Heavy Is the Crown'],
      ('Linkin Park', 'Hybrid Theory'): ['One Step Closer', 'Crawling'],
      ('Linkin Park', 'Meteora 20th Anniversary Edition'): ['Faint', 'Crawling (Live)'],
      ('Motionless In White', 'Decades'): ['Werewolf', 'R.I.P. (feat. Skylar Grey)'],
      ('Motionless In White', 'Disguise'): ['Disguise', 'Another Life'],
      ('Evanescence', 'The Open Door'): ["Call Me When You're Sober", 'Lithium', 'Like You'],
    };
    final (moved, unknown) = singlesInAlbums(plays, (artist, album) => tracks[(artist, album)] ?? const []);
    expect(unknown, isEmpty);
    String albumOf(String name) => moved.firstWhere((p) => p.name == name).album;
    expect(albumOf('The Emptiness Machine'), 'From Zero');
    expect(moved.where((p) => p.name == 'Heavy Is the Crown').map((p) => p.album).toSet(), {'From Zero'});
    expect(albumOf('Numb'), 'Meteora');
    expect(albumOf('Crawling - Linkin Park'), 'Hybrid Theory');
    expect(albumOf('Disguise'), 'Disguise');
    expect(albumOf('R.I.P. (feat. Skylar Grey)'), 'Decades');
    expect(albumOf('Like You - Remastered 2026'), 'The Open Door');
    final albums = {for (final album in topAlbums(moved, limit: 20)) album.title: (album.subtitle, album.plays)};
    expect(albums['Decades'], ('Motionless In White', 3));
    expect(albums['From Zero']?.$2, 8);

    final (_, notYet) = singlesInAlbums(plays, (artist, album) => null);
    expect(notYet, contains(('Linkin Park', 'From Zero')));
  });

  test('edition notes of the same album go and other notes stay', () {
    expect(plainAlbum('Phobia (Clean Version)'), 'Phobia');
    expect(plainAlbum('Phobia (Explicit Version)'), 'Phobia');
    expect(plainAlbum("Wonder What's Next (Expanded Edition)"), "Wonder What's Next");
    expect(plainAlbum('Welcome To The Masquerade (Fan Edition)'), 'Welcome To The Masquerade');
    expect(plainAlbum('Resist (Extended Deluxe)'), 'Resist');
    expect(plainAlbum('Disconnected (Special Edition)'), 'Disconnected');
    expect(plainAlbum('VINDICATE (Bonus Track Edition)'), 'VINDICATE');
    expect(plainAlbum('IN2 MINDS (Deluxe Version)'), 'IN2 MINDS');
    expect(plainAlbum('Leave It All Behind - Single'), 'Leave It All Behind');
    expect(plainAlbum('Metallica (Remastered 2021)'), 'Metallica');
    expect(plainAlbum('Metallica (Remastered Deluxe Box Set)'), 'Metallica');
    expect(plainAlbum('Master of Puppets (2017 Remaster)'), 'Master of Puppets');
    expect(plainAlbum('Rumours - Remastered 2004'), 'Rumours');
    expect(plainAlbum('Nevermind (30th Anniversary Super Deluxe)'), 'Nevermind (30th Anniversary Super Deluxe)');
    expect(plainAlbum('Meteora 20th Anniversary Edition'), 'Meteora 20th Anniversary Edition');
  });
}
