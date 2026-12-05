import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../data/stats.dart';

/// Everything the screens show, loaded from Supabase at once and again when the user pulls to refresh
class DataStore extends ChangeNotifier {
  final Repository repository;
  List<Play> plays = [];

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
      plays = await repository.plays();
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

  /// The release years; empty until the server has their table
  Future<Map<String, int?>> _years() async {
    try {
      return await repository.songYears();
    } catch (_) {
      return songYears;
    }
  }
}
