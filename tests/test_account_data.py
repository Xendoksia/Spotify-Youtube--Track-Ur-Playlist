import json
import tempfile
import unittest
import zipfile
from datetime import datetime, timezone
from pathlib import Path
from unittest import mock

from playlist_tracker.api import account as account_page, data
from playlist_tracker.core import account, i18n

USER = {"id": "u1", "email": "a@b.co", "name": "Ali", "created_at": "2026-11-05T10:00:00Z"}


class FakeClient:
    """The database as the copy reads it: two pages of plays, a purchase with the store's secrets, nothing else."""

    def __init__(self):
        self.calls = []
        self.plays = [{"played_at": f"2026-12-0{1 + n % 9}T10:00:00", "artist": "Mor ve Ötesi", "name": f"Şarkı {n}",
                       "album": None, "ms_played": 1000, "source": "phone", "device_name": "Honor"} for n in range(1500)]

    def rest(self, method, path, payload=None, prefer=None):
        self.calls.append((method, path, payload))
        if path.startswith("plays?"):
            offset = int(path.rsplit("offset=", 1)[1])
            return self.plays[offset:offset + data.PAGE]
        if path.startswith("purchases?"):
            return [{"product": "premium_yearly", "token": "secret", "raw": {"x": 1}, "order_id": "GPA.1"}]
        return []


class CopyTest(unittest.TestCase):
    def test_every_table_is_read_in_pages_and_secrets_stay_out(self):
        client = FakeClient()
        copy = data.collect(client, USER, datetime(2026, 12, 9, tzinfo=timezone.utc))
        self.assertEqual(len(copy["tables"]["plays"]), 1500)
        self.assertEqual(copy["tables"]["purchases"], [{"product": "premium_yearly", "order_id": "GPA.1"}])
        self.assertEqual(set(copy["tables"]), set(data.TABLES) | {"friendships", "reactions"})
        self.assertEqual(copy["account"]["email"], "a@b.co")
        self.assertTrue(any(path.startswith("blocks?blocker=eq.u1") for _, path, _ in client.calls))

    def test_the_zip_holds_the_json_and_the_plays_in_order(self):
        copy = data.collect(FakeClient(), USER)
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "copy.zip"
            data.write_zip(path, copy)
            with zipfile.ZipFile(path) as archive:
                self.assertEqual(sorted(archive.namelist()), ["data.json", "plays.csv"])
                self.assertEqual(json.loads(archive.read("data.json"))["app"], "Songlog")
                lines = archive.read("plays.csv").decode("utf-8-sig").splitlines()
        self.assertEqual(lines[0], ",".join(data.PLAY_COLUMNS))
        self.assertEqual(len(lines), 1501)
        self.assertLessEqual(lines[1].split(",")[0], lines[-1].split(",")[0])
        self.assertIn("Mor ve Ötesi", lines[1])

    def test_the_file_is_named_after_its_day(self):
        self.assertEqual(data.file_name(datetime(2026, 3, 7)), "songlog-2026-03-07.zip")


class DeleteTest(unittest.TestCase):
    def test_the_account_is_deleted_on_the_server_then_forgotten_here(self):
        client = mock.Mock()
        page = account_page.Account(emit=mock.Mock())
        with mock.patch.object(i18n, "_language", "en"), \
                mock.patch.object(account, "AccountClient", return_value=client), \
                mock.patch.object(page, "_run", side_effect=lambda task, done, status: done(task())):
            page.delete_account()
        client.rest.assert_called_once_with("POST", "rpc/delete_account", {})
        client._forget.assert_called_once()
        self.assertFalse(account.decided)


if __name__ == "__main__":
    unittest.main()
