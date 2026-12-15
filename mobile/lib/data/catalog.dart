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

/// Words that make a video another version of the song it names: a remix, a sped up or slowed upload, a live or
/// acoustic take, an epic or orchestral rework. It counts only when Deezer has that version too, as
/// "Linkin Park - Numb (Pxndo Remix)" is not Numb (the desktop app's _VERSION)
final _version = RegExp(
  r'\b(remix|rmx|bootleg|flip|rework|vip|nightcore|sped[\s-]?up|speed[\s-]?up|slowed|reverb|8d|'
  r'bass[\s-]?boost(?:ed)?|instrumental|live|acoustic|epic|orchestral|piano)\b',
  caseSensitive: false,
);
const _versionSpellings = {'speedup': 'spedup', 'bassboosted': 'bassboost'};

/// The version words a title carries, the same however they are spelled ("Sped Up", "speed-up")
Set<String> versions(String text) => {for (final match in _version.allMatches(text)) _versionWord(match.group(1)!)};

String _versionWord(String word) {
  final plain = word.toLowerCase().replaceAll(RegExp(r'[\s-]'), '');
  return _versionSpellings[plain] ?? plain;
}

// A remix keeps a key of its own, or it would take the answer found for the song it remixes
String _songKey(String artist, String name) =>
    '${textKey(artist)}|${textKey(plainTitle(name))}|${(versions(name).toList()..sort()).join(',')}';

/// Whether Deezer credits a song (its /track answer) with the other artists a video's title names with its artist,
/// among its contributors or in its title: "Linkin Park & Eminem - NUMB" is a mashup, as Deezer's Numb is Linkin
/// Park's alone (the desktop app's _credits)
bool creditsAll(Map<String, dynamic> track, List<String> others) {
  final names = {
    for (final person in track['contributors'] as List? ?? []) textKey(((person as Map)['name'] as String?) ?? ''),
  };
  final title = textKey((track['title'] as String?) ?? '');
  return others.every((other) => names.contains(textKey(other)) || title.contains(textKey(other)));
}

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

/// The one of Deezer's answers that is this song, carrying the version words wanted (a remix must be that remix)
Map<String, dynamic>? thisSong(
  String artist,
  String name,
  List<Map<String, dynamic>> results, {
  Set<String> wantedVersions = const {},
}) {
  final wanted = {for (final title in titleForms(name)) textKey(title)};
  for (final result in results) {
    final title = (result['title'] as String?) ?? '';
    if (textKey(((result['artist'] as Map?)?['name'] as String?) ?? '') == textKey(artist) &&
        titleForms(title).any((form) => wanted.contains(textKey(form))) &&
        versions(title).containsAll(wantedVersions)) {
      return result;
    }
  }
  return null;
}

/// Whether one of Deezer's answers is this song
bool isThisSong(String artist, String name, List<Map<String, dynamic>> results) =>
    thisSong(artist, name, results) != null;

/// One of Deezer's answers by its path, or null when Deezer could not answer
Future<Map<String, dynamic>?> _deezer(String path, [Map<String, String>? query]) async {
  final response = await http.get(Uri.https('api.deezer.com', path, query)).timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) return null;
  final answer = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return answer.containsKey('error') ? null : answer;
}

/// True when Deezer knows the song, false when it does not, null when it could not be asked (offline). When the
/// artist is a fan channel, the artist and title written in the video's title are tried too. A remix, live or sped
/// up take counts only when Deezer has that version, and artists the video's title names together only when Deezer
/// credits them all.
Future<bool?> inCatalog(String artist, String name) async {
  final song = _songKey(artist, name);
  final known = _known[song];
  if (known != null) return known;
  // (who to search, the title as the play or the video's title has it, the artist the video's title names when the
  // song comes from there)
  final tries = <(String, String, String?)>[
    for (final who in nameVariants(artist)) (who, name, null),
    for (final (foundArtist, title) in titleSongs(name))
      for (final who in nameVariants(foundArtist)) (who, title, foundArtist),
  ];
  try {
    var found = false;
    // The exact search finds nothing now and then where a plain one does, as for the covers. A collaboration such
    // as "supercell & Hideyuki Fukasawa" is under its main artist at Deezer, so that is searched second
    search:
    for (final (who, title, fromTitle) in tries) {
      // Without the artist's own words, so the band Live is not taken for a live take
      final wanted = versions(name).difference(versions(fromTitle ?? artist));
      // Searched under its first artist, a song the video's title names with others must credit them too
      final others = fromTitle != null && who != fromTitle
          ? [
              for (final part in fromTitle.split(_videoSeparators))
                if (part.trim().isNotEmpty && textKey(part) != textKey(who)) part.trim(),
            ]
          : const <String>[];
      for (final form in titleForms(title)) {
        for (final query in ['artist:"$who" track:"$form"', '$who $form']) {
          final answer = await _deezer('/search', {'q': query, 'limit': '5'});
          if (answer == null) return null;
          Map<String, dynamic>? match;
          for (final row in answer['data'] as List? ?? []) {
            final result = row as Map<String, dynamic>;
            if (thisSong(who, title, [result], wantedVersions: wanted) == null) continue;
            if (others.isNotEmpty) {
              if (result['id'] == null) continue;
              final track = await _deezer('/track/${result['id']}');
              if (track == null) return null;
              if (!creditsAll(track, others)) continue;
            }
            match = result;
            break;
          }
          if (match == null) continue;
          found = true;
          if (fromTitle != null) {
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
