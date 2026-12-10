import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/catalog.dart';

void main() {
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

  test('a fan upload names its song in the title, both ways round, but a cover does not', () {
    expect(titleSongs('「Homura (炎 ) - LiSA」KAN/ENG/ROMAJI LYRICS (Demon Slayer the movie: Mugen Train theme)'), [
      ('Homura (炎 )', 'LiSA'),
      ('LiSA', 'Homura (炎 )'),
    ]);
    expect(titleSongs('Linkin Park - Numb (Lyrics)'), [('Linkin Park', 'Numb (Lyrics)'), ('Numb (Lyrics)', 'Linkin Park')]);
    expect(titleSongs('Linkin Park - Numb (Cover)'), isEmpty);
    expect(titleSongs('VLOG'), isEmpty);
    expect(isThisSong('LiSA', 'Homura (炎 )', [
      {'artist': {'name': 'LiSA'}, 'title': 'homura'},
    ]), isTrue);
  });
}
