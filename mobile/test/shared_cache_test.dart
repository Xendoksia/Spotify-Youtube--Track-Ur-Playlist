import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:playlist_tracker/data/shared_cache.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final now = DateTime.utc(2026, 12, 23, 12);

/// The catalog_cache table answering from [rows] (key → value, days old), counting the requests
(SupabaseClient, List<String>) database(Map<String, (Object?, int)> rows, {bool down = false}) {
  final asked = <String>[];
  final client = SupabaseClient('https://example.supabase.co', 'anon',
      httpClient: MockClient((request) async {
        asked.add(request.method);
        if (down) throw http.ClientException('offline');
        final key = request.url.queryParameters['key']!.substring('eq.'.length);
        final row = rows[key];
        return http.Response(
            jsonEncode([
              if (row != null) {'value': row.$1, 'found_at': now.subtract(Duration(days: row.$2)).toIso8601String()},
            ]),
            200,
            headers: {'content-type': 'application/json'},
            request: request);
      }));
  return (client, asked);
}

void main() {
  test('keys are folded as the desktop app folds them', () {
    expect(SharedCache.key('cover', ['Linkin  Park', 'Meteora']), 'cover:linkin park|meteora');
    expect(SharedCache.key('cover', ['A', '', 'Song']), 'cover:a||song');
  });

  test("what another device found is taken without asking the catalog", () async {
    final (db, _) = database({
      'recordings:a|b': ([{'id': 'r1', 'title': 'B'}], 400),
    });
    final cache = SharedCache(client: () => db, clock: () => now);
    var found = 0;
    final value = await cache.lookup('recordings:a|b', () async => ++found);
    expect(value, [{'id': 'r1', 'title': 'B'}]);
    expect(found, 0);
  });

  test('nothing found is asked again after a week, and logged out nothing is written', () async {
    final (db, asked) = database({'cover:a|b': (null, 2), 'cover:c|d': (null, 8)});
    final cache = SharedCache(client: () => db, clock: () => now);
    expect(await cache.lookup('cover:a|b', () async => 'https://coverartarchive.org/x.jpg'), isNull);
    expect(await cache.lookup('cover:c|d', () async => 'https://coverartarchive.org/x.jpg'), 'https://coverartarchive.org/x.jpg');
    expect(asked, ['GET', 'GET']);
  });

  test('without the database the catalog is asked, and the database is left alone a while', () async {
    expect(await SharedCache(client: () => null).lookup('cover:a|b', () async => 'found'), 'found');
    final (db, asked) = database({}, down: true);
    final cache = SharedCache(client: () => db, clock: () => now);
    expect(await cache.lookup('cover:a|b', () async => 'one'), 'one');
    expect(await cache.lookup('cover:c|d', () async => 'two'), 'two');
    expect(asked, ['GET']);
  });
}
