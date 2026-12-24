import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/moments.dart';
import 'package:playlist_tracker/data/stats.dart';

/// The same cases as the desktop app's tests/test_moments.py
final cases = jsonDecode(File('../tests/moments.json').readAsStringSync()) as Map<String, dynamic>;

List<Play> plays() => [
      for (final row in cases['plays'] as List)
        for (var i = 0; i < (row[4] as int); i++)
          Play(
            uid: '${row[0]}-${row[3]}-$i',
            deviceId: row[2] == 'android' ? 'phone' : 'computer',
            playedAt: DateTime.parse(row[3] as String).add(Duration(minutes: (row[5] as int) * i)).toLocal(),
            artist: row[0] as String,
            name: row[1] as String,
            album: '',
            msPlayed: 200000,
            source: row[2] as String,
          ),
    ];

Map<String, Object> shape(Moment moment, Map<String, dynamic> expected) => {
      for (final key in expected.keys)
        key: switch (key) {
          'kind' => moment.kind.name,
          'type' => moment.type!.name,
          'count' => moment.count,
          'name' => moment.name,
          'plays' => moment.count,
          'where' => moment.where,
          'share' => moment.share,
          _ => '',
        },
    };

void main() {
  test('the shared weeks', () {
    final all = plays();
    for (final week in cases['weeks'] as List) {
      final range = DateRange(DateTime.parse(week['start'] as String), DateTime.parse(week['end'] as String));
      final found = momentsOf(all, range);
      final expected = [for (final item in week['moments'] as List) item as Map<String, dynamic>];
      expect(found.length, expected.length, reason: week['start'] as String);
      for (final (index, item) in expected.indexed) {
        expect(shape(found[index], item), item, reason: '${week['start']} $index');
      }
    }
  });
}
