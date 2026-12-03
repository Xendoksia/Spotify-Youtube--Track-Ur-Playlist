import json
import unittest
from pathlib import Path
from unittest import mock

from playlist_tracker.core import plan

# The table both apps hold (the phone's data/plan.dart is checked against the same file)
SHARED = Path(__file__).with_name("plan_limits.json")


class PlanTest(unittest.TestCase):
    def test_the_table_is_the_one_both_apps_share(self):
        self.assertEqual(plan.LIMITS, json.loads(SHARED.read_text(encoding="utf-8")))
        self.assertEqual(set(plan.LIMITS[plan.FREE]), set(plan.LIMITS[plan.PREMIUM]))

    def test_without_an_account_service_everything_is_open(self):
        with mock.patch.object(plan.account, "configured", return_value=False):
            self.assertEqual(plan.current(), plan.PREMIUM)
        with mock.patch.object(plan.account, "configured", return_value=True), \
                mock.patch.object(plan.account, "plan", return_value="free"):
            self.assertEqual(plan.info()["limits"]["top_rows"], 10)
            card = plan.card()
            self.assertFalse(card["premium"])
            self.assertEqual(len(card["benefits"]), len(plan.BENEFITS))


if __name__ == "__main__":
    unittest.main()
