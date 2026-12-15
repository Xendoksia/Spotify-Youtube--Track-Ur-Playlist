import unittest
from unittest import mock

from playlist_tracker.music import artwork


def answers(*rows):
    return [{"artist": {"name": artist}, "title": title} for artist, title in rows]


class CatalogTest(unittest.TestCase):
    def setUp(self):
        artwork._catalog.clear()
        artwork._under_main.clear()
        artwork._renamed.clear()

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
        self.assertEqual(artwork.catalog_names("supercell & Hideyuki Fukasawa", "Yoru to Ao"),
                         ("supercell, Hideyuki Fukasawa", "Yoru to Ao"))

    def test_a_band_found_by_its_whole_name_keeps_it(self):
        with mock.patch.object(artwork, "_search", return_value=answers(("Simon & Garfunkel", "The Boxer"))):
            self.assertIs(artwork.in_catalog("Simon & Garfunkel", "The Boxer"), True)
        self.assertEqual(artwork.catalog_names("Simon & Garfunkel", "The Boxer"), ("Simon & Garfunkel", "The Boxer"))

    def test_a_fan_upload_counts_under_the_song_in_its_title(self):
        def search(path, query):
            return answers(("LiSA", "homura")) if "LiSA" in query else []
        title = "「Homura (炎 ) - LiSA」KAN/ENG/ROMAJI LYRICS (Demon Slayer the movie: Mugen Train theme)"
        with mock.patch.object(artwork, "_search", side_effect=search):
            self.assertIs(artwork.in_catalog("uyuutea", title), True)
        self.assertEqual(artwork.catalog_names("uyuutea", title), ("LiSA", "homura"))

    def test_the_names_in_a_fan_upload_title_are_cleaned(self):
        self.assertEqual(artwork._title_songs('Lisa - "HOMURA (炎)" Lyrics _ [ Kan/Rom/Eng ]')[0], ("Lisa", "HOMURA"))
        self.assertEqual(artwork._title_songs("Linkin Park - Numb (Lyrics)")[0], ("Linkin Park", "Numb"))
        self.assertEqual(artwork._title_songs("Evanescence - Bring Me To Life Lyrics")[0],
                         ("Evanescence", "Bring Me To Life"))

    def test_a_cover_is_not_counted_as_the_song_in_its_title(self):
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(("Linkin Park", "Numb"))
                               if "Linkin" in query else []):
            self.assertIs(artwork.in_catalog("Some Singer", "Linkin Park - Numb (Cover)"), False)

    def test_a_fan_upload_of_the_song_still_counts_as_it(self):
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(("Linkin Park", "Numb"))
                               if "Linkin" in query else []):
            self.assertIs(artwork.in_catalog("7clouds", "Linkin Park - Numb (Lyrics)"), True)
        self.assertEqual(artwork.catalog_names("7clouds", "Linkin Park - Numb (Lyrics)"), ("Linkin Park", "Numb"))

    def test_a_remix_deezer_does_not_have_is_not_the_song(self):
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(("Linkin Park", "Numb"))
                               if "Linkin" in query else []):
            self.assertIs(artwork.in_catalog("Echale Mojo Remix", "Linkin Park - Numb (Pxndo & Echale Mojo Remix)"),
                          False)
            self.assertIs(artwork.in_catalog("Linkin Park", "Numb (Pxndo & Echale Mojo Remix)"), False)
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(
                ("Evanescence", "Bring Me To Life")) if "Bring" in query else []):
            self.assertIs(artwork.in_catalog("Boris Harizanov", "EVANESCENCE - BRING ME TO LIFE (EPIC VERSION)"),
                          False)
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(("Linkin Park", "Numb"))
                               if "Linkin" in query else []):
            # The song itself under the same channel keeps its own answer
            self.assertIs(artwork.in_catalog("Linkin Park", "Numb"), True)

    def test_a_remix_deezer_has_counts_as_that_remix(self):
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(
                ("Linkin Park", "Numb"), ("Linkin Park", "Numb (Pxndo Remix)")) if "Linkin" in query else []):
            self.assertIs(artwork.in_catalog("Pxndo", "Linkin Park - Numb (Pxndo Remix)"), True)
        self.assertEqual(artwork.catalog_names("Pxndo", "Linkin Park - Numb (Pxndo Remix)"),
                         ("Linkin Park", "Numb (Pxndo Remix)"))

    def test_a_band_named_like_a_version_is_not_taken_for_one(self):
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(("Live", "Lightning Crashes"))
                               if "Lightning" in query else []):
            self.assertIs(artwork.in_catalog("7clouds", "Live - Lightning Crashes (Lyrics)"), True)

    def test_version_words_are_the_same_however_spelled(self):
        self.assertEqual(artwork._versions("Numb (Slowed + Reverb)"), {"slowed", "reverb"})
        self.assertEqual(artwork._versions("Numb (Sped-Up)"), artwork._versions("Numb (speed up)"))
        self.assertEqual(artwork._versions("Numb (Official Video) [Remastered]"), set())

    def test_two_artists_in_a_title_count_only_when_deezer_credits_both(self):
        song = [{"id": 1, "artist": {"name": "Linkin Park"}, "title": "Numb"}]
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: song if "Linkin" in query else []), \
                mock.patch.object(artwork, "_get", return_value={"contributors": [{"name": "Linkin Park"}]}):
            self.assertIs(artwork.in_catalog("Mashup Channel", "Linkin Park & Eminem - NUMB (2022)"), False)
        duet = [{"id": 2, "artist": {"name": "Starset"}, "title": "Monster"}]
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: duet if "Starset" in query else []), \
                mock.patch.object(artwork, "_get", return_value={"contributors": [{"name": "Starset"},
                                                                                  {"name": "Breaking Benjamin"}]}):
            self.assertIs(artwork.in_catalog("Some Channel", "Starset & Breaking Benjamin - Monster (Lyrics)"), True)

    def test_offline_is_not_known_and_an_answer_is_kept(self):
        with mock.patch.object(artwork, "_search", side_effect=OSError("offline")):
            self.assertIsNone(artwork.in_catalog("A", "B"))
        with mock.patch.object(artwork, "_search", return_value=answers(("A", "B"))):
            self.assertIs(artwork.in_catalog("A", "B"), True)
        with mock.patch.object(artwork, "_search", side_effect=AssertionError("asked again")):
            self.assertIs(artwork.in_catalog("A", "B"), True)


if __name__ == "__main__":
    unittest.main()
