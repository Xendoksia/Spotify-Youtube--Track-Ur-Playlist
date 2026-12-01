import unittest
from unittest import mock

from playlist_tracker.api import wrapped_analog as analog
from playlist_tracker.api import wrapped_scene as scene
from playlist_tracker.api import wrapped_sky as sky

# November 2026's plays by hour
HOURS = [14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 12, 32, 124, 91, 66, 45, 108, 151, 142, 120, 15, 8, 19, 9]


class WrappedSceneTest(unittest.TestCase):
    def test_the_pulse(self):
        self.assertEqual(scene.flat_run(HOURS), (1, 10))
        self.assertIsNone(scene.flat_run([1] * 24))
        self.assertEqual(scene.busiest_window(HOURS), (14, 632))

    def test_the_part_of_the_day(self):
        self.assertEqual(analog.day_part(HOURS), ("afternoon", 12, 585))
        self.assertEqual(analog.day_part([5] * 6 + [0] * 18), ("night", 0, 30))

    def test_the_sky(self):
        # November 2026's top five: the first as wide as a bubble gets, the others by their plays' root
        self.assertEqual(sky.bubble_sizes([46, 26, 19, 19, 17]), [170.0, 127.8, 109.3, 109.3, 103.3])
        self.assertEqual(sky.bubble_sizes([10, 10]), [147.1, 147.1])
        self.assertEqual(sky.orbit_radius(0), 66.0)
        self.assertEqual(sky.orbit_radius(1), 84.0)
        self.assertEqual(sky.orbit_radius(500), 176.0)
        self.assertEqual(sky.weathers(["metal", "metal", "rock", "metal", "metal"]),
                         ["storm", "rain", "wind", "fog", "lightning"])
        self.assertEqual(sky.weathers(["latin", "latin", "latin"]), ["hot", "sun", "hot"])
        self.assertEqual(sky.album_title("Meteora (Bonus Edition)"), "Meteora")
        self.assertEqual(sky.album_title("Meteora 20th Anniversary Edition"), "Meteora")
        self.assertEqual(sky.album_title("From Zero (Deluxe Edition)"), "From Zero")
        self.assertEqual(sky.album_title("One - Remastered"), "One")
        self.assertEqual(sky.album_title("(Untitled)"), "(Untitled)")
        self.assertEqual(sky.petal_name("Somewhere I Belong"), "Somewhere I Belong")
        self.assertEqual(sky.petal_name("The Emptiness Machine"), "The Emptiness Mac…")

    def test_capitals(self):
        self.assertEqual(scene.name_upper("Linkin Park"), "LINKIN PARK")
        self.assertEqual(scene.name_upper("Kurşuni Renkler"), "KURŞUNİ RENKLER")
        with mock.patch("playlist_tracker.core.i18n.current", return_value="tr"):
            self.assertEqual(scene.upper("Ayın şarkısı"), "AYIN ŞARKISI")
            self.assertEqual(scene.upper("teşekkürler, yine bekleriz"), "TEŞEKKÜRLER, YİNE BEKLERİZ")
        with mock.patch("playlist_tracker.core.i18n.current", return_value="en"):
            self.assertEqual(scene.upper("main stage"), "MAIN STAGE")


if __name__ == "__main__":
    unittest.main()
