import 'dart:convert';
import 'dart:io' show File, SocketException, gzip;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/discover.dart';
import 'package:playlist_tracker/data/errors.dart';
import 'package:playlist_tracker/data/listenbrainz.dart';
import 'package:playlist_tracker/data/models.dart' show textKey;
import 'package:playlist_tracker/data/musicbrainz.dart';

final now = DateTime.utc(2026, 11, 20, 12).millisecondsSinceEpoch;

PlayRow play(String artist, String name, {int hoursAgo = 26}) =>
    (artist: artist, name: name, at: now - hoursAgo * Duration.millisecondsPerHour);

List<Uint8List> files(List<Map<String, Object>> items, List<List<int>> neighbours) {
  final ids = Int32List.fromList([for (final row in neighbours) ...[...row, -1, -1, -1].take(3)]);
  return [
    Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode(items)))),
    Uint8List.fromList(gzip.encode(ids.buffer.asUint8List())),
  ];
}

/// Metallica is alike to Megadeth and Slayer, Göksel to Sertab Erener. One is alike to Megadeth's Symphony of
/// Destruction, Metallica's Fade to Black and the played Enter Sandman.
final models = [
  ...files([
    {'name': 'Metallica', 'key': 'metallica', 'listeners': 900},
    {'name': 'Megadeth', 'key': 'megadeth', 'listeners': 500},
    {'name': 'Slayer', 'key': 'slayer', 'listeners': 400},
    {'name': 'Göksel', 'key': 'goksel', 'listeners': 300},
    {'name': 'Sertab Erener', 'key': 'sertab erener', 'listeners': 200},
  ], [[1, 2], [0], [0], [4], [3]]),
  ...files([
    {'artist': 'Metallica', 'title': 'One', 'key': 'metallica|one', 'listeners': 90},
    {'artist': 'Megadeth', 'title': 'Symphony of Destruction', 'key': 'megadeth|symphony of destruction', 'listeners': 50},
    {'artist': 'Metallica', 'title': 'Fade to Black', 'key': 'metallica|fade to black', 'listeners': 70},
    {'artist': 'Metallica', 'title': 'Enter Sandman', 'key': 'metallica|enter sandman', 'listeners': 95},
    {'artist': 'Slayer', 'title': 'Raining Blood', 'key': 'slayer|raining blood', 'listeners': 40},
    {'artist': 'Metallica', 'title': 'Fade To Black!', 'key': 'metallica|fade to black!', 'listeners': 10},
  ], [[1, 2, 3], [0], [0], [0], [1], [0]]),
];

class NoDeezer extends Deezer {
  var asked = 0;
  NoDeezer() : super((url) async => {'data': []});

  @override
  Future<List<Map<String, dynamic>>> data(String path, [Map<String, String>? query]) async {
    asked++;
    return [];
  }
}

/// ListenBrainz's answers from a small catalog, and MusicBrainz's search of the picked recordings by id, counting the
/// requests: Kenan Doğulu is alike to Tarkan and Sertab Erener, and Tarkan's radio picks five songs in no order
class FakeListenBrainz {
  var asked = 0;
  final top = {'tarkan-id': ['Şımarık', 'Kuzu Kuzu', 'Şımarık - Remix', 'Dudu', 'Hepsi Senin Mi?']};

  Future<Object?> listenBrainz(Uri url) async {
    asked++;
    if (url.toString().startsWith(similarUrl)) {
      return url.queryParameters['artist_mbids'] == 'kenan-id'
          ? [
              {'artist_mbid': 'tarkan-id', 'name': 'Tarkan'},
              {'artist_mbid': 'sertab-id', 'name': 'Sertab Erener'},
            ]
          : [];
    }
    final id = url.pathSegments.last;
    final titles = top[id] ?? const [];
    return {
      id: [for (var n = titles.length - 1; n >= 0; n--) {'recording_mbid': '$id#$n', 'total_listen_count': 100 - n}],
    };
  }

  Future<Object?> musicBrainz(Uri url) async {
    asked++;
    if (url.host.contains('wikidata')) return {'query': {'search': []}};
    if (url.path.endsWith('/artist/')) return {'artists': []};
    final ids = (url.queryParameters['query'] ?? '').split(' OR ').map((part) => part.substring(4)).toList()..sort();
    return {
      'recordings': [
        for (final id in ids)
          {
            'id': id,
            'title': top[id.split('#').first]![int.parse(id.split('#').last)],
            'artist-credit': [
              {'name': 'Tarkan', 'artist': {'id': id.split('#').first}},
            ],
          },
      ],
    };
  }

