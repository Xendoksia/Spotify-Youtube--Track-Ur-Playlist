import 'package:flutter/foundation.dart';

import '../data/ignored.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/stats.dart';

/// Everything the screens show, loaded from Supabase at once and again when the user pulls to refresh
class DataStore extends ChangeNotifier {
  final Repository repository;

  /// Every play of the account, as Recently played lists them
  List<Play> allPlays = [];

  /// The plays the statistics count: allPlays without the artists and songs not counted (data/ignored.dart)
  List<Play> plays = [];
  List<Ignored> _ignored = const [];

  /// The songs' release years the desktop app found, by song key (data/years.dart)
  Map<String, int?> songYears = {};
  bool loading = false;
  bool loaded = false;
  Object? error;

  /// When the plays were last loaded from the cloud
  DateTime? loadedAt;

  DataStore(this.repository);

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      allPlays = sameNames(await repository.plays());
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
