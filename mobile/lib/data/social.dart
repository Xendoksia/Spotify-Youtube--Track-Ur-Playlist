/// Friends (supabase/migrations/20261206140000_social.sql): the user's profile there, with the username friends find
/// them by, the name they see and the switches of what they may see. The profile as last read is kept on the phone, so
/// the Friends tab opens at once and offline. The desktop app's core/social.py does the same.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';
import 'now_playing.dart';
import 'releases.dart' show isoDay;
import 'stats.dart';

/// Where the profile as last read is kept, as JSON
const socialSetting = 'SOCIAL_PROFILE';

/// What friends may see, all on for a new profile ("arkadaşlara açık", chosen 2026-12-06)
const socialSwitches = ['share_now', 'share_recent', 'share_stats', 'share_board', 'discoverable'];

/// The longest display name
const displayNameLength = 30;

/// When the summaries were last sent, as JSON {at, day}
const socialPushedSetting = 'SOCIAL_PUSHED';

// The summaries friends read (social_snapshots), as the desktop app's core/social.py: the lists' lengths, the weeks
// kept for the match line, and how often they are sent at most
const _topArtists = 50;
const _topTracks = 100;
const _recent = 20;
const socialWeeks = 8;
const _pushEvery = Duration(minutes: 10);

/// A song told again as playing at most this often; a new song goes at once
const _nowEvery = Duration(minutes: 5);

const _columns = 'username,display_name,share_now,share_recent,share_stats,share_board,discoverable';

// As the profiles table's check: lower case letters, digits, dots and underscores, 3 to 20, starting and ending with a
// letter or digit, and none of the reserved names
final _username = RegExp(r'^[a-z0-9][a-z0-9._]{1,18}[a-z0-9]$');
const _reserved = {'songlog', 'admin', 'support', 'help', 'official', 'premium'};
const _latin = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};

class SocialProfile {
  final String username;
  final String displayName;

  /// What friends may see, by the switch's name in [socialSwitches]
  final Map<String, bool> switches;

  const SocialProfile({required this.username, required this.displayName, required this.switches});

  factory SocialProfile.fromRow(Map<String, dynamic> row) => SocialProfile(
    username: row['username'] as String,
    displayName: row['display_name'] as String,
    switches: {for (final key in socialSwitches) key: row[key] as bool? ?? true},
  );

  Map<String, dynamic> toRow() => {'username': username, 'display_name': displayName, ...switches};
}

/// The username was taken by another user while this one was being saved
class UsernameTaken implements Exception {}

/// What was typed, as it is saved: no spaces or @ in front, lower case
String cleanUsername(String text) {
  var name = text.trim();
  while (name.startsWith('@')) {
    name = name.substring(1);
  }
  return name.trim().toLowerCase();
}

/// Why a cleaned username cannot be used ('short', 'long', 'chars', 'edge', 'reserved'), null when it can
String? usernameProblem(String name) {
  if (name.length < 3) return 'short';
  if (name.length > 20) return 'long';
  if (!RegExp(r'^[a-z0-9._]+$').hasMatch(name)) return 'chars';
  if (!_username.hasMatch(name)) return 'edge';
  if (_reserved.contains(name)) return 'reserved';
  return null;
}

/// A username to start from, made of the account's first name: "Deniz Kaya" gives "deniz"
String suggestUsername(String name) {
  final first = name.trim().split(' ').first.replaceAll('İ', 'i').toLowerCase();
  final latin = first.split('').map((letter) => _latin[letter] ?? letter).join();
  var found = latin.replaceAll(RegExp(r'[^a-z0-9._]'), '').replaceAll(RegExp(r'^[._]+|[._]+$'), '');
  if (found.length > 20) found = found.substring(0, 20);
  return found.length >= 3 ? found : '';
}

/// The logged-in account's name from its login (Google's full name), '' without one
String accountName() {
  final data = Supabase.instance.client.auth.currentUser?.userMetadata ?? const {};
  return '${data['full_name'] ?? data['name'] ?? ''}'.trim();
}

class Social {
  SupabaseClient get _db => Supabase.instance.client;

  /// The profile as last read, null when there is none or it was never read
  Future<SocialProfile?> cached() async {
    final saved = (await SharedPreferences.getInstance()).getString(socialSetting);
    return saved == null ? null : SocialProfile.fromRow(jsonDecode(saved) as Map<String, dynamic>);
  }

  Future<SocialProfile?> _keep(Map<String, dynamic>? row) async {
    final prefs = await SharedPreferences.getInstance();
    if (row == null) {
      await prefs.remove(socialSetting);
      return null;
    }
    final profile = SocialProfile.fromRow(row);
    await prefs.setString(socialSetting, jsonEncode(profile.toRow()));
    return profile;
  }

  /// The user's profile from the database, kept for next time; null when they have not made one
  Future<SocialProfile?> read() async {
    final row = await _db.from('profiles').select(_columns).eq('user_id', _db.auth.currentUser!.id).maybeSingle();
    return _keep(row);
  }

  /// Whether nobody else has the username (public.username_free)
  Future<bool> free(String name) async => await _db.rpc('username_free', params: {'name': name}) == true;

  /// Make or change the profile; throws UsernameTaken when another user got the name first
  Future<SocialProfile> save(SocialProfile profile) async {
    try {
      final row = await _db
          .from('profiles')
          .upsert({'user_id': _db.auth.currentUser!.id, ...profile.toRow()}, onConflict: 'user_id')
          .select(_columns)
          .single();
      return (await _keep(row))!;
    } on PostgrestException catch (error) {
      if (error.code == '23505') throw UsernameTaken();
      rethrow;
    }
  }

