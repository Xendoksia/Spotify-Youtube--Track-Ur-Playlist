import unittest
from unittest import mock

from playlist_tracker.api.account import Account
from playlist_tracker.core import account, i18n, legal


class EmailLoginTest(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.object(i18n, "_language", "en")
        patcher.start()
        self.addCleanup(patcher.stop)
        self.client = mock.Mock()
        patcher = mock.patch.object(account, "AccountClient", return_value=self.client)
        patcher.start()
        self.addCleanup(patcher.stop)
        # The terms and the consent are ticked (test_legal.py checks a login without them)
        patcher = mock.patch.object(legal, "agreed_before_login", return_value=True)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.page = Account(emit=mock.Mock())

    def test_a_code_goes_to_a_valid_address_only(self):
        self.assertEqual(self.page.send_code("  deniz@example.com "), {"sent": True})
        self.client.send_code.assert_called_once_with("deniz@example.com")
        for bad in ("", "deniz", "deniz@example", "a b@example.com"):
            self.assertEqual(self.page.send_code(bad), {"error": "Write a valid e-mail address"})
        self.assertEqual(self.client.send_code.call_count, 1)

    def test_asking_again_too_soon_says_to_wait(self):
        self.client.send_code.side_effect = account.AccountError("rate", 429)
        self.assertEqual(self.page.send_code("deniz@example.com"),
                         {"error": "A code was sent a moment ago. Wait a minute before asking again."})
        self.client.send_code.side_effect = account.AccountError("offline")
        self.assertTrue(self.page.send_code("deniz@example.com")["error"].startswith("The code could not be sent"))

    def test_the_remember_choice_is_kept_with_the_request(self):
        with mock.patch.object(account, "set_remembered") as remembered:
            self.page.send_code("deniz@example.com", remember=False)
        remembered.assert_called_once_with(False)


class VerifyCodeTest(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.object(i18n, "_language", "en")
        patcher.start()
        self.addCleanup(patcher.stop)
        config = {"SUPABASE_URL": "https://x.supabase.co", "SUPABASE_KEY": "sb_publishable_x"}
        self.client = account.AccountClient(config)

    def test_the_code_asks_supabase_for_an_email_session(self):
        session = {"access_token": "a", "refresh_token": "r", "user": {"id": "u", "email": "deniz@example.com"}}
        with mock.patch.object(self.client, "_call", return_value=session) as call, \
                mock.patch.object(self.client, "_store", return_value={"id": "u"}) as store:
            self.assertEqual(self.client.verify_code("deniz@example.com", "123456"), {"id": "u"})
        call.assert_called_once_with("/auth/v1/verify", {"type": "email", "email": "deniz@example.com", "token": "123456"})
        store.assert_called_once_with(session)

    def test_a_wrong_or_old_code_says_so(self):
        with mock.patch.object(self.client, "_call", side_effect=account.AccountError("Token has expired", 403)):
            with self.assertRaises(account.AccountError) as raised:
                self.client.verify_code("deniz@example.com", "000000")
        self.assertEqual(str(raised.exception), "The code is wrong or has expired")

    def test_sending_creates_the_account_when_there_is_none(self):
        with mock.patch.object(self.client, "_call") as call:
            self.client.send_code("deniz@example.com")
        call.assert_called_once_with("/auth/v1/otp", {"email": "deniz@example.com", "create_user": True})


if __name__ == "__main__":
    unittest.main()
