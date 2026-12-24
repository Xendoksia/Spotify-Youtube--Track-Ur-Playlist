import unittest
from datetime import datetime, timedelta
from unittest import mock

from playlist_tracker.api import profile

NOW = datetime(2026, 12, 24, 18, 0).astimezone()


def daily(first_back: int, last_back: int) -> dict[str, int]:
    """Two plays a day from first_back days ago to last_back days ago."""
    return {(NOW.date() - timedelta(days=back)).isoformat(): 2 for back in range(last_back, first_back + 1)}


class HealthTest(unittest.TestCase):
    """The same cases as the phone's mobile/test/health_test.dart."""

    def setUp(self):
        patch = mock.patch.object(profile, "t", side_effect=lambda key, **values: key)
        patch.start()
        self.addCleanup(patch.stop)

    def test_the_week_oldest_first(self):
        found = profile.health({NOW.date().isoformat(): 5, (NOW.date() - timedelta(days=6)).isoformat(): 1},
                               NOW, NOW, True)
        self.assertEqual(found["week"], [1, 0, 0, 0, 0, 0, 5])
        self.assertEqual(found["quiet"], "")

    def test_a_phone_quiet_for_two_days_after_weeks_of_plays(self):
        found = profile.health(daily(27, 3), NOW - timedelta(days=3), NOW, True)
        self.assertEqual(found["quiet"], "profile.health.quiet profile.health.phone")

    def test_a_computer_says_where_to_look(self):
        found = profile.health(daily(27, 3), NOW - timedelta(days=3), NOW, False)
        self.assertEqual(found["quiet"], "profile.health.quiet profile.health.computer")

    def test_not_quiet_when_it_played_lately(self):
        self.assertEqual(profile.health(daily(27, 0), NOW - timedelta(hours=5), NOW, True)["quiet"], "")

    def test_not_quiet_when_it_seldom_played(self):
        self.assertEqual(profile.health(daily(12, 3), NOW - timedelta(days=3), NOW, True)["quiet"], "")


if __name__ == "__main__":
    unittest.main()
