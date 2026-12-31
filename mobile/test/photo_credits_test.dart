import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:playlist_tracker/data/artwork.dart';
import 'package:playlist_tracker/data/photo_credits.dart';
import 'package:playlist_tracker/l10n/strings.dart';
import 'package:playlist_tracker/screens/photo_credits_screen.dart';
import 'package:playlist_tracker/theme/palette.dart';
import 'package:playlist_tracker/widgets/artwork_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show pump;

String _t(String key, [Map<String, Object> args = const {}]) => translate('en', key, args);

const PhotoCredit _ada = (author: 'Ada Lindqvist', license: 'CC BY-SA 4.0', source: 'https://commons.example/a');
const PhotoCredit _tomas = (author: 'Tomás Herrera', license: 'CC BY 2.0', source: 'https://commons.example/b');
const PhotoCredit _kenji = (author: 'Kenji Watanabe', license: 'CC BY-SA 4.0', source: 'https://commons.example/c');

void main() {
  setUpAll(() => initializeDateFormatting());

  test('the line groups the photographers by licence', () {
    expect(creditLine([_ada, _tomas, _kenji, _ada], _t),
        'Photos: Ada Lindqvist, Kenji Watanabe (CC BY-SA 4.0), Tomás Herrera (CC BY 2.0) · Wikimedia Commons');
    expect(creditLine([_ada], _t), 'Photo: Ada Lindqvist (CC BY-SA 4.0) · Wikimedia Commons');
    expect(creditLine([], _t), isNull);
  });

  testWidgets('a slide collects the artists whose photos it draws', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final artists = <String>{};
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.dark),
      home: PhotoCreditScope(
        artists: artists,
        child: Column(children: [
          ArtworkImage.artist(artist: 'Juniper Static'),
          ArtworkImage.cover(artist: 'Kestrel Avenue', album: 'Concrete Daydream', name: 'Night Bus'),
          ArtworkImage.artist(artist: 'Mira Okonkwo-Lind', round: false),
        ]),
      ),
    ));
    expect(artists, {'Juniper Static', 'Mira Okonkwo-Lind'});
  });

  testWidgets('the credits page shows the kept credits by licence, most first', (tester) async {
    await pump(tester, (store) => PhotoCreditsScreen(store: store));
    // pump() sets its own preferences: the kept credits are written after it and the page opened again
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ARTWORK', jsonEncode({
      'credit:juniper static': jsonEncode({..._map(_ada), 'artist': 'Juniper Static'}),
      'credit:kestrel avenue': jsonEncode({..._map(_kenji), 'artist': 'Kestrel Avenue'}),
      // Kept before the name was: shown by its key
      'credit:mira okonkwo-lind': jsonEncode(_map(_tomas)),
    }));
    await prefs.setInt('ARTWORK_VERSION', 3);
    final credits = await Artwork().keptCredits();
    expect(credits.map((c) => c.artist ?? c.key), ['Juniper Static', 'Kestrel Avenue', 'mira okonkwo-lind']);
    expect(find.text('Photo credits'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Map<String, String> _map(PhotoCredit credit) =>
    {'author': credit.author, 'license': credit.license, 'source': credit.source};
