/// Album covers and artist photos, found the same way as the desktop app's artwork.py: covers at MusicBrainz and the
/// Cover Art Archive, artist photos at Wikimedia Commons through MusicBrainz and Wikidata, each with the credit its
/// licence asks for (musicbrainz.dart), or at Deezer's search when built with DEEZER on. None needs an account. The
/// picture addresses are kept on the phone; the pictures themselves are cached by cached_network_image.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File, Platform;

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cover_policy.dart';
import 'genres.dart';
import 'models.dart';
import 'musicbrainz.dart';
import 'shared_cache.dart';
import 'stats.dart';

export 'musicbrainz.dart' show Fetch, PhotoCredit;

const _searchUrl = 'https://api.deezer.com';

/// A lookup that found nothing is tried again after this long
const retryAfter = Duration(days: 7);

/// Deezer returns this placeholder path for artists without a photo
const _emptyPicture = '/images/artist//';

/// Raised when misses should be looked up again: 3 since collaborations are also searched by their main artist
const _cacheVersion = 3;

Future<Object?> _fetch(Uri url) async {
  final response = await http.get(url).timeout(const Duration(seconds: 20));
  if (response.statusCode != 200) throw http.ClientException('HTTP ${response.statusCode}', url);
  return jsonDecode(utf8.decode(response.bodyBytes));
}

class Artwork {
  static final instance = Artwork();

  final Fetch fetch;
  final DateTime Function() clock;

  /// Deezer allows about 50 requests in 5 seconds; a long list must not run into it
  final int parallel;

  /// Whether covers and photos come from Deezer rather than the free catalogs
  final bool deezer;

  final MusicBrainz _musicBrainz;

  /// The album and track names heard from an artist (by its key), to tell it from another of the same name; set
  /// by the home screen once the plays are loaded
  Set<String> Function(String artistKey) heard = (_) => const {};

  /// The app's own folder, where the recorder keeps the covers the music apps gave (another one in tests)
  final Future<Directory> Function() supportFolder;

  Artwork(
      {this.fetch = _fetch,
      DateTime Function()? clock,
      this.parallel = 4,
      this.deezer = deezerOn,
      MusicBrainz? musicBrainz,
      this.supportFolder = getApplicationSupportDirectory,
      SharedCache? shared,
      CoverPolicy? policy})
      : clock = clock ?? DateTime.now,
        policy = policy ?? CoverPolicy.instance,
        _musicBrainz = musicBrainz ?? MusicBrainz.instance,
        _shared = shared ?? SharedCache.instance;

  /// What other devices found already (shared_cache.dart)
  final SharedCache _shared;

  /// Covers turned off from afar (cover_policy.dart), asked before the phone's own covers too
  final CoverPolicy policy;

  /// key → picture address, or "" with the time when nothing was found
  Map<String, Object?>? _cache;
  Future<Map<String, Object?>>? _loading;
  final _pending = <String, Future<String?>>{};
  var _running = 0;
  final _waiting = <Completer<void>>[];
  Timer? _saveTimer;

  /// Loaded once even when many pictures are asked for at the same time
  Future<Map<String, Object?>> _load() => _loading ??= () async {
        try {
          final prefs = await SharedPreferences.getInstance();
          _cache = (jsonDecode(prefs.getString('ARTWORK') ?? '{}') as Map).cast<String, Object?>();
          if (prefs.getInt('ARTWORK_VERSION') != _cacheVersion) {
            _cache!.removeWhere((_, entry) => entry is int);
            await prefs.setInt('ARTWORK_VERSION', _cacheVersion);
          }
        } catch (_) {
          _cache = {};
        }
        return _cache!;
      }();

