import unittest
from datetime import datetime, timedelta, timezone
from unittest import mock
from urllib.parse import unquote

from playlist_tracker.core.account import AccountError
from playlist_tracker.music import shared_cache


class FakeClient:
    """The catalog_cache table in memory, counting the calls."""

    def __init__(self, rows: dict | None = None, fail: bool = False):
        self.rows = rows or {}
        self.fail = fail
        self.calls: list[str] = []

    def rest(self, method: str, path: str, payload=None, prefer=None):
        self.calls.append(method)
        if self.fail:
            raise AccountError("offline")
        if method == "GET":
            key = unquote(path.split("key=eq.", 1)[1])
            return [self.rows[key]] if key in self.rows else []
        for row in payload:
            self.rows[row["key"]] = {"value": row["value"], "found_at": datetime.now(timezone.utc).isoformat()}
        return None


def stamp(days_ago: float) -> str:
    return (datetime.now(timezone.utc) - timedelta(days=days_ago)).isoformat()


class SharedCacheTest(unittest.TestCase):
    def setUp(self):
        shared_cache._closed_until = 0.0
        self.addCleanup(setattr, shared_cache, "_closed_until", 0.0)

    def lookup(self, client, key, value):
        found = []
        with mock.patch.object(shared_cache, "_client", return_value=client):
            result = shared_cache.lookup(key, lambda: found.append(1) or value)
        return result, len(found)

    def test_keys_are_folded_as_both_apps_fold_them(self):
        self.assertEqual(shared_cache.cache_key("cover", "Linkin  Park", "Meteora"), "cover:linkin park|meteora")
        self.assertEqual(shared_cache.cache_key("cover", "A", "", "Song"), "cover:a||song")

    def test_what_another_device_found_is_taken_without_asking_the_catalog(self):
        client = FakeClient({"year:a|b": {"value": 2003, "found_at": stamp(400)}})
        self.assertEqual(self.lookup(client, "year:a|b", 1999), (2003, 0))

    def test_what_is_found_is_written_for_everyone(self):
        client = FakeClient()
        self.assertEqual(self.lookup(client, "year:a|b", 2003), (2003, 1))
        self.assertEqual(client.rows["year:a|b"]["value"], 2003)
        self.assertEqual(self.lookup(client, "year:a|b", 1999), (2003, 0))

    def test_nothing_found_is_asked_again_after_a_week(self):
        client = FakeClient({"year:a|b": {"value": None, "found_at": stamp(2)}})
        self.assertEqual(self.lookup(client, "year:a|b", 2003), (None, 0))
        client.rows["year:a|b"]["found_at"] = stamp(8)
        self.assertEqual(self.lookup(client, "year:a|b", 2003), (2003, 1))

    def test_logged_out_or_offline_asks_the_catalog_and_leaves_the_database_alone_a_while(self):
        self.assertEqual(self.lookup(None, "year:a|b", 2003), (2003, 1))
        client = FakeClient(fail=True)
        self.assertEqual(self.lookup(client, "year:a|b", 2003), (2003, 1))
        self.assertEqual(self.lookup(client, "year:c|d", 2004), (2004, 1))
        self.assertEqual(client.calls, ["GET"])

    def test_a_catalog_error_is_raised_and_nothing_is_written(self):
        client = FakeClient()
        with mock.patch.object(shared_cache, "_client", return_value=client), self.assertRaises(OSError):
            shared_cache.lookup("year:a|b", lambda: (_ for _ in ()).throw(OSError("busy")))
        self.assertEqual(client.rows, {})


if __name__ == "__main__":
    unittest.main()
