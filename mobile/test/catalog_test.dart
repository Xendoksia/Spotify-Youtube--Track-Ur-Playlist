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
}
