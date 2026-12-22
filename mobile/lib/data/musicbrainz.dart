/// The free catalogs the phone's music facts come from while Deezer is off (built with --dart-define=DEEZER=true to
/// turn it on), as the desktop app's music/musicbrainz.py: MusicBrainz for releases and recordings, the Cover Art
/// Archive for covers, Wikidata and Wikimedia Commons for artist photos. None needs an account. Only artist, album and
/// song names and the catalogs' own ids are sent, with the app's name and public page as the User-Agent MusicBrainz
/// asks for, never anything about the user. MusicBrainz allows one request a second, so every request of the phone
/// (genres, covers and photos alike) waits its turn here.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:http/http.dart' as http;

import 'models.dart';

/// Whether the jobs moved to the free catalogs still ask Deezer, for when Deezer agrees
const deezerOn = bool.fromEnvironment('DEEZER');

const musicBrainzUrl = 'https://musicbrainz.org/ws/2';
const _coverArtUrl = 'https://coverartarchive.org';
const _wikidataUrl = 'https://www.wikidata.org/w/api.php';
const _commonsUrl = 'https://commons.wikimedia.org/w/api.php';
const userAgent = 'Songlog/1.0 ( https://xendoksia.github.io/songlog-site/ )';
const _gap = Duration(milliseconds: 1100);
const _photoWidth = 500;

/// A plain answer: the decoded JSON, null for a 404 (nothing there), raised for anything else so it is asked again
typedef Fetch = Future<Object?> Function(Uri url);

/// MusicBrainz is busy (503), with the pause its Retry-After asks for when it gives one
class Busy implements Exception {
  final Duration retryAfter;

  const Busy([this.retryAfter = Duration.zero]);
}

Future<Object?> _fetch(Uri url) async {
  final response = await http.get(url, headers: {'User-Agent': userAgent}).timeout(const Duration(seconds: 20));
  if (response.statusCode == 404) return null;
  if (response.statusCode == 503) {
    throw Busy(Duration(seconds: int.tryParse(response.headers['retry-after'] ?? '') ?? 0));
  }
  if (response.statusCode != 200) throw http.ClientException('HTTP ${response.statusCode}', url);
  return jsonDecode(utf8.decode(response.bodyBytes));
}

