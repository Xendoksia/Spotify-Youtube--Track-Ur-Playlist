import unittest

from playlist_tracker.music import artwork


def mood(pixels):
    return artwork._colors(artwork._analyse_pixels(pixels), 0.06)


class MoodTest(unittest.TestCase):
    def test_a_dark_picture_takes_the_hue_its_dark_pixels_share(self):
        # Metallica's black album: a very dark green with a grey snake
        found = mood([(6, 13, 13)] * 80 + [(14, 26, 25)] * 15 + [(90, 92, 92)] * 5)
        self.assertTrue(170 <= found["hue"] <= 220)

    def test_a_black_or_light_grey_picture_has_no_color(self):
        self.assertIsNone(mood([(14, 14, 14)] * 100))
        self.assertIsNone(mood([(200, 205, 200)] * 100))

    def test_a_red_picture_is_red(self):
        self.assertTrue(15 <= mood([(200, 30, 40)] * 90 + [(128, 128, 128)] * 10)["hue"] <= 35)


if __name__ == "__main__":
    unittest.main()
