import unittest
from unittest import mock

from playlist_tracker.api import premium
from playlist_tracker.core import account, i18n


class PremiumTest(unittest.TestCase):
    def setUp(self):
        for patcher in (mock.patch.object(i18n, "_language", "en"),
                        mock.patch.object(account, "configured", return_value=True),
                        mock.patch.object(account, "profile", return_value={"email": "a@b.c"})):
            patcher.start()
            self.addCleanup(patcher.stop)
        premium._prices.update(at=0.0, found=None)
        self.client = mock.Mock()
        patcher = mock.patch.object(account, "AccountClient", return_value=self.client)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_prices_from_paddle_are_kept_for_an_hour(self):
        self.client.function.return_value = {"monthly": "₺49,00", "yearly": "₺399,00", "lifetime": "₺999,00",
                                             "trial": False}
        found = premium.prices()
        self.assertEqual(found["state"], "ready")
        self.assertEqual(found["yearly"], "₺399,00")
        self.assertFalse(found["trial"])
        premium.prices()
        self.assertEqual(self.client.function.call_count, 1)
        self.client.function.assert_called_with("paddle-checkout", {"prices": True})

    def test_without_prices_or_connection_the_page_says_soon(self):
        self.client.function.side_effect = account.AccountError("offline")
        found = premium.prices()
        self.assertEqual(found["state"], "unavailable")
        self.assertIsNone(found["monthly"])
        self.assertTrue(found["trial"])
        self.client.function.side_effect = None
        self.client.function.return_value = {"error": "no prices"}
        self.assertEqual(premium.prices()["state"], "unavailable")

    def test_logged_out_asks_nothing(self):
        with mock.patch.object(account, "profile", return_value=None):
            self.assertEqual(premium.prices()["state"], "unavailable")
        self.client.function.assert_not_called()

    def test_checkout_answers_the_url_and_asks_the_prices_again_later(self):
        premium._prices.update(at=1e12, found={"state": "ready"})
        self.client.function.return_value = {"url": "https://pay.example/checkout?_ptxn=txn_1"}
        self.assertEqual(premium.checkout("yearly"), {"url": "https://pay.example/checkout?_ptxn=txn_1"})
        self.client.function.assert_called_with("paddle-checkout", {"period": "yearly"})
        self.assertIsNone(premium._prices["found"])

    def test_checkout_fails_on_an_unknown_plan_or_no_url(self):
        self.assertEqual(premium.checkout("weekly"), {"error": "The payment page could not be opened"})
        self.client.function.return_value = {"error": "store"}
        self.assertIn("error", premium.checkout("monthly"))

    def test_manage_opens_paddles_portal_for_a_purchase_made_here_and_play_for_any_other(self):
        self.client.function.return_value = {"url": "https://portal.example"}
        with mock.patch.object(premium, "load_config", return_value={account.MEMBERSHIP_KEY: {"source": "paddle"}}):
            self.assertEqual(premium.manage(), {"url": "https://portal.example"})
        with mock.patch.object(premium, "load_config", return_value={account.MEMBERSHIP_KEY: {"source": "google_play"}}):
            self.assertEqual(premium.manage(), {"url": premium.PLAY_MANAGE_URL})
        with mock.patch.object(premium, "load_config", return_value={}):
            self.assertEqual(premium.manage(), {"url": premium.PLAY_MANAGE_URL})

    def test_refresh_reads_the_plan_and_membership_again(self):
        with mock.patch.object(premium.sync, "pull_plan", return_value=True) as pull_plan, \
                mock.patch.object(premium.sync, "pull_membership") as pull_membership, \
                mock.patch.object(premium.plan, "current", return_value="premium"):
            self.assertEqual(premium.refresh(), {"premium": True, "changed": True})
        pull_plan.assert_called_once_with(self.client)
        pull_membership.assert_called_once_with(self.client)


if __name__ == "__main__":
    unittest.main()
