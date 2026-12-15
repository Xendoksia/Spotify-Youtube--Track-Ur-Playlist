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
    expect(titleSongs('「Homura (炎 ) - LiSA」KAN/ENG/ROMAJI LYRICS (Demon Slayer the movie: Mugen Train theme)'), [
      ('Homura', 'LiSA'),
      ('LiSA', 'Homura'),
    ]);
    expect(titleSongs('Linkin Park - Numb (Lyrics)'), [('Linkin Park', 'Numb'), ('Numb', 'Linkin Park')]);
    expect(titleSongs('Lisa - "HOMURA (炎)" Lyrics _ [ Kan/Rom/Eng ]'), [('Lisa', 'HOMURA'), ('HOMURA', 'Lisa')]);
    expect(titleSongs('Evanescence - Bring Me To Life Lyrics'), [
      ('Evanescence', 'Bring Me To Life'),
      ('Bring Me To Life', 'Evanescence'),
    ]);
    expect(titleSongs('Linkin Park - Numb (Cover)'), isEmpty);
    expect(titleSongs('VLOG'), isEmpty);
    expect(isThisSong('LiSA', 'Homura (炎 )', [
      {'artist': {'name': 'LiSA'}, 'title': 'homura'},
    ]), isTrue);
  });
}
