import os
import tempfile
import unittest
from datetime import datetime, timedelta
from pathlib import Path
from unittest import mock

from playlist_tracker.core import plan
from playlist_tracker.playlists import allowance, history


class AllowanceTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.spotify, self.youtube = Path(folder.name) / "spotify.db", Path(folder.name) / "youtube.db"
        self.databases = (self.spotify, self.youtube)
        patch = mock.patch.dict(os.environ, {plan.FORCED_ENV: plan.FREE})
        patch.start()
        self.addCleanup(patch.stop)

    def track(self, db, playlist_id, began: str, checked: str | None = None):
        history.set_tracked(playlist_id, playlist_id.upper(), True, db)
        with history.open_db(db) as connection:
            connection.execute("UPDATE playlists SET changed_at = ?, last_checked = ? WHERE playlist_id = ?",
                               (began, checked, playlist_id))

    def test_the_first_three_tracked_are_checked_across_both_services(self):
        self.track(self.spotify, "late", "2026-12-04T10:00:00Z")
        self.track(self.youtube, "first", "2026-11-01T10:00:00Z")
        self.track(self.spotify, "second", "2026-11-02T10:00:00Z")
        self.track(self.youtube, "third", "2026-11-03T10:00:00Z")
        keys = allowance.open_keys(self.databases)
        self.assertEqual(keys, {(str(self.youtube), "first"), (str(self.spotify), "second"),
                                (str(self.youtube), "third")})
        self.assertEqual([p["playlist_id"] for p in allowance.open_tracked(self.spotify, self.databases)], ["second"])
        self.assertFalse(allowance.can_track_more(self.databases))
        with mock.patch.dict(os.environ, {plan.FORCED_ENV: plan.PREMIUM}):
            self.assertIsNone(allowance.open_keys(self.databases))
            self.assertTrue(allowance.can_track_more(self.databases))

    def test_a_check_runs_once_a_day_without_premium(self):
        now = datetime.now().astimezone()
        self.assertIsNone(allowance.next_check(now, self.databases))
        self.track(self.spotify, "list", "2026-11-01T10:00:00Z", (now - timedelta(hours=2)).isoformat())
        self.assertEqual(allowance.next_check(now, self.databases).replace(microsecond=0),
                         (now + timedelta(hours=22)).replace(microsecond=0))
        self.assertIsNone(allowance.next_check(now + timedelta(hours=23), self.databases))
        with mock.patch.dict(os.environ, {plan.FORCED_ENV: plan.PREMIUM}):
            self.assertIsNone(allowance.next_check(now, self.databases))


if __name__ == "__main__":
    unittest.main()
