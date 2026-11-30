import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/data/years.dart';

Play play(String artist, String name, int minute) => Play(
  uid: '$artist|$name|$minute',
  deviceId: 'pc',
  playedAt: DateTime(2026, 11, 1, 12, minute),
  artist: artist,
  name: name,
  album: 'Album',
  msPlayed: 180000,
);

void main() {
  test('the song key is the desktop app\'s years.song_key', () {
    expect(yearKey('Metallica', 'One - Remastered'), 'metallica|one');
    expect(yearKey('Pera, Işıl Ayman', 'Uyanmayalım'), yearKey('Pera', 'Uyanmayalım'));
    expect(yearKey('Evanescence', 'Lacrymosa (Remastered 2026)'), 'evanescence|lacrymosa');
    // Python's 'SELIN'.casefold() and 'SENİ GÖRDÜĞÜM AN'.casefold()
    expect(yearKey('SELIN , Canozan', 'SENİ GÖRDÜĞÜM AN'), 'selin|seni̇ gördüğüm an');
  });

  test('the median year, the decades and each decade\'s most played song', () {
    final plays = [
      for (var i = 0; i < 3; i++) play('Slipknot', 'Snuff', i),
      play('Metallica', 'One - Remastered', 10),
      play('Linkin Park', 'Faint', 11),
      play('Unknown', 'Song', 12),
    ];
    final age = MusicAge.of(plays, {'slipknot|snuff': 2008, 'metallica|one': 1988, 'linkin park|faint': 2003});
    expect((age.total, age.found, age.median), (6, 5, 2008));
    expect(age.topDecade, 2000);
    expect([for (final c in age.columns) (c.decade, c.plays)], [(1980, 1), (1990, 0), (2000, 4)]);
    expect([for (final s in age.songs) (s.decade, s.track.title)], [(1980, 'One - Remastered'), (2000, 'Snuff')]);
    expect((age.oldest!.title, age.oldestYear), ('One - Remastered', 1988));
    expect(MusicAge.of(plays, {}).median, isNull);
  });

  test('decade names follow the desktop app\'s keys', () {
    expect(decadeKey(1980), 'stats.age.decade.80');
    expect(decadeKey(2010), 'stats.age.decade.2010');
    expect(decadeKey(2010, of: true), 'stats.age.decade_of.2010');
    expect([ageWhen(Period.month, 0), ageWhen(Period.week, 1), ageWhen(Period.all, 0)], ['this_month', 'that_week', 'all']);
  });
}
