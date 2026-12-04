import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/play_cache.dart';

Map<String, dynamic> row(String uid, String playedAt, String updatedAt, {int ms = 200000}) =>
    {'uid': uid, 'played_at': playedAt, 'updated_at': updatedAt, 'ms_played': ms};

void main() {
  test('changed rows replace the kept ones and the newest change time is where the next fetch starts', () {
    final cache = PlayCache('me')
      ..merge([
        row('a', '2026-11-01T10:00:00Z', '2026-12-01T10:00:00.000000+00:00'),
        row('b', '2026-11-02T10:00:00Z', '2026-12-02T10:00:00.000000+00:00'),
      ]);
    cache.merge([row('a', '2026-11-01T10:00:00Z', '2026-12-03T10:00:00.5+00:00', ms: 300000)]);
    expect(cache.rows.length, 2);
    expect(cache.rows['a']!['ms_played'], 300000);
    expect(cache.newest, '2026-12-03T10:00:00.5+00:00');
    expect(DateTime.parse(cache.since!), DateTime.utc(2026, 12, 3, 9, 58, 0, 500));
    expect(PlayCache('me').since, isNull);
  });

  test('the newest play comes first', () {
    final cache = PlayCache('me')
      ..merge([
        row('x', '2020-01-01T10:00:00Z', '2026-12-01T10:00:00+00:00'),
        row('y', '2026-11-02T10:00:00.250000Z', '2026-12-01T10:00:00+00:00'),
        row('z', '2024-05-02T10:00:00Z', '2026-12-01T10:00:00+00:00'),
      ]);
    expect(cache.ordered.map((r) => r['uid']), ['y', 'z', 'x']);
  });

  test('a saved cache comes back only for its own account', () {
    final cache = PlayCache('me')..merge([row('a', '2026-11-01T10:00:00Z', '2026-12-01T10:00:00+00:00')]);
    final saved = jsonDecode(jsonEncode(cache.toJson()));
    final again = PlayCache.fromJson(saved, 'me');
    expect(again.rows.keys, ['a']);
    expect(again.newest, cache.newest);
    expect(PlayCache.fromJson(saved, 'someone else').rows, isEmpty);
    expect(PlayCache.fromJson('broken', 'me').rows, isEmpty);
  });
}
