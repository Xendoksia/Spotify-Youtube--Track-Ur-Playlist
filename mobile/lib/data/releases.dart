/// New releases of the artists played, the Feed tab, as the desktop app's music/releases.py: their albums, EPs and
/// singles of the last [recentDays] days and the coming ones already listed. An artist counts once played at least
/// [minPlays] times across at least [minTracks] songs.
///
/// They come from MusicBrainz, through ListenBrainz's list of every release of the last [recentDays] days and as many
/// ahead (listenbrainz.dart), matched to the artists by their MusicBrainz id when it is known, else by name; only the
/// songs of the ones out are asked of MusicBrainz, once for each. With Premium, which looks further ahead than that
/// list reaches, the coming ones up to [aheadDays] ahead are searched for at MusicBrainz too, [farGroup] artists in one
/// search. Built with DEEZER on they come from Deezer instead, each artist's up to [aheadDays] ahead.
///
/// Versions of an earlier record (remastered, instrumental, deluxe and the like) are kept apart, to be named in a
/// line. A single that is on an album of the same artist in the list goes into that album. A release counts as
/// heard when one of its songs was played. The answers are kept in the settings and looked up again once a day.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'discover.dart' show Deezer, songKey;
import 'genres.dart' show Genres;
import 'listenbrainz.dart';
import 'models.dart';
import 'musicbrainz.dart' show MusicBrainz, deezerOn;
import 'search.dart' show fold;
import 'stats.dart' show plainTitle;

const recentDays = 30;
const aheadDays = 150;
const minPlays = 5;
const minTracks = 2;

/// An artist's releases are looked up again after this long
const refreshAfter = Duration(hours: 24);

/// Enough of an artist's releases to hold the last month and the coming ones
const albumsRead = 50;
const releaseKinds = ['album', 'ep', 'single'];

/// The artists searched for together at MusicBrainz for the releases further ahead, so a day's search is a few requests
const farGroup = 20;
final _version = RegExp(
    r'\b(remaster(ed)?|instrumentals?|a ?cappellas?|acapellas?|deluxe|anniversary|expanded|sped up|slowed|karaoke|'
    r're-?recorded|commentary)\b',
    caseSensitive: false);
const _cacheKey = 'RELEASES_CACHE';
const _farKey = 'RELEASES_FAR';

/// The coming releases a notification on their day was asked for, as the desktop app's RELEASES_WATCH: [{id, title,
/// artist, date}], synced with the other devices
const watchSetting = 'RELEASES_WATCH';

/// What the phone's background check (ReleaseNotice.kt) looks up: the most played artists' Deezer ids, [{id, name}],
/// or without Deezer their names and MusicBrainz ids when known, [{name, mbid}], empty without Premium
const alertArtistsSetting = 'RELEASE_ALERT_ARTISTS';

/// The most played artists whose every release brings a notification on its day (Premium)
const alertArtists = 20;

/// An artist whose releases are followed, with its place among every artist played
typedef FollowedArtist = ({String key, String name, int rank, int plays});

/// The artists whose releases are followed, most played first
List<FollowedArtist> followedArtists(List<Play> plays) {
  final solo = knownArtists(plays.map((p) => p.artist));
  final found = <String, ({String name, int plays, Set<String> tracks})>{};
  for (final play in plays) {
    for (final part in credited(play.artist, solo)) {
      final entry = found[textKey(part)] ?? (name: part, plays: 0, tracks: <String>{});
      entry.tracks.add(play.trackKey);
      found[textKey(part)] = (name: entry.name, plays: entry.plays + 1, tracks: entry.tracks);
    }
  }
  final every = found.entries.toList()..sort((a, b) => b.value.plays.compareTo(a.value.plays));
  return [
    for (final (index, e) in every.indexed)
      if (e.value.plays >= minPlays && e.value.tracks.length >= minTracks)
        (key: e.key, name: e.value.name, rank: index + 1, plays: e.value.plays),
  ];
}

