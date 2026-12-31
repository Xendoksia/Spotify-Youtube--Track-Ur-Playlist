import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'catalog.dart';
import 'models.dart';

/// A song the Spotify app plays (or has paused) on the phone
class Song {
  final String title;
  final String artist;
  final String album;
  final int? duration;
  final bool playing;

  /// Stored as a play of the phone, once listened to for 30 seconds
  final bool recorded;

  /// Where the song was at [positionAt], moving on at [speed] while playing
  final int? position;
  final DateTime? positionAt;
  final double speed;

  const Song({
    required this.title,
    required this.artist,
    required this.album,
    this.duration,
    this.position,
    this.positionAt,
    this.speed = 1,
    required this.playing,
    this.recorded = false,
  });

  factory Song.fromMap(Map<Object?, Object?> map) => Song(
        title: map['title'] as String,
        artist: map['artist'] as String? ?? '',
        album: map['album'] as String? ?? '',
        duration: (map['duration'] as num?)?.toInt(),
        position: (map['position'] as num?)?.toInt(),
        positionAt: map['positionAt'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch((map['positionAt'] as num).toInt()),
        speed: (map['speed'] as num?)?.toDouble() ?? 1,
        playing: map['playing'] as bool? ?? false,
        recorded: map['recorded'] as bool? ?? false,
      );

  /// The same key as the plays', so the song's page can be found
  String get trackKey => songKeyOf(artist, title);

  /// Recorded but left out when sent, as the catalog does not know it as a song (a video app's, catalog.dart)
  bool get notSong => NowPlaying.notSongs.contains(trackKey);

  /// Where the song is now: between two updates from Android it keeps going
  int? positionAtTime(DateTime now) {
    var at = position;
    if (at == null) return null;
    if (playing && positionAt != null) at += (now.difference(positionAt!).inMilliseconds * speed).round();
    if (duration != null && at > duration!) at = duration!;
    return at < 0 ? 0 : at;
  }
}

/// What plays on the phone, read by the Android side (NowPlaying.kt) once notification access is given
class NowPlaying extends ChangeNotifier with WidgetsBindingObserver {
  static const _methods = MethodChannel('playlist_tracker/now_playing');
  static const _events = EventChannel('playlist_tracker/now_playing/events');

  bool hasAccess = false;
  Song? song;

  /// The songs recorded this time the app runs and left out when sent, as the catalog does not know them as songs, so the
  /// mini player says they are not counted instead of recorded
  static final notSongs = <String>{};
  static final _notSongsChanged = ValueNotifier(0);

  /// The recorded songs of video apps already checked in the catalog for the mini player
  static final _checked = <String>{};

  /// Done once the first look at the access is over, so hasAccess can be trusted
  late final Future<void> checked;
  StreamSubscription<dynamic>? _subscription;

  NowPlaying() {
    WidgetsBinding.instance.addObserver(this);
    _subscription = _events.receiveBroadcastStream().listen((event) {
      song = event == null ? null : Song.fromMap(event as Map<Object?, Object?>);
      notifyListeners();
      // Sent while the app was closed (PlaySender), a play the catalog left out is not in notSongs: a video app's song
      // marked recorded is checked again, from the answers already kept
      final app = event is Map ? event['app'] : null;
      final now = song;
      if (now != null && now.recorded && app != null && app != 'com.spotify.music' && !now.notSong &&
          _checked.add(now.trackKey)) {
        inCatalog(now.artist, now.title).then((known) {
          if (known == null) _checked.remove(now.trackKey);
          if (known == false && notSongs.add(now.trackKey)) _notSongsChanged.value++;
          if (known != null) _tellWidget(now.artist, now.title, known);
        });
      }
    }, onError: (_) {});
    _notSongsChanged.addListener(notifyListeners);
    checked = _checkAccess();
  }

  Future<void> _checkAccess() async {
    final had = hasAccess;
    try {
      hasAccess = await _methods.invokeMethod<bool>('hasAccess') ?? false;
    } on MissingPluginException {
      hasAccess = false;
    }
    if (hasAccess != had) {
      // Given (or taken back) in the settings: follow the sessions with it
      await _methods.invokeMethod('restart');
      notifyListeners();
    }
  }

  /// Send the plays recorded on the phone (PlayRecorder.kt) to Supabase, as the desktop app sends its own;
  /// return how many. A play whose listening time grew since it was sent is sent again with the new time. Also
  /// run while the app is closed (PlaySender.kt, backgroundSend).
  Future<int> sendPlays() => send();

