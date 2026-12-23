/// What the free catalogs answered, shared by every user in the account database (the catalog_cache table), as the
/// desktop app's music/shared_cache.py: an album's cover and track list and a song's recordings are asked of
/// MusicBrainz once for everyone rather than once on every device. A lookup reads there first and, logged in, writes
/// what it found; nothing about who asked is kept. Without the database the lookups go to the catalogs as before, and
/// an answer that found nothing is asked about again after a week.
library;

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart' show textKey;

/// Nothing found is asked about again after this long
const _retryAfter = Duration(days: 7);

/// After the database failed, it is not asked for this long, so every lookup is not held up by it
const _breakFor = Duration(minutes: 5);
const _wait = Duration(seconds: 10);

class SharedCache {
  static final instance = SharedCache();

  /// The account database, null when there is none (tests, or no Supabase settings)
  final SupabaseClient? Function() client;
  final DateTime Function() clock;

  SharedCache({SupabaseClient? Function()? client, DateTime Function()? clock})
      : client = client ?? _app,
        clock = clock ?? DateTime.now;

  static SupabaseClient? _app() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  DateTime? _closedUntil;

  /// A key as both apps build it: the kind, then the names folded and joined with "|"
  static String key(String kind, List<String> names) => '$kind:${names.map(textKey).join('|')}';

  /// What the shared cache holds for [key], else [find]'s answer (whose errors are raised, so it is tried again
  /// later), written there for everyone. Null means nothing was found
  Future<Object?> lookup(String key, Future<Object?> Function() find) async {
    final closed = _closedUntil;
    final db = closed != null && clock().isBefore(closed) ? null : client();
    var write = false;
    if (db != null) {
      try {
        // Not tried again: a lookup the database cannot answer goes to the catalog at once
        final rows = await db
            .from('catalog_cache')
            .select('value,found_at')
            .eq('key', key)
            .limit(1)
            .retry(enabled: false)
            .timeout(_wait);
        if (rows.isNotEmpty) {
          final value = rows.first['value'];
          final found = DateTime.tryParse('${rows.first['found_at']}');
          if (value != null || (found != null && clock().difference(found) < _retryAfter)) return value;
        }
        write = db.auth.currentUser != null;
      } catch (_) {
        // Offline or the table missing: the catalogs as before, the database left alone a while
        _closedUntil = clock().add(_breakFor);
      }
    }
    final value = await find();
    if (write) {
      try {
        await db!.from('catalog_cache').upsert({'key': key, 'value': value}).timeout(_wait);
      } catch (_) {
        // A value the table refuses, or the database gone meanwhile: kept on this phone only
      }
    }
    return value;
  }
}
