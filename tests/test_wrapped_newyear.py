import unittest
from unittest import mock

from playlist_tracker.api import wrapped_autumn as autumn
from playlist_tracker.api import wrapped_newyear as newyear
from playlist_tracker.api import wrapped_spring as spring


def artists(*plays):
    return [{"plays": p, "name": n} for p, n in zip(plays, ["A", "B", "C", "D", "E"])]


class WrappedNewYearTest(unittest.TestCase):
    def test_the_greeting_card(self):
        self.assertEqual(newyear.greeting_kind(None, False), "plain")
        self.assertEqual(newyear.greeting_kind({"kind": "never", "changes": 0}, False), "never")
        self.assertEqual(newyear.greeting_kind({"kind": "late", "changes": 1}, True), "last")
        self.assertEqual(newyear.greeting_kind({"kind": "late", "changes": 1}, False), "late")
        self.assertEqual(newyear.greeting_kind({"kind": "lead", "changes": 3}, False), "swaps")
        self.assertEqual(newyear.greeting_kind({"kind": "lead", "changes": 1}, False), "lead")

    def test_the_string_of_lights(self):
        with mock.patch.object(newyear, "t", side_effect=lambda key, **values: key):
            self.assertEqual(newyear.lights_fact(artists(98, 92, 89)), "wrapped.lights.close")
            self.assertEqual(newyear.lights_fact(artists(98, 89, 60)), "wrapped.lights.gap")
            self.assertEqual(newyear.lights_fact(artists(50, 50)), "wrapped.lights.tie")

    def test_every_slide_has_a_sky(self):
        self.assertEqual(set(newyear.BACKDROPS),
                         {"intro", "song", "artist", "tracks", "artists", "discoveries", "rhythm", "identity",
                          "genres", "closing", "months"})


    def test_the_kites(self):
        with mock.patch.object(spring, "t", side_effect=lambda key, **values: key):
            self.assertEqual(spring.kites_fact(artists(85, 84, 79)), "wrapped.kites.close")
            self.assertEqual(spring.kites_fact(artists(85, 60, 40)), "wrapped.lights.gap")
            self.assertEqual(spring.kites_fact(artists(50, 50)), "wrapped.kites.tie")
        self.assertEqual(set(spring.BACKDROPS), set(newyear.BACKDROPS))

    def test_the_library_shelf(self):
        with mock.patch.object(autumn, "t", side_effect=lambda key, **values: key):
            self.assertEqual(autumn.shelf_fact(artists(85, 84, 79)), "wrapped.shelf.close")
            self.assertEqual(autumn.shelf_fact(artists(85, 60, 40)), "wrapped.lights.gap")
            self.assertEqual(autumn.shelf_fact(artists(50, 50)), "wrapped.shelf.tie")
        self.assertEqual(set(autumn.BACKDROPS), set(newyear.BACKDROPS))


if __name__ == "__main__":
    unittest.main()
