/// Whether a song a video app played is the song itself as released, as the desktop app's artwork.in_catalog: found
/// in the catalog under its artist and title, without version notes, MusicBrainz's recordings (musicbrainz.dart) or
/// with DEEZER on, Deezer's search, whose answers the rules below were first written for. YouTube Music plays any video
/// as a song, so the phone sends such a play only when the catalog knows it (now_playing.dart).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import 'models.dart' show nameVariants, textKey;
import 'musicbrainz.dart';
import 'shared_cache.dart';

final _known = <String, bool>{};

/// The songs found only under their main artist, and the songs found under the artist and title written in the
/// video's title with Deezer's names for them (catalogNames)
final _underMain = <String>{};
final _renamed = <String, (String, String)>{};

/// How video apps list several artists in one name: "supercell & Hideyuki Fukasawa", "A, B & C", "A x B", "A feat. B"
final _videoSeparators = RegExp(r',|&| x | feat(?:uring)?\.? | ft\.? ', caseSensitive: false);

/// A letter, a digit or "_", in any script: Dart's \w and \b know only the English ones
const _w = r'[\p{L}\p{N}_]';

/// Someone else singing or playing the song: its title names the real song, which must not be counted for it, and a
/// Deezer track noting it ("Numb (Linkin Park Cover)", "Numb (Karaoke Version)") is not the song either (the desktop
/// app's _NOT_THE_SONG)
final _notTheSong = RegExp(
  '(?<!$_w)(cover|karaoke|reaction|reacts|reacting|tutorial|parody|how\\s+to\\s+play)(?!$_w)',
  caseSensitive: false,
  unicode: true,
);

/// The dashes a title puts between two names: "Linkin Park - Numb", "Evanescence – Bring Me To Life"
final _dash = RegExp(r'\s[-–—]\s');

/// Words that make a video another take on the song it names rather than the song: a remix, a sped up or slowed
/// upload, a live, acoustic, epic or piano take, a cover, a karaoke or reaction video, a loop of hours, a full album,
/// a #shorts clip, in English, Turkish, Spanish and Portuguese, and any "... Version" or "... Mix" but the album,
/// radio or original one ("Female Version", "Taylor's Version", "Club Mix"). Such a video counts only when Deezer has
/// that take under the same artist, who has the song itself too. "Edit" is left out on purpose: a TV or radio edit is
/// the song (the desktop app's apps.VERSION, MusicApps.kt holds the same words)
const _versionWords =
    r'remix|rmx|bootleg|flip|rework|vip|remake|reprise|nightcore|daycore|sped[\s-]?up|speed[\s-]?up|'
    r'h[ıiİI]zland[ıiİI]r[ıiİI]lm[ıiİI][şŞsS]|slowed|yava[şŞsS]lat[ıiİI]lm[ıiİI][şŞsS]|reverb(?:ed)?|8d|'
    r'bass[\s-]?boost(?:ed)?|instrumental|enstr[üÜuU]mantal|a[\s-]?cappella|acapp?ella|vocals?[\s-]only|'
    r'backing[\s-]track|karaoke|live|canl[ıiİI]|en[\s-]vivo|ao[\s-]vivo|acoustic|akustik|ac[úÚuU]stic[oa]|'
    r'unplugged|sessions?|rehearsal|soundcheck|demo|outtake|extended|epic|orchestral|symphonic|piano|'
    r'music[\s-]?box|8[\s-]?bit|lo[\s-]?fi|phonk|hardstyle|jersey[\s-]club|audio[\s-]edit|teaser|trailer|snippet|'
    r'loop(?:ed)?|full[\s-]album|[aá]lbum[\s-]completo|concert|cover|reaction|reacts|reacting|tutorial|parody|'
    r'shorts|\d+[\s-]?(?:hours?|hrs?|saat)';
const _versionKind =
    '(?!(?:album|single|radio|original|explicit|clean|official|full|tv|short|main|lp|ep|mono|stereo|'
    "remaster(?:ed)?|new|\\d+)(?!$_w))$_w+(?:['’]s)?";
