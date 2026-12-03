import os
import unittest
from datetime import datetime
from unittest import mock

from playlist_tracker.music import wrapped


def rows(*plays, artists=None):
    return [{"plays": p, "artist": (artists or ["A", "B", "C", "D", "E"])[i], "name": f"S{i}"} for i, p in enumerate(plays)]


class WrappedStoryTest(unittest.TestCase):
    def test_the_theme_turns_month_by_month(self):
        with mock.patch.dict(os.environ, {"PLAYLIST_TRACKER_WRAPPED_THEME": ""}):
            months = [wrapped.theme(datetime(2026, m, 1), datetime(2026, m + 1, 1)) for m in (8, 10, 11)]
            self.assertEqual(months, ["sky", "stage", "analog"])
            self.assertEqual(wrapped.theme(datetime(2026, 12, 1), datetime(2027, 1, 1)), "sky")
            # The year's summary always has the New Year's look
            self.assertEqual(wrapped.theme(datetime(2026, 1, 1), datetime(2027, 1, 1)), "newyear")
            self.assertEqual(wrapped.theme(datetime(2027, 1, 1), datetime(2028, 1, 1)), "newyear")
            # March, whose summary opens on the first of April, has the spring's look
            self.assertEqual(wrapped.theme(datetime(2027, 3, 1), datetime(2027, 4, 1)), "spring")
            # June's and September's have the summer's and the autumn's
            self.assertEqual(wrapped.theme(datetime(2027, 6, 1), datetime(2027, 7, 1)), "summer")
            self.assertEqual(wrapped.theme(datetime(2026, 9, 1), datetime(2026, 10, 1)), "autumn")
        with mock.patch.dict(os.environ, {"PLAYLIST_TRACKER_WRAPPED_THEME": "sky"}):
            self.assertEqual(wrapped.theme(datetime(2026, 9, 1), datetime(2026, 10, 1)), "sky")

    def test_every_year_has_the_same_themes(self):
        # The turn of four comes back to its start every year, the seasons in place of their months: the user's
        # table of 2026-12-03, the same on the phone (wrapped_test.dart)
        table = ["classic", "stage", "spring", "sky", "classic", "summer", "analog", "sky", "autumn", "stage", "analog",
                 "sky"]
        with mock.patch.dict(os.environ, {"PLAYLIST_TRACKER_WRAPPED_THEME": ""}):
            for year in (2026, 2027, 2030):
                months = [wrapped.theme(datetime(year, m, 1), datetime(year + m // 12, m % 12 + 1, 1)) for m in range(1, 13)]
                self.assertEqual(months, table)

    def test_the_top_songs_story(self):
        # November 2026: Snuff 46, Sign Of Life 26
        self.assertEqual(wrapped.tracks_story(rows(46, 26, 19, 19, 17)), {"kind": "unrivalled", "diff": 20})
        self.assertEqual(wrapped.tracks_story(rows(20, 19, 10))["kind"], "close")
        self.assertEqual(wrapped.tracks_story(rows(20, 20, 10))["kind"], "tie")
        owned = wrapped.tracks_story(rows(20, 15, 12, 11, 9, artists=["X", "X, Y", "Z", "X", "W"]))
        self.assertEqual((owned["kind"], owned["count"], owned["artist"]), ("owned", 3, "X"))
        self.assertIsNone(wrapped.tracks_story(rows(20, 15, 12, 11, 9)))
        self.assertEqual(wrapped.ties(rows(46, 26, 19, 19, 17)), {2, 3})

    def test_the_top_artists_story(self):
        self.assertEqual(wrapped.artists_story(rows(85, 84, 79, 68, 48)), {"kind": "photo", "diff": 6})
        self.assertEqual(wrapped.artists_story(rows(90, 50, 40))["kind"], "clear")
        self.assertIsNone(wrapped.artists_story(rows(90, 80, 40)))

    def test_the_word_under_an_artist(self):
        self.assertEqual(wrapped.artist_note(48, 3, {"name": "Snuff", "plays": 46}, False),
                         ("one_song", {"song": "Snuff", "count": 46}))
        self.assertEqual(wrapped.artist_note(84, 24, {"name": "Gone Forever", "plays": 7}, True), ("widest", {"count": 24}))
        self.assertEqual(wrapped.artist_note(79, 13, {"name": "Sign Of Life", "plays": 26}, False),
                         ("best", {"song": "Sign Of Life"}))


if __name__ == "__main__":
    unittest.main()