/// A new version of an earlier record rather than a release of its own
bool isVersion(String title) => _version.hasMatch(title);

/// A title for matching: without version notes, case or accents
String plainOf(String title) => fold(plainTitle(title));

String isoDay(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

/// One release as the tab shows it
class Release {
  final String id;
  final String title;

  /// album, ep or single
  final String kind;

  /// YYYY-MM-DD
  final String date;
  final String artist;
  final String artistKey;
  final int rank;
  final bool heard;

  /// Singles of it that came out before, in the list no more
  final int singles;

  /// How many songs, 0 before it is out
  final int songs;
  final String firstTrack;
  final String? cover;

  const Release({
    required this.id,
    required this.title,
    required this.kind,
    required this.date,
    required this.artist,
    required this.artistKey,
    required this.rank,
    this.heard = false,
    this.singles = 0,
    this.songs = 0,
    required this.firstTrack,
    this.cover,
  });

  DateTime get day => DateTime.parse(date);
}

class Releases {
  /// Out already, newest first
  final List<Release> out;

  /// Coming, soonest first
  final List<Release> coming;

  /// New versions of earlier records, newest first
  final List<Release> versions;

  const Releases(this.out, this.coming, this.versions);

  static const empty = Releases([], [], []);
}

/// The lookups kept: by artist key {at, releases: [{id, title, type, date, tracks, cover}]}, and apart from them the
/// coming ones further ahead ([far], {at, artists: {key: releases}})
class ReleaseCache {
  final Map<String, Map<String, Object?>> artists;
  Map<String, Object?> far;

  ReleaseCache(this.artists, [Map<String, Object?>? far]) : far = far ?? {};

  static Future<ReleaseCache> load() async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, Object?> far = {};
    try {
      far = (jsonDecode(prefs.getString(_farKey) ?? '{}') as Map).cast<String, Object?>();
    } catch (_) {}
    try {
      final saved = (jsonDecode(prefs.getString(_cacheKey) ?? '{}') as Map).cast<String, Object?>();
      return ReleaseCache({for (final e in saved.entries) e.key: (e.value as Map).cast<String, Object?>()}, far);
    } catch (_) {
      return ReleaseCache({}, far);
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(artists));
    await prefs.setString(_farKey, jsonEncode(far));
  }

  bool farStale(DateTime now) {
    final at = far['at'] as int?;
    return at == null || now.difference(DateTime.fromMillisecondsSinceEpoch(at)) >= refreshAfter;
  }

  bool stale(String key, DateTime now) {
    final at = artists[key]?['at'] as int?;
    return at == null || now.difference(DateTime.fromMillisecondsSinceEpoch(at)) >= refreshAfter;
  }
}

/// An artist's releases from [recentDays] ago to [aheadDays] ahead, from Deezer, the songs of the ones out already
Future<Map<String, Object?>> lookUp(Deezer deezer, String name, DateTime now) async {
  final id = await deezer.artistId(name);
  final found = <Map<String, Object?>>[];
  if (id != null) {
    final today = DateTime(now.year, now.month, now.day);
    final first = isoDay(today.subtract(const Duration(days: recentDays)));
    final last = isoDay(today.add(const Duration(days: aheadDays)));
    final kept = [
      for (final album in await deezer.data('/artist/$id/albums', {'limit': '$albumsRead'}))
        if ((album['release_date'] as String? ?? '').compareTo(first) >= 0 &&
            (album['release_date'] as String? ?? '').compareTo(last) <= 0 &&
            releaseKinds.contains(album['record_type']))
          album,
    ];
    // The songs of the ones out already, asked for together (Deezer's pace still kept by [Deezer.data])
    found.addAll(await Future.wait([
      for (final album in kept)
        () async {
          final albumId = (album['id'] as num).toInt();
          final day = album['release_date'] as String;
          return <String, Object?>{
            'id': '$albumId',
            'title': album['title'] as String? ?? '',
            'type': album['record_type'],
            'date': day,
            'cover': album['cover_big'],
            'tracks': day.compareTo(isoDay(today)) <= 0
                ? [for (final t in await deezer.data('/album/$albumId/tracks', {'limit': '100'})) t['title'] as String? ?? '']
                : <String>[],
          };
        }(),
    ]));
  }
  return {'at': now.millisecondsSinceEpoch, 'deezer': id, 'releases': found};
}