final _version = RegExp(
  '(?<!$_w)(?:($_versionWords)|($_versionKind)\\s+(version|ver\\.?|versi[oóÓ]n|versiyon(?:u)?|mix))(?!$_w)',
  caseSensitive: false,
  unicode: true,
);
const _versionFold = {'ı': 'i', 'ş': 's', 'ü': 'u', 'ç': 'c', 'ğ': 'g', 'ö': 'o', 'á': 'a', 'ú': 'u', 'ó': 'o'};
const _versionSpellings = {
  'speedup': 'spedup',
  'hizlandirilmis': 'spedup',
  'yavaslatilmis': 'slowed',
  'reverbed': 'reverb',
  'bassboosted': 'bassboost',
  'enstrumantal': 'instrumental',
  'acappella': 'acapella',
  'vocalonly': 'acapella',
  'vocalsonly': 'acapella',
  'canli': 'live',
  'envivo': 'live',
  'aovivo': 'live',
  'akustik': 'acoustic',
  'acustico': 'acoustic',
  'acustica': 'acoustic',
  'sessions': 'session',
  'looped': 'loop',
  'albumcompleto': 'fullalbum',
  'reacts': 'reaction',
  'reacting': 'reaction',
};
final _notLetters = RegExp(r'[^\p{L}\p{N}]', unicode: true);
final _hours = RegExp(r'^\d+(hours?|hrs?|saat)$');

/// The takes a title names, the same however they are spelled: "Sped Up" and "speed-up" are "spedup", "Canlı" and
/// "En Vivo" are "live", "Female Version" is "femaleversion" (the desktop app's apps.versions)
Set<String> versions(String text) => {
  for (final match in _version.allMatches(text))
    match.group(1) != null
        ? _versionWord(match.group(1)!)
        : _versionWord(match.group(2)!) + (match.group(3)!.toLowerCase() == 'mix' ? 'mix' : 'version'),
};

String _versionWord(String word) {
  var plain = word.toLowerCase().replaceAll('̇', '');
  _versionFold.forEach((from, to) => plain = plain.replaceAll(from, to));
  plain = plain.replaceAll(_notLetters, '');
  return _hours.hasMatch(plain) ? 'hours' : _versionSpellings[plain] ?? plain;
}

/// Whether a Deezer track's notes (in brackets or after a dash) say it is a cover or karaoke take
bool notTheSong(String title) {
  final notes = [
    for (final match in RegExp(r'\(.*?\)|\[.*?\]').allMatches(title)) match.group(0)!,
    ..._afterDash(title),
  ];
  return _notTheSong.hasMatch(notes.join(' '));
}

List<String> _afterDash(String text) {
  final dash = _dash.firstMatch(text);
  return dash == null ? const [] : [text.substring(dash.end)];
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

/// The artist and title a video's title names, read both ways round: "LiSA - Homura (Lyrics)",
/// "「Homura (炎) - LiSA」KAN/ENG LYRICS", "LiSA 『炎』", "Numb by Linkin Park" or "BTS (방탄소년단) 'Dynamite' Official MV"
/// (the desktop app's _title_pairs)
List<(String, String)> titlePairs(String name) {
  final quoted = RegExp(r'(.*?)[「『](.+?)[」』]').firstMatch(name);
  final text = quoted?.group(2) ?? name;
  final dash = _dash.firstMatch(text);
  var parts = dash == null ? [text] : [text.substring(0, dash.start), text.substring(dash.end)];
  if (parts.length < 2 && quoted != null && quoted.group(1)!.trim().isNotEmpty) {
    parts = [quoted.group(1)!, quoted.group(2)!];
  }
  if (parts.length < 2) {
    final by = RegExp(r'\s+by\s+', caseSensitive: false).firstMatch(text);
    if (by != null) parts = [text.substring(0, by.start), text.substring(by.end)];
  }
  if (parts.length < 2) {
    final song = RegExp(r'''^(.+?)\s+["“'‘]([^"”'’]+)["”'’](?:\s|$)''').firstMatch(text);
    if (song != null) parts = [song.group(1)!, song.group(2)!];
  }
  parts = parts.map(_titlePart).toList();
  if (parts.length < 2 || parts.any((part) => part.isEmpty)) return const [];
  return [(parts[0], parts[1]), (parts[1], parts[0])];
}

/// The artist and title a video's title names when a fan channel uploaded the song, none for a cover (the desktop
/// app's _title_songs)
List<(String, String)> titleSongs(String name) => _notTheSong.hasMatch(name) ? const [] : titlePairs(name);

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
  const ends = ' _|:~-–—"\'“”‘’';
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
  // "-TV Edit - - All Alone With You (TV Edit)" leaves a dash in front of the second name
  final rest = _afterDash(name).map((part) => plainTitle(part.replaceFirst(RegExp(r'^[\s\-–—]+'), '')));
  return {plainTitle(name), ...rest.where((part) => part.isNotEmpty)}.toList();
}

