import json
import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest import mock

from playlist_tracker.api import time_machine
from playlist_tracker.core import i18n
from playlist_tracker.music import listening

CASES = json.loads((Path(__file__).parent / "time_machine.json").read_text(encoding="utf-8"))["cases"]


class TimeMachineTest(unittest.TestCase):
    """The cases the phone app's time machine is checked against too (mobile/test/time_machine_test.dart)"""

    def setUp(self):
        self._folder = tempfile.TemporaryDirectory()
        self.addCleanup(self._folder.cleanup)
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)
        patcher = mock.patch.object(time_machine, "history_floor", lambda now=None: None)
        patcher.start()
        self.addCleanup(patcher.stop)

    def card(self, case: dict) -> tuple[dict, Path]:
        db = Path(self._folder.name) / f"{case['name']}.db"
        with listening.open_db(db) as connection:
            for at, artist, name, album, ms in case["plays"]:
                played = {"artist": artist, "name": name, "album": album, "ms_played": ms,
                          "played_at": listening.to_utc(datetime.fromisoformat(at).astimezone())}
                listening._insert(connection, played, "local")
        genres = case["genres"]
        with mock.patch.object(time_machine, "main_genre", lambda key: genres.get(key)):
            card = time_machine.time_machine(case["pick"], case["compare"],
                                             now=datetime.fromisoformat(case["today"]).astimezone(), db_path=db)
        return card, db

    def test_cases(self):
        for case in CASES:
            with self.subTest(case["name"]):
                expect = case["expect"]
                card, db = self.card(case)
                self.assertEqual(card["kind"], expect["kind"])
                self.assertEqual([unit["key"] for unit in card["units"]], expect["units"])
                if "waiting" in expect:
                    self.assertEqual(card["waiting"]["text"], expect["waiting"])
                    self.assertEqual(card["waiting"]["progress_text"], expect["waiting_days"])
                    self.assertIsNone(card["board"])
                    continue
                self.assertEqual((card["pick"], card["compare"]), (expect["pick"], expect["compare"]))
                today = datetime.fromisoformat(case["today"]).date()
                plays = time_machine.load_plays(None, db)
                _, units = time_machine.build_units(plays, today)
                by_key = {unit.key: unit for unit in units}
                first = plays[0][0].date()
                for key, numbers in expect["numbers"].items():
                    unit = by_key[key]
                    self.assertEqual({"plays": unit.plays, "minutes": unit.minutes, "tracks": len(unit.track_tallies),
                                      "artists": len(unit.artist_tallies), "new": unit.new_artists,
                                      "peak": unit.peak(), "days": time_machine.unit_days(unit, first, today)},
                                     numbers, key)
                for key, tracks in expect["top_tracks"].items():
                    self.assertEqual([row.key for row in by_key[key].tracks()], tracks, key)
                for key, artists in expect["top_artists"].items():
                    self.assertEqual([row.key for row in by_key[key].artists()], artists, key)
                board = card["board"]

                def changes(rows):
                    return [[row["change"]["kind"], int(row["change"]["short"][1:]) if row["change"]["kind"] in
                             ("up", "down") else 0] for row in rows]

                self.assertEqual(changes(board["songs"]["rows"]), expect["song_changes"])
                self.assertEqual(changes(board["artists"]["rows"]), expect["artist_changes"])
                matrix = card["matrix"]
                self.assertEqual([row["key"] for row in matrix["rows"]], expect["matrix_artists"])
                self.assertEqual([[cell["rank"] for cell in row["cells"]] for row in matrix["rows"]],
                                 expect["matrix_ranks"])
                texts = expect["texts"]
                rows = {row["label"]: row["diff"] for row in board["compare"]["rows"]}
                self.assertEqual({
                    "summary": card["summary"], "title": board["title"], "sentence": board["compare"]["sentence"],
                    "song_drop": board["songs"]["drop"], "genres": board["genres"]["text"],
                    "hours": board["hours"]["text"], "peak_diff": rows["Busiest hour"], "plays_diff": rows["Plays"],
                    "matrix": matrix["text"],
                }, texts)

    def test_kind(self):
        today = datetime(2026, 12, 21).date()
        # Two years but the first play not a year old yet: months
        self.assertEqual(time_machine.unit_kind(datetime(2026, 2, 1).date(), today, today), time_machine.MONTH)
        self.assertEqual(time_machine.unit_kind(datetime(2025, 12, 22).date(), today, today), time_machine.MONTH)
        self.assertEqual(time_machine.unit_kind(datetime(2025, 12, 21).date(), today, today), time_machine.YEAR)

    def test_whole(self):
        self.assertEqual([time_machine.whole(value) for value in (0.5, 1.5, 2.5, -0.5, -2.5, 2.4)], [1, 2, 3, -1, -3, 2])

    def test_peak_shift(self):
        self.assertEqual(time_machine.peak_shift(8, 21), 11)
        self.assertEqual(time_machine.peak_shift(23, 1), -2)
        self.assertEqual(time_machine.peak_shift(17, 17), 0)


if __name__ == "__main__":
    unittest.main()
