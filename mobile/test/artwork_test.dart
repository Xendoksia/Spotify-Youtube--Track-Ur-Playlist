import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/artwork.dart';
import 'package:playlist_tracker/data/musicbrainz.dart';
import 'package:playlist_tracker/data/stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Deezer answering from a table of query → results, counting the requests
class FakeDeezer {
  final Map<String, List<Map<String, Object?>>> answers;
  final requests = <String>[];

  FakeDeezer(this.answers);

  Future<Object?> fetch(Uri url) async {
    final query = '${url.path} ${url.queryParameters['q']}';
    requests.add(query);
    return {'data': answers[query] ?? []};
  }
}

Map<String, Object?> track(String artist, String cover) => {
      'artist': {'name': artist},
      'album': {'cover_big': cover},
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('version notes are dropped from titles', () {
    expect(plainTitle('Song - Remastered 2026'), 'Song');
    expect(plainTitle('Album (Deluxe) [Live]'), 'Album');
    expect(plainTitle('(Intro)'), '(Intro)');
  });

  test('a cover comes only from the same artist, and the plain title is tried too', () async {
    final deezer = FakeDeezer({
      '/search artist:"Band" track:"Song - Remastered"': [track('Other Band', 'wrong.jpg')],
      '/search artist:"Band" track:"Song"': [track('band', 'right.jpg')],
    });
    final artwork = Artwork(fetch: deezer.fetch, deezer: true);
    expect(await artwork.cover('Band', 'Album', 'Song - Remastered'), 'right.jpg');
  });

  test("a played song's cover is the one its app gave, kept on the phone, before any catalog", () async {
    final folder = Directory.systemTemp.createTempSync('songlog_covers');
    addTearDown(() => folder.deleteSync(recursive: true));
    final covers = Directory('${folder.path}/device_covers')..createSync();
    File('${covers.path}/index.tsv').writeAsStringSync(
        'Linkin Park\tMeteora (Bonus Edition)\tNumb\tmeteora.jpg\n'
        'Hilal Bilen\t\tStay With Me\tsingle.jpg\n'
        'broken line\n');
    var asked = 0;
    final artwork = Artwork(
        fetch: (url) async {
          asked++;
          return null;
        },
        musicBrainz: MusicBrainz(fetch: (url) async {
          asked++;
          return null;
        }, gap: Duration.zero),
        supportFolder: () async => folder);
    final meteora = 'file://${covers.path}/meteora.jpg';
    // By the album with and without its edition note, as the album pages name it
    expect(await artwork.cover('Linkin Park', 'Meteora (Bonus Edition)', 'Faint'), meteora);
    expect(await artwork.albumCover('LINKIN PARK', 'Meteora'), meteora);
    // A song without an album by its title
    expect(await artwork.cover('Hilal Bilen', '', 'Stay With Me'), 'file://${covers.path}/single.jpg');
    expect(asked, 0);
    // One the recorder lists later is found without the app starting again
    File('${covers.path}/index.tsv').writeAsStringSync('Starset\tVessels\tMonster\tvessels.jpg\n', mode: FileMode.append);
    expect(await artwork.cover('Starset', 'Vessels', 'Monster'), 'file://${covers.path}/vessels.jpg');
  });

  test('an artist without a photo has none', () async {
    final deezer = FakeDeezer({
      '/search/artist Band': [
        {'name': 'Band', 'picture_big': 'https://e-cdns-images.dzcdn.net/images/artist//500x500.jpg'},
      ],
    });
    expect(await Artwork(fetch: deezer.fetch, deezer: true).artistPhoto('Band'), isNull);
  });

  test('a collaboration gets its main artist\'s photo and covers', () async {
    final deezer = FakeDeezer({
      '/search/artist Pera': [
        {'name': 'Pera', 'picture_big': 'pera.jpg'},
      ],
      '/search artist:"Pera" track:"Song"': [track('Pera', 'song.jpg')],
    });
    final artwork = Artwork(fetch: deezer.fetch, deezer: true);
    expect(await artwork.artistPhoto('Pera, Işıl Ayman'), 'pera.jpg');
    expect(await artwork.cover('Pera, Işıl Ayman', '', 'Song'), 'song.jpg');
  });

  test('what was found is not looked up again, nothing found is tried again after a week', () async {
    var now = DateTime(2026, 11, 8);
    final deezer = FakeDeezer({});
    final artwork = Artwork(fetch: deezer.fetch, clock: () => now, deezer: true);
    expect(await artwork.artistPhoto('Band'), isNull);
    final asked = deezer.requests.length;
    expect(await artwork.artistPhoto('Band'), isNull);
    expect(deezer.requests.length, asked);
    now = now.add(const Duration(days: 8));
    await artwork.artistPhoto('Band');
    expect(deezer.requests.length, greaterThan(asked));
  });

  test('tracks of one album share one lookup', () async {
    final deezer = FakeDeezer({
      '/search artist:"Band" track:"One"': [track('Band', 'album.jpg')],
    });
    final artwork = Artwork(fetch: deezer.fetch, deezer: true);
    expect(await artwork.cover('Band', 'Album', 'One'), 'album.jpg');
    expect(await artwork.cover('Band', 'Album', 'Two'), 'album.jpg');
    expect(deezer.requests, hasLength(1));
  });

  test("an album's track list comes from the same artist's album of that title", () async {
    final deezer = FakeDeezer({
      '/search/album artist:"Band" album:"Record (Deluxe)"': [
        {'id': 1, 'title': 'Other Record', 'artist': {'name': 'Band'}},
        {'id': 2, 'title': 'Record', 'artist': {'name': 'Band'}},
      ],
    });
    final artwork = Artwork(deezer: true, fetch: (url) async {
      if (url.path == '/album/2/tracks') {
        return {
          'data': [
            {'title': 'One', 'duration': 180},
            {'title': 'Two', 'duration': 200},
          ],
        };
      }
      return deezer.fetch(url);
    });
    expect(await artwork.tracklist('Band', 'Record (Deluxe)'), [('One', 180000), ('Two', 200000)]);
  });

  group('free catalogs', () {
    Map<String, Object?> group(String id, String title, String artist, [String type = 'Album', List<String> secondary = const []]) =>
        {'id': id, 'title': title, 'primary-type': type, 'secondary-types': secondary, 'artist-credit': [{'name': artist}]};

    /// MusicBrainz, the Cover Art Archive, Wikidata and Commons answering from what a test gives
    MusicBrainz catalogs(Map<String, Object?> Function(Uri url) answer) =>
        MusicBrainz(gap: Duration.zero, fetch: (url) async => answer(url));

    Map<String, Object?> front(String id) => {
          'images': [
            {'front': true, 'thumbnails': {'500': 'caa/$id.jpg'}},
          ],
        };

    test('a cover is the album release group of the same artist, a single only without one', () async {
      final musicBrainz = catalogs((url) => switch (url.host) {
            'coverartarchive.org' => front(url.pathSegments.last),
            _ when url.path.endsWith('/release-group') => {
                'release-groups': [group('other', 'Hybrid Theory', 'Band'), group('record', 'Record', 'Band')],
              },
            _ => {
                'recordings': [
                  {
                    'title': 'Song',
                    'artist-credit': [{'name': 'Band'}],
                    'releases': [
                      {'date': '2001', 'release-group': group('best', 'Best', 'Band', 'Album', ['Compilation'])},
                      {'date': '2003', 'release-group': group('single', 'Song', 'Band', 'Single')},
                      {'date': '2004', 'release-group': group('later', 'Later', 'Band')},
                    ],
                  },
                ],
              },
          });
      final artwork = Artwork(musicBrainz: musicBrainz, deezer: false);
      expect(await artwork.cover('Band', 'Record (Deluxe)', 'Song'), 'caa/record.jpg');
      expect(await artwork.cover('Band', '', 'Song'), 'caa/later.jpg');
    });

    test("an artist's photo comes from Commons with its credit, for the artist whose songs were heard", () async {
      final musicBrainz = catalogs((url) => switch (url.host) {
            'www.wikidata.org' => {
                'entities': {
                  'Q1': {
                    'claims': {
                      'P18': [
                        {'mainsnak': {'datavalue': {'value': 'Band.jpg'}}},
                      ],
                    },
                  },
                },
              },
            'commons.wikimedia.org' => {
                'query': {
                  'pages': {
                    '1': {
                      'imageinfo': [
                        {
                          'thumburl': 'commons/Band.jpg',
                          'descriptionurl': 'commons/File:Band.jpg',
                          'extmetadata': {
                            'Artist': {'value': '<a href="x">Someone</a>'},
                            'LicenseShortName': {'value': 'CC BY-SA 4.0'},
                          },
                        },
                      ],
                    },
                  },
                },
              },
            _ when url.path.endsWith('/artist/') => {
                'artists': [
                  {'id': 'other', 'name': 'Band'},
                  {'id': 'band', 'name': 'Band'},
                ],
              },
            _ when url.path.endsWith('/release-group') => {
                'release-groups': [
                  {'title': url.queryParameters['artist'] == 'band' ? 'Record' : 'Elsewhere'},
                ],
              },
            _ => {
                'relations': [
                  {'type': 'wikidata', 'url': {'resource': 'https://www.wikidata.org/wiki/Q1'}},
                ],
              },
          });
      final artwork = Artwork(musicBrainz: musicBrainz, deezer: false)..heard = (_) => {'Record'};
      expect(await artwork.artistPhoto('Band'), 'commons/Band.jpg');
      final credit = await artwork.photoCredit('Band');
      expect(credit?.author, 'Someone');
      expect(credit?.license, 'CC BY-SA 4.0');
      expect(credit?.source, 'commons/File:Band.jpg');
    });

    test("an album's track list comes from the edition played, else its earliest release", () async {
      Map<String, Object?> answer(Uri url) => switch (url.path) {
            _ when url.host == 'www.wikidata.org' => url.queryParameters['action'] == 'query'
                ? {
                    'query': {
                      'search': [
                        {'title': url.queryParameters['srsearch']!.contains('P175') ? 'Q2' : 'Q1'},
                      ],
                    },
                  }
                : {
                    'entities': {
                      'Q1': {'id': 'Q1', 'labels': {'en': {'value': 'Band'}}, 'claims': {'P434': [{'mainsnak': {'datavalue': {'value': 'mb'}}}]}},
                      'Q2': {'id': 'Q2', 'labels': {'en': {'value': 'Record'}}, 'claims': {'P436': [{'mainsnak': {'datavalue': {'value': 'group'}}}]}},
                    },
                  },
            '/ws/2/release' => {
                'releases': [
                  {'id': 'late', 'title': 'Record', 'date': '2010'},
                  {'id': 'deluxe', 'title': 'Record (Deluxe)', 'date': '2005'},
                  {'id': 'first', 'title': 'Record', 'date': '2003'},
                ],
              },
            _ => {
                'media': [
                  {
                    'tracks': [
                      {'title': '${url.pathSegments.last} one', 'length': 180000},
                    ],
                  },
                ],
              },
          };
      final artwork = Artwork(musicBrainz: catalogs(answer), deezer: false);
      expect(await artwork.tracklist('Band', 'Record (Deluxe)'), [('deluxe one', 180000)]);
      expect(await artwork.tracklist('Band', 'Record'), [('first one', 180000)]);
    });

    test('a cover and a photo found on Wikidata need no MusicBrainz request', () async {
      Map<String, Object?> entity(String id, String name, Map<String, Object?> claims) => {
            'id': id,
            'labels': {'en': {'value': name}},
            'claims': {
              for (final MapEntry(:key, :value) in claims.entries)
                key: [
                  {'mainsnak': {'datavalue': {'value': value}}},
                ],
            },
          };
      final asked = <String>[];
      final musicBrainz = catalogs((url) {
        asked.add(url.host);
        return switch (url.host) {
          'coverartarchive.org' => front(url.pathSegments.last),
          'commons.wikimedia.org' => {
              'query': {
                'pages': {
                  '1': {
                    'imageinfo': [
                      {'thumburl': 'commons/Band.jpg', 'descriptionurl': 'commons/File:Band.jpg', 'extmetadata': {}},
                    ],
                  },
                },
              },
            },
          _ when url.queryParameters['action'] == 'query' => {
              'query': {
                'search': [
                  {'title': url.queryParameters['srsearch']!.contains('P175') ? 'Q2' : 'Q1'},
                ],
              },
            },
          _ => {
              'entities': {
                'Q1': entity('Q1', 'BAND', {'P434': 'mb-band', 'P18': 'Band.jpg'}),
                'Q2': entity('Q2', 'Record', {'P436': 'record', 'P175': {'id': 'Q1'}}),
              },
            },
        };
      });
      final artwork = Artwork(musicBrainz: musicBrainz, deezer: false);
      expect(await artwork.cover('Band', 'Record (Deluxe)', 'Song'), 'caa/record.jpg');
      expect(await artwork.artistPhoto('Band'), 'commons/Band.jpg');
      expect(asked, isNot(contains('musicbrainz.org')));
    });
  });
}