/// Whether a Deezer track is by the artist under one of the titles, and not a cover or karaoke take
bool _isSong(Map<String, dynamic> result, String artist, List<String> titles) {
  final title = (result['title'] as String?) ?? '';
  final wanted = {for (final form in titles) textKey(form)};
  return textKey(((result['artist'] as Map?)?['name'] as String?) ?? '') == textKey(artist) &&
      titleForms(title).any((form) => wanted.contains(textKey(form))) &&
      !notTheSong(title);
}

/// The one of Deezer's answers that is this song, carrying the version words wanted (a remix must be that remix)
Map<String, dynamic>? thisSong(
  String artist,
  String name,
  List<Map<String, dynamic>> results, {
  Set<String> wantedVersions = const {},
}) {
  final titles = titleForms(name);
  for (final result in results) {
    if (_isSong(result, artist, titles) && versions((result['title'] as String?) ?? '').containsAll(wantedVersions)) {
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

/// Deezer could not be asked (offline or its limit): the song is not known yet
class _NoAnswer implements Exception {}

/// Deezer's answers for a search
Future<List<Map<String, dynamic>>> _search(String query) async {
  final answer = await _deezer('/search', {'q': query, 'limit': '5'});
  if (answer == null) throw _NoAnswer();
  return [for (final row in answer['data'] as List? ?? []) row as Map<String, dynamic>];
}

/// Whether the check asks Deezer rather than MusicBrainz (musicbrainz.dart), as the build says; tests read the rules
/// through Deezer's answers
@visibleForTesting
var catalogDeezer = deezerOn;

/// The catalog's answers for a song, asked one at a time (the desktop app's _results): MusicBrainz's recordings, or
/// with Deezer on its exact search first and then a plain one, which finds what the exact one misses now and then
Stream<List<Map<String, dynamic>>> _results(String who, String title) async* {
  if (!catalogDeezer) {
    // A song's recordings are the same for everyone (shared_cache.dart)
    final found = await SharedCache.instance
        .lookup(SharedCache.key('recordings', [who, title]), () => MusicBrainz.instance.recordings(who, title));
    yield [for (final recording in (found as List?) ?? const []) (recording as Map).cast<String, dynamic>()];
    return;
  }
  for (final query in ['artist:"$who" track:"$title"', '$who $title']) {
    yield await _search(query);
  }
}

/// Whether Deezer has the song itself under the artist, not only a take on it: "Bring Me To Life (EPIC VERSION)" on
/// Boris Harizanov's name is his take on Evanescence's song, as he has no plain Bring Me To Life. The answers already
/// fetched are looked at first (the desktop app's _original)
Future<bool> _original(String who, List<String> titles, List<Map<String, dynamic>> seen) async {
  final own = {...versions(titles.join(' ')), ...versions(who)};
  bool plain(Map<String, dynamic> result) =>
      _isSong(result, who, titles) && own.containsAll(versions((result['title'] as String?) ?? ''));
  if (seen.any(plain)) return true;
  for (final title in titles) {
    await for (final results in _results(who, title)) {
      if (results.any(plain)) return true;
    }
  }
  return false;
}

/// Whether a video's title names another artist who has the song at Deezer, as "EVANESCENCE - BRING ME TO LIFE (EPIC
/// VERSION)" on Boris Harizanov's channel: then what the channel finds under its own name is its take on that
/// artist's song, which is not counted (the desktop app's _sung_by_another)
Future<bool> _sungByAnother(String who, String name) async {
  final mine = {for (final variant in nameVariants(who)) textKey(variant)};
  for (final (artist, title) in titlePairs(name)) {
    final parts = {
      for (final part in artist.split(_videoSeparators))
        if (part.trim().isNotEmpty) textKey(part),
    };
    if (parts.any(mine.contains)) continue;
    final titles = titleForms(title);
    for (final variant in nameVariants(artist)) {
      if (await _original(variant, titles, const [])) return true;
    }
  }
  return false;
}

/// The Deezer track that is this song under the artist: one of the titles, the takes wanted ("remix", "live") in its
/// title, the other artists the video's title names credited, and when a take is wanted, the artist having the song
/// itself too, as only the artist's own remix or live take is that song's (the desktop app's _match)
Future<Map<String, dynamic>?> _match(String who, List<String> titles, Set<String> takes, List<String> others) async {
  final seen = <Map<String, dynamic>>[];
  for (final title in titles) {
    await for (final results in _results(who, title)) {
      seen.addAll(results);
      for (final result in results) {
        if (!_isSong(result, who, titles) || !versions((result['title'] as String?) ?? '').containsAll(takes)) {
          continue;
        }
        if (others.isNotEmpty) {
          // MusicBrainz's answers carry their credited artists, Deezer's are asked for them
          final Map<String, dynamic>? track;
          if (result.containsKey('contributors')) {
            track = result;
          } else {
            if (result['id'] == null) continue;
            track = await _deezer('/track/${result['id']}');
          }
          if (track == null) throw _NoAnswer();
          if (!creditsAll(track, others)) continue;
        }
        if (takes.difference(versions(titles.join(' '))).isNotEmpty && !await _original(who, titles, seen)) {
          return null;
        }
        return result;
      }
    }
  }
  return null;
}

/// True when the song is the song itself as released, false when it is not, null when the catalog could not be asked
/// (offline). The channel may be the artist's or a fan's whose title names the artist and the song ("Linkin Park -
/// Numb (Lyrics)"), as both play the song. A remix, live or sped up take counts only when the catalog has that take
/// under the artist, who has the song itself too, artists the video's title names together only when the catalog
/// credits them all, and never a cover, nor a channel's own take on a song its title gives to another artist.
Future<bool?> inCatalog(String artist, String name) async {
  final song = _songKey(artist, name);
  final known = _known[song];
  if (known != null) return known;
  // (who to search, the titles to search, the artist the video's title names when the song comes from there)
  final tries = <(String, List<String>, String?)>[
    for (final who in nameVariants(artist)) (who, titleForms(name), null),
    for (final (foundArtist, title) in titleSongs(name))
      for (final who in nameVariants(foundArtist)) (who, titleForms(title), foundArtist),
  ];
  try {
    var found = false;
    for (final (who, titles, fromTitle) in tries) {
      // Without the artist's own words, so the band Live is not taken for a live take
      final takes = versions(name).difference(versions(fromTitle ?? artist));
      // Searched under its first artist, a song the video's title names with others must credit them too
      final others = fromTitle != null && who != fromTitle
          ? [
              for (final part in fromTitle.split(_videoSeparators))
                if (part.trim().isNotEmpty && textKey(part) != textKey(who)) part.trim(),
            ]
          : const <String>[];
      final match = await _match(who, titles, takes, others);
      if (match == null) continue;
      // A channel's own take on another artist's song is not the song, and neither is that artist's
      if (fromTitle == null && await _sungByAnother(who, name)) break;
      found = true;
      if (fromTitle != null) {
        _renamed[song] = ((match['artist'] as Map)['name'] as String, (match['title'] as String?) ?? titles.first);
      } else if (who != artist) {
        _underMain.add(song);
      }
      break;
    }
    _known[song] = found;
    return found;
  } catch (_) {
    return null;
  }
}
