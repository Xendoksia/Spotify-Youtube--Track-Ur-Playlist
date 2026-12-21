import json
import tempfile
import unittest
from datetime import date, datetime
from pathlib import Path
from unittest import mock

from playlist_tracker.api import memories
from playlist_tracker.core import i18n
from playlist_tracker.music import listening

CASE = json.loads((Path(__file__).parent / "memories.json").read_text(encoding="utf-8"))


class MemoriesTest(unittest.TestCase):
    """The cases the phone app's memories are checked against too (mobile/test/memories_test.dart)"""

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
        patcher = mock.patch.object(memories, "history_floor", lambda now=None: None)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.now = datetime.fromisoformat(CASE["today"]).astimezone()

    def test_memories(self):
        card = memories.memories(self.now, self.db)
        self.assertEqual(card["strip"], CASE["strip"])
        self.assertEqual([{name: item[name] for name in ("kind", "months", "date", "title", "text", "strip")}
                          for item in card["items"]], CASE["memories"])

    def test_day_page(self):
        expected = CASE["day"]
        page = memories.day_page(expected["day"], expected["months"], self.now, self.db)
        self.assertEqual(page["title"], expected["title"])
        self.assertEqual(page["subtitle"], expected["subtitle"])
        self.assertEqual([figure["text"] for figure in page["figures"]], expected["figures"])
        self.assertEqual(page["hours"]["text"], expected["hours"])
        self.assertEqual([row["key"] for row in page["artists"]["rows"]], expected["artists"])
        self.assertEqual([row["times"] for row in page["order"]["rows"]], expected["times"])

    def test_months_back(self):
        self.assertEqual(memories.months_back(date(2026, 3, 31), 1), None)
        self.assertEqual(memories.months_back(date(2026, 1, 15), 1), date(2025, 12, 15))
        self.assertEqual(memories.months_back(date(2026, 12, 21), 12), date(2025, 12, 21))


if __name__ == "__main__":
    unittest.main()
