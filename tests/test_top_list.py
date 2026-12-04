import unittest
from unittest import mock

from playlist_tracker.api import overview
from playlist_tracker.core import i18n, plan


def tracks(count: int) -> list[dict]:
    return [{"key": f"artist|song {i}", "name": f"Song {i}", "artist": "Artist", "album": "Album",
             "plays": 100 - i, "minutes": 100 - i} for i in range(count)]


class TopListTest(unittest.TestCase):
    def setUp(self):
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)
        for name, value in (("top_tracks", lambda start, end, limit: tracks(60)[:limit]), ("first_play", lambda: None)):
            patcher = mock.patch.object(overview.listening, name, side_effect=value)
            patcher.start()
            self.addCleanup(patcher.stop)
        patcher = mock.patch.object(overview, "picture_colors", return_value=None)
        patcher.start()
        self.addCleanup(patcher.stop)

    def top_list(self, plan_name: str, count: int = 120) -> dict:
        overview.listening.top_tracks.side_effect = lambda start, end, limit: tracks(count)[:limit]
        with mock.patch.object(plan, "current", return_value=plan_name):
            return overview.top_list("tracks", "year", 0)

    def test_the_list_holds_up_to_a_hundred_ranked_rows(self):
        found = self.top_list(plan.PREMIUM)
        self.assertEqual(len(found["rows"]), overview.LIST_COUNT)
        self.assertEqual([row["rank"] for row in found["rows"][:3]], [1, 2, 3])
        self.assertEqual(found["rows"][0]["time_text"], "1 h 40 min")
        self.assertIsNone(found["open"])
        self.assertIsNone(found["lock"])

    def test_without_premium_the_first_ten_show_and_a_lock_names_the_rest(self):
        found = self.top_list(plan.FREE)
        self.assertEqual(found["open"], 10)
        self.assertEqual(len(found["rows"]), 100)
        self.assertEqual(found["lock"]["title"], "90 more songs open with Premium")
        self.assertEqual(found["lock"]["text"], "The whole list, down to number 100")

    def test_a_short_list_has_nothing_to_lock(self):
        found = self.top_list(plan.FREE, count=8)
        self.assertEqual((len(found["rows"]), found["open"], found["lock"]), (8, None, None))

    def test_an_unknown_kind_is_refused(self):
        with self.assertRaises(ValueError):
            overview.top_list("genres", "year", 0)


if __name__ == "__main__":
    unittest.main()
