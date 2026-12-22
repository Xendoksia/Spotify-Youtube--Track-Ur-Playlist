import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:playlist_tracker/data/catalog.dart';

/// Video titles and what the rules make of them, shared with the desktop app's tests and MusicAppsTest.kt
final titles = jsonDecode(File('../tests/video_titles.json').readAsStringSync()) as Map<String, dynamic>;

List<List<String>> pairs(List<(String, String)> found) => [for (final (a, b) in found) [a, b]];

/// Asks inCatalog with Deezer answering from a list of (artist, title) rows: the rows whose words a search names
Future<bool?> askWith(List<(String, String)> rows, String artist, String name) => http.runWithClient(
  () => inCatalog(artist, name),
  () => MockClient((request) async {
    final query = (request.url.queryParameters['q'] ?? '').toLowerCase();
    final data = [
      for (final (who, title) in rows)
        if (query.contains(who.toLowerCase())) {'artist': {'name': who}, 'title': title},
    ];
    return http.Response(jsonEncode({'data': data}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
  }),
);

void main() {
  // The rules, read through Deezer's answers, as the MusicBrainz ones are shaped alike (the free group below)
  setUp(() => catalogDeezer = true);

  test('titles lose their version notes, as the desktop app\'s', () {
    expect(plainTitle('Numb - Remastered 2026'), 'Numb');
    expect(plainTitle('Monster (Deluxe) [Live]'), 'Monster');
    expect(plainTitle('(Intro)'), '(Intro)');
  });

  test('a song counts when Deezer has its artist and title', () {
    final results = [
      {'artist': {'name': 'Skillet'}, 'title': 'Monster'},
      {'artist': {'name': 'Starset'}, 'title': 'Monster (Remastered)'},
    ];
    expect(isThisSong('Starset', 'Monster', results), isTrue);
    expect(isThisSong('Starset', 'Halo', results), isFalse);
    expect(isThisSong('Random Guy', 'Monster', results), isFalse);
  });

  test('a romanized title after the dash counts too', () {
    expect(titleForms('夜と青 - Yoru to Ao'), ['夜と青', 'Yoru to Ao']);
    expect(titleForms('Numb (Live)'), ['Numb']);
    expect(titleForms('All Alone With You -TV Edit - - All Alone With You (TV Edit)'), [
      'All Alone With You -TV Edit',
      'All Alone With You',
    ]);
    expect(isThisSong('supercell', '夜と青 - Yoru to Ao', [
      {'artist': {'name': 'Supercell'}, 'title': 'Yoru to Ao'},
    ]), isTrue);
  });

  test('an artist not found under its main artist keeps its name', () {
    expect(catalogNames('Simon & Garfunkel', 'The Boxer'), ('Simon & Garfunkel', 'The Boxer'));
  });

  test('version words are the same however spelled, as the desktop app\'s', () {
    expect(versions('Numb (Slowed + Reverb)'), {'slowed', 'reverb'});
    expect(versions('Numb (Sped-Up)'), versions('Numb (speed up)'));
    expect(versions('Numb (Official Video) [Remastered]'), isEmpty);
    expect(versions('EVANESCENCE - BRING ME TO LIFE (EPIC VERSION)'), {'epic'});
  });

  test('a remix is only the remix Deezer has, not the song it remixes', () {
    final results = [
      {'artist': {'name': 'Linkin Park'}, 'title': 'Numb'},
    ];
    expect(isThisSong('Linkin Park', 'Numb', results), isTrue);
    expect(thisSong('Linkin Park', 'Numb', results, wantedVersions: {'remix'}), isNull);
    expect(thisSong('Linkin Park', 'Numb', [
      {'artist': {'name': 'Linkin Park'}, 'title': 'Numb (Pxndo Remix)'},
    ], wantedVersions: {'remix'}), isNotNull);
  });

  test('artists a title names together count only when Deezer credits them all', () {
    final numb = {
      'title': 'Numb',
      'contributors': [
        {'name': 'Linkin Park'},
      ],
    };
    expect(creditsAll(numb, ['Eminem']), isFalse);
    final duet = {
      'title': 'Monster',
      'contributors': [
        {'name': 'Starset'},
        {'name': 'Breaking Benjamin'},
      ],
    };
    expect(creditsAll(duet, ['Breaking Benjamin']), isTrue);
  });

  test('a fan upload names its song in the title, both ways round, but a cover does not', () {
    for (final row in titles['title_pairs'] as List) {
      final [title as String, found as List] = row as List;
      expect(pairs(titlePairs(title)), found, reason: title);
    }
    for (final row in titles['title_songs'] as List) {
      final [title as String, found as List] = row as List;
      expect(pairs(titleSongs(title)), found, reason: title);
    }
    expect(isThisSong('LiSA', 'Homura (炎 )', [
      {'artist': {'name': 'LiSA'}, 'title': 'homura'},
    ]), isTrue);
  });

  test('a Deezer track noted as a cover or karaoke is not the song, one named with the word is', () {
    expect(notTheSong('Numb (Linkin Park Cover)'), isTrue);
    expect(notTheSong('Numb (Karaoke Version)'), isTrue);
    expect(notTheSong('Numb - Karaoke Version'), isTrue);
    expect(notTheSong('Cover Me'), isFalse);
    expect(isThisSong('Sing King', 'Numb', [
      {'artist': {'name': 'Sing King'}, 'title': 'Numb (Karaoke Version)'},
    ]), isFalse);
  });

  test("a channel's take on a song its title gives to another artist is not counted", () async {
    const rows = [('Boris Harizanov', 'Bring Me To Life (EPIC VERSION)'), ('Evanescence', 'Bring Me To Life')];
    expect(await askWith(rows, 'Boris Harizanov', 'EVANESCENCE - BRING ME TO LIFE (EPIC VERSION)'), isFalse);
    expect(await askWith(rows, 'Boris Harizanov', 'Bring Me To Life (Epic Version)'), isFalse);
    expect(await askWith([('Halocene', 'Numb'), ('Linkin Park', 'Numb')], 'Halocene', 'Linkin Park - Numb'), isFalse);
  });

  test('a fan upload of the song counts under the artist its title names', () async {
    const rows = [('Linkin Park', 'Numb')];
    expect(await askWith(rows, '7clouds', 'Linkin Park - Numb'), isTrue);
    expect(catalogNames('7clouds', 'Linkin Park - Numb'), ('Linkin Park', 'Numb'));
    expect(await askWith(rows, 'Some Channel', 'Numb by Linkin Park'), isTrue);
    expect(await askWith(rows, 'Some Channel', 'Linkin Park - Numb (Slowed Reverb)'), isFalse);
  });

  test("the artist's own live take counts only when the artist has the song too", () async {
    expect(await askWith([('Linkin Park', 'Numb (Live)'), ('Linkin Park', 'Numb')], 'Linkin Park', 'Numb (Live in Texas)'),
        isTrue);
    expect(await askWith([('Starset', 'Monster (Live)')], 'Starset', 'Monster (Live at Ahoy)'), isFalse);
  });

  group('MusicBrainz', () {
    setUp(() => catalogDeezer = false);

    Map<String, Object?> recording(String title, List<String> artists, [String note = '']) => {
          'id': title,
          'title': title,
          'disambiguation': note,
          'artist-credit': [
            for (final (index, artist) in artists.indexed) {'name': artist, 'joinphrase': index < artists.length - 1 ? ' & ' : ''},
          ],
        };

    /// Asks inCatalog with MusicBrainz answering the recordings whose first artist the search names
    Future<bool?> ask(List<Map<String, Object?>> recordings, String artist, String name) => http.runWithClient(
          () => inCatalog(artist, name),
          () => MockClient((request) async {
            final query = (request.url.queryParameters['query'] ?? '').toLowerCase();
            final found = [
              for (final recording in recordings)
                if (query.contains(((recording['artist-credit'] as List).first['name'] as String).toLowerCase())) recording,
            ];
            return http.Response(jsonEncode({'recordings': found}), 200,
                headers: {'content-type': 'application/json; charset=utf-8'});
          }),
        );

    test("the artist's recording counts, another artist's does not", () async {
      expect(await ask([recording('Monster', ['Starset'])], 'Starset', 'Monster (Official Video)'), isTrue);
      expect(await ask([recording('Monster', ['Skillet'])], 'Starset', 'Halo'), isFalse);
    });

    test('a live take counts only when MusicBrainz has it and the song itself', () async {
      final songs = [recording('Numb', ['Linkin Park']), recording('Numb', ['Linkin Park'], 'live, 2003-06-01')];
      expect(await ask(songs, 'Linkin Park', 'Numb (Live)'), isTrue);
      expect(await ask([recording('Crawling', ['Linkin Park'])], 'Linkin Park', 'Crawling (Live)'), isFalse);
    });

    test('two artists in a title count only when both are credited', () async {
      expect(await ask([recording('Numb', ['Linkin Park'])], 'Mashup Channel', 'Linkin Park & Eminem - NUMB'), isFalse);
      expect(
        await ask([recording('Monster', ['Starset', 'Breaking Benjamin'])], 'Some Channel',
            'Starset & Breaking Benjamin - Monster (Lyrics)'),
        isTrue,
      );
    });
  });
}
