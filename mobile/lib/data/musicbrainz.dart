/// The free catalogs the phone's music facts come from while Deezer is off (built with --dart-define=DEEZER=true to
/// turn it on), as the desktop app's music/musicbrainz.py. Wikidata comes first: an artist's item gives its photo (P18,
/// from Wikimedia Commons) and MusicBrainz id (P434), an album's item its MusicBrainz release group (P436), whose cover
/// the Cover Art Archive gives. MusicBrainz is asked only for what Wikidata does not have. None needs an account. Only
/// artist, album and song names and the catalogs' own ids are sent, with the app's name and public page as the
/// User-Agent, never anything about the user. MusicBrainz allows one request a second from one address (shared with the
/// computer on the same network), so every request of the phone waits its turn here, a busy answer holds them all, and
/// after a request that still failed MusicBrainz is left alone for a few minutes.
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

/// MusicBrainz was not asked, as it failed a short while ago: the lookup is tried another time
class Unavailable implements Exception {
  const Unavailable();
}

/// After a MusicBrainz request that still failed, it is not asked for this long
const _breakFor = Duration(minutes: 5);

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

  final DateTime Function() clock;

  MusicBrainz({this.fetch = _fetch, this.gap = _gap, DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  Future<void> _turn = Future.value();
  DateTime? _closedUntil;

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
      if (_closedUntil != null && clock().isBefore(_closedUntil!)) throw const Unavailable();
      try {
        final answer = await _queued(() => fetch(url));
        return answer is Map ? answer.cast<String, Object?>() : {};
      } on Busy catch (busy) {
        if (attempt == 4) {
          _closedUntil = clock().add(_breakFor);
          rethrow;
        }
        final backoff = Duration(seconds: 2 << attempt);
        _holdEveryone(busy.retryAfter > backoff ? busy.retryAfter : backoff);
      } on http.ClientException catch (error) {
        // A server error, or the connection dropped (as MusicBrainz does to an address asking too much)
        if (!RegExp(r'HTTP 4\d\d').hasMatch(error.message)) _closedUntil = clock().add(_breakFor);
        rethrow;
      } on TimeoutException {
        _closedUntil = clock().add(_breakFor);
        rethrow;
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

  /// MusicBrainz's recordings of a song under an artist, shaped as Deezer's search answers so the catalog check's rules
  /// read them alike (the desktop app's recordings): a recording's disambiguation ("live, 2003-06-01") joins its title
  /// in brackets, and every credited artist is a contributor, so a song two artists share needs no second request
  Future<List<Map<String, dynamic>>> recordings(String who, String title) async {
    final answer = await get('/recording', {'query': 'recording:${quoted(title)} AND artist:${quoted(who)}', 'limit': '25'});
    return [
      for (final recording in ((answer['recordings'] as List?) ?? const []).cast<Map>())
        if (((recording['artist-credit'] as List?) ?? const []).cast<Map>() case final credits when credits.isNotEmpty)
          {
            'id': recording['id'],
            'title': '${recording['title'] ?? ''}'
                '${(recording['disambiguation'] as String?)?.isNotEmpty ?? false ? ' (${recording['disambiguation']})' : ''}',
            'artist': {'name': credits.first['name'] ?? (credits.first['artist'] as Map?)?['name'] ?? ''},
            'contributors': [
              for (final credit in credits) {'name': credit['name'] ?? ''},
            ],
          },
    ];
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

  /// An artist's photo from Wikimedia Commons through its MusicBrainz id's Wikidata item (P18), with its credit; null
  /// without one
  Future<(String, PhotoCredit)?> artistPhoto(String artistId) async {
    final details = await get('/artist/$artistId', {'inc': 'url-rels'});
    final item = ((details['relations'] as List?) ?? const [])
        .cast<Map>()
        .where((relation) => relation['type'] == 'wikidata')
        .map((relation) => ((relation['url'] as Map)['resource'] as String).replaceAll(RegExp(r'/+$'), '').split('/').last)
        .firstOrNull;
    if (item == null) return null;
    final entities = (await _wikidata({'action': 'wbgetentities', 'ids': item, 'props': 'claims'}))['entities'] as Map?;
    final entity = entities?[item] as Map?;
    return entity == null ? null : wikidataPhoto(entity);
  }

  var _wikidataRunning = 0;
  final _wikidataWaiting = <Completer<void>>[];

  /// A Wikidata answer, at most two at a time: Wikidata asks for no fixed pace, only not too many at once
  Future<Map<String, Object?>> _wikidata(Map<String, String> params) async {
    while (_wikidataRunning >= 2) {
      final turn = Completer<void>();
      _wikidataWaiting.add(turn);
      await turn.future;
    }
    _wikidataRunning++;
    try {
      final answer = await fetch(Uri.parse(_wikidataUrl).replace(queryParameters: {...params, 'format': 'json'}));
      return answer is Map ? answer.cast<String, Object?>() : {};
    } finally {
      _wikidataRunning--;
      if (_wikidataWaiting.isNotEmpty) _wikidataWaiting.removeAt(0).complete();
    }
  }

  /// A Wikidata item's values of one property: strings as they are, items as their ids
  static List<String> values(Map entity, String property) => [
        for (final claim in (((entity['claims'] as Map?)?[property] as List?) ?? const []).cast<Map>())
          switch (((claim['mainsnak'] as Map?)?['datavalue'] as Map?)?['value']) {
            final String text => text,
            final Map item when item['id'] is String => item['id'] as String,
            _ => null,
          },
      ].whereType<String>().toList();

  static List<String> _names(Map entity) => [
        for (final label in ((entity['labels'] as Map?) ?? const {}).values.cast<Map>()) label['value'] as String,
        for (final aliases in ((entity['aliases'] as Map?) ?? const {}).values.cast<List>())
          for (final alias in aliases.cast<Map>()) alias['value'] as String,
      ];

  /// The Wikidata items called [name] (a label or another name in any language, without regard to case) that the
  /// search [filters] keep, such as "haswbstatement:P434" for items holding a MusicBrainz artist id
  Future<List<Map>> _itemsNamed(String name, bool Function(String, String) same, String filters) async {
    final answer = await _wikidata(
        {'action': 'query', 'list': 'search', 'srsearch': '$name $filters', 'srnamespace': '0', 'srlimit': '10'});
    final ids = [
      for (final hit in ((answer['query'] as Map?)?['search'] as List? ?? const []).cast<Map>()) hit['title'] as String,
    ];
    if (ids.isEmpty) return [];
    final entities =
        ((await _wikidata({'action': 'wbgetentities', 'ids': ids.join('|'), 'props': 'claims|labels|aliases'}))['entities']
                as Map?) ??
            const {};
    return [
      for (final id in ids)
        if (entities[id] case final Map entity when _names(entity).any((other) => same(other, name))) entity,
    ];
  }

  /// Wikidata's artists by name, kept while the app runs: every cover of an artist asks for them
  final _artists = <String, Future<List<Map>>>{};

  /// Wikidata's artists of this name: items holding a MusicBrainz artist id
  Future<List<Map>> wikidataArtists(String name, bool Function(String, String) same) {
    final key = name.toLowerCase();
    if (_artists.length > 2000) _artists.clear();
    return _artists[key] ??= _itemsNamed(name, same, 'haswbstatement:P434').catchError((Object error) {
      _artists.remove(key);
      throw error;
    });
  }

  /// Of same named artists, the one whose works on Wikidata (items it performs, P175) match most of the album and song
  /// names [heard] (as [titleKey] gives them); null when none matches, so MusicBrainz is asked instead
  Future<Map?> wikidataByWorks(List<Map> items, Set<String> heard, String Function(String) titleKey) async {
    Map? best;
    var bestHits = 0;
    for (final entity in items) {
      final answer = await _wikidata({
        'action': 'query',
        'list': 'search',
        'srsearch': 'haswbstatement:P175=${entity['id']}',
        'srnamespace': '0',
        'srlimit': '50',
      });
      final ids = [
        for (final hit in ((answer['query'] as Map?)?['search'] as List? ?? const []).cast<Map>()) hit['title'] as String,
      ];
      if (ids.isEmpty) continue;
      final works = ((await _wikidata({'action': 'wbgetentities', 'ids': ids.join('|'), 'props': 'labels|aliases'}))[
              'entities'] as Map?) ??
          const {};
      final hits = {for (final work in works.values.cast<Map>()) ..._names(work).map(titleKey)}.intersection(heard).length;
      if (hits > bestHits) {
        best = entity;
        bestHits = hits;
      }
    }
    return best;
  }

  /// The Wikidata item holding a MusicBrainz artist id (P434), found by Wikidata's own search: no MusicBrainz request
  Future<Map?> wikidataItem(String artistId) async {
    final answer = await _wikidata(
        {'action': 'query', 'list': 'search', 'srsearch': 'haswbstatement:P434=$artistId', 'srnamespace': '0', 'srlimit': '1'});
    final hits = ((answer['query'] as Map?)?['search'] as List? ?? const []).cast<Map>();
    if (hits.isEmpty) return null;
    final id = hits.first['title'] as String;
    return ((await _wikidata({'action': 'wbgetentities', 'ids': id, 'props': 'claims'}))['entities'] as Map?)?[id] as Map?;
  }

  /// A Wikidata genre's English label as the app names genres: lower case, without a closing "music" ("rock music"
  /// is "rock"), as the desktop app's genre_name
  static String genreName(String label) {
    final name = label.trim().replaceFirst(RegExp(r'\s+music$', caseSensitive: false), '').toLowerCase();
    return name == 'music' ? '' : name;
  }

  /// An artist item's genres (P136), its main genre first, as the desktop app's wikidata_genres: ranked by how many of
  /// the artist's works name them, as Wikidata keeps no order (Linkin Park's list starts with hip-hop), the preferred
  /// ones first among equals; an artist without genres of its own takes its works' most named
  Future<List<String>> wikidataGenres(Map entity) async {
    final claims = [
      for (final claim in (((entity['claims'] as Map?)?['P136'] as List?) ?? const []).cast<Map>())
        if (claim['rank'] != 'deprecated') claim,
    ];
    final ordered = [...claims.where((c) => c['rank'] == 'preferred'), ...claims.where((c) => c['rank'] != 'preferred')];
    final own = <String>[];
    for (final claim in ordered) {
      final value = ((claim['mainsnak'] as Map?)?['datavalue'] as Map?)?['value'];
      if (value is Map && value['id'] is String && !own.contains(value['id'])) own.add(value['id'] as String);
    }
    final votes = <String, int>{};
    try {
      if (entity['id'] is String) {
        final answer = await _wikidata({
          'action': 'query',
          'list': 'search',
          'srsearch': 'haswbstatement:P175=${entity['id']} haswbstatement:P136',
          'srnamespace': '0',
          'srlimit': '50',
        });
        final ids = [
          for (final hit in ((answer['query'] as Map?)?['search'] as List? ?? const []).cast<Map>()) hit['title'] as String,
        ];
        if (ids.isNotEmpty) {
          final works =
              ((await _wikidata({'action': 'wbgetentities', 'ids': ids.join('|'), 'props': 'claims'}))['entities'] as Map?) ??
                  const {};
          for (final work in works.values.cast<Map>()) {
            for (final genre in values(work, 'P136').toSet()) {
              votes[genre] = (votes[genre] ?? 0) + 1;
            }
          }
        }
      }
    } catch (_) {
      // Unranked then
    }
    int byVotes(String a, String b) => (votes[b] ?? 0).compareTo(votes[a] ?? 0);
    // A stable sort keeps the preferred and the item's order among equals
    final ids = own.isNotEmpty
        ? (own.indexed.toList()..sort((a, b) => byVotes(a.$2, b.$2) != 0 ? byVotes(a.$2, b.$2) : a.$1.compareTo(b.$1)))
            .map((each) => each.$2)
            .toList()
        : (votes.keys.toList()..sort(byVotes)).take(3).toList();
    if (ids.isEmpty) return [];
    final labels = ((await _wikidata({'action': 'wbgetentities', 'ids': ids.take(50).join('|'), 'props': 'labels', 'languages': 'en'}))[
            'entities'] as Map?) ??
        const {};
    final names = <String>[];
    for (final id in ids) {
      final name = genreName((((labels[id] as Map?)?['labels'] as Map?)?['en'] as Map?)?['value'] as String? ?? '');
      if (name.isNotEmpty && !names.contains(name)) names.add(name);
    }
    return names;
  }

  /// An artist item's photo (P18) from Commons with its credit; null when it has none
  Future<(String, PhotoCredit)?> wikidataPhoto(Map entity) async {
    final files = values(entity, 'P18');
    return files.isEmpty ? null : _commonsPhoto(files.first);
  }

  /// The MusicBrainz release groups (P436) of the album's Wikidata items: the same title by one of the artist's items.
  /// No MusicBrainz request is made
  Future<List<String>> wikidataReleaseGroups(List<String> artists, String album, bool Function(String, String) same) async {
    final groups = <String>[];
    for (final who in artists) {
      final performers = [for (final entity in await wikidataArtists(who, same)) entity['id'] as String]..sort();
      for (final performer in performers) {
        for (final entity in await _itemsNamed(album, same, 'haswbstatement:P175=$performer haswbstatement:P436')) {
          groups.addAll(values(entity, 'P436').where((group) => !groups.contains(group)));
        }
      }
    }
    return groups;
  }

  /// An album's cover through its Wikidata item's release group, from the Cover Art Archive
  Future<String?> wikidataCover(List<String> artists, String album, bool Function(String, String) same) async {
    for (final group in await wikidataReleaseGroups(artists, album, same)) {
      final found = await _frontCover(group);
      if (found != null) return found;
    }
    return null;
  }

  /// An album's tracks in order with their length ({title, ms}), from one of its official releases at MusicBrainz,
  /// its release group found through Wikidata first: the release named as the edition played ("Meteora (Bonus
  /// Edition)") when there is one, else the earliest, as the desktop app's tracklist. Null when MusicBrainz does not
  /// have the album
  Future<List<Map<String, Object>>?> tracklist(
      List<String> artists, String album, String edition, bool Function(String, String) same) async {
    var groups = await wikidataReleaseGroups(artists, album, same);
    if (groups.isEmpty) {
      groups = [
        for (final who in artists)
          for (final group in (((await get('/release-group',
                      {'query': 'releasegroup:${quoted(album)} AND artist:${quoted(who)}', 'limit': '5'}))['release-groups']
                  as List?) ??
              const [])
              .cast<Map>())
            if (same(group['title'] as String? ?? '', album) && same(_credited(group), who)) group['id'] as String,
      ];
    }
    for (final group in groups) {
      final releases =
          (((await get('/release', {'release-group': group, 'status': 'official', 'limit': '50'}))['releases'] as List?) ??
                  const [])
              .cast<Map>();
      if (releases.isEmpty) continue;
      final named = [
        for (final release in releases)
          if ((release['title'] as String? ?? '').toLowerCase() == edition.toLowerCase()) release,
      ];
      String date(Map release) => release['date'] as String? ?? '9999';
      final release = (named.isNotEmpty ? named : releases).reduce((a, b) => date(b).compareTo(date(a)) < 0 ? b : a);
      final details = await get('/release/${release['id']}', {'inc': 'recordings'});
      final tracks = <Map<String, Object>>[
        for (final medium in ((details['media'] as List?) ?? const []).cast<Map>())
          for (final track in ((medium['tracks'] as List?) ?? const []).cast<Map>())
            {'title': track['title'] as String? ?? '', 'ms': (track['length'] as num?)?.toInt() ?? 0},
      ];
      if (tracks.isNotEmpty) return tracks;
    }
    return null;
  }

  /// The albums, EPs and singles of some artists (by MusicBrainz id, or by name when the id is not known) whose first
  /// release falls between two days, in one search, as the desktop app's coming_releases: [{id (the release group),
  /// title, type, date, credit, artists (their ids, the main one first)}], only those with a whole date
  Future<List<Map<String, Object?>>> comingReleases(List<String> ids, List<String> names, String first, String last) async {
    final who = [for (final id in ids) 'arid:$id', for (final name in names) 'artistname:${quoted(name)}'];
    if (who.isEmpty) return [];
    final query = 'firstreleasedate:[$first TO $last] AND (${who.join(' OR ')}) '
        'AND (primarytype:album OR primarytype:ep OR primarytype:single)';
    const kinds = {'Album': 'album', 'EP': 'ep', 'Single': 'single'};
    return [
      for (final group in (((await get('/release-group', {'query': query, 'limit': '100'}))['release-groups'] as List?) ??
              const [])
          .cast<Map>())
        if (kinds[group['primary-type']] case final String kind)
          if ((group['first-release-date'] as String? ?? '').length == 10)
            {
              'id': group['id'] as String,
              'title': group['title'] as String? ?? '',
              'type': kind,
              'date': group['first-release-date'] as String,
              'credit': _credited(group),
              'artists': [
                for (final credit in ((group['artist-credit'] as List?) ?? const []).cast<Map>())
                  (credit['artist'] as Map?)?['id'] as String? ?? '',
              ],
            },
    ];
  }

  /// The song titles of a release, in order, as the desktop app's release_titles
  Future<List<String>> releaseTitles(String releaseId) async {
    final details = await get('/release/$releaseId', {'inc': 'recordings'});
    return [
      for (final medium in ((details['media'] as List?) ?? const []).cast<Map>())
        for (final track in ((medium['tracks'] as List?) ?? const []).cast<Map>()) track['title'] as String? ?? '',
    ];
  }

  /// A Commons file's address at the photo width with the credit its licence asks for
  Future<(String, PhotoCredit)?> _commonsPhoto(String file) async {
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
