import unittest

from playlist_tracker.music import apps


class AppsTest(unittest.TestCase):
    def test_windows_sessions_are_told_apart(self):
        self.assertEqual(apps.app_of("Spotify.exe"), "spotify")
        self.assertEqual(apps.app_of("AppleInc.AppleMusicWin_nzyj5cx40ttqa!App"), "apple")
        self.assertEqual(apps.app_of("com.github.th-ch.youtube-music"), "ytmusic")
        self.assertEqual(apps.app_of("MSEdge"), "browser")
        self.assertIsNone(apps.app_of("VLC.VLC"))
        self.assertIsNone(apps.app_of(None))

    def test_browsers_are_off_until_chosen(self):
        self.assertEqual(apps.recorded({}), set(apps.APPS) - {"browser"})
        self.assertEqual(apps.recorded({apps.RECORD_KEY: ["spotify", "browser", "nothing"]}), {"spotify", "browser"})

    def test_video_names_are_made_plain_but_spotify_keeps_its_own(self):
        self.assertEqual(apps.clean("ytmusic", "Linkin Park - Topic", "Numb (Official Music Video) [HD]"),
                         ("Linkin Park", "Numb"))
        self.assertEqual(apps.clean("ytmusic", "Evanescence", "Bring Me To Life (Lyrics)"),
                         ("Evanescence", "Bring Me To Life"))
        self.assertEqual(apps.clean("spotify", "A - Topic", "Song (Official Video)"), ("A - Topic", "Song (Official Video)"))
        self.assertEqual(apps.clean("ytmusic", "Metallica", "One (Remastered)"), ("Metallica", "One (Remastered)"))


if __name__ == "__main__":
    unittest.main()