  /// Send the summaries when the user has a profile, at most every 10 minutes ([force] at once), the past weeks once
  /// a day; weeks older than the line's go. Returns how many were sent
  Future<int> pushSnapshots(List<Play> plays, {bool force = false, DateTime? now}) async {
    if (await cached() == null) return 0;
    now ??= DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(socialPushedSetting);
    final pushed = saved == null ? const <String, dynamic>{} : jsonDecode(saved) as Map<String, dynamic>;
    final last = DateTime.tryParse('${pushed['at']}');
    if (!force && last != null && now.difference(last) < _pushEvery) return 0;
    final day = isoDay(now);
    final weeks = force || pushed['day'] != day;
    final user = _db.auth.currentUser!.id;
    final rows = [
      for (final (period, key, data) in snapshotRows(plays, now, weeks: weeks))
        {'user_id': user, 'period': period, 'period_key': key, 'data': data},
    ];
    await _db.from('social_snapshots').upsert(rows, onConflict: 'user_id,period,period_key');
    if (weeks) {
      final oldest = weekKey(periodRange(Period.week, socialWeeks - 1, now).start);
      await _db.from('social_snapshots').delete().eq('user_id', user).eq('period', 'week').lt('period_key', oldest);
    }
    await prefs.setString(socialPushedSetting, jsonEncode({'at': now.toIso8601String(), 'day': day}));
    return rows.length;
  }

  static String? _nowSent;
  static DateTime? _nowAt;

  /// Tell friends the song playing, when the user has a profile that shares it: a new song at once, the same one
  /// again after 5 minutes, so it stays live while it plays
  Future<void> sendNowPlaying(Song song) async {
    final key = '${song.artist}|${song.title}';
    final now = DateTime.now();
    if (key == _nowSent && _nowAt != null && now.difference(_nowAt!) < _nowEvery) return;
    final profile = await cached();
    if (profile == null || profile.switches['share_now'] != true) return;
    _nowSent = key;
    _nowAt = now;
    await _db.from('now_playing').upsert({
      'user_id': _db.auth.currentUser!.id,
      'name': song.title,
      'artist': song.artist,
      'album': song.album,
      'started_at': now.toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }
}

/// The ISO week a local Monday starts, as "2026-W49", as the desktop app names weeks
String weekKey(DateTime monday) {
  final day = DateTime.utc(monday.year, monday.month, monday.day);
  final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
  final week = thursday.difference(DateTime.utc(thursday.year)).inDays ~/ 7 + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

/// The key of the current week, month, year or all time, as the summaries are sent
String periodKey(String period, DateTime now) {
  final range = switch (period) {
    'week' => periodRange(Period.week, 0, now),
    'month' => periodRange(Period.month, 0, now),
    'year' => periodRange(Period.year, 0, now),
    _ => null,
  };
  if (range == null) return 'all';
  final start = range.start;
  return switch (period) {
    'week' => weekKey(start),
    'month' => '${start.year}-${start.month.toString().padLeft(2, '0')}',
    _ => '${start.year}',
  };
}

/// The key of the week before this one, for the podium while this week has hardly begun
String lastWeekKey(DateTime now) => weekKey(periodRange(Period.week, 1, now).start);

/// The keys of the weeks on the match line, the oldest first
List<String> lastWeeks(DateTime now) => [
  for (var back = socialWeeks - 1; back >= 0; back--) weekKey(periodRange(Period.week, back, now).start),
];

/// What friends see of some plays: totals, the top artists (a collaboration for the artists it credits) and songs
Map<String, dynamic> summaryOf(List<Play> plays) {
  final summary = Summary.of(plays);
  return {
    'ms': summary.minutes * 60000,
    'plays': summary.plays,
    'track_count': summary.tracks,
    'artist_count': summary.artists,
    'artists': [
      for (final artist in topArtists(plays, limit: _topArtists))
        {'k': artist.key, 'n': artist.title, 'p': artist.plays, 'ms': artist.minutes * 60000},
    ],
    'tracks': [
      for (final track in topTracks(plays, limit: _topTracks))
        {'k': track.key, 'n': track.title, 'a': track.subtitle, 'p': track.plays},
    ],
  };
}

/// A play's time as the desktop app keeps it, "2026-12-05T16:38:19Z"
String _playedAt(DateTime moment) => '${moment.toUtc().toIso8601String().split('.').first.replaceAll('Z', '')}Z';

/// Every summary to send as (period, key, data), as the desktop app's social.snapshots: this week, month and year,
/// all time, the last 90 days (the match score's), the last plays, and with [weeks] the 7 weeks before this one
List<(String, String, Map<String, dynamic>)> snapshotRows(List<Play> plays, DateTime now, {bool weeks = true}) {
  List<Play> within(DateRange range) => playsIn(plays, range);
  final month = periodRange(Period.month, 0, now).start;
  final latest = [...plays]..sort((a, b) => b.playedAt.compareTo(a.playedAt));
  return [
    for (var back = 0; back < (weeks ? socialWeeks : 1); back++)
      if (periodRange(Period.week, back, now) case final range)
        ('week', weekKey(range.start), summaryOf(within(range))),
    (
      'month',
      '${month.year}-${month.month.toString().padLeft(2, '0')}',
      summaryOf(within(periodRange(Period.month, 0, now))),
    ),
    ('year', '${now.year}', summaryOf(within(periodRange(Period.year, 0, now)))),
    ('all', 'all', summaryOf(plays)),
    (
      'quarter',
      'now',
      summaryOf(within(DateRange(now.subtract(const Duration(days: 90)), now.add(const Duration(minutes: 1))))),
    ),
    (
      'recent',
      'now',
      {
        'plays': [
          for (final play in latest.take(_recent))
            {'n': play.name, 'a': play.artist, 'al': play.album, 'at': _playedAt(play.playedAt)},
        ],
      },
    ),
  ];
}
