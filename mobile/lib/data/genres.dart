/// Artists' genres from MusicBrainz, which needs no account, found the same way as the desktop app's
/// artist_info.py: a MusicBrainz artist of the same name is used only when some of its releases match the album or
/// track names in the listening history, so a different artist of the same name is not taken. The genres are kept
/// on the phone; artists are looked up one at a time, as MusicBrainz allows one request per second.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'artwork.dart' show retryAfter;
import 'musicbrainz.dart';
import 'models.dart';
import 'stats.dart';

const _kept = 3;

/// Compare titles without version notes such as " - Remastered" or " (Deluxe Edition)"
String titleKey(String title) => textKey(plainTitle(title));

class Genres extends ChangeNotifier {
  static final instance = Genres();

  final MusicBrainz _musicBrainz;
  final DateTime Function() clock;

  /// Asking through the phone's one MusicBrainz queue (musicbrainz.dart), shared with covers and photos
  Genres({Fetch? fetch, DateTime Function()? clock})
      : _musicBrainz = fetch == null ? MusicBrainz.instance : MusicBrainz(fetch: fetch),
        clock = clock ?? DateTime.now;

  /// artist key → {"genres": [...]} or {"missing": seconds since epoch}
  Map<String, Object?> _cache = {};
  var _loaded = false;
  final _queue = <(String, String, Set<String>)>[];
  final _waiting = <String>{};
  var _working = false;
  Timer? _notify;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _cache = (jsonDecode(prefs.getString('ARTIST_GENRES') ?? '{}') as Map).cast<String, Object?>();
    } catch (_) {}
    // Genres kept from before Wikidata are read again behind the ones shown (the artist's name is not needed then)
    for (final MapEntry(:key, :value) in _cache.entries) {
      if (_needsGenres(value) && _waiting.add(key)) _queue.add((key, key, const <String>{}));
    }
    if (_queue.isNotEmpty && !_working) unawaited(_work());
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ARTIST_GENRES', jsonEncode(_cache));
    } catch (_) {}
  }

  /// The artist's genres, most voted first, once known
  List<String>? genres(String artistKey) {
    final facts = _cache[artistKey];
    return facts is Map && facts['genres'] is List ? (facts['genres'] as List).cast<String>() : null;
  }

  String? mainGenre(String artistKey) => genres(artistKey)?.firstOrNull;

  /// The artist's MusicBrainz id, once its genres were looked up
  String? idOf(String artistKey) {
    final facts = _cache[artistKey];
    return facts is Map ? facts['id'] as String? : null;
  }

  bool waiting(String artistKey) => _waiting.contains(artistKey);

  /// Look the artist up in the background unless known (or not found within a week); listeners hear when it is
  void request(String artist, String artistKey, Set<String> titles) {
    if (!_loaded || _waiting.contains(artistKey)) return;
    final facts = _cache[artistKey];
    if (facts is Map && !_needsGenres(facts)) {
      final missing = facts['missing'];
      if (missing is! num) return;
      final since = clock().difference(DateTime.fromMillisecondsSinceEpoch(missing.toInt() * 1000));
      if (since < retryAfter) return;
    }
    _waiting.add(artistKey);
    _queue.add((artist, artistKey, titles));
    if (!_working) _work();
  }

  Future<void> _work() async {
    _working = true;
    while (_queue.isNotEmpty) {
      final (artist, key, titles) = _queue.removeAt(0);
      try {
        final kept = _cache[key];
        _cache[key] = _needsGenres(kept) ? await _refresh(kept as Map) : await _lookUp(artist, titles);
        unawaited(_save());
      } catch (_) {
        // Offline or MusicBrainz unavailable: asked again next time
      }
      _waiting.remove(key);
      // Redrawn at most every few seconds while the genres come in
      _notify ??= Timer(const Duration(seconds: 3), () {
        _notify = null;
        notifyListeners();
      });
    }
    _working = false;
  }

  /// The artist's genres from its Wikidata item (P136), whose data is free for any use, or when Wikidata has none,
  /// MusicBrainz's, with its MusicBrainz id (kept for its photo, artwork.dart) and where the genres came from. The item
  /// is Wikidata's artist of the name, told apart by the works heard when several share it; MusicBrainz is asked only
  /// for an artist Wikidata does not know, as the desktop app's artist_info
  Future<Map<String, Object?>> _lookUp(String artist, Set<String> titles) async {
    final heard = titles.map(titleKey).where((t) => t.isNotEmpty).toSet();
    Map? item;
    for (final name in nameVariants(artist)) {
      final items = await _musicBrainz.wikidataArtists(name, _same);
      item = items.length == 1 ? items.first : await _musicBrainz.wikidataByWorks(items, heard, titleKey);
      if (item != null) break;
    }
    var id = item == null ? null : MusicBrainz.values(item, 'P434').firstOrNull;
    if (item == null) {
      id = await _musicBrainz.artistId(artist, heard, titleKey);
      if (id == null) return {'missing': clock().millisecondsSinceEpoch ~/ 1000};
      item = await _musicBrainz.wikidataItem(id).catchError((Object _) => null);
    }
    final found = item == null ? const <String>[] : await _musicBrainz.wikidataGenres(item);
    if (found.isNotEmpty) return {'genres': found.take(_kept).toList(), 'id': id, 'source': 'wikidata'};
    final details = await _musicBrainz.get('/artist/$id', {'inc': 'genres'});
    final genres = ((details['genres'] as List?) ?? []).cast<Map>().where((g) => (g['count'] as num? ?? 0) > 0).toList()
      ..sort((a, b) => (b['count'] as num).compareTo(a['count'] as num));
    return {'genres': [for (final g in genres.take(_kept)) g['name'] as String], 'id': id, 'source': 'musicbrainz'};
  }

  static bool _same(String a, String b) => titleKey(a) == titleKey(b);

  /// Genres kept from before they came from Wikidata (2026-12-22): read again through the MusicBrainz id they hold,
  /// so no MusicBrainz request is made, the kept ones staying when Wikidata has none
  bool _needsGenres(Object? facts) => facts is Map && facts['id'] is String && facts['source'] == null;

  Future<Map<String, Object?>> _refresh(Map facts) async {
    final item = await _musicBrainz.wikidataItem(facts['id'] as String);
    final found = item == null ? const <String>[] : await _musicBrainz.wikidataGenres(item);
    return {
      ...facts.cast<String, Object?>(),
      if (found.isNotEmpty) 'genres': found.take(_kept).toList(),
      'source': found.isNotEmpty ? 'wikidata' : 'musicbrainz',
    };
  }
}

