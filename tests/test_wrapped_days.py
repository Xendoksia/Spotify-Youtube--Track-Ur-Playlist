import unittest
from datetime import datetime
from unittest import mock

from playlist_tracker.music import wrapped
from playlist_tracker.music.wrapped import showing


class WrappedDayTest(unittest.TestCase):
    def test_only_the_first_day_from_ten(self):
        self.assertFalse(showing(datetime(2026, 12, 1, 0, 5)))
        self.assertFalse(showing(datetime(2026, 12, 1, 9, 59)))
        self.assertTrue(showing(datetime(2026, 12, 1, 10)))
        self.assertTrue(showing(datetime(2026, 12, 1, 23, 59)))
        self.assertFalse(showing(datetime(2026, 12, 2, 10)))

    def test_the_bell_keeps_a_seen_summary_until_midnight(self):
        november = (datetime(2026, 11, 1), datetime(2026, 12, 1))
        config: dict = {}
        with mock.patch.object(wrapped, "available", return_value=[november]),                 mock.patch.object(wrapped, "load_config", lambda: dict(config)),                 mock.patch.object(wrapped, "save_config", config.update):
            self.assertEqual((wrapped.inbox(), wrapped.was_seen(november)), ([november], False))
            wrapped.seen(november)
            self.assertEqual((wrapped.inbox(), wrapped.was_seen(november)), ([november], True))
            self.assertIsNone(wrapped.notice_due())

    def test_past_summaries_are_the_last_three_whose_day_is_over(self):
        # Plays in every month but October 2026, on a day after the first of January
        def summary(start, end):
            return {"plays": 0 if (start.year, start.month, end.year - start.year) == (2026, 10, 0) else 5}
        with mock.patch.object(wrapped.listening, "summary", summary):
            names = [wrapped._key(item) for item in wrapped.past(now=datetime(2027, 1, 2))]
            # On the first of January itself the year's and December's are still the day's
            today = [wrapped._key(item) for item in wrapped.past(now=datetime(2027, 1, 1, 12))]
        self.assertEqual(names, ["2026", "2026-12", "2026-11"])
        self.assertEqual(today, ["2026-11", "2026-09", "2026-08"])


if __name__ == "__main__":
    unittest.main()
