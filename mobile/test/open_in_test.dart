import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/open_in.dart';

/// The same links as the desktop app's music/services.py (tests/test_services.py)
void main() {
  test('each service opens its own search', () {
    expect(serviceLink('spotify', 'Pop Evil Trenches').toString(), 'https://open.spotify.com/search/Pop%20Evil%20Trenches');
    expect(serviceLink('ytmusic', 'Güneş').toString(), 'https://music.youtube.com/search?q=G%C3%BCne%C5%9F');
    expect(serviceLink('youtube', 'Linkin Park Numb').toString(),
        'https://www.youtube.com/results?search_query=Linkin%20Park%20Numb');
    expect(serviceLink('apple', 'Skillet').toString(), 'https://music.apple.com/search?term=Skillet');
  });
}
