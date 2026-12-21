import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/comebacks.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/l10n/strings.dart';

/// The cases the desktop app's comebacks are checked against too (tests/test_comebacks.py)
void main() {
  final cases = jsonDecode(File('../tests/comebacks.json').readAsStringSync()) as Map<String, dynamic>;
  final plays = [
    for (final (index, row) in (cases['plays'] as List).cast<List>().indexed)
      Play(
        uid: '$index',
        deviceId: 'test',
        playedAt: DateTime.parse(row[0] as String),
        artist: row[1] as String,
        name: row[2] as String,
        album: row[3] as String,
        msPlayed: 180000,
      ),
  ];
  final now = DateTime.parse(cases['today'] as String);
  final texts = ComebackTexts(t: (key, [args = const {}]) => translate('en', key, args), number: (value) => '$value');
  String day(DateTime moment) =>
      '${moment.year}-${moment.month.toString().padLeft(2, '0')}-${moment.day.toString().padLeft(2, '0')}';

  for (final (kind, artists) in [('songs', false), ('artists', true)]) {
    test('the $kind come back to', () {
      rememberSoloArtists(plays);
      final found = comebacks(plays, artists: artists);
      final expected = cases[kind] as Map<String, dynamic>;
      expect([
        for (final item in found)
          {
            'key': item.key,
            'before': item.before,
            'after': item.after,
            'days': item.days,
            'months': item.months,
            'back': day(item.back),
          },
      ], expected['found']);
      expect(texts.story(found, now, artists: artists), expected['story']);
      expect([for (final item in found) texts.subtitle(item, now, artists: artists)], expected['subtitles']);
      expect([for (final item in found) texts.gap(item)], expected['gaps']);
      expect([for (final item in found) texts.after(item)], expected['afters']);
    });
  }
}
