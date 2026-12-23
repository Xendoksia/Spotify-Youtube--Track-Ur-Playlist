/// ListenBrainz, whose listening data is free for any use (CC0), for Discover and the Feed's new releases while Deezer
/// is off, as the desktop app's music/listenbrainz.py: the artists alike to an artist the bundled model does not know
/// (its labs similar artists, from the same sessions the model was trained on), an artist's most listened recordings,
/// and every release MusicBrainz lists of the last days and the coming ones. None needs an account, and only
/// MusicBrainz artist ids are sent, with the app's name and public page as the User-Agent. ListenBrainz allows 30
/// requests in 10 seconds, so they are spaced out here.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'genres.dart' show titleKey;
import 'musicbrainz.dart';

const similarUrl = 'https://labs.api.listenbrainz.org/similar-artists/json';
const listenBrainzUrl = 'https://api.listenbrainz.org/1';

/// The similar artists ListenBrainz shows on its own artist pages
const similarAlgorithm = 'session_based_days_7500_session_300_contribution_5_threshold_10_limit_100_filter_True_skip_30';

/// An artist's songs are taken from the most listened fifth of its recordings, as ListenBrainz's radio picks them
const popularFrom = 80;

Future<Object?> _get(Uri url) async {
  final response = await http.get(url, headers: {'User-Agent': userAgent}).timeout(const Duration(seconds: 20));
  if (response.statusCode == 404) return null;
  if (response.statusCode != 200) throw http.ClientException('HTTP ${response.statusCode}', url);
  return jsonDecode(utf8.decode(response.bodyBytes));
}

class ListenBrainz {
  final Fetch fetch;
  final MusicBrainz musicBrainz;
  final Duration gap;

  ListenBrainz({Fetch? fetch, MusicBrainz? musicBrainz, this.gap = const Duration(milliseconds: 400)})
      : fetch = fetch ?? _get,
        musicBrainz = musicBrainz ?? MusicBrainz.instance;

  DateTime _next = DateTime(0);

  Future<Object?> _spaced(Uri url) async {
    final wait = _next.difference(DateTime.now());
    _next = (wait.isNegative ? DateTime.now() : _next).add(gap);
    if (!wait.isNegative) await Future<void>.delayed(wait);
    return fetch(url);
  }

  static bool _same(String a, String b) => titleKey(a) == titleKey(b);

  /// A played artist's MusicBrainz id: [known] (the one its genres were read with), else Wikidata's artist of the
  /// name, told apart by the songs [heard] when several share it, else MusicBrainz's, as the desktop app's
  /// recommend.artist_mbid
  Future<String?> artistId(String name, {String? known, Set<String> heard = const {}}) async {
    if (known != null) return known;
    var items = await musicBrainz.wikidataArtists(name, _same);
    if (items.length > 1) {
      final picked = await musicBrainz.wikidataByWorks(items, heard, titleKey);
      items = picked == null ? [] : [picked];
    }
    final ids = items.isEmpty ? const <String>[] : MusicBrainz.values(items.first, 'P434');
    return ids.firstOrNull ?? await musicBrainz.artistId(name, heard, titleKey);
  }

  /// The artists most alike to an artist, best first: [{name, mbid}]. [] when ListenBrainz knows none
  Future<List<Map<String, Object?>>> similar(String artistId, {int limit = 20}) async {
    final answer = await _spaced(
        Uri.parse(similarUrl).replace(queryParameters: {'artist_mbids': artistId, 'algorithm': similarAlgorithm}));
    return [
      for (final a in (answer is List ? answer : const []).whereType<Map>())
        if (a['name'] is String && a['artist_mbid'] != artistId) {'name': a['name'] as String, 'mbid': a['artist_mbid']},
    ].take(limit).toList();
  }

  /// Of an artist's most listened recordings, as ListenBrainz's radio picks them, the most listened first:
  /// [{title, artist}]. Their names come from one MusicBrainz search, as ListenBrainz's list of an artist's top
  /// recordings needs an account
  Future<List<Map<String, Object?>>> top(String artistId, {int limit = 8}) async {
    final answer = await _spaced(Uri.parse('$listenBrainzUrl/lb-radio/artist/$artistId').replace(queryParameters: {
      'mode': 'easy',
      'max_similar_artists': '1',
      'max_recordings_per_artist': '$limit',
      'pop_begin': '$popularFrom',
      'pop_end': '100',
    }));
    final picked = [
      for (final r in ((answer is Map ? answer[artistId] : null) as List? ?? const []).whereType<Map>())
        if (r['recording_mbid'] is String) r,
    ]..sort((a, b) => ((b['total_listen_count'] as num?) ?? 0).compareTo((a['total_listen_count'] as num?) ?? 0));
    final ids = {for (final r in picked) r['recording_mbid'] as String}.take(limit).toList();
    if (ids.isEmpty) return [];
    final found = {
      for (final r in ((await musicBrainz.get('/recording', {'query': ids.map((i) => 'rid:$i').join(' OR '), 'limit': '${ids.length}'}))[
                  'recordings'] as List? ??
              const [])
          .whereType<Map>())
        r['id']: r,
    };
    return [
      for (final id in ids)
        if (found[id] case final Map recording)
          if (((recording['artist-credit'] as List?) ?? const []).whereType<Map>().firstOrNull case final Map credit)
            // Its own, not one it only joins
            if ((credit['artist'] as Map?)?['id'] == artistId)
              {'title': recording['title'] as String? ?? '', 'artist': credit['name'] as String? ?? ''},
    ];
  }
}

const freshUrl = '$listenBrainzUrl/explore/fresh-releases/';
const _coverUrl = 'https://coverartarchive.org/release';
const _freshKinds = {'Album': 'album', 'EP': 'ep', 'Single': 'single'};

extension FreshReleases on ListenBrainz {
  /// The albums, EPs and singles MusicBrainz lists of the last [days] days and of as many ahead, as ListenBrainz
  /// gathers them, one per release group (its earliest release), as the desktop app's fresh_releases: [{id (the
  /// release group), release, title, type, date, credit, artists (their ids, the main one first), cover}]. About 1 MB,
  /// as the phone asks for it gzipped
  Future<List<Map<String, Object?>>> fresh(int days) async {
    final answer = await _spaced(Uri.parse(freshUrl).replace(queryParameters: {
      'days': '$days',
      'future': 'true',
      'sort': 'release_date',
    }));
    final found = <String, Map<String, Object?>>{};
    for (final r in (((answer is Map ? answer['payload'] : null) as Map?)?['releases'] as List? ?? const []).whereType<Map>()) {
      final kind = _freshKinds[r['release_group_primary_type']];
      final group = r['release_group_mbid'], date = r['release_date'], title = r['release_name'];
      if (kind == null || group is! String || date is! String || date.length < 10 || title is! String) continue;
      if (found[group] case final kept? when (kept['date'] as String).compareTo(date) <= 0) continue;
      final caa = r['caa_id'], caaRelease = r['caa_release_mbid'];
      found[group] = {
        'id': group,
        'release': r['release_mbid'] as String? ?? '',
        'title': title,
        'type': kind,
        'date': date.substring(0, 10),
        'credit': r['artist_credit_name'] as String? ?? '',
        'artists': ((r['artist_mbids'] as List?) ?? const []).whereType<String>().toList(),
        'cover': caa != null && caaRelease is String ? '$_coverUrl/$caaRelease/$caa-500.jpg' : null,
      };
    }
    return found.values.toList();
  }
}