/// The followed artists' MusicBrainz ids known from their genres (genres.dart), by artist key
Map<String, String> knownIds(List<FollowedArtist> artists) => {
      for (final artist in artists)
        if (Genres.instance.idOf(artist.key) case final String id) artist.key: id,
    };

/// Look up the artists not looked up in the last day, all at once at Deezer's pace, the most played first; true
/// when any was. [found] is told after each artist, so the tab fills as they come. An artist that fails (offline,
/// Deezer's limit) is tried again on the next visit. Without Deezer ([useDeezer] off), every artist at once from
/// ListenBrainz's list ([refreshFree])
Future<bool> refreshReleases(ReleaseCache cache, List<FollowedArtist> artists, DateTime now,
    {Deezer? deezer,
    ListenBrainz? listenBrainz,
    bool useDeezer = deezerOn,
    Map<String, String>? ids,
    int ahead = recentDays,
    void Function()? found}) async {
  if (!useDeezer) {
    final free = listenBrainz ?? ListenBrainz();
    final known = ids ?? knownIds(artists);
    var changed = await refreshFree(cache, artists, now, free, known, found: found);
    if (ahead > recentDays) changed = await refreshFar(cache, artists, now, free.musicBrainz, known) || changed;
    return changed;
  }
  final client = deezer ?? Deezer();
  var changed = false;
  await Future.wait([
    for (final artist in artists)
      if (cache.stale(artist.key, now))
        () async {
          try {
            cache.artists[artist.key] = await lookUp(client, artist.name, now);
          } catch (_) {
            return;
          }
          changed = true;
          found?.call();
        }(),
  ]);
  if (changed) await cache.save();
  return changed;
}

/// The words joining two artists credited together that the plays' credits keep in one name ("Bring Me the Horizon &
/// Sega Bodega"), as a band may carry one in its own ("Simon & Garfunkel")
final _joined = RegExp(r' (?:&|x|and|with) ', caseSensitive: false);

/// The names a release's credit may be an artist's under, folded, as the desktop app's lead_names: its first credited
/// artist, and that name up to a joining word
List<String> leadNames(String credit) {
  final first = credit.isEmpty ? '' : creditParts(credit).first;
  return {fold(first), fold(first.split(_joined).first)}.toList();
}

