import json
import sqlite3
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from playlist_tracker.music import listening

NAMES = json.loads((Path(__file__).parent / "track_names.json").read_text(encoding="utf-8"))


class TrackNameTest(unittest.TestCase):
    def test_plain_names(self):
        for name, plain in NAMES["plain"]:
            with self.subTest(name=name):
                self.assertEqual(listening.plain_track(name), plain)

    def test_keys(self):
        for artist, name, key in NAMES["keys"]:
            with self.subTest(name=name):
                self.assertEqual(listening.track_key(artist, name), key)

    def test_saved_key_counts_as_now(self):
        self.assertEqual(listening.plain_track_key("evanescence|lacrymosa - remastered 2026"), "evanescence|lacrymosa")
        self.assertEqual(listening.plain_track_key("evanescence"), "evanescence")

    def test_version_note(self):
        self.assertEqual(listening.version_note("Lacrymosa - Remastered 2026"), "Remastered 2026")
        self.assertEqual(listening.version_note("Master of Puppets (Remastered)"), "Remastered")
        self.assertEqual(listening.version_note("Lacrymosa"), "")


class VersionsCountAsOneTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.db = Path(folder.name) / "listening.db"
        patch = mock.patch.object(listening, "ignored", return_value=[])
        patch.start()
        self.addCleanup(patch.stop)

    def play(self, name: str, when: str, album: str = "The Open Door") -> None:
        listening.record_local({"played_at": when, "artist": "Evanescence", "name": name, "album": album,
                                "ms": 200000}, db_path=self.db)

    def test_remaster_and_first_release_are_one_song(self):
        self.play("Lacrymosa", "2026-11-02T10:00:00Z")
        self.play("Lacrymosa - Remastered 2026", "2026-11-03T10:00:00Z", "The Open Door (Deluxe Edition)")
        self.play("Lacrymosa - Remastered 2026", "2026-11-04T10:00:00Z", "The Open Door (Deluxe Edition)")
        start, end = listening.period_range("all")
        top = listening.top_tracks(start, end, db_path=self.db)
        self.assertEqual([(row["name"], row["plays"]) for row in top], [("Lacrymosa", 3)])
        versions = listening.versions("evanescence|lacrymosa", db_path=self.db)
        self.assertEqual([(v["name"], v["album"], v["plays"]) for v in versions],
                         [("Lacrymosa - Remastered 2026", "The Open Door (Deluxe Edition)", 2),
                          ("Lacrymosa", "The Open Door", 1)])

    def test_one_name_has_no_versions(self):
        self.play("Lacrymosa", "2026-11-02T10:00:00Z")
        self.assertEqual(listening.versions("evanescence|lacrymosa", db_path=self.db), [])

    def test_keys_stored_before_are_made_again_once(self):
        self.play("Lacrymosa", "2026-11-02T10:00:00Z")
        db = sqlite3.connect(self.db)
        with db:
            db.execute("INSERT INTO listens (played_at, source, artist, name, album, artist_key, track_key, uid) "
                       "VALUES ('2026-11-03T10:00:00Z', 'local', 'Evanescence', 'Lacrymosa - Remastered 2026', "
                       "'The Open Door', 'evanescence', 'evanescence|lacrymosa - remastered 2026', 'old-uid')")
            db.execute("PRAGMA user_version = 0")
        db.close()
        with listening.open_db(self.db) as db:
            keys = sorted(row[0] for row in db.execute("SELECT track_key FROM main.listens"))
            version = db.execute("PRAGMA user_version").fetchone()[0]
        self.assertEqual(keys, ["evanescence|lacrymosa", "evanescence|lacrymosa"])
        self.assertEqual(version, listening.KEYS_VERSION)


if __name__ == "__main__":
    unittest.main()
