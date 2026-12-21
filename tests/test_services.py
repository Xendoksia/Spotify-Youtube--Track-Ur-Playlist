import unittest
from unittest import mock

from playlist_tracker.api import recommend, settings
from playlist_tracker.music import services


class ServicesTest(unittest.TestCase):
    """Where a song opens, the same links as the phone app's open_in.dart (mobile/test/open_in_test.dart)"""

    def test_links(self):
        self.assertEqual(services.link("spotify", "Pop Evil", "Trenches"), "https://open.spotify.com/search/Pop%20Evil%20Trenches")
        self.assertEqual(services.link("ytmusic", "Güneş"), "https://music.youtube.com/search?q=G%C3%BCne%C5%9F")
        self.assertEqual(services.link("youtube", "Linkin Park", "Numb"),
                         "https://www.youtube.com/results?search_query=Linkin%20Park%20Numb")
        self.assertEqual(services.link("apple", "Skillet"), "https://music.apple.com/search?term=Skillet")

    def test_spotify_until_chosen(self):
        self.assertEqual(services.current({}), "spotify")
        self.assertEqual(services.current({"OPEN_IN": "apple"}), "apple")
        self.assertEqual(services.current({"OPEN_IN": "tidal"}), "spotify")

    def test_asked_once(self):
        saved = {}
        with mock.patch.object(settings, "load_config", lambda: dict(saved)), \
                mock.patch.object(settings, "save_config", lambda config: saved.update(config)):
            question = settings.open_in_question()
            self.assertTrue(question["ask"])
            # The browser not recorded yet, so a browser service asks to turn it on
            self.assertFalse(question["browser"])
            self.assertEqual(settings.answer_open_in({"open_in": "youtube"}, lambda *a: None)["open_in"], "youtube")
            self.assertFalse(settings.open_in_question()["ask"])

    def test_other_service_opens_its_search(self):
        with mock.patch.object(recommend, "load_config", lambda: {"OPEN_IN": "ytmusic"}), \
                mock.patch.object(recommend.webbrowser, "open") as opened:
            self.assertEqual(recommend.open_song("Linkin Park", "Numb"), {"opened": "browser"})
        opened.assert_called_once_with("https://music.youtube.com/search?q=Linkin%20Park%20Numb")


if __name__ == "__main__":
    unittest.main()
