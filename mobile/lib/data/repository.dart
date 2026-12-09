import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'discover.dart';
import 'history_import.dart';
import 'models.dart';
import 'now_playing.dart';
import 'play_cache.dart';
import 'releases.dart';
import 'social.dart';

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
    // Plays deleted on a device stay as rows marked deleted: the cache drops them and the count leaves them out
    final count = await _db.from('plays').count(CountOption.exact).isFilter('deleted_at', null);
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

  /// Mark a play deleted in the cloud, so every device drops it with its next load (as the desktop app's
  /// sync.push_deletions); the row stays, so a device sending the play again does not bring it back
  Future<void> deletePlay(String uid) async {
    await _db.from('plays').update({'deleted_at': DateTime.now().toUtc().toIso8601String()}).eq('uid', uid);
    final cache = await PlayCache.load(_db.auth.currentUser!.id);
    cache.rows.remove(uid);
    await cache.save();
  }

  /// Plays sent in one request, as the desktop app's sync.BATCH
  static const importBatch = 500;

  /// The plays changed in the cloud from [since] on (an updated_at time), every play for null
  Future<List<Map<String, dynamic>>> _changedPlays(String? since) => _all((from, to) {
    var query = _db
        .from('plays')
        .select(
          'uid,device_id,device_name,played_at,source,artist,name,album,ms_played,'
          'updated_at,deleted_at,app',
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

  /// E-mail a one-time login code to the address; an address with no account gets one (the same account as a Google
  /// login with that address)
  Future<void> sendCode(String email) => _db.auth.signInWithOtp(email: email, shouldCreateUser: true);

  /// Log in with the code sendCode e-mailed
  Future<void> verifyCode(String email, String code) =>
      _db.auth.verifyOTP(email: email, token: code, type: OtpType.email);

  /// Log out; the next login asks for the notification access again if it is still not given
  Future<void> logOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ACCESS_ASKED');
    await prefs.remove(planSetting);
    await prefs.remove(membershipSetting);
    await prefs.remove(socialSetting);
    await prefs.remove(socialPushedSetting);
    await prefs.remove('SOCIAL_SEEN');
    // The account's suggestions, hidden ones and watched releases, else the next account sees them and saves them
    // to its own settings
    for (final key in [...discoverAccountSettings, watchSetting, alertArtistsSetting, 'PLAY_MONTHS']) {
      await prefs.remove(key);
    }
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
