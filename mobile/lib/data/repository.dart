import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'history_import.dart';
import 'models.dart';
import 'now_playing.dart';
import 'play_cache.dart';

/// Reads what the desktop app synced to Supabase. Row level security gives every user only their own rows.
/// Where the account's plan as last read is kept, so it holds offline
const planSetting = 'ACCOUNT_PLAN';

/// The membership's dates as last read (data/membership.dart), as JSON
const membershipSetting = 'ACCOUNT_MEMBERSHIP';

class Repository {
  /// Supabase returns at most this many rows per request (max_rows), so longer lists are read in pages
  static const pageSize = 1000;

  SupabaseClient get _db => Supabase.instance.client;

  /// How many plays the cloud held at the last load, before those two devices recorded together counted once
  int cloudPlays = 0;

  /// The account's plays: those kept on the phone (PlayCache) and what changed in the cloud since the last load.
  /// When the cloud then holds another number of plays than the phone, all of them are fetched again
  Future<List<Play>> plays() async {
    final user = _db.auth.currentUser!.id;
    var cache = await PlayCache.load(user);
    cache.merge(await _changedPlays(cache.since));
    final count = await _db.from('plays').count(CountOption.exact);
    if (count != cache.rows.length) {
      cache = PlayCache(user)..merge(await _changedPlays(null));
    }
    await cache.save();
    cloudPlays = cache.rows.length;
    // A play the computer and the phone both recorded counts once, as on the desktop app
    return withoutDuplicates(cache.ordered.map(Play.fromRow).toList());
  }

  /// Plays brought in from Spotify's history (data/history_import.dart), sent in batches as this phone's;
  /// [sent] is told how many went so far. Their ids are the same on every device, so sending again only adds the rest
  Future<void> importPlays(List<HistoryPlay> plays, void Function(int sent) sent) async {
    final user = _db.auth.currentUser!.id;
    final (deviceId, deviceName) = await NowPlaying.device();
    for (var start = 0; start < plays.length; start += importBatch) {
      final batch = plays.skip(start).take(importBatch);
      await _db.from('plays').upsert([
        for (final play in batch)
          {
            'user_id': user,
            'uid': importUid(play.playedAt, '${textKey(play.artist)}|${textKey(play.name)}'),
            'device_id': deviceId,
            'device_name': deviceName,
            'played_at': play.playedAt,
            'source': importSource,
            'artist': play.artist,
            'name': play.name,
            'album': play.album,
            'ms_played': play.ms,
          },
      ], onConflict: 'user_id,uid');
      sent(start + batch.length);
    }
  }

  /// Plays sent in one request, as the desktop app's sync.BATCH
  static const importBatch = 500;

  /// The plays changed in the cloud from [since] on (an updated_at time), every play for null
  Future<List<Map<String, dynamic>>> _changedPlays(String? since) => _all((from, to) {
    var query = _db
        .from('plays')
        .select(
          'uid,device_id,device_name,played_at,source,artist,name,album,ms_played,'
          'updated_at',
        );
    if (since != null) query = query.gte('updated_at', since);
    return query.order('updated_at').order('uid').range(from, to);
  });

  /// The songs' release years the desktop app found (music/years.py), by its song key
  Future<Map<String, int?>> songYears() async {
    final rows = await _all(
      (from, to) => _db.from('song_years').select('song_key,year').order('song_key').range(from, to),
    );
    return {for (final row in rows) row['song_key'] as String: row['year'] as int?};
  }

  /// Every playlist the desktop app knows: tracked, found in an account, or neither
  Future<List<TrackedPlaylist>> playlists() async {
    final rows = await _db.from('tracked_playlists').select('service,playlist_id,name,tracked,seen,size,found_at,changed_at');
    return rows.map(TrackedPlaylist.fromRow).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Track a playlist or not; the desktop app takes it at its next sync, the latest change winning. A playlist
  /// added by link has no name until the desktop app checks it
  Future<void> setTracking(String service, String playlistId, bool tracked, {String? name}) async {
    await _db.from('tracked_playlists').upsert({
      'user_id': _db.auth.currentUser!.id,
      'service': service,
      'playlist_id': playlistId,
      'name': ?name,
      'tracked': tracked,
      'seen': true,
      'changed_at': utcStamp(DateTime.now()),
    }, onConflict: 'user_id,service,playlist_id');
  }

  Future<PlaylistStatus> playlistStatus() async =>
      PlaylistStatus.fromRow(await _db.from('playlist_status').select().maybeSingle());

  /// Ask the desktop app to check the tracked playlists, which it does at its next sync
  Future<void> requestCheck() async {
    await _db.from('playlist_status').upsert({
      'user_id': _db.auth.currentUser!.id,
      'check_requested_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  Future<List<PlaylistEvent>> events() async {
    final rows = await _all(
      (from, to) => _db
          .from('playlist_events')
          .select('uid,service,playlist_id,checked_at,event,name,artist,album,uri')
          .order('checked_at', ascending: false)
          .order('uid')
          .range(from, to),
    );
    return rows.map(PlaylistEvent.fromRow).nonNulls.toList();
  }

  /// The language and theme the user chose on any device: {"LANGUAGE": "tr", "THEME": "dark"}
  Future<Map<String, dynamic>> settings() async {
    final row = await _db.from('settings').select('data').maybeSingle();
    return (row?['data'] as Map<String, dynamic>?) ?? {};
  }

  /// Save settings chosen here; the latest change wins on every device
  Future<void> saveSettings(Map<String, dynamic> data) async {
    await _db.from('settings').upsert({
      'user_id': _db.auth.currentUser!.id,
      'data': data,
      'changed_at': utcStamp(DateTime.now()),
    }, onConflict: 'user_id');
  }

  /// The account's plan now, 'free' or 'premium' (public.current_plan(), as the desktop app's sync.pull_plan)
  Future<String> plan() async => '${await _db.rpc('current_plan')}';

  /// The account's own row of public.entitlements (the membership's dates), null on the free plan
  Future<Map<String, dynamic>?> membership() =>
      _db.from('entitlements').select('premium_since,premium_until,period,trial_until,source').maybeSingle();

  Future<void> logIn() => _db.auth.signInWithOAuth(
    OAuthProvider.google,
    redirectTo: Config.loginRedirect,
    authScreenLaunchMode: LaunchMode.externalApplication,
  );

  /// Log out; the next login asks for the notification access again if it is still not given
  Future<void> logOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ACCESS_ASKED');
    await prefs.remove(planSetting);
    await prefs.remove(membershipSetting);
    await PlayCache.clear();
    await _db.auth.signOut();
  }

  Future<List<Map<String, dynamic>>> _all(
    PostgrestTransformBuilder<List<Map<String, dynamic>>> Function(int from, int to) page,
  ) async {
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final batch = await page(rows.length, rows.length + pageSize - 1);
      rows.addAll(batch);
      if (batch.length < pageSize) return rows;
    }
  }
}
