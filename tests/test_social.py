import unittest
from unittest import mock

from playlist_tracker.api import social as social_page
from playlist_tracker.core import account, i18n, social

USER = {"id": "u-1", "name": "Deniz Kaya", "email": "deniz@example.com"}
SAVED = {"username": "deniz", "display_name": "Deniz", "share_now": True, "share_recent": True,
         "share_stats": False, "share_board": True, "discoverable": True}


class UsernameTest(unittest.TestCase):
    def test_rules_as_the_database_checks_them(self):
        self.assertIsNone(social.username_problem("deniz"))
        self.assertIsNone(social.username_problem("de.niz_92"))
        self.assertEqual(social.username_problem("de"), "short")
        self.assertEqual(social.username_problem("a" * 21), "long")
        self.assertEqual(social.username_problem("deniz kaya"), "chars")
        self.assertEqual(social.username_problem("şeyma"), "chars")
        self.assertEqual(social.username_problem(".deniz"), "edge")
        self.assertEqual(social.username_problem("deniz_"), "edge")
        self.assertEqual(social.username_problem("songlog"), "reserved")

    def test_typed_names_are_cleaned(self):
        self.assertEqual(social.clean_username("  @Deniz "), "deniz")

    def test_a_suggestion_spells_turkish_letters_the_latin_way(self):
        self.assertEqual(social.suggest_username("Deniz Kaya"), "deniz")
        self.assertEqual(social.suggest_username("Şükrü Öztürk"), "sukru")
        self.assertEqual(social.suggest_username("İlker"), "ilker")
        self.assertEqual(social.suggest_username("Al"), "")
        self.assertEqual(social.suggest_username(""), "")


class SocialPageTest(unittest.TestCase):
    def setUp(self):
        self.config = {}
        self.client = mock.Mock()
        for patcher in (mock.patch.object(i18n, "_language", "en"),
                        mock.patch.object(account, "profile", return_value=USER),
                        mock.patch.object(account, "AccountClient", return_value=self.client),
                        mock.patch.object(social, "load_config", side_effect=lambda: dict(self.config)),
                        mock.patch.object(social, "save_config", side_effect=self._save)):
            patcher.start()
            self.addCleanup(patcher.stop)

    def _save(self, config):
        self.config = dict(config)

    def test_a_new_user_gets_a_name_to_start_from(self):
        self.client.rest.return_value = []
        found = social_page.page()
        self.assertTrue(found["logged_in"])
        self.assertIsNone(found["profile"])
        self.assertEqual(found["start"], {"display_name": "Deniz", "username": "deniz"})
        self.assertEqual([s["key"] for s in found["switches"]], list(social.SWITCHES))
        self.client.rest.assert_called_with("GET", f"profiles?user_id=eq.u-1&select={social.COLUMNS}")

    def test_the_profile_read_is_kept_and_shown_offline(self):
        self.client.rest.return_value = [SAVED]
        self.assertEqual(social_page.page()["profile"], SAVED)
        self.client.rest.side_effect = account.AccountError("offline")
        found = social_page.page()
        self.assertEqual(found["profile"], SAVED)
        self.assertFalse(found["offline"])

    def test_offline_without_a_kept_profile_says_so(self):
        self.client.rest.side_effect = account.AccountError("offline")
        found = social_page.page()
        self.assertTrue(found["offline"])
        self.assertIsNone(found["profile"])

    def test_logged_out_asks_nothing(self):
        with mock.patch.object(account, "profile", return_value=None):
            self.assertEqual(social_page.page(), {"logged_in": False})
        self.client.rest.assert_not_called()

    def test_a_broken_name_is_told_without_asking_the_server(self):
        self.assertEqual(social_page.check("@De"), {"name": "de", "free": False, "problem": "At least 3 characters"})
        self.client.rest.assert_not_called()

    def test_a_good_name_is_asked_about(self):
        self.client.rest.return_value = True
        self.assertEqual(social_page.check("Deniz"), {"name": "deniz", "free": True, "problem": ""})
        self.client.rest.assert_called_with("POST", "rpc/username_free", {"name": "deniz"})
        self.client.rest.return_value = False
        self.assertEqual(social_page.check("deniz")["problem"], "This name is taken")

    def test_saving_sends_the_cleaned_profile(self):
        self.client.rest.return_value = [SAVED]
        answer = social_page.save({"username": " @Deniz", "display_name": " Deniz ", "share_stats": False})
        self.assertEqual(answer, {"profile": SAVED})
        method, path, row = self.client.rest.call_args.args
        self.assertEqual((method, path.split("?")[0]), ("POST", "profiles"))
        self.assertEqual(row["user_id"], "u-1")
        self.assertEqual(row["username"], "deniz")
        self.assertEqual(row["display_name"], "Deniz")
        self.assertFalse(row["share_stats"])
        self.assertTrue(row["share_now"])
        self.assertIn("merge-duplicates", self.client.rest.call_args.kwargs["prefer"])
        self.assertEqual(self.config[social.PROFILE_KEY], SAVED)

    def test_a_name_taken_meanwhile_or_bad_input_is_an_error(self):
        self.client.rest.side_effect = account.AccountError("duplicate key", 409)
        self.assertEqual(social_page.save({"username": "deniz", "display_name": "Deniz"}),
                         {"error": "This name is taken"})
        self.assertEqual(social_page.save({"username": "deniz", "display_name": "  "}),
                         {"error": "Write a name of up to 30 letters"})
        self.assertEqual(social_page.save({"username": "x", "display_name": "Deniz"}),
                         {"error": "At least 3 characters"})


if __name__ == "__main__":
    unittest.main()
