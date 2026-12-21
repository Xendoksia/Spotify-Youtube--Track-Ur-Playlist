/// Where a song or an artist opens when tapped in Discover, the feed or a page's alike songs, as the desktop app's
/// music/services.py: the music app chosen on this phone, asked once after signing in and changed in the account
/// tab. Each is only its own search page or app, opened with the artist and the song's name, without any of the
/// services' APIs.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const openServices = ['spotify', 'ytmusic', 'youtube', 'apple'];

/// The service's web search for an artist or song, which Android hands to its app when one is installed
Uri serviceLink(String service, String query) {
  final text = Uri.encodeComponent(query);
  return Uri.parse(switch (service) {
    'ytmusic' => 'https://music.youtube.com/search?q=$text',
    'youtube' => 'https://www.youtube.com/results?search_query=$text',
    'apple' => 'https://music.apple.com/search?term=$text',
    _ => 'https://open.spotify.com/search/$text',
  });
}

class OpenIn extends ValueNotifier<String?> {
  static final instance = OpenIn();
  static const _setting = 'OPEN_IN';

  /// Null until chosen on this phone
  OpenIn() : super(null);

  Future<void> load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_setting);
      value = openServices.contains(saved) ? saved : null;
    } catch (_) {}
  }

  Future<void> choose(String service) async {
    if (!openServices.contains(service)) return;
    value = service;
    try {
      await (await SharedPreferences.getInstance()).setString(_setting, service);
    } catch (_) {}
  }

  String get service => value ?? openServices.first;

  /// The open buttons' name: "Open in Spotify", "Apple Music'te aç"
  String get labelKey => 'discover.open.$service';

  /// The app's own color, for its buttons
  Color get color => switch (service) {
    'ytmusic' || 'youtube' => const Color(0xFFE62117),
    'apple' => const Color(0xFFFA2D48),
    _ => const Color(0xFF1AA34A),
  };

  /// Open an artist, or one of their songs: Spotify's app on its own search where it is installed, else the chosen
  /// service's search, which Android opens in its app when one is installed and in the browser when not
  Future<void> open(String artist, [String title = '']) async {
    final query = [artist, title].where((w) => w.isNotEmpty).join(' ');
    if (service == 'spotify') {
      try {
        if (await launchUrl(Uri.parse('spotify:search:${Uri.encodeComponent(query)}'),
            mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {}
    }
    await launchUrl(serviceLink(service, query), mode: LaunchMode.externalApplication);
  }
}