/// A genre's share of a period's plays: an artist's plays count for its main genre
class GenreShare {
  final String name;
  final int plays;
  final List<String> artists;

  GenreShare(this.name, this.plays, this.artists);
}

/// The period's genres, most played first, with the plays whose artist's genre is known and the artists still
/// being looked up; asks for the genres it does not know yet
({List<GenreShare> genres, int known, int total, int waiting}) genreShares(List<Play> all, List<Play> plays) {
  final genres = Genres.instance;
  final shares = <String, GenreShare>{};
  var known = 0;
  var waiting = 0;
  final artists = topArtists(plays, limit: 1 << 30);
  for (final artist in artists) {
    final genre = genres.mainGenre(artist.key);
    if (genre != null) {
      shares.putIfAbsent(genre, () => GenreShare(genre, 0, []));
      final share = shares[genre]!;
      // A collaboration is listed by its main artist, once
      final name = nameVariants(artist.title).last;
      shares[genre] = GenreShare(genre, share.plays + artist.plays,
          share.artists.any((a) => textKey(a) == textKey(name)) ? share.artists : [...share.artists, name]);
      known += artist.plays;
    } else {
      genres.request(artist.title, artist.key, {
        for (final play in all.where((p) => p.artistKey == artist.key)) ...[play.name, play.album],
      });
      if (genres.waiting(artist.key)) waiting++;
    }
  }
  final sorted = shares.values.toList()..sort((a, b) => b.plays.compareTo(a.plays));
  return (genres: sorted, known: known, total: plays.length, waiting: waiting);
}

/// A genre's family, by words in its name, for its sigil and its message to the listener; the desktop app's
/// api/wrapped.py genre_family follows the same list
String genreFamily(String genre) {
  final name = genre.toLowerCase();
  bool has(List<String> words) => words.any(name.contains);
  if (has(['turkish', 'türk', 'anatolian', 'arabesk'])) return 'turkish';
  if (has(['metal', 'core', 'djent', 'grind'])) return 'metal';
  if (has(['hip hop', 'hip-hop', 'rap', 'trap', 'drill'])) return 'hiphop';
  if (has(['rock', 'grunge', 'punk', 'emo', 'alternative', 'indie'])) return 'rock';
  if (has(['electro', 'house', 'techno', 'edm', 'trance', 'dubstep', 'synth', 'dance', 'drum and bass'])) {
    return 'electronic';
  }
  if (has(['pop'])) return 'pop';
  if (has(['jazz', 'blues', 'soul', 'funk', 'r&b'])) return 'jazz';
  if (has(['classical', 'soundtrack', 'ambient', 'lo-fi', 'lofi', 'piano', 'score'])) return 'calm';
  if (has(['folk', 'country', 'acoustic', 'singer-songwriter'])) return 'folk';
  if (has(['latin', 'reggaeton', 'salsa', 'bachata'])) return 'latin';
  return 'other';
}

/// Pairs of genres with a word of their own, whichever of the two is bigger
const _genrePairs = {
  'metalcore|nu metal': 'metalcore_numetal',
  'metalcore|post-hardcore': 'metalcore_posthardcore',
  'alternative rock|nu metal': 'numetal_altrock',
  'alternative rock|post-grunge': 'altrock_postgrunge',
  'hard rock|heavy metal': 'hardrock_heavymetal',
  'hip hop|trap': 'hiphop_trap',
};

/// Pairs of families with a word of their own (in alphabetical order)
const _familyPairs = {
  'metal|rock', 'electronic|metal', 'metal|pop', 'hiphop|metal', 'pop|rock', 'electronic|rock', 'hiphop|rock',
  'folk|rock', 'electronic|pop', 'hiphop|pop', 'electronic|hiphop', 'hiphop|jazz', 'rock|turkish', 'pop|turkish',
  'metal|metal', 'rock|rock',
};

/// The text key of the word to the listener of [first] and [second], the two biggest genres: one for the pair when
/// there is, else for the first genre's family
String genreMessage(String first, String? second) {
  if (second != null) {
    final names = [first.toLowerCase(), second.toLowerCase()]..sort();
    if (_genrePairs[names.join('|')] case final pair?) return 'wrapped.genre.combo.$pair';
    final families = [genreFamily(first), genreFamily(second)]..sort();
    final key = families.join('|');
    if (_familyPairs.contains(key)) return 'wrapped.genre.combo.${families.join('_')}';
  }
  return 'wrapped.genre.say.${genreFamily(first)}';
}
