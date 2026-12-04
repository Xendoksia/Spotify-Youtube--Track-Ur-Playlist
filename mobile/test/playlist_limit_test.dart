import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/models.dart';
import 'package:playlist_tracker/data/repository.dart';
import 'package:playlist_tracker/state/data_store.dart';

TrackedPlaylist list(String id, String began, {bool tracked = true}) =>
    TrackedPlaylist(service: 'spotify', playlistId: id, name: id, tracked: tracked, changedAt: began);

void main() {
  test('without Premium the first three tracked, by when tracking began, are checked', () {
    final store = DataStore(Repository())
      ..playlists = [
        list('late', '2026-12-04T10:00:00Z'),
        list('first', '2026-11-01T10:00:00Z'),
        list('off', '2026-10-01T10:00:00Z', tracked: false),
        list('second', '2026-11-02T10:00:00Z'),
        list('third', '2026-11-03T10:00:00Z'),
      ];
    expect(store.openPlaylists(3)!.map((p) => p.playlistId).toSet(), {'first', 'second', 'third'});
    expect(store.canTrackMore(3), isFalse);
    expect(store.openPlaylists(null), isNull);
    expect(store.canTrackMore(null), isTrue);
  });
}
