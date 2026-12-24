/// The artists and songs the user asked not to count, as the desktop app's listening.IGNORED_KEY: kept with the
/// synced settings so every device leaves out the same. The statistics read DataStore.plays, which leaves them out,
/// while the plays stay recorded and listed in Recently played (DataStore.allPlays).
library;

import 'models.dart';

/// The synced setting holding the list, as the desktop app's
const ignoredSetting = 'IGNORED';

class Ignored {
  /// 'artist' or 'track'
  final String kind;

  /// The artist key or the track key, as Play.artistKey and Play.trackKey
  final String key;
  final String name;

  const Ignored(this.kind, this.key, this.name);

  Map<String, dynamic> toJson() => {'kind': kind, 'key': key, 'name': name};
}

/// The list as saved, leaving out what is broken
List<Ignored> ignoredFrom(Object? saved) => [
  if (saved is List)
    for (final item in saved)
      if (item is Map && (item['kind'] == 'artist' || item['kind'] == 'track') && item['key'] is String)
        Ignored(item['kind'] as String, item['key'] as String, (item['name'] as String?) ?? item['key'] as String),
];

/// The plays the statistics count: those whose artist or song is not on the list
List<Play> counted(List<Play> plays, List<Ignored> ignored) {
  if (ignored.isEmpty) return plays;
  final artists = {
    for (final item in ignored)
      if (item.kind == 'artist') item.key,
  };
  // A song put on the list before version notes were left out counts as it does now (plainTrackKey)
  final tracks = {
    for (final item in ignored)
      if (item.kind == 'track') plainTrackKey(item.key),
  };
  return [
    for (final play in plays)
      if (!artists.contains(play.artistKey) && !tracks.contains(play.trackKey)) play,
  ];
}

/// Whether a play is left out of the statistics
bool isIgnored(Play play, List<Ignored> ignored) =>
    ignored.any((item) => item.kind == 'artist' ? item.key == play.artistKey : plainTrackKey(item.key) == play.trackKey);
