import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/memories.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:playlist_tracker/l10n/strings.dart';

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
  'November', 'December'];

/// The cases the desktop app's memories are checked against too (tests/test_memories.py)
void main() {
  final cases = jsonDecode(File('../tests/memories.json').readAsStringSync()) as Map<String, dynamic>;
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
  final texts = MemoryTexts(
    t: (key, [args = const {}]) => translate('en', key, args),
    number: (value) => '$value',
    monthName: (month) => _months[month - 1],
  );

  test('the memories of today', () {
    rememberSoloArtists(plays);
    final found = memoriesOf(plays, now, texts);
    expect([
      for (final item in found)
        {
          'kind': item.kind,
          'months': item.months,
          'date': item.date,
          'title': item.title,
          'text': item.text,
          'strip': item.strip,
        },
    ], cases['memories']);
  });

  test('the page of a day come back', () {
    rememberSoloArtists(plays);
    final expected = cases['day'] as Map<String, dynamic>;
    final page = DayPage.of(plays, DateTime.parse(expected['day'] as String), expected['months'] as int, texts);
    expect(page.title, expected['title']);
    expect(page.subtitle, expected['subtitle']);
    expect([for (final figure in page.figures) figure.$2], expected['figures']);
    expect(page.hoursText, expected['hours']);
    expect([for (final row in page.artists) row.key], expected['artists']);
    expect([for (final row in page.order) row.times], expected['times']);
  });

  test('a month without the day has no memory of it', () {
    expect(monthsBack(DateTime(2026, 3, 31), 1), isNull);
    expect(monthsBack(DateTime(2026, 1, 15), 1), DateTime(2025, 12, 15));
  });
}
