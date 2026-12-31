import unittest
from unittest import mock

from playlist_tracker.api import share
from playlist_tracker.core import i18n, plan
from playlist_tracker.music import listening
from tests.test_listening import ListeningTestCase, utc

WEEK = (utc("2026-11-30 00:00"), utc("2026-12-07 00:00"))


class ShareCardTest(ListeningTestCase):
    def setUp(self):
        super().setUp()
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)
        # This week: Starset played most, then Skillet, then ten artists once each
        self.play("Starset", "Monster", "2026-12-01 10:00", ms=240_000)
        self.play("Starset", "Monster", "2026-12-02 10:00", ms=240_000)
        self.play("Starset", "Ricochet", "2026-12-03 10:00", ms=240_000)
        self.play("Skillet", "Hero", "2026-12-03 11:00", ms=180_000)
        self.play("Skillet", "Hero", "2026-12-04 11:00", ms=180_000)
        for i in range(10):
            self.play(f"Band {i}", "Song", f"2026-12-04 1{i % 10}:30", ms=3_600_000)
        # Last week, not on the card
        self.play("Old Band", "Old Song", "2026-11-20 10:00")

    def card(self, chosen: str) -> dict:
        """This week's card on a plan, read from the test's plays."""
        found = {name: getattr(listening, name) for name in ("summary", "top_tracks", "top_artists")}
        with mock.patch.object(share.listening, "summary", lambda s, e: found["summary"](s, e, self.db)), \
                mock.patch.object(share.listening, "top_tracks",
                                  lambda s, e, n: found["top_tracks"](s, e, n, db_path=self.db)), \
                mock.patch.object(share.listening, "top_artists",
                                  lambda s, e, n: found["top_artists"](s, e, n, db_path=self.db)), \
                mock.patch.object(share, "bounds", lambda period, offset: (0, *WEEK)), \
                mock.patch.object(share, "title", lambda period, start, end: "30 Nov – 6 Dec 2026"), \
                mock.patch.object(plan, "limits", lambda current=None: plan.LIMITS[chosen]):
            return share.card("week", 0)

    def test_the_card_tells_the_period_s_time_plays_songs_and_artists(self):
        card = self.card(plan.PREMIUM)
        self.assertEqual(card["caption"], "MY WEEK")
        self.assertEqual(card["period"], "30 Nov – 6 Dec 2026")
        self.assertEqual((card["plays"], card["tracks"], card["artists"]), ("15", "13", "12"))
        self.assertEqual(card["time"], "10 h 18 min")
        self.assertEqual(card["hours"], "10")
        self.assertEqual(card["fest"], "SONGLOG FEST")

    def test_the_top_songs_and_artists_come_most_played_first_without_last_week(self):
        card = self.card(plan.PREMIUM)
        self.assertEqual([(s["title"], s["plays"]) for s in card["songs"][:2]], [("Monster", 2), ("Hero", 2)])
        self.assertEqual(len(card["songs"]), share.TOP_SONGS)
        self.assertEqual([a["name"] for a in card["top_artists"][:2]], ["Starset", "Skillet"])
        self.assertEqual(len(card["top_artists"]), share.TOP_ARTISTS)
        self.assertNotIn("Old Band", [a["name"] for a in card["top_artists"]])
        # The poster names nine and counts the rest
        self.assertEqual(card["more_artists"], 3)

    def test_without_premium_the_list_cover_and_moments_designs_open_and_the_name_stays(self):
        free = self.card(plan.FREE)
        self.assertEqual([d["id"] for d in free["designs"] if not d["locked"]], ["list", "grid", "polaroid", "moments"])
        self.assertTrue(free["mark"])
        premium = self.card(plan.PREMIUM)
        self.assertFalse(any(d["locked"] for d in premium["designs"]))
        self.assertFalse(premium["mark"])
        self.assertEqual([d["id"] for d in premium["designs"]], list(share.DESIGNS))


if __name__ == "__main__":
    unittest.main()
