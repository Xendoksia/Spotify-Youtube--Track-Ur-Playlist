import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/data/time_machine.dart';
import 'package:playlist_tracker/l10n/strings.dart';

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
  'November', 'December'];

final _texts = TimeMachineTexts(
  t: (key, [args = const {}]) => translate('en', key, args),
  number: (value) => '$value',
  monthName: (month, short) => short ? _months[month - 1].substring(0, 3) : _months[month - 1],
);

/// The cases the desktop app's time machine is checked against too (tests/test_time_machine.py)
void main() {
  final cases = (jsonDecode(File('../tests/time_machine.json').readAsStringSync()) as Map)['cases'] as List;
  for (final item in cases.cast<Map<String, dynamic>>()) {
    test(item['name'], () {
      final plays = [
        for (final (index, row) in (item['plays'] as List).cast<List>().indexed)
          Play(
            uid: '$index',
            deviceId: 'test',
            playedAt: DateTime.parse(row[0] as String),
            artist: row[1] as String,
            name: row[2] as String,
            album: row[3] as String,
            msPlayed: row[4] as int,
          ),
      ];
      rememberSoloArtists(plays);
      final genres = (item['genres'] as Map).cast<String, String>();
      final now = DateTime.parse(item['today'] as String);
      final card = TimeMachine.of(plays, now,
          pick: item['pick'] as String?, compare: item['compare'] as String?, genreOf: (key) => genres[key], texts: _texts);
      final expect_ = item['expect'] as Map<String, dynamic>;
      expect(card.kind.name, expect_['kind']);
      expect([for (final unit in card.units) unit.key], expect_['units']);
      if (expect_.containsKey('waiting')) {
        expect(card.waiting!.text, expect_['waiting']);
        expect(card.waiting!.days, expect_['waiting_days']);
        expect(card.board, isNull);
        return;
      }
      expect((card.pick, card.compare), (expect_['pick'], expect_['compare']));
      final (_, units, first) = timeUnits(plays, now);
      final byKey = {for (final unit in units) unit.key: unit};
      (expect_['numbers'] as Map).cast<String, Map>().forEach((key, numbers) {
        final unit = byKey[key]!;
        expect({
          'plays': unit.plays,
          'minutes': unit.minutes,
          'tracks': unit.trackTallies.length,
          'artists': unit.artistTallies.length,
          'new': unit.newArtists,
          'peak': unit.peak(),
          'days': unitDays(unit, first!, now),
        }, numbers, reason: key);
      });
      (expect_['top_tracks'] as Map).cast<String, List>().forEach(
          (key, tracks) => expect([for (final row in byKey[key]!.tracks()) row.key], tracks, reason: key));
      (expect_['top_artists'] as Map).cast<String, List>().forEach(
          (key, artists) => expect([for (final row in byKey[key]!.artists()) row.key], artists, reason: key));
      List<List<Object>> changes(List<BoardRow> rows) => [
            for (final row in rows)
              [
                switch (row.change!.kind) {
                  ChangeKind.fresh => 'new',
                  final kind => kind.name,
                },
                row.change!.count,
              ],
          ];
      final board = card.board!;
      expect(changes(board.songs), expect_['song_changes']);
      expect(changes(board.artists), expect_['artist_changes']);
      expect([for (final row in card.matrix!.rows) row.key], expect_['matrix_artists']);
      expect([for (final row in card.matrix!.rows) row.ranks], expect_['matrix_ranks']);
      final rows = {for (final row in board.rows!) row.label: row.diff};
      expect({
        'summary': card.summary,
        'title': board.title,
        'sentence': board.sentence,
        'song_drop': board.songsDrop,
        'genres': board.genreText,
        'hours': board.hourText,
        'peak_diff': rows['Busiest hour'],
        'plays_diff': rows['Plays'],
        'matrix': card.matrix!.text,
      }, expect_['texts']);
    });
  }

  test('years need two of them and a year of plays', () {
    final today = DateTime(2026, 12, 21);
    expect(unitKind(DateTime(2026, 2, 1), today, today), TimeUnitKind.month);
    expect(unitKind(DateTime(2025, 12, 22), today, today), TimeUnitKind.month);
    expect(unitKind(DateTime(2025, 12, 21), today, today), TimeUnitKind.year);
  });

  test('the busiest hour moves the short way round', () {
    expect(peakShift(8, 21), 11);
    expect(peakShift(23, 1), -2);
    expect(peakShift(17, 17), 0);
  });
}