  static Future<int> send() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return 0;
    List<Map<Object?, Object?>> plays;
    try {
      plays = [...?await _methods.invokeListMethod<Map<Object?, Object?>>('unsyncedPlays')];
    } on MissingPluginException {
      return 0;
    }
    if (plays.isEmpty) return 0;
    // What a video app played goes only when the catalog knows it as a song: the rest is marked sent and never goes, and
    // what could not be checked (offline) waits for the next send
    final real = <Map<Object?, Object?>>[];
    final dropped = <Map<Object?, Object?>>[];
    for (final play in plays) {
      final app = play['app'] as String? ?? 'spotify';
      if (app == 'spotify') {
        real.add(play);
        continue;
      }
      final known = await inCatalog('${play['artist']}', '${play['name']}');
      if (known == true) real.add(play);
      if (known == false) dropped.add(play);
      if (known != null) await _tellWidget('${play['artist']}', '${play['name']}', known);
    }
    if (dropped.isNotEmpty) {
      await _methods.invokeMethod('markSynced', dropped);
      notSongs.addAll([for (final play in dropped) songKeyOf('${play['artist']}', '${play['name']}')]);
      _notSongsChanged.value++;
    }
    plays = real;
    if (plays.isEmpty) return 0;
    final (deviceId, deviceName) = await device();
    await client.from('plays').upsert([
      for (final play in plays)
        // A song found under the names in a fan upload's title goes with Deezer's names, and a collaboration Deezer
        // knows under its main artist with commas, as Spotify lists it
        if ((play['app'] as String? ?? 'spotify') == 'spotify'
            ? (play['artist'], play['name'])
            : catalogNames('${play['artist']}', '${play['name']}')
          case (final artist, final name))
        {
          'user_id': user.id,
          'uid': play['uid'],
          'device_id': deviceId,
          'device_name': deviceName,
          'played_at': play['played_at'],
          'source': source,
          'artist': artist,
          'name': name,
          'album': play['album'],
          'ms_played': play['ms_played'],
          'app': play['app'] ?? 'spotify',
        },
    ], onConflict: 'user_id,uid');
    await _methods.invokeMethod('markSynced', plays);
    return plays.length;
  }

  /// How many plays recorded on this phone wait to be sent
  static Future<int> pendingPlays() async {
    try {
      return (await _methods.invokeListMethod<Object?>('unsyncedPlays'))?.length ?? 0;
    } on MissingPluginException {
      return 0;
    }
  }

  /// The source of the phone's plays in Supabase (the desktop app's are "local")
  static const source = 'android';

  /// This phone's id (made once, as the desktop app's DEVICE_ID) and name
  static Future<(String, String)> device() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('DEVICE_ID');
    if (id == null) {
      final random = Random.secure();
      final hex = [for (var i = 0; i < 32; i++) random.nextInt(16).toRadixString(16)].join();
      id = '${hex.substring(0, 8)}-${hex.substring(8, 12)}-4${hex.substring(13, 16)}-'
          '${'89ab'[random.nextInt(4)]}${hex.substring(17, 20)}-${hex.substring(20)}';
      await prefs.setString('DEVICE_ID', id);
    }
    final name = await _methods.invokeMethod<String>('deviceName') ?? 'Android';
    return (id, name);
  }

  /// Android's notification access page, where the app is switched on
  Future<void> openSettings() => _methods.invokeMethod('openSettings');

  /// The phone's maker in small letters ("honor"), for the Recording settings page
  static Future<String> maker() async {
    try {
      return await _methods.invokeMethod<String>('maker') ?? '';
    } on MissingPluginException {
      return '';
    }
  }

  /// Whether battery saving leaves the app alone
  static Future<bool> batteryOk() async {
    try {
      return await _methods.invokeMethod<bool>('batteryOk') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// The catalog's answer for a video app's song, so the home screen widgets show and count it only when it is a song
  static Future<void> _tellWidget(String artist, String name, bool song) async {
    try {
      await _methods.invokeMethod('widgetVerdict', {'artist': artist, 'name': name, 'song': song});
    } catch (_) {
      // Tests and platforms without the widgets
    }
  }

  /// What the home screen widgets show (SonglogWidget.kt fromApp): today's plays of both devices, the streak, the last
  /// play, yesterday's most played song, the language and the theme
  static Future<void> updateWidget(Map<String, Object?> values) async {
    try {
      await _methods.invokeMethod('updateWidget', values);
    } on MissingPluginException {
      // Tests and platforms without the widgets
    }
  }

  /// The home screen widgets placed and their sizes in logical pixels ({kind, w, h}), as the launcher gives them
  static Future<List<Map<Object?, Object?>>> widgetSizes() async {
    try {
      final sizes = await _methods.invokeMethod<List<Object?>>('widgetSizes') ?? const [];
      return [for (final size in sizes) if (size is Map) size];
    } on MissingPluginException {
      return const [];
    }
  }

  /// Android's list of apps battery saving leaves alone
  static Future<void> openBattery() => _methods.invokeMethod('openBattery');

  /// Honor's or Huawei's app launch page where they have one, else the app's own settings page
  static Future<void> openAppLaunch() => _methods.invokeMethod('openAppLaunch');

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkAccess();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notSongsChanged.removeListener(notifyListeners);
    _subscription?.cancel();
    super.dispose();
  }
}
