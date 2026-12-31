import unittest
from datetime import datetime, timezone
from unittest import mock

from playlist_tracker.api import admin
from playlist_tracker.core.account import AccountError
from tests.test_listening import ListeningTestCase


class CodeTextCase(unittest.TestCase):
    def test_a_code_is_read_as_redeem_promo_reads_it(self):
        self.assertEqual(admin.code_of("song 7kxq m4tp"), "SONG-7KXQ-M4TP")
        self.assertEqual(admin.code_of(" SONG-7KXQ-M4TP "), "SONG-7KXQ-M4TP")
        self.assertEqual(admin.code_of("7kxqm4tp"), "SONG-7KXQ-M4TP")
        self.assertEqual(admin.code_of("abc"), "abc")

    def test_a_code_s_state(self):
        now = datetime(2027, 2, 1, tzinfo=timezone.utc)
        row = {"uses": 0, "max_uses": 1, "closed": False, "expires_at": None}
        self.assertEqual(admin.code_status(row, now), "waiting")
        self.assertEqual(admin.code_status({**row, "uses": 1}, now), "used")
        self.assertEqual(admin.code_status({**row, "uses": 3, "max_uses": 50}, now), "open")
        self.assertEqual(admin.code_status({**row, "expires_at": "2027-01-15T20:59:59+00:00"}, now), "expired")
        self.assertEqual(admin.code_status({**row, "closed": True, "uses": 1}, now), "closed")

    def test_a_message_is_told_once_and_never_once_opened(self):
        items = [{"id": 1, "read": False}, {"id": 2, "read": True}, {"id": 3, "read": False}]
        self.assertEqual([m["id"] for m in admin.untold(items, {"3"})], [1])
        self.assertEqual(admin.untold(items, {"1", "3"}), [])


class AdminCase(ListeningTestCase):
    def setUp(self):
        super().setUp()
        logged_in = mock.patch.object(admin, "_client", return_value=object())
        logged_in.start()
        self.addCleanup(logged_in.stop)

    def test_making_codes_checks_the_numbers_before_asking(self):
        with mock.patch.object(admin, "_rpc") as rpc:
            self.assertIn("error", admin.create({"count": 0, "months": 12, "max_uses": 1}))
            self.assertIn("error", admin.create({"count": 5, "months": 99, "max_uses": 1}))
            self.assertIn("error", admin.create({"count": "x"}))
            rpc.assert_not_called()
            rpc.return_value = ["SONG-AAAA-BBBB"]
            self.assertEqual(admin.create({"count": "1", "months": "12", "max_uses": "1", "expires": "2027-03-31",
                                           "note": " Closed test "}), {"codes": ["SONG-AAAA-BBBB"]})
            sent = rpc.call_args.args[1]
            self.assertEqual(sent["p_note"], "Closed test")
            # The end of the last day, here
            self.assertTrue(sent["p_expires"].startswith("2027-03-31T23:59:59"))

    def test_a_code_s_answer(self):
        with mock.patch.object(admin, "_rpc", return_value={"ok": False, "reason": "used"}):
            self.assertEqual(admin.redeem("song-aaaa-bbbb"), {"ok": False, "message": admin.t("promo.used")})
        with mock.patch.object(admin, "_rpc", side_effect=AccountError("offline")):
            self.assertEqual(admin.redeem("x")["message"], admin.t("promo.failed"))
        with mock.patch.object(admin, "_rpc", return_value={"ok": True, "until": "2028-01-02T10:00:00+00:00"}), \
                mock.patch.object(admin.account, "AccountClient"), \
                mock.patch.object(admin.sync, "pull_plan", return_value=True), \
                mock.patch.object(admin.sync, "pull_membership"):
            found = admin.redeem("SONG-AAAA-BBBB")
        self.assertTrue(found["ok"] and found["changed"])
        self.assertIn("2028", found["message"])

    def test_a_new_message_is_told_once_on_this_computer(self):
        rows = [{"id": 7, "title": "Thanks", "body": "Hi", "at": "2027-01-02T10:00:00+00:00", "read": False}]
        config = {}
        with mock.patch.object(admin, "_rpc", return_value=rows),                 mock.patch.object(admin, "load_config", side_effect=lambda: dict(config)),                 mock.patch.object(admin, "save_config", side_effect=config.update):
            self.assertEqual([m["id"] for m in admin.notices()], [7])
            self.assertEqual(admin.notices(), [])

    def test_a_message_needs_its_words_and_people(self):
        with mock.patch.object(admin, "_rpc", return_value=3) as rpc:
            self.assertIn("error", admin.send({"title": "", "body": "x", "audience": "all"}))
            self.assertIn("error", admin.send({"title": "x", "body": "x", "audience": "selected", "users": []}))
            self.assertIn("error", admin.send({"title": "x", "body": "x", "audience": "nobody"}))
            rpc.assert_not_called()
            self.assertEqual(admin.send({"title": "Thanks", "body": "Hi", "audience": "premium"}), {"sent": 3})
            self.assertNotIn("p_expires", rpc.call_args.args[1])
            for value, unit in ((0, "hours"), (2161, "hours"), (91, "days"), ("x", "days"), (3, "weeks")):
                self.assertIn("error", admin.send({"title": "x", "body": "x", "audience": "all",
                                                   "expires_value": value, "expires_unit": unit}))
            self.assertEqual(admin.send({"title": "x", "body": "x", "audience": "all", "expires_value": "6",
                                         "expires_unit": "hours"}), {"sent": 3})
            ends = datetime.fromisoformat(rpc.call_args.args[1]["p_expires"])
            self.assertAlmostEqual((ends - datetime.now(timezone.utc)).total_seconds(), 6 * 3600, delta=60)


if __name__ == "__main__":
    unittest.main()
