"""Deleting a play and leaving artists or songs out of the statistics (listening.delete_play, listening.IGNORED_KEY),
and how both reach the other devices (sync.push_deletions, sync.check, merge_remote)."""

from datetime import timedelta
from unittest import mock

from playlist_tracker.core import sync
from playlist_tracker.music import listening
from tests.test_listening import ListeningTestCase, utc
from tests.test_sync import FakeClient, remote


class DeleteTest(ListeningTestCase):
    def uid_of(self, name):
        return next(play["uid"] for play in listening.recent_plays(db_path=self.db) if play["name"] == name)

    def test_a_deleted_play_leaves_the_list_and_waits_to_be_sent(self):
        self.play("Linkin Park", "Numb", "2026-11-02 10:00")
        self.play("Linkin Park", "Faint", "2026-11-02 11:00")
        uid = self.uid_of("Numb")
        self.assertTrue(listening.delete_play(uid, self.db))
        self.assertEqual([play["name"] for play in listening.recent_plays(db_path=self.db)], ["Faint"])
        self.assertEqual(listening.unsent_deletions(10, self.db), [uid])
        self.assertFalse(listening.delete_play(uid, self.db))

    def test_a_play_deleted_here_does_not_come_back_from_another_device(self):
        listening.merge_remote([remote("p1", "2026-11-02 10:00")], self.db)
        listening.delete_play("p1", self.db)
        self.assertEqual(listening.merge_remote([remote("p1", "2026-11-02 10:00", ms=250_000)], self.db), 0)
        self.assertEqual(listening.recent_plays(db_path=self.db), [])

    def test_a_play_deleted_on_another_device_goes_here_too(self):
        listening.merge_remote([remote("p1", "2026-11-02 10:00")], self.db)
        listening.merge_remote([{**remote("p1", "2026-11-02 10:00"), "deleted_at": "2026-11-03T10:00:00Z"}], self.db)
        self.assertEqual(listening.recent_plays(db_path=self.db), [])
        # Already known in the cloud: nothing to send
        self.assertEqual(listening.unsent_deletions(10, self.db), [])

    def test_deletions_are_marked_in_the_cloud_once(self):
        listening.merge_remote([remote("p1", "2026-11-02 10:00"), remote("p2", "2026-11-02 11:00")], self.db)
        listening.delete_play("p1", self.db)
        listening.delete_play("p2", self.db)
        client = FakeClient()
        patches = [mock.patch.object(sync.listening, name,
                                     lambda *args, original=getattr(listening, name): original(*args, db_path=self.db))
                   for name in ("unsent_deletions", "mark_deletions_sent")]
        for patcher in patches:
            patcher.start()
            self.addCleanup(patcher.stop)
        self.assertEqual(sync.push_deletions(client), 2)
        [(path, payload)] = client.patched
        self.assertIn("uid=in.(", path)
        self.assertEqual(sorted(path.split("(")[1].rstrip(")").split(",")), ["p1", "p2"])
        self.assertIn("deleted_at", payload)
        self.assertEqual(sync.push_deletions(client), 0)


class IgnoreTest(ListeningTestCase):
    def setUp(self):
        super().setUp()
        self.ignored = []
        patcher = mock.patch.object(listening, "ignored", side_effect=lambda: list(self.ignored))
        patcher.start()
        self.addCleanup(patcher.stop)
        for n in range(3):
            self.play("Linkin Park", f"Song {n}", f"2026-11-02 1{n}:00")
        self.play("Rain Sounds", "Rain", "2026-11-02 13:00", ms=3_600_000)
        self.play("Rain Sounds", "Thunder", "2026-11-02 14:00")
        self.start, self.end = utc("2026-11-01 00:00"), utc("2026-11-01 00:00") + timedelta(days=7)

    def test_an_artist_not_counted_leaves_the_statistics_but_stays_listed(self):
        self.assertEqual(listening.summary(self.start, self.end, db_path=self.db)["plays"], 5)
        self.ignored = [{"kind": "artist", "key": "rain sounds", "name": "Rain Sounds"}]
        self.assertEqual(listening.summary(self.start, self.end, db_path=self.db)["plays"], 3)
        self.assertEqual([a["name"] for a in listening.top_artists(self.start, self.end, db_path=self.db)],
                         ["Linkin Park"])
        self.assertEqual(len(listening.recent_plays(db_path=self.db)), 5)

    def test_a_song_not_counted_leaves_only_that_song(self):
        self.ignored = [{"kind": "track", "key": "rain sounds|rain", "name": "Rain Sounds – Rain"}]
        names = [t["name"] for t in listening.top_tracks(self.start, self.end, limit=10, db_path=self.db)]
        self.assertNotIn("Rain", names)
        self.assertIn("Thunder", names)

    def test_taking_it_off_the_list_counts_it_again(self):
        self.ignored = [{"kind": "artist", "key": "rain sounds"}]
        self.assertEqual(listening.summary(self.start, self.end, db_path=self.db)["plays"], 3)
        self.ignored = []
        self.assertEqual(listening.summary(self.start, self.end, db_path=self.db)["plays"], 5)



class IgnoredListTest(ListeningTestCase):
    def test_broken_entries_are_left_out(self):
        saved = [{"kind": "artist", "key": "a"}, {"kind": "album", "key": "b"}, "x", {"kind": "track"},
                 {"kind": "track", "key": "a|b", "name": "A – B"}]
        with mock.patch.object(listening, "load_config", return_value={listening.IGNORED_KEY: saved}):
            self.assertEqual([item["key"] for item in listening.ignored()], ["a", "a|b"])
        with mock.patch.object(listening, "load_config", return_value={}):
            self.assertEqual(listening.ignored(), [])
