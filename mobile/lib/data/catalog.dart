/// Whether a song a video app played is a real release, as the desktop app's artwork.in_catalog: found at Deezer
/// under its artist and title, without version notes. YouTube Music plays any video as a song, so the phone sends
/// such a play only when Deezer knows it (now_playing.dart).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart' show nameVariants, textKey;

final _known = <String, bool>{};

/// The songs found only under their main artist (catalogArtist)
final _underMain = <String>{};

/// How video apps list several artists in one name: "supercell & Hideyuki Fukasawa", "A, B & C", "A x B", "A feat. B"
final _videoSeparators = RegExp(r',|&| x | feat\.? | ft\.? ', caseSensitive: false);

/// The artist name to send for a video app's song inCatalog found: one Deezer knows only under its main artist is a
/// collaboration and gets commas as Spotify lists it ("supercell, Hideyuki Fukasawa"), so it is credited the same
/// way, while a band found by its whole name such as "Simon & Garfunkel" keeps it (the desktop app's catalog_artist)
String catalogArtist(String artist, String name) {
  if (!_underMain.contains('${textKey(artist)}|${textKey(plainTitle(name))}')) return artist;
  final parts = artist.split(_videoSeparators).map((part) => part.trim()).where((part) => part.isNotEmpty);
  return parts.isEmpty ? artist : parts.join(', ');
}

/// A title without notes such as " - Remastered 2026" or " (Deluxe)", as the desktop app's _plain_title
String plainTitle(String name) {
  final head = name.split(' - ').first;
  final plain = head.replaceAll(RegExp(r'\s*(\(.*?\)|\[.*?\])'), '').trim();
  return plain.isEmpty ? name : plain;
}

/// The plain title and, for a title such as "夜と青 - Yoru to Ao" (a video app's original and romanized names), the
/// part after the dash too, as Deezer may know the song by either (the desktop app's _title_forms)
List<String> titleForms(String name) {
  final dash = name.indexOf(' - ');
  // "-TV Edit - - All Alone With You (TV Edit)" leaves a dash in front of the second name
  final rest = dash < 0 ? '' : plainTitle(name.substring(dash + 3).replaceFirst(RegExp(r'^[\s\-–—]+'), ''));
  return {plainTitle(name), if (rest.isNotEmpty) rest}.toList();
}

/// Whether one of Deezer's answers is this song
bool isThisSong(String artist, String name, List<Map<String, dynamic>> results) {
  final wanted = {for (final title in titleForms(name)) textKey(title)};
  return results.any(
    (result) =>
        textKey(((result['artist'] as Map?)?['name'] as String?) ?? '') == textKey(artist) &&
        titleForms((result['title'] as String?) ?? '').any((title) => wanted.contains(textKey(title))),
  );
}

/// True when Deezer knows the song, false when it does not, null when it could not be asked (offline)
Future<bool?> inCatalog(String artist, String name) async {
  final song = '${textKey(artist)}|${textKey(plainTitle(name))}';
  final known = _known[song];
  if (known != null) return known;
  try {
    var found = false;
    // The exact search finds nothing now and then where a plain one does, as for the covers. A collaboration such
    // as "supercell & Hideyuki Fukasawa" is under its main artist at Deezer, so that is searched second
    for (final (who, query) in [
      for (final who in nameVariants(artist))
        for (final title in titleForms(name)) ...[(who, 'artist:"$who" track:"$title"'), (who, '$who $title')],
    ]) {
      final url = Uri.https('api.deezer.com', '/search', {'q': query, 'limit': '5'});
      final response = await http.get(url).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      final answer = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (answer.containsKey('error')) return null;
      found = isThisSong(who, name, [for (final row in answer['data'] as List? ?? []) row as Map<String, dynamic>]);
      if (found) {
        if (who != artist) _underMain.add(song);
        break;
      }
    }
    _known[song] = found;
    return found;
  } catch (_) {
    return null;
  }
}
