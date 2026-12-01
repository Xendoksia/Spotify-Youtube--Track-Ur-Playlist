import unittest

from playlist_tracker.music.wrapped import race


class WrappedRaceTest(unittest.TestCase):
    def test_passed_on_the_last_day(self):
        # November 2026: Three Days Grace ahead nearly all month, Linkin Park on top only on the 30th
        story = race([3, 5, 9, 20, 30, 76, 85], [3, 10, 16, 35, 50, 83, 84])
        self.assertEqual((story["kind"], story["passed"], story["diff"]), ("late", 6, 1))

    def test_never_behind(self):
        story = race([0, 2, 5, 9], [0, 1, 3, 4])
        self.assertEqual((story["kind"], story["runner_days"], story["diff"]), ("never", 0, 5))

    def test_a_tie_keeps_the_one_ahead_before(self):
        story = race([1, 3, 4, 6, 8], [2, 3, 5, 5, 6])
        self.assertEqual((story["kind"], story["passed"], story["changes"], story["runner_days"]), ("late", 3, 1, 3))

    def test_the_lead_changing_hands(self):
        story = race([2, 2, 5, 5, 9, 12], [1, 4, 4, 7, 7, 8])
        self.assertEqual((story["kind"], story["changes"], story["passed"]), ("lead", 4, 4))


if __name__ == "__main__":
    unittest.main()
