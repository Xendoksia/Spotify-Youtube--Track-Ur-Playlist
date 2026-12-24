import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/ignored.dart';
import 'package:playlist_tracker/data/models.dart';

/// The same cases as the desktop app's tests/test_track_names.py, so both apps count a remaster as its song
final names = jsonDecode(File('../tests/track_names.json').readAsStringSync()) as Map<String, dynamic>;

Play play(String name, {String album = 'The Open Door', int day = 2}) => Play(
      uid: '$name-$day',
      deviceId: 'phone',
      playedAt: DateTime(2026, 11, day, 10),
      artist: 'Evanescence',
      name: name,
      album: album,
      msPlayed: 200000,
    );

void main() {
  test('plain names', () {
    for (final pair in names['plain'] as List) {
      expect(plainTrack(pair[0] as String), pair[1], reason: pair[0] as String);
    }
  });

  test('keys', () {
    for (final row in names['keys'] as List) {
      expect(songKeyOf(row[0] as String, row[1] as String), row[2], reason: row[1] as String);
    }
  });

  test('a key saved before counts as now', () {
    expect(plainTrackKey('evanescence|lacrymosa - remastered 2026'), 'evanescence|lacrymosa');
    expect(plainTrackKey('evanescence'), 'evanescence');
  });

  test('version notes', () {
    expect(versionNote('Lacrymosa - Remastered 2026'), 'Remastered 2026');
    expect(versionNote('Master of Puppets (Remastered)'), 'Remastered');
    expect(versionNote('Lacrymosa'), '');
  });

  test('a remaster and the first release are one song with two versions', () {
    final plays = sameNames([
      play('Lacrymosa'),
      play('Lacrymosa - Remastered 2026', album: 'The Open Door (Deluxe Edition)', day: 3),
      play('Lacrymosa - Remastered 2026', album: 'The Open Door (Deluxe Edition)', day: 4),
    ]);
    expect(plays.map((p) => p.name).toSet(), {'Lacrymosa'});
    expect(plays.map((p) => p.trackKey).toSet(), {'evanescence|lacrymosa'});
    final versions = trackVersions(plays);
    expect([for (final v in versions) (v.name, v.album, v.plays)], [
      ('Lacrymosa - Remastered 2026', 'The Open Door (Deluxe Edition)', 2),
      ('Lacrymosa', 'The Open Door', 1),
    ]);
  });

  test('a song left out before version notes went is still left out', () {
    final left = [const Ignored('track', 'evanescence|lacrymosa - remastered 2026', 'Lacrymosa - Remastered 2026')];
    final plays = sameNames([play('Lacrymosa'), play('Lacrymosa - Remastered 2026', day: 3)]);
    expect(counted(plays, left), isEmpty);
    expect(isIgnored(plays.first, left), isTrue);
  });
}
