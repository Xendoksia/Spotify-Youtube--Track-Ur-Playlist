import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/history_import.dart';

Map<String, Object?> extended(String? artist, String? name, String ended, {int ms = 200000, String album = 'Album'}) =>
    {
      'ts': ended,
      'ms_played': ms,
      'master_metadata_track_name': name,
      'master_metadata_album_artist_name': artist,
      'master_metadata_album_album_name': album,
    };

(String, Uint8List) file(String name, Object entries) => (name, Uint8List.fromList(utf8.encode(jsonEncode(entries))));

void main() {
  test('extended history starts when the play began, short plays and podcasts left out', () {
    final plays = historyPlays([
      file('Streaming_History_Audio_2020.json', [
        extended('Muse', 'Uprising', '2020-05-01T10:05:00Z', ms: 300000),
        extended('Muse', 'Short', '2020-05-01T10:06:00Z', ms: 10000),
        extended(null, null, '2020-05-01T11:00:00Z'),
      ]),
    ]);
    final plan = newPlays(plays, const []);
    expect((plan.found, plan.fresh.length, plan.short), (2, 1, 1));
    expect(plan.fresh.single.playedAt, '2020-05-01T10:00:00Z');
    // The id the desktop app gives the same play
    expect(importUid(plan.fresh.single.playedAt, 'muse|uprising'), 'import|2020-05-01T10:00:00Z|muse|uprising');
  });

  test('a ZIP gives only its audio history', () {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('Spotify Extended Streaming History/Streaming_History_Audio_2021_1.json',
          utf8.encode(jsonEncode([extended('A', 'Song', '2021-01-01T10:00:00Z')]))))
      ..addFile(ArchiveFile.bytes('Spotify Extended Streaming History/Streaming_History_Video_2021.json',
          utf8.encode(jsonEncode([extended('A', 'Video', '2021-01-01T12:00:00Z')]))));
    final zip = Uint8List.fromList(ZipEncoder().encode(archive));
    expect(historyPlays([('my_spotify_data.zip', zip)]).single.name, 'Song');
  });

  test('the account data is to the minute and has no album', () {
    final [play] = historyPlays([
      file('StreamingHistory_music_0.json', [
        {'endTime': '2025-03-01 10:04', 'artistName': 'A', 'trackName': 'Song', 'msPlayed': 240000},
      ]),
    ]);
    expect((play.playedAt, play.album), ('2025-03-01T10:00:00Z', null));
  });

  test('a song on repeat stays many plays, one already in the account is not counted again', () {
    final plays = historyPlays([
      file('endsong_0.json', [
        for (var minute = 1; minute <= 5; minute++) extended('A', 'Song', '2022-01-01T10:0$minute:00Z', ms: 60000),
        extended('B', 'Other', '2022-01-02T10:03:20Z'),
      ]),
    ]);
    final plan = newPlays(plays, [('b|other', DateTime.utc(2022, 1, 2, 10, 0, 10))]);
    expect((plan.fresh.length, plan.known), (5, 1));
  });

  test('another file gives nothing', () {
    expect(historyPlays([file('notes.json', {'not': 'a history'}), ('broken.zip', Uint8List(4))]), isEmpty);
  });
}
