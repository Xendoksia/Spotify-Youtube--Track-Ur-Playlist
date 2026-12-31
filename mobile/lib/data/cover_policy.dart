/// Covers turned off from afar, without a new version (2026-12-31), as the desktop app's music/cover_policy.py: the
/// account database's app_flags row covers_enabled turns every album cover, release cover and video thumbnail off, and
/// blocked_covers names single ones by the key the shared cache uses (`cover:<artist>|<album>`,
/// `cover:<artist>||<song>`) or `release:<id>`. Only the project's owner changes the rows, from the Supabase dashboard;
/// the app reads them with the public key, logged out too.
///
/// They are read at start and every six hours, and a cover never waits for them: until the first answer the last one
/// kept on the phone counts, and without any, or without Supabase settings, covers show as before. The recorder and the
/// home screen widgets (CoverRule.kt) are told the rules too, as they show the music apps' covers with the app closed.
/// Artist photos (Wikimedia Commons) stay out of it.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart' show textKey;
import 'shared_cache.dart';
import 'stats.dart' show plainTitle;

const _flag = 'covers_enabled';
const _saved = 'COVER_POLICY';
const _lookEvery = Duration(hours: 6);

/// After a failed read it is tried again sooner, as the phone may have been offline
const _retryAfter = Duration(minutes: 10);
const _wait = Duration(seconds: 15);
const _native = MethodChannel('playlist_tracker/now_playing');

/// The keys an album's cover is known by: the shared cache's (the album without its edition note), then the album as
/// played, so one blocked by either name is hidden, as the desktop app's artwork.cover_keys
List<String> coverKeys(String artist, String album, String name) => album.isEmpty
    ? [SharedCache.key('cover', [artist, '', name])]
    : {SharedCache.key('cover', [artist, plainTitle(album)]), SharedCache.key('cover', [artist, album])}.toList();

class CoverPolicy {
  static final instance = CoverPolicy();

  /// The account database, null when there is none (tests, or no Supabase settings)
  final SupabaseClient? Function() client;

  CoverPolicy({SupabaseClient? Function()? client}) : client = client ?? _app;

  static SupabaseClient? _app() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  var _covers = true;
  var _blocked = <String>{};
  Timer? _timer;

  /// Raised when the rules changed, so the pictures shown are looked up again
  final changes = ValueNotifier<int>(0);

  /// A key as the apps build it, whatever the case and spaces it was typed with on the dashboard
  static String normal(String key) {
    final at = key.indexOf(':');
    final kind = (at < 0 ? key : key.substring(0, at)).trim().toLowerCase();
    final names = at < 0 ? '' : key.substring(at + 1);
    return '$kind:${names.split('|').map(textKey).join('|')}';
  }

  bool get coversOn => _covers;

  /// Whether a picture known by these keys may show: covers on and none of them blocked
  bool allows(Iterable<String> keys) => _covers && !keys.any((key) => _blocked.contains(normal(key)));

  bool allowsCover(String artist, String album, String name) => allows(coverKeys(artist, album, name));

  bool allowsRelease(String id) => allows(['release:$id']);

  /// The rules as they are now, for a test
  @visibleForTesting
  void set({required bool covers, Iterable<String> blocked = const []}) {
    _covers = covers;
    _blocked = blocked.map(normal).toSet();
  }

  /// The last rules kept on the phone; none kept, covers show
  Future<void> load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_saved);
      if (saved == null) return;
      final rules = jsonDecode(saved) as Map;
      _covers = rules['covers'] != false;
      _blocked = {for (final key in (rules['blocked'] as List? ?? const [])) normal('$key')};
    } catch (_) {
      // Unreadable: covers show as before
    }
  }

  /// Read the rules again and keep them: whether they changed, null when the database could not be reached, which
  /// keeps the ones kept
  Future<bool?> refresh() async {
    final db = client();
    if (db == null) return false;
    final bool covers;
    final Set<String> blocked;
    try {
      final flags = await db.from('app_flags').select('key,enabled').eq('key', _flag).timeout(_wait);
      final rows = await db.from('blocked_covers').select('key').timeout(_wait);
      // A missing row keeps covers on
      covers = !flags.any((row) => row['key'] == _flag && row['enabled'] == false);
      blocked = {for (final row in rows) if (row['key'] is String) normal(row['key'] as String)};
    } catch (_) {
      return null;
    }
    final changed = covers != _covers || !setEquals(blocked, _blocked);
    _covers = covers;
    _blocked = blocked;
    if (changed) {
      try {
        await (await SharedPreferences.getInstance())
            .setString(_saved, jsonEncode({'covers': covers, 'blocked': blocked.toList()..sort()}));
      } catch (_) {
        // Kept in memory until the next start
      }
      await _tellNative();
      changes.value++;
    }
    return changed;
  }

  /// The recorder and the widgets hold the rules too, for the covers they keep and show with the app closed
  Future<void> _tellNative() async {
    try {
      await _native.invokeMethod('coverPolicy', {'covers': _covers, 'blocked': _blocked.toList()});
    } catch (_) {
      // Not on Android (tests): nothing to tell
    }
  }

  /// The kept rules at once, then read now and every six hours while the app runs
  Future<void> start() async {
    await load();
    await _tellNative();
    unawaited(_look());
  }

  Future<void> _look() async {
    _timer?.cancel();
    final done = await refresh();
    _timer = Timer(done == null ? _retryAfter : _lookEvery, _look);
  }
}
