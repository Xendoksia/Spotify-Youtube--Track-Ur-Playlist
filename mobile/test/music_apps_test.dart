import 'package:flutter_test/flutter_test.dart';
import 'package:playlist_tracker/data/music_apps.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('apps are named unless Spotify, the usual one', () {
    expect(appName('ytmusic'), 'YouTube Music');
    expect(appName('spotify'), isNull);
    expect(appName(null), isNull);
    expect(appName('nothing'), isNull);
    // Played in the computer's browser
    expect(appName('youtube'), 'YouTube');
    expect(appName('browser'), 'Web browser');
  });

  test('every app is recorded until one is turned off, and the list keeps their order', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await recordedApps(), musicApps.keys.toSet());
    await setRecorded('ytmusic', false);
    expect((await recordedApps()).contains('ytmusic'), isFalse);
    await setRecorded('ytmusic', true);
    final saved = (await SharedPreferences.getInstance()).getString(recordAppsSetting)!;
    expect(saved.indexOf('spotify') < saved.indexOf('ytmusic'), isTrue);
  });
}
