/// The music apps plays are recorded from, as MusicApps.kt and the desktop app's music/apps.py: each one's id, as a
/// play keeps it in its app field, and its name. The user turns apps off on the recording card, kept as RECORD_APPS
/// (the ids of those on) for MusicApps.kt to read; without it every app is recorded.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const recordAppsSetting = 'RECORD_APPS';

const musicApps = {
  'spotify': 'Spotify',
  'ytmusic': 'YouTube Music',
  'apple': 'Apple Music',
  'deezer': 'Deezer',
  'soundcloud': 'SoundCloud',
  'amazon': 'Amazon Music',
  'tidal': 'Tidal',
  'fizy': 'Fizy',
};

/// Apps a play may name that are not recorded on the phone: a site the computer's browser played it from with no
/// app of its own, or a browser whose site was not told (the desktop app's music/apps.py)
const _otherApps = {'youtube': 'YouTube', 'browser': 'Web browser'};

/// The name of a play's app, null for Spotify (the usual one, not named) or an unknown one
String? appName(String? app) => app == null || app == 'spotify' ? null : musicApps[app] ?? _otherApps[app];

Future<Set<String>> recordedApps() async {
  final saved = (await SharedPreferences.getInstance()).getString(recordAppsSetting);
  if (saved == null) return musicApps.keys.toSet();
  try {
    return {for (final id in jsonDecode(saved) as List) id as String};
  } catch (_) {
    return musicApps.keys.toSet();
  }
}

Future<void> setRecorded(String app, bool on) async {
  final apps = await recordedApps();
  on ? apps.add(app) : apps.remove(app);
  await (await SharedPreferences.getInstance()).setString(
    recordAppsSetting,
    jsonEncode([for (final id in musicApps.keys) if (apps.contains(id)) id]),
  );
}
