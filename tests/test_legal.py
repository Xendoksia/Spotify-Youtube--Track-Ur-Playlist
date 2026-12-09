import json
import unittest
from pathlib import Path
from unittest import mock

from playlist_tracker.api import account as account_page
from playlist_tracker.core import account, i18n, legal

ROOT = Path(__file__).resolve().parents[1]
USER = "00000000-0000-4000-8000-000000000001"


class FakeClient:
    """The database as legal.py reaches it: rows sent to consents are kept and read back."""

    def __init__(self, rows=None, fail=False):
        self.rows = list(rows or [])
        self.fail = fail
        self.calls = []

    def rest(self, method, path, payload=None, prefer=None):
        self.calls.append((method, path))
        if self.fail:
            raise OSError("offline")
        if method == "POST" and path == "consents":
            self.rows += payload
            return None
        if method == "GET" and path.startswith("consents?"):
            return [{"document": row["document"], "version": row["version"]} for row in self.rows]
        raise AssertionError(path)


class LegalTextsTest(unittest.TestCase):
    def test_both_apps_carry_the_same_texts(self):
        for document in legal.DOCUMENTS:
            self.assertEqual((ROOT / "legal" / f"{document}.json").read_bytes(),
                             (ROOT / "mobile" / "assets" / "legal" / f"{document}.json").read_bytes(), document)

    def test_every_text_has_both_languages_with_the_same_sections(self):
        for document in legal.DOCUMENTS:
            data = json.loads((ROOT / "legal" / f"{document}.json").read_text(encoding="utf-8"))
            self.assertRegex(data["version"], r"^\d{4}-\d{2}-\d{2}(\.\d+)?$")
            self.assertEqual(len(data["tr"]["sections"]), len(data["en"]["sections"]), document)
            for section in data["tr"]["sections"]:
                self.assertNotIn(";", " ".join(section["p"]), f"{document}: {section['h']}")

    def test_a_text_in_a_language_and_english_for_others(self):
        self.assertEqual(legal.text("terms", "tr")["title"], "Kullanım Koşulları")
        self.assertEqual(legal.text("terms", "de")["title"], "Terms of Use")
        with self.assertRaises(KeyError):
            legal.text("cookies", "en")

    def test_a_text_counts_as_agreed_only_at_its_current_version(self):
        current = {"terms": "2026-12-09", "transfer": "2026-12-09", "privacy": "2026-12-09"}
        self.assertEqual(legal.missing(current, []), list(legal.DOCUMENTS))
        self.assertEqual(legal.missing(current, [{"document": "terms", "version": "2026-12-09"},
                                                 {"document": "transfer", "version": "2026-11-01"},
                                                 {"document": "privacy", "version": "2026-12-09"}]), ["transfer"])


class ConsentTest(unittest.TestCase):
    def setUp(self):
        self.config = {}
        for patcher in (mock.patch.object(i18n, "_language", "tr"),
                        mock.patch.object(legal, "load_config", side_effect=lambda: dict(self.config)),
                        mock.patch.object(legal, "save_config", side_effect=self._save)):
            patcher.start()
            self.addCleanup(patcher.stop)

    def _save(self, config):
        self.config = dict(config)

    def test_the_ticked_boxes_are_kept_until_one_is_unticked(self):
        self.assertFalse(legal.agreed_before_login())
        legal.remember(True, "tr")
        self.assertTrue(legal.agreed_before_login())
        self.assertEqual(self.config[legal.PENDING_KEY]["versions"], legal.versions())
        legal.remember(False, "tr")
        self.assertFalse(legal.agreed_before_login())

    def test_boxes_ticked_for_older_texts_do_not_count(self):
        self.config[legal.PENDING_KEY] = {"versions": {"terms": "2020-01-01"}, "language": "tr", "at": "x"}
        self.assertFalse(legal.agreed_before_login())

    def test_the_boxes_ticked_before_the_login_are_sent_once_logged_in(self):
        legal.remember(True, "tr")
        client = FakeClient()
        self.assertEqual(legal.check(client, USER), {"missing": [], "before": True})
        self.assertEqual(sorted(row["document"] for row in client.rows), sorted(legal.DOCUMENTS))
        self.assertTrue(all(row["platform"] == "windows" and row["language"] == "tr" for row in client.rows))
        self.assertNotIn(legal.PENDING_KEY, self.config)
        # Known now: the next start does not ask the server
        client.calls.clear()
        self.assertEqual(legal.check(client, USER)["missing"], [])
        self.assertEqual(client.calls, [])

    def test_an_account_without_rows_is_asked_and_one_with_older_rows_is_told_they_changed(self):
        self.assertEqual(legal.check(FakeClient(), USER), {"missing": list(legal.DOCUMENTS), "before": False})
        older = [{"document": document, "version": "2026-01-01"} for document in legal.DOCUMENTS]
        self.assertEqual(legal.check(FakeClient(older), USER)["before"], True)

    def test_offline_lets_the_user_in_and_keeps_the_boxes(self):
        legal.remember(True, "tr")
        self.assertEqual(legal.check(FakeClient(fail=True), USER), {"missing": [], "before": False})
        self.assertIn(legal.PENDING_KEY, self.config)
        self.assertNotIn(legal.DONE_KEY, self.config)


class LoginNeedsConsentTest(unittest.TestCase):
    def setUp(self):
        self.page = account_page.Account(emit=lambda *args, **kwargs: None)
        patcher = mock.patch.object(i18n, "_language", "en")
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_no_login_or_code_before_the_boxes(self):
        with mock.patch.object(legal, "agreed_before_login", return_value=False), \
                mock.patch.object(account, "AccountClient") as client:
            self.assertEqual(self.page.login(True)["started"], False)
            self.assertIn("error", self.page.send_code("a@b.co"))
            client.assert_not_called()

    def test_a_login_starts_once_the_boxes_are_ticked(self):
        with mock.patch.object(legal, "agreed_before_login", return_value=True), \
                mock.patch.object(account, "set_remembered"), \
                mock.patch.object(self.page, "_run", return_value={"started": True}) as run:
            self.assertEqual(self.page.login(True), {"started": True})
            run.assert_called_once()


if __name__ == "__main__":
    unittest.main()
