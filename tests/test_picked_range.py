import unittest
from datetime import datetime
from unittest import mock

from playlist_tracker.api import overview
from playlist_tracker.core import i18n, plan
from playlist_tracker.music import listening
from playlist_tracker.music.text import period_title

PICKED = "range:2026-11-04:2026-11-20"


def local(*args) -> datetime:
    return datetime(*args).astimezone()


class PickedRangeTest(unittest.TestCase):
    def setUp(self):
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)

    def on(self, plan_name: str):
        patcher = mock.patch.object(plan, "current", return_value=plan_name)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_the_days_both_count_and_one_back_is_as_many_days_before(self):
        self.assertEqual(listening.period_range(PICKED), (local(2026, 11, 4), local(2026, 11, 21)))
        self.assertEqual(listening.period_range(PICKED, 1), (local(2026, 10, 18), local(2026, 11, 4)))
        self.assertEqual(listening.period_kind(PICKED), "range")
        self.assertTrue(listening.valid_period(PICKED))
        self.assertFalse(listening.valid_period("range:2026-11-20:2026-11-04"))
        self.assertFalse(listening.valid_period("range:soon:later"))

    def test_named_by_its_days(self):
        self.assertEqual(period_title(PICKED, *listening.period_range(PICKED)), "4 – 20 November 2026")
        one = "range:2026-11-01:2026-11-01"
        self.assertEqual(period_title(one, *listening.period_range(one)), "1 November 2026")

    def test_drawn_by_its_length(self):
        self.assertEqual(overview.shape("range:2026-11-24:2026-11-27", *listening.period_range("range:2026-11-24:2026-11-27")), "week")
        self.assertEqual(overview.shape(PICKED, *listening.period_range(PICKED)), "month")
        long = "range:2026-06-01:2026-11-30"
        self.assertEqual(overview.shape(long, *listening.period_range(long)), "year")
        self.assertEqual(overview.shape("week", local(2026, 11, 30), local(2026, 12, 7)), "week")

    def test_with_premium_it_has_no_arrows(self):
        self.on(plan.PREMIUM)
        with mock.patch.object(listening, "first_play", return_value=None):
            self.assertEqual(overview.bounds(PICKED, 3), (0, local(2026, 11, 4), local(2026, 11, 21)))
        self.assertFalse(overview.can_go_back(PICKED, 0))

    def test_without_premium_it_is_refused(self):
        self.on(plan.FREE)
        with self.assertRaises(ValueError):
            overview.bounds(PICKED, 0)


if __name__ == "__main__":
    unittest.main()
