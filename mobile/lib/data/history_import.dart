/// Spotify's own listening history brought in on the phone (Premium), as the desktop app's music/history_import.py:
/// the extended streaming history (Streaming_History_Audio_*.json, endsong_*.json, years back) or the account data's
/// last year (StreamingHistory*.json), as the ZIP Spotify sends or its JSON files. A play counts from 30 seconds,
/// podcasts and videos are left out, and a play already in the account, recorded by an app or brought in before, is
/// not counted again.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'models.dart';

/// The source of imported plays in Supabase, as the desktop app's
const importSource = 'import';

/// Like Spotify, a track counts as played after 30 seconds (the desktop app's listening.MIN_PLAY_MS)
const minPlayMs = 30000;

/// A song's play in Spotify's history: its start (UTC, to the second, as the desktop app stores it)
typedef HistoryPlay = ({String artist, String name, String? album, int ms, String playedAt});

/// The id of an imported play, the same on every device, so a history imported on the phone and on the computer
/// is one set of plays in the account
String importUid(String playedAt, String trackKey) => '$importSource|$playedAt|$trackKey';

/// Every song's play in the files (a ZIP's history files, or JSON files); a file of another kind gives none
List<HistoryPlay> historyPlays(List<(String, Uint8List)> files) => [
  for (final (name, bytes) in files)
    for (final entry in _entries(name, bytes))
      ?_play(entry),
];

Iterable<Map> _entries(String name, Uint8List bytes) sync* {
  if (name.toLowerCase().endsWith('.zip')) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      return;
    }
    for (final file in archive.files) {
      final base = file.name.split('/').last;
      if (file.isFile && base.toLowerCase().endsWith('.json') && _historyFile(base)) {
        yield* _list(file.content);
      }
    }
  } else {
    yield* _list(bytes);
  }
}

bool _historyFile(String name) =>
    name.startsWith('Streaming_History_Audio') || name.startsWith('endsong') || name.startsWith('StreamingHistory');

Iterable<Map> _list(List<int> bytes) {
  try {
    final value = jsonDecode(utf8.decode(bytes, allowMalformed: true).replaceFirst('﻿', ''));
    return value is List ? value.whereType<Map>() : const [];
  } catch (_) {
    return const [];
  }
}

HistoryPlay? _play(Map entry) {
  final String? artist, name, album;
  final DateTime? ended;
  final Object? ms;
  if (entry.containsKey('ts')) {
    // Extended streaming history: the moment it ended, in UTC
    artist = entry['master_metadata_album_artist_name'] as String?;
    name = entry['master_metadata_track_name'] as String?;
    album = entry['master_metadata_album_album_name'] as String?;
    ended = DateTime.tryParse('${entry['ts']}');
    ms = entry['ms_played'];
  } else if (entry.containsKey('endTime')) {
    // The account data's last year, to the minute
    artist = entry['artistName'] as String?;
    name = entry['trackName'] as String?;
    album = null;
    ended = DateTime.tryParse('${entry['endTime']}:00Z'.replaceFirst(' ', 'T'));
    ms = entry['msPlayed'];
  } else {
    return null;
  }
  if (artist == null || artist.isEmpty || name == null || name.isEmpty || ended == null || ms is! int) return null;
  return (
    artist: artist,
    name: name,
    album: album == null || album.isEmpty ? null : album,
    ms: ms,
    playedAt: _utc(ended.toUtc().subtract(Duration(milliseconds: ms))),
  );
}

String _utc(DateTime moment) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${moment.year}-${two(moment.month)}-${two(moment.day)}T${two(moment.hour)}:${two(moment.minute)}:'
      '${two(moment.second)}Z';
}

/// What an import brings: the plays to add, and how many were here already or shorter than 30 seconds
typedef ImportPlan = ({List<HistoryPlay> fresh, int found, int known, int short});

/// The plays to add: 30 seconds or longer and not in the account already. A play of the same track within its
/// length plus [matchMargin] of one there, by any source, is the same play; those of this import are not compared
/// with each other, so a song on repeat stays many plays. [existing] are the account's plays as (track key, start).
ImportPlan newPlays(List<HistoryPlay> plays, List<(String, DateTime)> existing) {
  final here = <String, List<DateTime>>{};
  for (final (key, at) in existing) {
    here.putIfAbsent(key, () => []).add(at);
  }
  final fresh = <HistoryPlay>[];
  final taken = <String>{};
  var known = 0, short = 0;
  for (final play in [...plays]..sort((a, b) => a.playedAt.compareTo(b.playedAt))) {
    if (play.ms < minPlayMs) {
      short++;
      continue;
    }
    final key = '${textKey(play.artist)}|${textKey(play.name)}';
    final at = DateTime.parse(play.playedAt);
    final window = matchMargin + Duration(milliseconds: play.ms);
    if (!taken.add('${play.playedAt}|$key') ||
        (here[key]?.any((other) => other.difference(at).abs() <= window) ?? false)) {
      known++;
      continue;
    }
    fresh.add(play);
  }
  return (fresh: fresh, found: plays.length, known: known, short: short);
}