/// A phrase for a MusicBrainz search, with the search language's own characters escaped
String quoted(String text) => '"${text.replaceAllMapped(RegExp(r'([+\-&|!(){}\[\]^"~*?:\\/])'), (m) => '\\${m[1]}')}"';

String _credited(Map item) => [
      for (final part in ((item['artist-credit'] as List?) ?? const []).cast<Map>())
        '${part['name'] ?? ''}${part['joinphrase'] ?? ''}',
    ].join();

/// Release group types in the order a cover is taken from: the album before a single, others last
const _typeOrder = {'Album': 0, 'EP': 1, 'Single': 2};

/// Who took a Commons photo and under which licence, which its licence asks to show
typedef PhotoCredit = ({String author, String license, String source});

class MusicBrainz {
  /// Without the pause under `flutter test`, where every request fails at once and a pause left waiting fails a
  /// widget test
  static final instance = MusicBrainz(gap: Platform.environment.containsKey('FLUTTER_TEST') ? Duration.zero : _gap);

  final Fetch fetch;

  /// The pause between two requests, shorter only in tests
  final Duration gap;

  MusicBrainz({this.fetch = _fetch, this.gap = _gap});

  Future<void> _turn = Future.value();

  /// Runs a request when the one before it has ended and a second has gone by since
  Future<T> _queued<T>(Future<T> Function() task) {
    final run = _turn.then((_) => task());
    Future<void> pause() => gap == Duration.zero ? Future.value() : Future<void>.delayed(gap);
    _turn = run.then((_) => pause(), onError: (_) => pause());
    return run;
  }

  /// Holds the whole queue: after a 503 every waiting lookup pauses, not just the one refused
  void _holdEveryone(Duration pause) {
    if (gap == Duration.zero) return;
    _turn = _turn.then((_) => Future<void>.delayed(pause));
  }

  /// A MusicBrainz answer in this phone's turn. A 503 (too many requests, also when the computer on the same network
  /// asks at the same time) holds the whole queue for as long as the server's Retry-After asks, else 2, 4, 8 and 16
  /// seconds, then is raised, so it is asked another time rather than taken as found nothing
  Future<Map<String, Object?>> get(String path, Map<String, String> params) async {
    final url = Uri.parse('$musicBrainzUrl$path').replace(queryParameters: {...params, 'fmt': 'json'});
    for (var attempt = 0;; attempt++) {
      try {
        final answer = await _queued(() => fetch(url));
        return answer is Map ? answer.cast<String, Object?>() : {};
      } on Busy catch (busy) {
        if (attempt == 4) rethrow;
        final backoff = Duration(seconds: 2 << attempt);
        _holdEveryone(busy.retryAfter > backoff ? busy.retryAfter : backoff);
      }
    }
  }

  Future<String?> _frontCover(String groupId) async {
    final answer = await fetch(Uri.parse('$_coverArtUrl/release-group/$groupId'));
    if (answer is! Map) return null;
    for (final image in ((answer['images'] as List?) ?? const []).cast<Map>()) {
      if (image['front'] == true) {
        final thumbnails = (image['thumbnails'] as Map?) ?? const {};
        return (thumbnails['500'] ?? thumbnails['large'] ?? image['image']) as String?;
      }
    }
    return null;
  }

  /// A cover for a song, as the desktop app's cover_url: its album's release group when the album is known, else
  /// the earliest album or single holding the recording. [artists] are the names to try, [titles] the song's forms,
  /// and [same] compares two names as the app does
  Future<String?> coverUrl(List<String> artists, String album, List<String> titles, bool Function(String, String) same) async {
    for (final who in artists) {
      if (album.isNotEmpty) {
        final answer = await get('/release-group', {'query': 'releasegroup:${quoted(album)} AND artist:${quoted(who)}', 'limit': '5'});
        for (final group in ((answer['release-groups'] as List?) ?? const []).cast<Map>()) {
          if (same(group['title'] as String? ?? '', album) && same(_credited(group), who)) {
            final found = await _frontCover(group['id'] as String);
            if (found != null) return found;
          }
        }
      }
      for (final title in titles) {
        final answer = await get('/recording', {'query': 'recording:${quoted(title)} AND artist:${quoted(who)}', 'limit': '10'});
        final groups = <(int, String, String)>{};
        for (final recording in ((answer['recordings'] as List?) ?? const []).cast<Map>()) {
          if (!same(recording['title'] as String? ?? '', title) || !same(_credited(recording), who)) continue;
          for (final release in ((recording['releases'] as List?) ?? const []).cast<Map>()) {
            final group = (release['release-group'] as Map?) ?? const {};
            if (group['id'] == null || ((group['secondary-types'] as List?) ?? const []).isNotEmpty) continue;
            groups.add((_typeOrder[group['primary-type']] ?? 3, release['date'] as String? ?? '9999', group['id'] as String));
          }
        }
        final sorted = groups.toList()
          ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3));
        for (final (_, _, id) in sorted.take(4)) {
          final found = await _frontCover(id);
          if (found != null) return found;
        }
      }
    }
    return null;
  }

  /// The MusicBrainz id of an artist whose releases match the album or track names heard, as the desktop app's
  /// artist_info.find_artist, so a different artist of the same name is not taken
  Future<String?> artistId(String artist, Set<String> heard, String Function(String) titleKey) async {
    const candidates = 4;
    for (final name in nameVariants(artist)) {
      final results = ((await get('/artist/', {'query': 'artist:${quoted(name)}', 'limit': '10'}))['artists'] as List?) ?? [];
      final sameName = results.cast<Map>().where((a) =>
          textKey(a['name'] as String?) == textKey(name) ||
          ((a['aliases'] as List?) ?? []).cast<Map>().any((alias) => textKey(alias['name'] as String?) == textKey(name)));
      String? best;
      var bestHits = 0;
      for (final candidate in sameName.take(candidates)) {
        final groups =
            ((await get('/release-group', {'artist': candidate['id'] as String, 'limit': '100'}))['release-groups'] as List?) ?? [];
        final hits = groups.cast<Map>().map((g) => titleKey(g['title'] as String? ?? '')).toSet().intersection(heard);
        if (hits.length > bestHits) {
          best = candidate['id'] as String;
          bestHits = hits.length;
        }
      }
      if (best != null) return best;
    }
    return null;
  }

  /// An artist's photo from Wikimedia Commons through its Wikidata item (P18), with its credit; null without one
  Future<(String, PhotoCredit)?> artistPhoto(String artistId) async {
    final details = await get('/artist/$artistId', {'inc': 'url-rels'});
    final item = ((details['relations'] as List?) ?? const [])
        .cast<Map>()
        .where((relation) => relation['type'] == 'wikidata')
        .map((relation) => ((relation['url'] as Map)['resource'] as String).replaceAll(RegExp(r'/+$'), '').split('/').last)
        .firstOrNull;
    if (item == null) return null;
    final entity = await fetch(Uri.parse(_wikidataUrl)
        .replace(queryParameters: {'action': 'wbgetentities', 'ids': item, 'props': 'claims', 'format': 'json'}));
    final claims = (((entity as Map?)?['entities'] as Map?)?[item] as Map?)?['claims'] as Map?;
    final file = ((claims?['P18'] as List?) ?? const [])
        .cast<Map>()
        .map((claim) => ((claim['mainsnak'] as Map?)?['datavalue'] as Map?)?['value'])
        .whereType<String>()
        .firstOrNull;
    if (file == null) return null;
    final answer = await fetch(Uri.parse(_commonsUrl).replace(queryParameters: {
      'action': 'query',
      'titles': 'File:$file',
      'prop': 'imageinfo',
      'iiprop': 'url|extmetadata',
      'iiurlwidth': '$_photoWidth',
      'format': 'json',
    }));
    final pages = (((answer as Map?)?['query'] as Map?)?['pages'] as Map?) ?? const {};
    for (final page in pages.values.cast<Map>()) {
      for (final info in ((page['imageinfo'] as List?) ?? const []).cast<Map>()) {
        final meta = (info['extmetadata'] as Map?) ?? const {};
        String plain(String key) => (((meta[key] as Map?)?['value'] as String?) ?? '')
            .replaceAll(RegExp(r'<[^>]+>'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        final url = (info['thumburl'] ?? info['url']) as String?;
        if (url == null) return null;
        return (
          url,
          (author: plain('Artist'), license: plain('LicenseShortName'), source: info['descriptionurl'] as String? ?? ''),
        );
      }
    }
    return null;
  }
}