  ListenBrainz get client =>
      ListenBrainz(fetch: listenBrainz, musicBrainz: MusicBrainz(fetch: musicBrainz, gap: Duration.zero), gap: Duration.zero);
}

void main() {
  group('without Deezer', () {
    test('an artist the model does not know is looked up on ListenBrainz, its fame from the model alone', () async {
      final free = FakeListenBrainz();
      final deezer = NoDeezer();
      final found = await workOut(models, [play('Kenan Doğulu', 'Tutamıyorum Zamanı'), play('Tarkan', 'Dudu')], now,
          deezer: deezer, listenBrainz: free.client, ids: {textKey('Kenan Doğulu'): 'kenan-id'});
      final artists = (found['artists'] as List).cast<Map>();
      // Tarkan is played, so left out; Sertab Erener's listeners come from the model
      expect(artists.map((a) => a['name']), ['Sertab Erener']);
      expect(artists.first['listeners'], 200);
      expect(artists.first.containsKey('deezer_fans'), false);
      expect((deezer.asked, found['complete']), (0, true));
    });

    test("an artist's songs come from ListenBrainz's radio, the most listened first, without the played ones", () async {
      final free = FakeListenBrainz();
      final found = await workOut(models, [play('Kenan Doğulu', 'Tutamıyorum Zamanı'), play('Name', 'Dudu')], now,
          deezer: NoDeezer(), listenBrainz: free.client, ids: {textKey('Kenan Doğulu'): 'kenan-id'});
      final tarkan = (found['artists'] as List).cast<Map>().firstWhere((a) => a['name'] == 'Tarkan');
      // A remix of a song already listed is the same song
      expect((tarkan['tracks'] as List).map((t) => (t as Map)['title']), ['Şımarık', 'Kuzu Kuzu', 'Dudu']);
      expect(tarkan['listeners'], 0);
    });

    test('an artist found nowhere suggests nothing and asks Deezer nothing', () async {
      final free = FakeListenBrainz();
      final deezer = NoDeezer();
      final found = await workOut(models, [play('Nobody', 'Song')], now, deezer: deezer, listenBrainz: free.client);
      expect(((found['artists'] as List).length, found['complete'], deezer.asked), (0, true, 0));
    });
  });

  test('unplayed artists with their unplayed songs, and Deezer is asked only for their fans, once', () async {
    final deezer = NoDeezer();
    final found = await workOut(models, [play('Metallica', 'One - Remastered')], now, deezer: deezer, useDeezer: true);
    final artists = (found['artists'] as List).cast<Map>();
    expect(artists.map((a) => a['name']), ['Megadeth', 'Slayer']);
    expect((artists[1]['tracks'] as List).first['title'], 'Raining Blood');
    expect(deezer.asked, 2);
    expect(found['complete'], true);
    final again = NoDeezer();
    await workOut(models, [play('Metallica', 'One - Remastered')], now,
        deezer: again, useDeezer: true, fans: (found['fans'] as Map).cast<String, Object?>());
    expect(again.asked, 0);
  });

  test('each suggestion keeps what each seed added, named for the largest and the rest together', () {
    final ranked = score([
      {'key': 'a', 'name': 'A', 'weight': 2.0},
      {'key': 'b', 'name': 'B', 'weight': 1.0},
    ], {
      'a': [{'name': 'X'}, {'name': 'Y'}],
      'b': [{'name': 'X'}],
    }, {}, decay: 0.5, size: 2);
    expect(ranked.first['name'], 'X');
    final why = whyOf(ranked.first);
    expect(why.map((w) => w.name), ['A', 'B']);
    expect(why.fold(0.0, (sum, w) => sum + w.share), closeTo(1, 1e-9));
    final many = whyOf({'shares': [for (var i = 0; i < 6; i++) ['S$i', 1.0]]});
    expect((many.length, many.last.rest), (5, 2));
    expect(many.last.share, closeTo(2 / 6, 1e-9));
  });

  test('hidden artists and songs are left out and each fame setting shows its own third', () {
    final artists = <Item>[
      {'name': 'Duman', 'score': 3.0, 'listeners': 300, 'deezer_fans': 900000},
      {'name': 'Small Band', 'score': 2.8, 'listeners': 50, 'deezer_fans': 400},
      {'name': 'Metallica', 'score': 2.0, 'listeners': 90000, 'deezer_fans': 12000000},
    ];
    List<Object?> names(List<Item> found) => found.map((a) => a['name']).toList();
    // Too few for three thirds, so all of them in the model's order
    expect(names(pickArtists(artists, 3)), ['Duman', 'Small Band', 'Metallica']);
    expect(names(pickArtists(artists, 2, hidden: {'duman'})), ['Small Band', 'Metallica']);
    expect(names(pickArtists(artists, 1, setting: 'known')), ['Metallica']);
    expect(names(pickArtists(artists, 1)), ['Duman']);
    expect(names(pickArtists(artists, 1, setting: 'lesser')), ['Small Band']);
    // Ninety worked out: each setting shows thirty of its own, none of them shown by another (as on the desktop)
    final many = <Item>[
      for (var i = 0; i < 90; i++) {'name': 'A$i', 'score': 100.0 - i, 'listeners': 0, 'deezer_fans': (i * 37) % 90 * 1000},
    ];
    final bands = {for (final setting in fameBands.keys) ...names(pickArtists(many, 30, setting: setting))};
    expect(bands.length, 90);
    // The ones suggested on the days before come last, today's own stay
    expect(names(pickArtists(artists, 3, recent: {'duman'})), ['Small Band', 'Metallica', 'Duman']);
    expect([for (final s in pickSongs([{'key': 'a'}, {'key': 'b'}], 2, recent: {'a'})) s['key']], ['b', 'a']);
    final now = DateTime(2026, 11, 20, 12);
    final history = {'2026-11-17': ['Old'], '2026-11-18': ['Two days'], '2026-11-19': ['Yesterday'], '2026-11-20': ['Today']};
    expect(recentIn(history, now, artistMatch), {'two days', 'yesterday'});
    // Worked out weekly, the two weeks before
    expect(rotateFor(7), 14);
    expect(recentIn(history, now, artistMatch, rotate: 14), {'old', 'two days', 'yesterday'});
    // Few ListenBrainz listeners do not make an artist with many Deezer fans unknown
    expect(fame(300, 900000), greaterThan(fame(50, 400) + 2));
  });

  test('a hidden song gives its place to the next', () async {
    final saved = await workOut(models, [play('Metallica', 'One')], now, deezer: NoDeezer());
    final shown = Suggestions.of(saved, [play('Metallica', 'One')],
        hidden: [(kind: 'song', key: 'metallica|fade to black', name: 'Fade to Black', at: '')]);
    expect(shown.knownSongs.map((s) => s['name']), ['Enter Sandman']);
  });

  test('songs leave out played ones, spelt any way, and split new and known artists', () async {
    final found = await workOut(models, [play('Metallica', 'One'), play('Metallica', 'Enter Sandman')], now,
        deezer: NoDeezer());
    // Megadeth is suggested as an artist already, so its song is not repeated among the new artists' songs
    expect((found['new'] as List), isEmpty);
    expect((found['known'] as List).map((s) => s['name']), ['Fade to Black']);
  });

  test('the second song table is fused in', () async {
    // RP3beta finds Fade to Black first and Raining Blood alike to One
    final withRp3 = [...models, files(const [], [[2, 4], [0], [0], [0], [1], [0]])[1]];
    final found = await workOut(withRp3, [play('Metallica', 'One'), play('Metallica', 'Enter Sandman')], now,
        deezer: NoDeezer());
    expect((found['known'] as List).map((s) => s['name']), ['Fade to Black']);
  });

  test('fusing puts a song high in both lists first, breaks ties by listeners and keeps the rest after', () {
    Item song(String key, int fans, String seed) => {'key': key, 'fans': fans, 'because': [seed]};
    final top = [for (var i = 0; i < rrfTop; i++) song('t$i', 1, 'S')];
    expect(fuse([[song('x', 1, 'S'), song('y', 9, 'S')], [song('y', 9, 'T'), song('x', 1, 'S'), song('z', 5, 'T')]])
        .map((s) => '${s['key']} ${s['because']}'), ['y [S, T]', 'x [S]', 'z [T]']);
    expect(fuse([[...top, song('low', 1, 'S')], [...top, song('low', 1, 'S')]]).last['key'], 'low');
  });

  test('what is played after the suggestions were worked out is left out', () async {
    final saved = await workOut(models, [play('Metallica', 'One')], now, deezer: NoDeezer());
    final shown = Suggestions.of(saved, [play('Metallica', 'One'), play('Slayer', 'South of Heaven'),
        play('Metallica', "Fade to Black")]);
    expect(shown.artists.map((a) => a['name']), ['Megadeth']);
    expect(shown.knownSongs.map((s) => s['name']), ['Enter Sandman']);
  });

  test('the report: favorites, played and untried from the day an artist was suggested', () {
    final suggested = DateTime.fromMillisecondsSinceEpoch(now);
    final history = remember({'2026-09-01': ['Too old']}, ['Megadeth', 'Slayer'], suggested);
    expect(history.keys, [dayKey(suggested)]);
    final day = DateTime.parse(dayKey(suggested)).millisecondsSinceEpoch;
    final report = Report.of(history, [
      (artist: 'Slayer', name: 'Raining Blood', at: day - Duration.millisecondsPerHour), // before: not counted
      (artist: 'Megadeth', name: 'Symphony of Destruction', at: day + Duration.millisecondsPerDay),
    ], suggested.add(const Duration(days: 2)));
    expect(report.rows.map((r) => (r.name, r.state, r.plays)),
        [('Megadeth', ReportState.favorite, 1), ('Slayer', ReportState.untried, 0)]);
    expect((report.listened, report.favorites, report.days.length), (1, 1, 1));
  });

  test('the report counts every suggestion and shows the newest untried first', () {
    final today = DateTime.fromMillisecondsSinceEpoch(now);
    var history = remember({}, ['A', 'B', 'C', 'D', 'E', 'F'], today.subtract(const Duration(days: 3)));
    history = remember(history, ['G', 'H'], today.subtract(const Duration(days: 1)));
    final played = DateTime.parse(dayKey(today.subtract(const Duration(days: 2)))).millisecondsSinceEpoch;
    final report = Report.of(history, [(artist: 'F', name: 'Song', at: played)], today);
    expect((report.suggested, report.listened), (8, 1));
    expect(report.rows.map((r) => r.name), ['F', 'G', 'H', 'A', 'B']);
  });

  test('the mix is the same as on the desktop', () {
    // As test_recommend.py's, so both apps pick the same alike songs for a song
    expect((mix('metallica|one|Slayer'), mix('ş#Kurşuni Renkler')), (1746117843, 2005960483));
  });

  test('alike songs skip the song itself and one spelt twice, and an unknown one has none', () {
    final songs = Model.parse(models[2], models[3], songs: true);
    expect(alikeIn(songs, songKey('Metallica', 'One - Remastered'), 12, songs: true).map((s) => s.title),
        ['Symphony of Destruction', 'Fade to Black', 'Enter Sandman']);
    final artists = Model.parse(models[0], models[1], songs: false);
    // Two of Metallica's own, then the alike artists' most listened unplayed songs
    expect(
        alikeSongs(songs, artists, songsByArtist(songs), 'Metallica', 'One', {songKey('Slayer', 'Nothing')}, 12)
            .map((s) => s.title),
        ['Symphony of Destruction', 'Fade to Black', 'Enter Sandman', 'Raining Blood']);
    expect(alikeIn(artists, artistMatch('Göksel'), 12, songs: false).map((a) => a.artist), ['Sertab Erener']);
    expect(alikeIn(artists, artistMatch('Nobody'), 12, songs: false), isEmpty);
  });

  test('a key without punctuation', () {
    expect(loose("what i’ve done"), loose("what i've done"));
    expect(songKey('Linkin Park, Jay-Z', "What I've Done - Remastered"), 'linkin park|what i ve done');
  });

  test("the app's models are the same as the repository's", () {
    for (final path in modelAssets) {
      final repository = File(path.replaceFirst('assets/', '../'));
      expect(File(path).readAsBytesSync(), repository.readAsBytesSync(),
          reason: 'copy ${repository.path} to mobile/$path after the models are refreshed');
    }
  });

  testWidgets('the models are bundled with the app', (tester) async {
    for (final path in modelAssets) {
      expect((await rootBundle.load(path)).lengthInBytes, greaterThan(1000000), reason: path);
    }
  });

  test('a hidden suggestion comes back after its days and an old one counts from today', () {
    final now = DateTime(2026, 12, 12, 10);
    final live = hiddenFrom([
      {'kind': 'artist', 'key': 'duman', 'name': 'Duman', 'at': '2026-11-12'},
      {'kind': 'artist', 'key': 'mor', 'name': 'Mor', 'at': '2026-11-13'},
      {'kind': 'song', 'key': 'a|b', 'name': 'A · B'},
    ], now);
    expect(live.map((h) => h.key), ['mor', 'a|b']);
    expect(live.last.at, '2026-12-12');
    expect(hiddenJson(live).last['at'], '2026-12-12');
  });

  test('no connection reads as such instead of the raw exception', () {
    String t(String key) => key;
    expect(errorReason(Exception('ClientException with SocketException: Failed host lookup: x.supabase.co'), t),
        'error.offline');
    expect(errorReason(const SocketException('Network is unreachable'), t), 'error.offline');
    expect(errorReason(Exception('Username taken'), t), 'Username taken');
  });
}