/// Every artist's releases from ListenBrainz's list, asked for once when any artist was not looked up in the last
/// day, as the desktop app's refresh_free: a release is an artist's when the artist is its first credited one, by
/// MusicBrainz id when the artist's is known ([ids]), else by name. The songs of the ones out come from MusicBrainz,
/// once for each release; an artist whose songs could not be asked for is tried again on the next visit
Future<bool> refreshFree(
    ReleaseCache cache, List<FollowedArtist> artists, DateTime now, ListenBrainz free, Map<String, String> ids,
    {void Function()? found}) async {
  if (!artists.any((a) => cache.stale(a.key, now))) return false;
  final List<Map<String, Object?>> listed;
  try {
    listed = await free.fresh(recentDays);
  } catch (_) {
    return false;
  }
  final byName = <String, List<Map<String, Object?>>>{}, byId = <String, List<Map<String, Object?>>>{};
  for (final release in listed) {
    for (final name in leadNames(release['credit'] as String)) {
      (byName[name] ??= []).add(release);
    }
    final mbids = release['artists'] as List<String>;
    if (mbids.isNotEmpty) (byId[mbids.first] ??= []).add(release);
  }
  // The songs found before, by MusicBrainz release: they do not change
  final songs = <String, List<String>>{
    for (final entry in cache.artists.values)
      for (final r in ((entry['releases'] as List?) ?? const []).whereType<Map>())
        if (r['release'] is String && (r['tracks'] as List?)?.isNotEmpty == true)
          r['release'] as String: (r['tracks'] as List).cast<String>(),
  };
  final today = isoDay(now);
  var changed = false;
  for (final artist in artists) {
    final id = ids[artist.key];
    final kept = <Map<String, Object?>>[];
    try {
      for (final release in (id != null ? byId[id] : byName[fold(artist.name)]) ?? const <Map<String, Object?>>[]) {
        final out = (release['date'] as String).compareTo(today) <= 0;
        final releaseId = release['release'] as String;
        kept.add({
          'id': release['id'],
          'release': releaseId,
          'title': release['title'],
          'type': release['type'],
          'date': release['date'],
          'cover': release['cover'],
          'tracks': out && releaseId.isNotEmpty ? songs[releaseId] ??= await free.musicBrainz.releaseTitles(releaseId) : <String>[],
        });
      }
    } catch (_) {
      continue;
    }
    cache.artists[artist.key] = {'at': now.millisecondsSinceEpoch, 'releases': kept};
    changed = true;
    found?.call();
  }
  if (changed) await cache.save();
  return changed;
}

/// Whether the tab should look up: an artist not looked up in the last day, or with Premium ([ahead] past ListenBrainz's
/// list, without Deezer) the ones further ahead not searched for in the last day
bool releasesStale(ReleaseCache cache, List<FollowedArtist> artists, DateTime now, {int ahead = recentDays, bool useDeezer = deezerOn}) =>
    artists.any((a) => cache.stale(a.key, now)) || (!useDeezer && ahead > recentDays && cache.farStale(now));

/// Search MusicBrainz for the artists' coming releases past ListenBrainz's list, up to [aheadDays] ahead, unless
/// searched in the last day, as the desktop app's refresh_far; true when they were. A release is an artist's as in
/// [refreshFree]. One that fails is tried again on the next visit
Future<bool> refreshFar(
    ReleaseCache cache, List<FollowedArtist> artists, DateTime now, MusicBrainz musicBrainz, Map<String, String> ids) async {
  if (!cache.farStale(now)) return false;
  final today = DateTime(now.year, now.month, now.day);
  final first = isoDay(today.add(const Duration(days: recentDays + 1)));
  final last = isoDay(today.add(const Duration(days: aheadDays)));
  final found = <String, List<Map<String, Object?>>>{};
  try {
    for (var start = 0; start < artists.length; start += farGroup) {
      final group = artists.skip(start).take(farGroup).toList();
      final coming = await musicBrainz.comingReleases([
        for (final artist in group)
          if (ids[artist.key] case final String id) id,
      ], [
        for (final artist in group)
          if (ids[artist.key] == null) artist.name,
      ], first, last);
      for (final release in coming) {
        for (final artist in group) {
          final known = ids[artist.key];
          final mine = known != null
              ? (release['artists'] as List).firstOrNull == known
              : leadNames(release['credit'] as String).contains(fold(artist.name));
          if (!mine) continue;
          (found[artist.key] ??= []).add({
            'id': release['id'],
            'title': release['title'],
            'type': release['type'],
            'date': release['date'],
            'tracks': <String>[],
          });
          break;
        }
      }
    }
  } catch (_) {
    return false;
  }
  cache.far = {'at': now.millisecondsSinceEpoch, 'artists': found};
  await cache.save();
  return true;
}

