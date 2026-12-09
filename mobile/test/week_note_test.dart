import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/week_note.dart';

Play _play(String uid, String artist, DateTime at) => Play.fromRow({
  'uid': uid,
  'device_id': 'phone',
  'played_at': at.toUtc().toIso8601String(),
  'artist': artist,
  'name': 'Song $uid',
  'album': '',
  'ms_played': 200000,
});

void main() {
  final plays = [
    _play('1', 'Linkin Park', DateTime(2026, 12, 1, 10)),
    _play('2', 'Linkin Park', DateTime(2026, 12, 6, 23)),
    _play('3', 'Evanescence', DateTime(2026, 12, 3, 10)),
    // This week and the week before last stay out
    _play('4', 'Evanescence', DateTime(2026, 12, 7, 9)),
    _play('5', 'Evanescence', DateTime(2026, 11, 29, 10)),
  ];

  test('the note tells of the week before the Monday, as the desktop app counts it', () {
    expect(weekNote(plays, DateTime(2026, 12, 7, 10)), {'week': '2026-12-07', 'plays': 3, 'artist': 'Linkin Park'});
    // Any day of the week points to the same Monday
    expect(weekNote(plays, DateTime(2026, 12, 9, 10))!['week'], '2026-12-07');
  });

  test('a silent week has no note', () {
    expect(weekNote(plays, DateTime(2026, 12, 21, 10)), isNull);
  });
}
