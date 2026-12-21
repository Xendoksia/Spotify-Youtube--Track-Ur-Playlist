import json
import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest import mock

from playlist_tracker.api import sections
from playlist_tracker.core import i18n
from playlist_tracker.music import comebacks, listening

CASE = json.loads((Path(__file__).parent / "comebacks.json").read_text(encoding="utf-8"))


class ComebacksTest(unittest.TestCase):
    """The cases the phone app's comebacks are checked against too (mobile/test/comebacks_test.dart)"""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.db = Path(folder.name) / "listening.db"
        with listening.open_db(self.db) as connection:
            for at, artist, name, album in CASE["plays"]:
                listening._insert(connection, {
                    "artist": artist, "name": name, "album": album, "ms_played": 180_000,
                    "played_at": listening.to_utc(datetime.fromisoformat(at).astimezone())}, "local")
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)
        patcher = mock.patch.object(sections, "history_floor", lambda now=None: None)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_found(self):
        for kind, artists in (("songs", False), ("artists", True)):
            with self.subTest(kind):
                found = comebacks.comebacks(artists, db_path=self.db)
                self.assertEqual([{"key": item["key"], "before": item["before"], "after": item["after"],
                                   "days": item["days"], "months": item["months"],
                                   "back": item["back"].date().isoformat()} for item in found], CASE[kind]["found"])

    def test_texts(self):
        card = sections.forgotten(now=datetime.fromisoformat(CASE["today"]), db_path=self.db)["comebacks"]
        for kind in ("songs", "artists"):
            with self.subTest(kind):
                part = card[kind]
                self.assertEqual(part["story"], CASE[kind]["story"])
                self.assertEqual([row["subtitle"] for row in part["rows"]], CASE[kind]["subtitles"])
                self.assertEqual([row["gap"] for row in part["rows"]], CASE[kind]["gaps"])
                self.assertEqual([row["after"] for row in part["rows"]], CASE[kind]["afters"])

    def test_months_between(self):
        self.assertEqual(comebacks.months_between(datetime(2026, 1, 31), datetime(2026, 3, 1)), 1)
        self.assertEqual(comebacks.months_between(datetime(2025, 3, 10), datetime(2026, 3, 10)), 12)


if __name__ == "__main__":
    unittest.main()
