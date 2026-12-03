import unittest
from datetime import datetime
from unittest import mock

from playlist_tracker.api import overview
from playlist_tracker.core import i18n, plan

TODAY = datetime(2026, 12, 4, 15, 0).astimezone()


def period_range(period: str, offset: int = 0, now=None):
    """Months and years back from TODAY, as listening.period_range"""
    if period == "month":
        month = 12 - offset
        year = 2026 + (month - 1) // 12
        month = (month - 1) % 12 + 1
        start = datetime(year, month, 1).astimezone()
        return start, datetime(year + month // 12, month % 12 + 1, 1).astimezone()
    if period == "year":
        return datetime(2026 - offset, 1, 1).astimezone(), datetime(2027 - offset, 1, 1).astimezone()
    return datetime(2000, 1, 1).astimezone(), datetime(2026, 12, 5).astimezone()


class HistoryFloorTest(unittest.TestCase):
    def setUp(self):
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)
        for patcher in (mock.patch.object(overview.listening, "period_range", side_effect=period_range),
                        mock.patch.object(overview.listening, "first_play",
                                          return_value=datetime(2024, 3, 1).astimezone()),
                        mock.patch.object(overview, "datetime", mock.Mock(now=lambda: TODAY))):
            patcher.start()
            self.addCleanup(patcher.stop)

    def on(self, plan_name: str):
        patcher = mock.patch.object(plan, "current", return_value=plan_name)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_premium_reaches_all_the_way(self):
        self.on(plan.PREMIUM)
        self.assertIsNone(overview.history_floor(TODAY))
        self.assertEqual(overview.bounds("all", 0)[1], datetime(2024, 3, 1).astimezone())
        self.assertTrue(overview.can_go_back("year", 5))
        self.assertEqual(overview.title("all", *overview.bounds("all", 0)[1:]), "All time")

    def test_without_premium_all_time_is_the_last_12_months(self):
        self.on(plan.FREE)
        floor = overview.history_floor(TODAY)
        self.assertEqual(floor, datetime(2025, 12, 4).astimezone())
        offset, start, end = overview.bounds("all", 0)
        self.assertEqual(start, floor)
        self.assertEqual(overview.title("all", start, end), "Last 12 months")

    def test_without_premium_going_back_stops_at_the_last_period_reached(self):
        self.on(plan.FREE)
        # Last year is reached from 4 December only, the year before not at all
        self.assertTrue(overview.can_go_back("year", 0))
        self.assertFalse(overview.can_go_back("year", 1))
        offset, start, end = overview.bounds("year", 3)
        self.assertEqual((offset, start), (1, datetime(2025, 12, 4).astimezone()))
        # December last year is the earliest month
        self.assertTrue(overview.can_go_back("month", 11))
        self.assertFalse(overview.can_go_back("month", 12))
        self.assertEqual(overview.bounds("month", 20)[0], 12)


if __name__ == "__main__":
    unittest.main()