  void _save() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('ARTWORK', jsonEncode(_cache));
      } catch (_) {}
    });
  }

  /// The cover of a track; tracks of one album share it, as in the desktop app. None while covers are off or this
  /// one is blocked
  Future<String?> cover(String artist, String album, String name) async =>
      !policy.allowsCover(artist, album, name) ? null : _lookup(
    album.isNotEmpty ? 'cover:${textKey(artist)}|${textKey(album)}' : 'cover:${textKey(artist)}||${textKey(name)}',
    () => deezer ? _findCover(artist, name) : _freeCover(artist, album, [name, plainTitle(name)]),
  );

  Future<String?> albumCover(String artist, String album) async =>
      !policy.allowsCover(artist, album, '') ? null : _lookup(
    'cover:${textKey(artist)}|${textKey(album)}',
    () => deezer ? _findAlbumCover(artist, album) : _freeCover(artist, album, const []),
  );

  Future<String?> artistPhoto(String artist) =>
      _lookup('artist:${textKey(artist)}', () => deezer ? _findArtistPhoto(artist) : _freeArtistPhoto(artist));

  /// Who took an artist's Commons photo and its licence, once the photo was found; null for a Deezer one
  Future<PhotoCredit?> photoCredit(String artist) async {
    await artistPhoto(artist);
    try {
      final saved = (await _load())['credit:${textKey(artist)}'];
      if (saved is! String) return null;
      final credit = jsonDecode(saved) as Map;
      return (author: credit['author'] as String, license: credit['license'] as String, source: credit['source'] as String);
    } catch (_) {
      return null;
    }
  }

  /// Every credit kept, without looking any photo up: the artist's name as it was looked up (null for one kept
  /// before the name was), its key and the credit, for the photo credits page
  Future<List<({String? artist, String key, PhotoCredit credit})>> keptCredits() async {
    final found = <({String? artist, String key, PhotoCredit credit})>[];
    try {
      for (final MapEntry(:key, :value) in (await _load()).entries) {
        if (!key.startsWith('credit:') || value is! String) continue;
        final saved = jsonDecode(value) as Map;
        found.add((
          artist: saved['artist'] as String?,
          key: key.substring('credit:'.length),
          credit: (author: '${saved['author'] ?? ''}', license: '${saved['license'] ?? ''}', source: '${saved['source'] ?? ''}'),
        ));
      }
    } catch (_) {
      // A credit unreadable: the ones read so far
    }
    return found;
  }

  static bool _same(String a, String b) => textKey(plainTitle(a)) == textKey(plainTitle(b));

  /// Wikidata first, which needs no MusicBrainz request, then MusicBrainz for what it does not have
  Future<String?> _freeCover(String artist, String album, List<String> titles) async {
    // An album's cover is the same for every song of it, and for everyone
    final key = album.isNotEmpty
        ? SharedCache.key('cover', [artist, plainTitle(album)])
        : SharedCache.key('cover', [artist, '', titles.first]);
    return await _shared.lookup(key, () => _catalogCover(artist, album, titles)) as String?;
  }

  Future<String?> _catalogCover(String artist, String album, List<String> titles) async {
    if (album.isNotEmpty) {
      final found = await _musicBrainz.wikidataCover(nameVariants(artist), plainTitle(album), _same);
      if (found != null) return found;
    }
    return _musicBrainz.coverUrl(nameVariants(artist), album.isEmpty ? '' : plainTitle(album), titles.toSet().toList(), _same);
  }

  /// The album's track list as JSON from MusicBrainz, its release group found through Wikidata first
  Future<String?> _freeTracklist(String artist, String album) async {
    final tracks = await _shared.lookup(SharedCache.key('tracklist', [artist, album]),
        () => _musicBrainz.tracklist(nameVariants(artist), plainTitle(album), album, _same));
    return tracks == null ? null : jsonEncode(tracks);
  }

  /// A collaboration gets its main artist's photo. Wikidata's artist of the name gives it; only when several share
  /// the name is MusicBrainz asked which one the history's albums and songs belong to (the id kept from the genres'
  /// lookup when that came first), and only when Wikidata has none is the artist looked up there
  Future<String?> _freeArtistPhoto(String artist) async {
    for (final who in nameVariants(artist)) {
      final heard = this.heard(textKey(who)).map(titleKey).where((t) => t.isNotEmpty).toSet();
      Future<String?> id() async => Genres.instance.idOf(textKey(who)) ?? await _musicBrainz.artistId(who, heard, titleKey);

      var items = await _musicBrainz.wikidataArtists(who, _same);
      if (items.length > 1) {
        // Told apart on Wikidata by the albums and songs heard, MusicBrainz only when that does not settle it
        final picked = await _musicBrainz.wikidataByWorks(items, heard, titleKey);
        if (picked != null) {
          items = [picked];
        } else {
          final known = await id();
          items = [for (final item in items) if (MusicBrainz.values(item, 'P434').contains(known)) item];
        }
      }
      final (String, PhotoCredit)? found;
      if (items.isNotEmpty) {
        found = await _musicBrainz.wikidataPhoto(items.first);
      } else {
        final known = await id();
        found = known == null ? null : await _musicBrainz.artistPhoto(known);
      }
      if (found != null) {
        final (url, credit) = found;
        // With the artist's name, for the photo credits page
        (await _load())['credit:${textKey(artist)}'] = jsonEncode(
            {'author': credit.author, 'license': credit.license, 'source': credit.source, 'artist': artist});
        return url;
      }
    }
    return null;
  }

  /// The tracks of an album in album order with their length in milliseconds, or null when Deezer does not have it
  Future<List<(String, int)>?> tracklist(String artist, String album) async {
    final found = await _lookup('tracks:${textKey(artist)}|${textKey(album)}',
        () => deezer ? _findTracklist(artist, album) : _freeTracklist(artist, album));
    if (found == null) return null;
    return [
      for (final track in (jsonDecode(found) as List).cast<Map<String, dynamic>>())
        (track['title'] as String, track['ms'] as int),
    ];
  }

  /// The titles of an album's tracks for counting a single under it (singlesInAlbums): looked up when [fetch], else
  /// only what was looked up before, null when not yet
  Future<List<String>?> titles(String artist, String album, {required bool fetch}) async {
    if (fetch) return (await tracklist(artist, album))?.map((track) => track.$1).toList() ?? [];
    try {
      final known = _known(await _load(), 'tracks:${textKey(artist)}|${textKey(album)}');
      if (known == null) return null;
      if (known.isEmpty) return [];
      return [for (final track in (jsonDecode(known) as List).cast<Map<String, dynamic>>()) track['title'] as String];
    } catch (_) {
      return null;
    }
  }

  /// What the cache knows: the address, "" for nothing found lately, null when not looked up yet
  String? _known(Map<String, Object?> cache, String key) {
    final entry = cache[key];
    if (entry is String) return entry;
    if (entry is int && clock().difference(DateTime.fromMillisecondsSinceEpoch(entry)) < retryAfter) return '';
    return null;
  }

  /// The covers the music apps gave with the songs played, kept by the phone's recorder (DeviceCovers.kt), by cover
  /// key: a file address. Read again when the recorder has listed more
  final _device = <String, String>{};
  var _deviceRead = -1;
  Directory? _deviceFolder;
  /// Under `flutter test` the app's folder is not asked for, as a widget test waits for the answer forever; a test
  /// gives its own folder
  late var _noDevice =
      supportFolder == getApplicationSupportDirectory && Platform.environment.containsKey('FLUTTER_TEST');

  /// A played song's cover as its app showed it, found by the keys [cover] and [albumCover] use, the album with and
  /// without its edition note; null when the recorder kept none
  Future<String?> _deviceCover(String key) async {
    if (_noDevice) return null;
    try {
      final folder = _deviceFolder ??= Directory('${(await supportFolder()).path}/device_covers');
      final index = File('${folder.path}/index.tsv');
      final length = index.existsSync() ? index.lengthSync() : 0;
      if (length != _deviceRead) {
        _deviceRead = length;
        for (final line in length == 0 ? const <String>[] : index.readAsLinesSync()) {
          final parts = line.split('\t');
          if (parts.length != 4) continue;
          final (artist, album, title, file) = (parts[0], parts[1], parts[2], parts[3]);
          final keys = album.isEmpty
              ? ['cover:${textKey(artist)}||${textKey(title)}']
              : ['cover:${textKey(artist)}|${textKey(plainAlbum(album))}', 'cover:${textKey(artist)}|${textKey(album)}'];
          for (final key in keys) {
            _device.putIfAbsent(key, () => 'file://${folder.path}/$file');
          }
        }
      }
      return _device[key];
    } catch (_) {
      // No folder to read (tests, or another platform): the catalogs as before
      _noDevice = true;
      return null;
    }
  }

  Future<String?> _lookup(String key, Future<String?> Function() find) {
    return _pending[key] ??= () async {
      try {
        if (key.startsWith('cover:')) {
          final kept = await _deviceCover(key);
          if (kept != null) return kept;
        }
        final cache = await _load();
        final known = _known(cache, key);
        if (known != null) return known.isEmpty ? null : known;
        final url = await _limited(find);
        cache[key] = url ?? clock().millisecondsSinceEpoch;
        _save();
        return url;
      } catch (_) {
        return null; // offline: tried again next time
      } finally {
        _pending.remove(key);
      }
    }();
  }

  Future<T> _limited<T>(Future<T> Function() task) async {
    while (_running >= parallel) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _running++;
    try {
      return await task();
    } finally {
      _running--;
      if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
    }
  }

  Future<List<Map<String, dynamic>>> _search(String path, String query) async {
    final result = await fetch(Uri.parse('$_searchUrl$path').replace(queryParameters: {'q': query, 'limit': '5'}));
    // An error such as Deezer's rate limit is not "nothing found": raised, so the picture is tried again later
    if (result is Map && result['error'] != null) throw StateError('Deezer: ${result['error']}');
    final data = result is Map ? result['data'] : null;
    return data is List ? data.whereType<Map<String, dynamic>>().toList() : [];
  }

  /// Exact search first, then a loose one; only the same artist counts
  Future<List<Map<String, dynamic>>> _searchBoth(String path, String exact, String loose) async {
    final results = await _search(path, exact);
    return results.isNotEmpty ? results : _search(path, loose);
  }

  static String _artistOf(Map<String, dynamic> result) => textKey((result['artist'] as Map?)?['name'] as String?);

  /// The address of Deezer's 30 second preview of a track, or null, as the desktop app's find_preview. The address
  /// carries a signature that runs out after a while, so it is looked up when it is played, not kept
  Future<String?> preview(String artist, String name) => _limited(() async {
        for (final who in nameVariants(artist)) {
          for (final title in {name, plainTitle(name)}) {
            final results = await _searchBoth('/search', 'artist:"$who" track:"$title"', '$who $title');
            for (final result in results) {
              final url = result['preview'] as String?;
              if (_artistOf(result) == textKey(who) &&
                  url != null &&
                  url.isNotEmpty &&
                  textKey(plainTitle(result['title'] as String? ?? '')) == textKey(plainTitle(name))) {
                return url;
              }
            }
          }
        }
        return null;
      });

  /// A collaboration such as "Pera, Işıl Ayman" is under its main artist at Deezer, so that is searched second
  Future<String?> _findCover(String artist, String name) async {
    for (final who in nameVariants(artist)) {
      for (final title in {name, plainTitle(name)}) {
        final results = await _searchBoth('/search', 'artist:"$who" track:"$title"', '$who $title');
        for (final result in results) {
          if (_artistOf(result) == textKey(who)) return (result['album'] as Map?)?['cover_big'] as String?;
        }
      }
    }
    return null;
  }

  Future<String?> _findAlbumCover(String artist, String album) async {
    for (final who in nameVariants(artist)) {
      for (final title in {album, plainTitle(album)}) {
        final results = await _searchBoth('/search/album', 'artist:"$who" album:"$title"', '$who $title');
        for (final result in results) {
          if (_artistOf(result) == textKey(who)) return result['cover_big'] as String?;
        }
      }
    }
    return null;
  }

  /// The album's track list as JSON: the same artist and the same title apart from version notes
  Future<String?> _findTracklist(String artist, String album) async {
    for (final (who, title) in [
      for (final who in nameVariants(artist))
        for (final title in {album, plainTitle(album)}) (who, title),
    ]) {
      final results = await _searchBoth('/search/album', 'artist:"$who" album:"$title"', '$who $title');
      for (final result in results) {
        if (_artistOf(result) != textKey(who) ||
            textKey(plainTitle(result['title'] as String? ?? '')) != textKey(plainTitle(album))) {
          continue;
        }
        final answer = await fetch(Uri.parse('$_searchUrl/album/${result['id']}/tracks?limit=200'));
        final data = answer is Map && answer['data'] is List ? answer['data'] as List : const [];
        final tracks = [
          for (final track in data.whereType<Map<String, dynamic>>())
            {'title': track['title'] as String? ?? '', 'ms': ((track['duration'] as num?) ?? 0).toInt() * 1000},
        ];
        if (tracks.isNotEmpty) return jsonEncode(tracks);
      }
    }
    return null;
  }

  /// A collaboration gets its main artist's photo
  Future<String?> _findArtistPhoto(String artist) async {
    for (final who in nameVariants(artist)) {
      for (final result in await _search('/search/artist', who)) {
        final picture = result['picture_big'] as String? ?? '';
        if (textKey(result['name'] as String?) == textKey(who) && !picture.contains(_emptyPicture)) return picture;
      }
    }
    return null;
  }
}
