/// Friends (supabase/migrations/20261206140000_social.sql): the user's profile there, with the username friends find
/// them by, the name they see and the switches of what they may see. The profile as last read is kept on the phone, so
/// the Friends tab opens at once and offline. The desktop app's core/social.py does the same.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Where the profile as last read is kept, as JSON
const socialSetting = 'SOCIAL_PROFILE';

/// What friends may see, all on for a new profile ("arkadaşlara açık", chosen 2026-12-06)
const socialSwitches = ['share_now', 'share_recent', 'share_stats', 'share_board', 'discoverable'];

/// The longest display name
const displayNameLength = 30;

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
}
