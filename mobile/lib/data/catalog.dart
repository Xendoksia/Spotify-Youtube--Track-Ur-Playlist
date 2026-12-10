/// Whether a song a video app played is a real release, as the desktop app's artwork.in_catalog: found at Deezer
/// under its artist and title, without version notes. YouTube Music plays any video as a song, so the phone sends
/// such a play only when Deezer knows it (now_playing.dart).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart' show nameVariants, textKey;

final _known = <String, bool>{};

/// The songs found only under their main artist, and the songs found under the artist and title written in the
/// video's title with Deezer's names for them (catalogNames)
final _underMain = <String>{};
final _renamed = <String, (String, String)>{};

/// How video apps list several artists in one name: "supercell & Hideyuki Fukasawa", "A, B & C", "A x B", "A feat. B"
final _videoSeparators = RegExp(r',|&| x | feat\.? | ft\.? ', caseSensitive: false);

/// Someone else singing or playing the song: its title names the real song, which must not be counted for it
final _notTheSong = RegExp(r'\b(cover|karaoke|reaction|tutorial)\b', caseSensitive: false);

String _songKey(String artist, String name) => '${textKey(artist)}|${textKey(plainTitle(name))}';

/// The artist and title to send for a video app's song inCatalog found: one found under the names in the video's
/// title gets Deezer's ("LiSA", "homura") rather than the fan channel's, and one Deezer knows only under its main
/// artist is a collaboration and gets commas as Spotify lists it ("supercell, Hideyuki Fukasawa"), so it is credited
/// the same way, while a band found by its whole name such as "Simon & Garfunkel" keeps it (the desktop app's
/// catalog_names)
(String, String) catalogNames(String artist, String name) {
  final song = _songKey(artist, name);
  final renamed = _renamed[song];
  if (renamed != null) return renamed;
  if (!_underMain.contains(song)) return (artist, name);
  final parts = artist.split(_videoSeparators).map((part) => part.trim()).where((part) => part.isNotEmpty);
  return (parts.isEmpty ? artist : parts.join(', '), name);
}

/// The artist and title a video's title names when a fan channel uploaded it: "LiSA - Homura (Lyrics)" or
/// "「Homura (炎) - LiSA」KAN/ENG LYRICS" under the channel's name, read both ways round (the desktop app's _title_songs)
List<(String, String)> titleSongs(String name) {
  if (_notTheSong.hasMatch(name)) return const [];
  final quoted = RegExp(r'[「『](.+?)[」』]').firstMatch(name)?.group(1);
  final text = quoted ?? name;
  final dash = text.indexOf(' - ');
  if (dash < 0) return const [];
  final first = _titlePart(text.substring(0, dash));
  final second = _titlePart(text.substring(dash + 3));
  if (first.isEmpty || second.isEmpty) return const [];
  return [(first, second), (second, first)];
}

/// Where a fan upload's title goes on past the song: 'Lisa - "HOMURA (炎)" Lyrics _ [ Kan/Rom/Eng ]'
final _titleTail = RegExp(
  r'\b(lyrics?|official|video|audio|m/?v|sub(title)?s?|romaji|kan|rom|eng|letra|sözleri|altyaz\w*|hd|4k)\b.*',
  caseSensitive: false,
);

/// One side of a fan upload's title as a plain name: what is in quotes, else what comes before notes such as
/// Lyrics, without brackets and the marks left at its ends (the desktop app's _title_part)
String _titlePart(String part) {
  final quoted = RegExp(r'["“](.+?)["”]').firstMatch(part)?.group(1);
  final plain = (quoted ?? part).replaceAll(RegExp(r'\s*(\(.*?\)|\[.*?\])'), '');
  final text = quoted == null ? plain.replaceFirst(_titleTail, '') : plain;
  const ends = ' _|:~-–—"\'“”';
  var start = 0;
  var end = text.length;
  while (start < end && ends.contains(text[start])) {
    start++;
  }
  while (end > start && ends.contains(text[end - 1])) {
    end--;
  }
  return text.substring(start, end);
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

/// The one of Deezer's answers that is this song
Map<String, dynamic>? thisSong(String artist, String name, List<Map<String, dynamic>> results) {
  final wanted = {for (final title in titleForms(name)) textKey(title)};
  for (final result in results) {
    if (textKey(((result['artist'] as Map?)?['name'] as String?) ?? '') == textKey(artist) &&
        titleForms((result['title'] as String?) ?? '').any((title) => wanted.contains(textKey(title)))) {
      return result;
    }
  }
  return null;
}

/// Whether one of Deezer's answers is this song
bool isThisSong(String artist, String name, List<Map<String, dynamic>> results) =>
    thisSong(artist, name, results) != null;

/// True when Deezer knows the song, false when it does not, null when it could not be asked (offline). When the
/// artist is a fan channel, the artist and title written in the video's title are tried too.
Future<bool?> inCatalog(String artist, String name) async {
  final song = _songKey(artist, name);
  final known = _known[song];
  if (known != null) return known;
  // (who to search, the title as the play or the video's title has it, whether it comes from the video's title)
  final tries = [
    for (final who in nameVariants(artist)) (who, name, false),
    for (final (foundArtist, title) in titleSongs(name))
      for (final who in nameVariants(foundArtist)) (who, title, true),
  ];
  try {
    var found = false;
    // The exact search finds nothing now and then where a plain one does, as for the covers. A collaboration such
    // as "supercell & Hideyuki Fukasawa" is under its main artist at Deezer, so that is searched second
    search:
    for (final (who, title, fromTitle) in tries) {
      for (final form in titleForms(title)) {
        for (final query in ['artist:"$who" track:"$form"', '$who $form']) {
          final url = Uri.https('api.deezer.com', '/search', {'q': query, 'limit': '5'});
          final response = await http.get(url).timeout(const Duration(seconds: 15));
          if (response.statusCode != 200) return null;
          final answer = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
          if (answer.containsKey('error')) return null;
          final match = thisSong(who, title, [
            for (final row in answer['data'] as List? ?? []) row as Map<String, dynamic>,
          ]);
          if (match == null) continue;
          found = true;
          if (fromTitle) {
            _renamed[song] = ((match['artist'] as Map)['name'] as String, (match['title'] as String?) ?? form);
          } else if (who != artist) {
            _underMain.add(song);
          }
          break search;
        }
      }
    }
    _known[song] = found;
    return found;
  } catch (_) {
    return null;
  }
}
