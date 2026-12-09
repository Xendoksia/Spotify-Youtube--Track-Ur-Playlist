/// The account's own data to take away and the account's deletion, as the desktop app's api/data.py: a copy of
/// everything the server keeps for the user in one JSON file (KVKK's and GDPR's right to take one's data), and
/// public.delete_account(), which removes the user with every row of theirs.
library;

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

/// The tables a user reads their own rows of, each with the column that holds the user
const exportTables = {
  'plays': 'user_id',
  'settings': 'user_id',
  'song_years': 'user_id',
  'entitlements': 'user_id',
  'purchases': 'user_id',
  'profiles': 'user_id',
  'social_snapshots': 'user_id',
  'now_playing': 'user_id',
  'blocks': 'blocker',
  'consents': 'user_id',
  'tracked_playlists': 'user_id',
  'playlist_events': 'user_id',
};

/// What a purchase row holds that is the store's secret, left out of the copy
const _secret = {'token', 'raw'};

class AccountData {
  final SupabaseClient? client;

  AccountData({this.client});

  SupabaseClient get _db => client ?? Supabase.instance.client;

  static const _page = 1000;

  Future<List<Map<String, dynamic>>> _rows(String table, String column, String user) async {
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final batch = await _db.from(table).select().eq(column, user).range(rows.length, rows.length + _page - 1);
      rows.addAll(batch);
      if (batch.length < _page) return rows;
    }
  }

  /// Everything the server keeps for the signed in user, as the JSON file the copy is saved as
  Future<String> export(DateTime now) async {
    final user = _db.auth.currentUser!;
    final tables = <String, Object>{};
    for (final MapEntry(key: table, value: column) in exportTables.entries) {
      final rows = await _rows(table, column, user.id);
      tables[table] = [
        for (final row in rows) {for (final MapEntry(:key, :value) in row.entries) if (!_secret.contains(key)) key: value},
      ];
    }
    // Friendships and reactions hold two people: the user's side of each, as the friends list shows it
    tables['friendships'] = await _db
        .from('friendships')
        .select('user_a, user_b, requested_by, status, created_at, accepted_at')
        .or('user_a.eq.${user.id},user_b.eq.${user.id}');
    tables['reactions'] = await _db
        .from('reactions')
        .select()
        .or('from_user.eq.${user.id},to_user.eq.${user.id}');
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'Songlog',
      'exported_at': now.toUtc().toIso8601String(),
      'account': {'id': user.id, 'email': user.email, 'created_at': user.createdAt, 'name': user.userMetadata?['name']},
      'tables': tables,
    });
  }

  /// The file name the copy is offered under
  static String fileName(DateTime now) =>
      'songlog-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.json';

  /// Remove the signed in account and all its data on the server, for good
  Future<void> delete() => _db.rpc('delete_account');
}
