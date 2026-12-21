import json
import unittest
from pathlib import Path
from unittest import mock

from playlist_tracker.api import settings
from playlist_tracker.music import apps

# Video titles and what the rules make of them, shared with the phone's Dart and Kotlin tests
TITLES = json.loads((Path(__file__).parent / "video_titles.json").read_text(encoding="utf-8"))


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

    def test_browser_site_is_told_from_its_window_titles(self):
        opera = " - Opera"
        self.assertEqual(apps.site_of("Points of Authority", ["Points of Authority | YouTube Music" + opera]), "ytmusic")
        self.assertEqual(apps.site_of("Fly on the Wall", ["‎Apple Music - Web Player" + opera]), "apple")
        self.assertEqual(apps.site_of("Fly on the Wall", ["‎Top Music Charts - Apple Music" + opera]), "apple")
        self.assertEqual(apps.site_of("Fly on the Wall", ["‎Music Genres and Categories on Apple Music" + opera]),
                         "apple")
        title = "Thousand Foot Krutch: Fly On The Wall (Official Audio)"
        self.assertEqual(apps.site_of(title, [title + " - YouTube" + opera]), "ytmusic")
        # A search for the site, or plain YouTube open on another video while the song plays in a tab behind it
        self.assertIsNone(apps.site_of("Numb", ["apple music - Google'da Ara" + opera]))
        self.assertIsNone(apps.site_of("Numb", ["ÖĞRENCİ İŞİ: HARBİYE - YouTube" + opera]))
        self.assertIsNone(apps.site_of("Numb", []))
        # The window naming the song wins over another one open on a music site
        self.assertEqual(apps.site_of("Numb", ["Numb - YouTube" + opera, "Apple Music - Web Player" + opera]), "ytmusic")
        # Spotify's web player names its tab "Song • Artist" while it plays, nothing of Spotify in it
        self.assertEqual(apps.site_of("Numb", ["Numb • Linkin Park" + opera]), "spotify")
        self.assertEqual(apps.site_of("Numb", ["Numb • Linkin Park - Google Chrome"]), "spotify")
        # Its page while nothing plays, or a dot on a page not naming the song, tells nothing alone
        self.assertIsNone(apps.site_of("Numb", ["Spotify – Web Player" + opera]))
        self.assertIsNone(apps.site_of("Numb", ["News • Today" + opera]))

    def test_browser_is_asked_once_and_answer_kept(self):
        config = {apps.RECORD_KEY: ["spotify", "apple"]}
        with mock.patch.object(settings, "load_config", lambda: dict(config)),                 mock.patch.object(settings, "save_config", config.update):
            self.assertTrue(settings.browser_question()["ask"])
            settings.answer_browser({"on": True}, lambda *a: None)
            self.assertEqual(config[apps.RECORD_KEY], ["spotify", "apple", "browser"])
            self.assertFalse(settings.browser_question()["ask"])
            settings.answer_browser({"on": False}, lambda *a: None)
            self.assertEqual(config[apps.RECORD_KEY], ["spotify", "apple"])
            self.assertFalse(settings.browser_question()["ask"])

    def test_video_names_are_made_plain_but_spotify_keeps_its_own(self):
        # The cases the phone's MusicAppsTest.kt checks too
        for artist, title, plain_artist, plain_title in TITLES["clean"]:
            with self.subTest(title=title):
                self.assertEqual(apps.clean("ytmusic", artist, title), (plain_artist, plain_title))
        self.assertEqual(apps.clean("spotify", "A - Topic", "Song (Official Video)"), ("A - Topic", "Song (Official Video)"))

    def test_a_take_named_in_a_note_that_goes_stays(self):
        self.assertEqual(apps.clean("ytmusic", "Linkin Park", "Numb (Official Remix Video)"), ("Linkin Park", "Numb (Remix)"))
        self.assertEqual(apps.clean("ytmusic", "Linkin Park", "Numb | Slowed + Reverb"),
                         ("Linkin Park", "Numb (Slowed Reverb)"))
        self.assertEqual(apps.clean("ytmusic", "Linkin Park", "Numb #shorts"), ("Linkin Park", "Numb (Shorts)"))

    def test_mashups_and_medleys_are_skipped(self):
        for title, skipped in TITLES["skipped"]:
            with self.subTest(title=title):
                self.assertIs(apps.skipped("ytmusic", title), skipped)
        self.assertFalse(apps.skipped("spotify", "Linkin Park vs. Eminem"))

    def test_takes_are_the_same_however_spelled(self):
        for text, words in TITLES["versions"]:
            with self.subTest(text=text):
                self.assertEqual(sorted(apps.versions(text)), words)


if __name__ == "__main__":
    unittest.main()
