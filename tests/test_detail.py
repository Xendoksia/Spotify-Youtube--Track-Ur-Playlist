import unittest
from datetime import date

from playlist_tracker.api import detail
from playlist_tracker.core import i18n


def hours(**counts: int) -> list[int]:
    """24 hours of plays from counts like h18=4."""
    return [counts.get(f"h{hour}", 0) for hour in range(24)]


class DayCurveTest(unittest.TestCase):
    def setUp(self):
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)

    def test_no_plays_say_nothing(self):
        self.assertEqual(detail.day_curve([0] * 24), {"peak": None, "peak_text": "", "summary": ""})

    def test_the_peak_and_the_part_of_the_day_with_most_plays(self):
        curve = detail.day_curve(hours(h18=5, h20=3, h9=1))
        self.assertEqual((curve["peak"], curve["peak_text"]), (18, "Most around 18:00"))
        self.assertEqual(curve["summary"], "You play it mostly in the evening")

    def test_the_night_runs_from_midnight_to_six(self):
        self.assertEqual(detail.day_part(hours(h0=2, h5=2, h6=1)), "night")

    def test_two_close_parts_side_by_side_are_named_together(self):
        # Snuff's hours: 23 plays in the afternoon, 20 in the evening, most at 19:00
        snuff = hours(h10=1, h11=2, h12=5, h13=4, h14=1, h15=3, h16=5, h17=5, h18=8, h19=9, h21=1, h22=1, h23=1)
        self.assertEqual(detail.day_part(snuff), "afternoon_evening")
        self.assertEqual(detail.day_curve(snuff)["summary"], "You play it mostly in the afternoon and evening")
        self.assertEqual(detail.day_part(hours(h1=4, h22=3)), "evening_night")

    def test_the_part_of_the_most_played_hour_is_never_left_out(self):
        # Most plays in the morning, but the most played hour in the afternoon next to it
        self.assertEqual(detail.day_part(hours(h7=2, h8=2, h9=2, h13=4)), "morning_afternoon")
        # The most played hour far from the most played part: no part is named
        self.assertIsNone(detail.day_part(hours(h7=2, h8=2, h9=2, h20=4)))

    def test_an_even_spread_is_not_called_mostly(self):
        self.assertIsNone(detail.day_part(hours(h1=1, h7=1, h13=1, h19=1)))
        self.assertEqual(detail.day_curve(hours(h1=1, h7=1, h13=1, h19=1))["summary"],
                         "You play it all through the day")


class HighlightsTest(unittest.TestCase):
    def test_longest_run_of_days(self):
        days = [date(2026, 11, d) for d in (1, 2, 3, 5, 6, 9)]
        self.assertEqual(detail.longest_run(days), 3)
        self.assertEqual(detail.longest_run([date(2026, 12, 31), date(2027, 1, 1)]), 2)
        self.assertEqual(detail.longest_run([]), 0)


if __name__ == "__main__":
    unittest.main()
