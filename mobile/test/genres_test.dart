import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/genres.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('titles are compared without version notes, several artists by the first', () {
    expect(titleKey('Snuff - Remastered (2026)'), 'snuff');
    expect(titleKey('All Hope Is Gone [Deluxe]'), 'all hope is gone');
    expect(nameVariants('Linkin Park feat. JAY-Z'), ['Linkin Park feat. JAY-Z', 'Linkin Park']);
  });

  test("an artist Wikidata does not know is found on MusicBrainz, whose own genres are not taken", () async {
    SharedPreferences.setMockInitialValues({});
    final asked = <String>[];
    final genres = Genres(fetch: (url) async {
      asked.add(url.path);
      if (url.path == '/ws/2/artist/') {
        return {
          'artists': [
            {'id': 'other', 'name': 'Slipknot'},
            {'id': 'real', 'name': 'slipknot'},
          ],
        };
      }
      if (url.path == '/ws/2/release-group') {
        return {
          'release-groups': url.queryParameters['artist'] == 'real'
              ? [{'title': 'All Hope Is Gone'}]
              : [{'title': 'Something Else'}],
        };
      }
      return {
        'genres': [
          {'name': 'nu metal', 'count': 5},
          {'name': 'metal', 'count': 9},
          {'name': 'unvoted', 'count': 0},
        ],
      };
    });
    await genres.load();
    genres.request('Slipknot', 'slipknot', {'Snuff', 'All Hope Is Gone (Deluxe)'});
    expect(genres.waiting('slipknot'), isTrue);
    while (genres.waiting('slipknot')) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    // MusicBrainz's genres are its users' tags, non-commercial only: none rather than theirs, and not asked for
    expect(genres.genres('slipknot'), isEmpty);
    expect(genres.idOf('slipknot'), 'real');
    expect(asked, isNot(contains('/ws/2/artist/real')));
  });

  /// Wikidata answering for one artist (Q1, MusicBrainz id mb) with hip-hop, alternative rock and nu metal, whose two
  /// works name alternative rock twice and nu metal once
  Future<Object?> wikidata(Uri url, List<String> asked) async {
    asked.add(url.host);
    Map claim(String genre) => {'rank': 'normal', 'mainsnak': {'datavalue': {'value': {'id': genre}}}};
    final params = url.queryParameters;
    if (params['action'] == 'query') {
      final works = params['srsearch']!.contains('P175');
      return {
        'query': {
          'search': works
              ? [
                  {'title': 'W1'},
                  {'title': 'W2'},
                ]
              : [
                  {'title': 'Q1'},
                ],
        },
      };
    }
    if (params['props'] == 'labels') {
      const names = {'hiphop': 'hip-hop', 'altrock': 'alternative rock music', 'numetal': 'nu metal'};
      return {
        'entities': {
          for (final id in params['ids']!.split('|')) id: {'labels': {'en': {'value': names[id]}}},
        },
      };
    }
    return {
      'entities': {
        'Q1': {
          'id': 'Q1',
          'labels': {'en': {'value': 'Band'}},
          'claims': {
            'P434': [
              {'mainsnak': {'datavalue': {'value': 'mb'}}},
            ],
            'P136': [claim('hiphop'), claim('altrock'), claim('numetal')],
          },
        },
        'W1': {
          'claims': {'P136': [claim('altrock'), claim('numetal')]},
        },
        'W2': {
          'claims': {'P136': [claim('altrock')]},
        },
      },
    };
  }

  test("Wikidata's genres come first, ranked by the artist's works, with no MusicBrainz request", () async {
    SharedPreferences.setMockInitialValues({});
    final asked = <String>[];
    final genres = Genres(fetch: (url) => wikidata(url, asked));
    await genres.load();
    genres.request('Band', 'band', {'Record'});
    while (genres.waiting('band')) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(genres.genres('band'), ['alternative rock', 'nu metal', 'hip-hop']);
    expect(genres.idOf('band'), 'mb');
    expect(asked, isNot(contains('musicbrainz.org')));
  });

  test('genres kept from MusicBrainz are dropped and read again from Wikidata through the id they hold', () async {
    SharedPreferences.setMockInitialValues({
      'ARTIST_GENRES': '{"band": {"genres": ["metal"], "id": "mb", "source": "musicbrainz"}}',
    });
    final asked = <String>[];
    final genres = Genres(fetch: (url) => wikidata(url, asked));
    await genres.load();
    while (genres.waiting('band')) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(genres.mainGenre('band'), 'alternative rock');
    expect(asked, isNot(contains('musicbrainz.org')));
  });

  test('genres kept from before Wikidata are read again through the id they hold', () async {
    SharedPreferences.setMockInitialValues({
      'ARTIST_GENRES': '{"band": {"genres": ["metal"], "id": "mb"}}',
    });
    final asked = <String>[];
    final genres = Genres(fetch: (url) => wikidata(url, asked));
    await genres.load();
    while (genres.waiting('band')) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(genres.mainGenre('band'), 'alternative rock');
    expect(asked, isNot(contains('musicbrainz.org')));
  });
}
