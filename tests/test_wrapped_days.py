import unittest
from datetime import datetime

from playlist_tracker.music.wrapped import showing


class WrappedDayTest(unittest.TestCase):
    def test_only_the_first_day_from_ten(self):
        self.assertFalse(showing(datetime(2026, 12, 1, 0, 5)))
        self.assertFalse(showing(datetime(2026, 12, 1, 9, 59)))
        self.assertTrue(showing(datetime(2026, 12, 1, 10)))
        self.assertTrue(showing(datetime(2026, 12, 1, 23, 59)))
        self.assertFalse(showing(datetime(2026, 12, 2, 10)))


if __name__ == "__main__":
    unittest.main()
