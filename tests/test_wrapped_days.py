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


if __name__ == "__main__":
    unittest.main()
