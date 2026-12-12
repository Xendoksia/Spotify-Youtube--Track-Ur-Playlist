import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/ignored.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/stats.dart';

/// The titles of an album's tracks (Artwork.titles): looked up when fetch, else only those known, null when not yet
typedef Tracklists = Future<List<String>?> Function(String artist, String album, {required bool fetch});

/// Everything the screens show, loaded from Supabase at once and again when the user pulls to refresh
class DataStore extends ChangeNotifier {
  final Repository repository;

  /// Every play of the account, as Recently played lists them
  List<Play> allPlays = [];

  /// The plays the statistics count: allPlays without the artists and songs not counted (data/ignored.dart)
  List<Play> plays = [];
  List<Ignored> _ignored = const [];

  /// The plays as last loaded, one spelling for each artist (sameNames), before singles go to their albums
  List<Play> _named = const [];

  /// The songs' release years the desktop app found, by song key (data/years.dart)
  Map<String, int?> songYears = {};
  bool loading = false;
  bool loaded = false;
  Object? error;

  /// When the plays were last loaded from the cloud
  DateTime? loadedAt;

  /// Where the albums' tracklists come from, for counting singles under their album; none in tests
  final Tracklists? tracklists;

  DataStore(this.repository, {this.tracklists});

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final named = _named = sameNames(await repository.plays());
      allPlays = await _inAlbums(named, lookUp: true);
      plays = counted(allPlays, _ignored);
      rememberSoloArtists(plays);
      songYears = await _years();
      loaded = true;
      loadedAt = DateTime.now();
    } catch (e) {
      error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// The plays with each single's counted under its album (singlesInAlbums), from the tracklists known. The
  /// others are looked up after, and the plays shown again when they bring a single to its album.
  Future<List<Play>> _inAlbums(List<Play> named, {required bool lookUp}) async {
    final source = tracklists;
    if (source == null) return named;
    final known = <(String, String), List<String>?>{};
    var (moved, unknown) = singlesInAlbums(named, (artist, album) => known[(artist, album)]);
    for (final album in unknown) {
      known[album] = await source(album.$1, album.$2, fetch: false);
    }
    (moved, unknown) = singlesInAlbums(named, (artist, album) => known[(artist, album)]);
    if (lookUp && unknown.isNotEmpty) {
      unawaited(() async {
        for (final (artist, album) in unknown) {
          await source(artist, album, fetch: true);
        }
        final again = await _inAlbums(named, lookUp: false);
        // Unless the plays were loaded again in the meantime
        if (identical(named, _named) && loaded) {
          allPlays = again;
          plays = counted(allPlays, _ignored);
          notifyListeners();
        }
      }());
    }
    return moved;
  }

  /// A new list of what is not counted, from here or another device: the statistics count again without it
  void ignore(List<Ignored> ignored) {
    if (_same(ignored, _ignored)) return;
    _ignored = List.unmodifiable(ignored);
    plays = counted(allPlays, _ignored);
    rememberSoloArtists(plays);
    notifyListeners();
  }

  List<Ignored> get ignored => _ignored;

  static bool _same(List<Ignored> a, List<Ignored> b) =>
      a.length == b.length && a.indexed.every((entry) => entry.$2.kind == b[entry.$1].kind && entry.$2.key == b[entry.$1].key);

  /// Delete a play on every device: marked deleted in the cloud, gone here at once
  Future<void> deletePlay(Play play) async {
    await repository.deletePlay(play.uid);
    allPlays = [for (final each in allPlays) if (each.uid != play.uid) each];
    plays = counted(allPlays, _ignored);
    notifyListeners();
  }

  /// The release years; empty until the server has their table
  Future<Map<String, int?>> _years() async {
    try {
      return await repository.songYears();
    } catch (_) {
      return songYears;
    }
  }
}
