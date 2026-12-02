import unittest
from datetime import datetime

from playlist_tracker.api import wrapped_ends as ends
from playlist_tracker.music import wrapped


class WrappedEndsTest(unittest.TestCase):
    def test_the_dim_stars(self):
        # The phone draws the same stars (mobile/test/wrapped_ends_test.dart)
        self.assertEqual(ends.dim_stars(3), [[215.9, 112.2, 1.1, 0.35], [174.9, 166.9, 1.06, 0.47],
                                             [98.0, 132.8, 1.2, 0.38]])
        self.assertEqual(len(ends.dim_stars(500)), ends.CHART_DIM)
        self.assertEqual(ends.dim_stars(0), [])
        for x, y, _, _ in ends.dim_stars(ends.CHART_DIM):
            self.assertLessEqual((x - 170) ** 2 + (y - 170) ** 2, (ends.CHART_REACH + 0.1) ** 2)

    def test_the_headline(self):
        late = {"kind": "late", "changes": 1}
        self.assertEqual(ends.headline("Linkin Park", late, True, False), "Linkin Park takes the top on the last day")
        self.assertEqual(ends.headline("Linkin Park", late, False, False), "Linkin Park comes from behind to the top")
        self.assertEqual(ends.headline("A", {"kind": "never", "changes": 0}, False, True), "A stays on top all year")
        self.assertEqual(ends.headline("A", {"kind": "lead", "changes": 3}, False, False), "A wins a close race")
        self.assertEqual(ends.headline("A", {"kind": "lead", "changes": 1}, False, False), "A takes the top early")
        self.assertEqual(ends.headline("A", None, False, False), "A tops the month")

    def test_the_sleeve_code(self):
        totals = {"plays": 3, "minutes": 0, "tracks": 1, "artists": 1}
        track = {"name": "Snuff", "artist": "Slipknot", "plays": 3, "key": "slipknot|snuff"}
        artist = {"name": "Slipknot", "plays": 3, "key": "slipknot"}
        part = ends.sleeve("November 2026", datetime(2026, 11, 1), False, totals, [track], [artist], None)
        self.assertEqual(part["code"], "SL-2611")
        self.assertEqual(part["title"], ["NOVEMBER", "2026"])
        # Without lengths or a genre there is nothing to note
        self.assertEqual(part["notes"], [])
        self.assertEqual(ends.sleeve("2026", datetime(2026, 1, 1), True, totals, [track], [artist], None)["code"],
                         "SL-2026")


class SkyLookTest(unittest.TestCase):
    def test_the_sky_takes_its_other_look_each_time(self):
        # As the phone's skyLookOf (mobile/test/wrapped_ends_test.dart)
        months = [(2026, 12), (2027, 4), (2027, 8), (2027, 12)]
        looks = [wrapped.sky_look(datetime(y, m, 1), datetime(y + m // 12, m % 12 + 1, 1)) for y, m in months]
        self.assertEqual(looks, ["moon", "dawn", "moon", "dawn"])
        self.assertEqual(wrapped.theme(datetime(2026, 12, 1), datetime(2027, 1, 1)), "sky")

    def test_the_typewriter_lines(self):
        parts = [{"type": "big", "value": 3219, "kind": "minutes"},
                 {"type": "text", "text": "of music", "muted": False, "gap": False},
                 {"type": "chip", "icon": "clock", "text": "That is about 53 hours"},
                 {"type": "text", "text": "956 plays", "muted": True, "gap": True}]
        lines = ends.typewriter("November 2026", parts)["lines"]
        self.assertEqual([line["text"] for line in lines],
                         ["NOVEMBER 2026", "3,219 minutes", "of music", "That is about 53 hours", "956 plays"])
        self.assertEqual([line["size"] for line in lines], [22, 30, 20, 15, 15])


if __name__ == "__main__":
    unittest.main()
