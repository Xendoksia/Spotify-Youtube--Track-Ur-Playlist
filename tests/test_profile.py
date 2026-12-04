import unittest
from datetime import datetime, timedelta, timezone
from unittest import mock

from playlist_tracker.api import profile
from playlist_tracker.core import i18n


def iso(moment: datetime) -> str:
    return moment.astimezone(timezone.utc).isoformat()


class MembershipTest(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.object(i18n, "_language", "en")
        patcher.start()
        self.addCleanup(patcher.stop)

    def membership(self, row: dict | None, premium: bool = True):
        with mock.patch.object(profile.plan, "current", return_value="premium" if premium else "free"), \
                mock.patch.object(profile.account, "membership", return_value=row):
            return profile.membership()

    def test_the_free_plan_has_no_membership(self):
        self.assertIsNone(self.membership(None, premium=False))

    def test_a_yearly_plan_counts_the_days_to_its_renewal_and_shows_its_trial(self):
        now = datetime.now().astimezone()
        found = self.membership({"premium_since": iso(now - timedelta(days=1)), "trial_until": iso(now + timedelta(days=2)),
                                 "premium_until": iso(now + timedelta(days=100)), "period": "yearly",
                                 "source": "google_play"})
        self.assertEqual((found["kind"], found["left"], found["manage"]), ("Yearly Premium", "100", True))
        self.assertEqual([(stop["label"], stop["done"]) for stop in found["stops"]],
                         [("Started", True), ("Trial ends", False), ("Renews", False)])
        self.assertEqual(found["note"], "Paid through Google Play.")
        self.assertAlmostEqual(found["share"], 100 / 101, places=2)

    def test_a_membership_given_by_the_owner_has_no_end(self):
        found = self.membership({"premium_since": "2026-12-03 14:35:37.312106+00", "premium_until": None,
                                 "period": None, "trial_until": None, "source": "owner"})
        self.assertEqual((found["kind"], found["left"], found["share"], found["manage"]), ("Premium", "∞", 1.0, False))
        self.assertEqual([(stop["label"], stop["date"]) for stop in found["stops"]],
                         [("Started", "3 December 2026"), ("Ends", "No end")])


if __name__ == "__main__":
    unittest.main()
