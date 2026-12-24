import json
import tempfile
import unittest
from datetime import datetime, timedelta
from pathlib import Path
from unittest import mock

from playlist_tracker.music import listening, moments

CASES = json.loads((Path(__file__).parent / "moments.json").read_text(encoding="utf-8"))


class MomentsTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.db = Path(folder.name) / "listening.db"
        patch = mock.patch.object(listening, "ignored", return_value=[])
        patch.start()
        self.addCleanup(patch.stop)
        with listening.open_db(self.db) as db:
            for artist, name, source, first, count, step in CASES["plays"]:
                at = listening.from_utc(first)
                for index in range(count):
                    listening._insert(db, {"played_at": listening.to_utc(at + timedelta(minutes=step * index)),
                                           "artist": artist, "name": name, "album": "", "ms_played": 200000,
                                           "device": "phone" if source == "android" else None}, source)

    def test_the_shared_weeks(self):
        for week in CASES["weeks"]:
            start = datetime.fromisoformat(week["start"]).astimezone()
            end = datetime.fromisoformat(week["end"]).astimezone()
            found = moments.moments(start, end, db_path=self.db)
            with self.subTest(week=week["start"]):
                self.assertEqual([{k: moment[k] for k in expected} for moment, expected in zip(found, week["moments"])],
                                 week["moments"])
                self.assertEqual(len(found), len(week["moments"]))


if __name__ == "__main__":
    unittest.main()