/// What the tab shows, from the kept lookups
Releases releasesOf(ReleaseCache cache, List<FollowedArtist> artists, List<Play> plays, DateTime now,
    {bool useDeezer = deezerOn}) {
  // The ones further ahead, kept apart ([refreshFar]), only without Deezer
  final far = useDeezer ? const {} : (cache.far['artists'] as Map?) ?? const {};
  final today = isoDay(now);
  final first = isoDay(DateTime(now.year, now.month, now.day).subtract(const Duration(days: recentDays)));
  final heard = {for (final play in plays) songKey(play.artist, play.name)};
  final out = <Release>[], coming = <Release>[], versions = <Release>[];
  for (final artist in artists) {
    final found = [
      for (final r in (cache.artists[artist.key]?['releases'] as List?) ?? const [])
        if (((r as Map)['date'] as String).compareTo(first) >= 0) r.cast<String, Object?>(),
    ];
    final ids = {for (final r in found) r['id']};
    found.addAll([
      for (final r in (far[artist.key] as List?) ?? const [])
        if (!ids.contains((r as Map)['id'])) r.cast<String, Object?>(),
    ]);
    List<String> tracksOf(Map<String, Object?> r) => ((r['tracks'] as List?) ?? const []).cast<String>();
    // The songs of each album or EP out already, by its id, to find the singles that are on it
    final albums = {
      for (final r in found)
        if (r['type'] != 'single' && (r['date'] as String).compareTo(today) <= 0 && !isVersion(r['title'] as String))
          r['id'] as String: {for (final song in tracksOf(r)) plainOf(song)},
    };
    final items = <Map<String, Object?>>[];
    final singles = <String, int>{};
    for (final r in found) {
      final title = r['title'] as String;
      final onAlbum = albums.entries.where((a) => a.value.contains(plainOf(title))).map((a) => a.key).firstOrNull;
      if (isVersion(title)) {
        items.add({...r, 'as': 'version'});
      } else if ((r['date'] as String).compareTo(today) > 0) {
        items.add({...r, 'as': 'coming'});
      } else if (r['type'] == 'single' && onAlbum != null) {
        singles[onAlbum] = (singles[onAlbum] ?? 0) + 1;
      } else {
        items.add({...r, 'as': 'out'});
      }
    }
    for (final r in items) {
      final tracks = tracksOf(r);
      final release = Release(
        id: r['id'] as String,
        title: r['title'] as String,
        kind: r['type'] as String,
        date: r['date'] as String,
        artist: artist.name,
        artistKey: artist.key,
        rank: artist.rank,
        heard: tracks.any((song) => heard.contains(songKey(artist.name, song))),
        singles: singles[r['id']] ?? 0,
        songs: tracks.length,
        firstTrack: tracks.isNotEmpty ? tracks.first : r['title'] as String,
        cover: r['cover'] as String?,
      );
      (switch (r['as']) { 'version' => versions, 'coming' => coming, _ => out }).add(release);
    }
  }
  out.sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : a.rank.compareTo(b.rank);
  });
  coming.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.rank.compareTo(b.rank);
  });
  versions.sort((a, b) => b.date.compareTo(a.date));
  return Releases(out, coming, versions);
}

/// Tell the background check which artists to look up: the [alertArtists] most played with their Deezer ids, or
/// without Deezer their names and the MusicBrainz ids known ([ids]), or none without Premium
Future<void> rememberAlertArtists(ReleaseCache cache, List<FollowedArtist> artists,
    {required bool on, bool useDeezer = deezerOn, Map<String, String>? ids}) async {
  final known = useDeezer ? const <String, String>{} : ids ?? knownIds(artists);
  final found = [
    if (on && useDeezer)
      for (final artist in artists.take(alertArtists))
        if (cache.artists[artist.key]?['deezer'] case final int id) {'id': id, 'name': artist.name},
    if (on && !useDeezer)
      for (final artist in artists.take(alertArtists))
        {'name': artist.name, if (known[artist.key] case final String id) 'mbid': id},
  ];
  await (await SharedPreferences.getInstance()).setString(alertArtistsSetting, jsonEncode(found));
}

