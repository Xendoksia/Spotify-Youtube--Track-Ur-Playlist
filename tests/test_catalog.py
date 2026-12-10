import unittest
from unittest import mock

from playlist_tracker.music import artwork


def answers(*rows):
    return [{"artist": {"name": artist}, "title": title} for artist, title in rows]


class CatalogTest(unittest.TestCase):
    def setUp(self):
        artwork._catalog.clear()
        artwork._under_main.clear()

    def test_a_song_counts_when_deezer_has_its_artist_and_title(self):
        with mock.patch.object(artwork, "_search", return_value=answers(("Starset", "Monster (Remastered)"))):
            self.assertIs(artwork.in_catalog("Starset", "Monster"), True)

    def test_the_plain_search_is_tried_when_the_exact_one_finds_nothing(self):
        with mock.patch.object(artwork, "_search", side_effect=[[], answers(("Starset", "Monster"))]) as search:
            self.assertIs(artwork.in_catalog("Starset", "Monster"), True)
        self.assertEqual(search.call_count, 2)

    def test_another_artist_or_title_does_not_count(self):
        with mock.patch.object(artwork, "_search", return_value=answers(("Skillet", "Monster"), ("Starset", "Halo"))):
            self.assertIs(artwork.in_catalog("Starset", "Monster"), False)

    def test_a_romanized_title_after_the_dash_counts(self):
        with mock.patch.object(artwork, "_search", return_value=answers(("Supercell", "Yoru to Ao"))):
            self.assertIs(artwork.in_catalog("supercell", "夜と青 - Yoru to Ao"), True)

    def test_a_dash_left_in_front_of_the_second_name_is_dropped(self):
        with mock.patch.object(artwork, "_search", return_value=answers(("EGOIST", "All Alone with You (TV Edit)"))):
            self.assertIs(artwork.in_catalog("EGOIST", "All Alone With You -TV Edit - - All Alone With You (TV Edit)"),
                          True)

    def test_a_collaboration_found_under_its_main_artist_gets_commas(self):
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(("Supercell", "Yoru to Ao"))):
            self.assertIs(artwork.in_catalog("supercell & Hideyuki Fukasawa", "Yoru to Ao"), True)
        self.assertEqual(artwork.catalog_artist("supercell & Hideyuki Fukasawa", "Yoru to Ao"),
                         "supercell, Hideyuki Fukasawa")

    def test_a_band_found_by_its_whole_name_keeps_it(self):
        with mock.patch.object(artwork, "_search", return_value=answers(("Simon & Garfunkel", "The Boxer"))):
            self.assertIs(artwork.in_catalog("Simon & Garfunkel", "The Boxer"), True)
        self.assertEqual(artwork.catalog_artist("Simon & Garfunkel", "The Boxer"), "Simon & Garfunkel")

    def test_offline_is_not_known_and_an_answer_is_kept(self):
        with mock.patch.object(artwork, "_search", side_effect=OSError("offline")):
            self.assertIsNone(artwork.in_catalog("A", "B"))
        with mock.patch.object(artwork, "_search", return_value=answers(("A", "B"))):
            self.assertIs(artwork.in_catalog("A", "B"), True)
        with mock.patch.object(artwork, "_search", side_effect=AssertionError("asked again")):
            self.assertIs(artwork.in_catalog("A", "B"), True)


if __name__ == "__main__":
    unittest.main()
