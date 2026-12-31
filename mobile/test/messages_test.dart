import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/messages.dart';

void main() {
  test('a code is read the way redeem_promo reads it', () {
    expect(promoCode('song 7kxq m4tp'), 'SONG-7KXQ-M4TP');
    expect(promoCode(' SONG-7KXQ-M4TP '), 'SONG-7KXQ-M4TP');
    expect(promoCode('7kxqm4tp'), 'SONG-7KXQ-M4TP');
    expect(promoCode('abc'), 'abc');
  });

  test('a message is told once and never once opened', () {
    final at = DateTime(2027);
    final items = [
      Message(1, 'a', 'b', at, false),
      Message(2, 'c', 'd', at, true),
      Message(3, 'e', 'f', at, false),
    ];
    expect(untold(items, {'3'}).map((m) => m.id), [1]);
    expect(untold(items, {'1', '3'}), isEmpty);
  });
}
