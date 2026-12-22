import json
import unittest
from pathlib import Path
from unittest import mock

from playlist_tracker.music import artwork, musicbrainz

# Video titles and what the rules make of them, shared with the phone's Dart and Kotlin tests
TITLES = json.loads((Path(__file__).parent / "video_titles.json").read_text(encoding="utf-8"))


def answers(*rows):
    return [{"artist": {"name": artist}, "title": title} for artist, title in rows]


class CatalogTest(unittest.TestCase):
    def setUp(self):
        artwork._catalog.clear()
        artwork._under_main.clear()
        artwork._renamed.clear()
        # The rules, read through Deezer's answers (the free catalog's are shaped alike, MusicBrainzCatalogTest)
        deezer = mock.patch.object(musicbrainz, "deezer_on", return_value=True)
        deezer.start()
        self.addCleanup(deezer.stop)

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
        # The cases the phone's catalog_test.dart checks too
        for title, pairs in TITLES["title_pairs"]:
            with self.subTest(title=title):
                self.assertEqual([list(pair) for pair in artwork._title_pairs(title)], pairs)
        for title, pairs in TITLES["title_songs"]:
            with self.subTest(title=title):
                self.assertEqual([list(pair) for pair in artwork._title_songs(title)], pairs)

    def test_a_channels_take_on_a_song_its_title_gives_to_another_artist_is_not_counted(self):
        def search(path, query):
            if "Boris" in query:
                return answers(("Boris Harizanov", "Bring Me To Life (EPIC VERSION)"))
            return answers(("Evanescence", "Bring Me To Life")) if "EVANESCENCE" in query.upper() else []
        with mock.patch.object(artwork, "_search", side_effect=search):
            self.assertIs(artwork.in_catalog("Boris Harizanov", "EVANESCENCE - BRING ME TO LIFE (EPIC VERSION)"), False)
            # Without the artist in the title, the channel has only its take and not the song itself
            self.assertIs(artwork.in_catalog("Boris Harizanov", "Bring Me To Life (Epic Version)"), False)

    def test_a_cover_band_uploading_another_artists_song_under_its_name_is_not_counted(self):
        def search(path, query):
            if "Halocene" in query:
                return answers(("Halocene", "Numb"))
            return answers(("Linkin Park", "Numb")) if "Linkin" in query else []
        with mock.patch.object(artwork, "_search", side_effect=search):
            self.assertIs(artwork.in_catalog("Halocene", "Linkin Park - Numb"), False)

    def test_the_artists_own_live_take_counts_when_the_artist_has_the_song_too(self):
        with mock.patch.object(artwork, "_search", return_value=answers(
                ("Linkin Park", "Numb (Live)"), ("Linkin Park", "Numb"))):
            self.assertIs(artwork.in_catalog("Linkin Park", "Numb (Live in Texas)"), True)
        artwork._catalog.clear()
        with mock.patch.object(artwork, "_search", return_value=answers(("Linkin Park", "Numb"))):
            self.assertIs(artwork.in_catalog("Linkin Park", "Numb (Live in Texas)"), False)

    def test_a_deezer_track_noted_as_a_cover_or_karaoke_is_not_the_song(self):
        with mock.patch.object(artwork, "_search", return_value=answers(
                ("Sing King", "Numb (Karaoke Version)"), ("Sing King", "Numb (Linkin Park Cover)"))):
            self.assertIs(artwork.in_catalog("Sing King", "Numb (Karaoke Version)"), False)
            self.assertIs(artwork.in_catalog("Sing King", "Numb"), False)
        # A song whose own name has the word is still the song
        with mock.patch.object(artwork, "_search", return_value=answers(("Bruce Springsteen", "Cover Me"))):
            self.assertIs(artwork.in_catalog("Bruce Springsteen", "Cover Me"), True)

    def test_a_song_named_after_by_counts(self):
        with mock.patch.object(artwork, "_search", side_effect=lambda path, query: answers(("Linkin Park", "Numb"))
                               if "Linkin" in query else []):
            self.assertIs(artwork.in_catalog("Some Channel", "Numb by Linkin Park"), True)
        self.assertEqual(artwork.catalog_names("Some Channel", "Numb by Linkin Park"), ("Linkin Park", "Numb"))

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



def recording(title, *artists, note=""):
    return {"id": title, "title": title, "disambiguation": note,
            "artist-credit": [{"name": artist, "joinphrase": " & " if index < len(artists) - 1 else ""}
                              for index, artist in enumerate(artists)]}


class MusicBrainzCatalogTest(unittest.TestCase):
    """The same rules with MusicBrainz's recordings, which the free catalog check reads when Deezer is off."""

    def setUp(self):
        artwork._catalog.clear()
        artwork._under_main.clear()
        artwork._renamed.clear()
        deezer = mock.patch.object(musicbrainz, "deezer_on", return_value=False)
        deezer.start()
        self.addCleanup(deezer.stop)

    def ask(self, recordings, artist, name):
        with mock.patch.object(musicbrainz, "get", side_effect=lambda path, **params: {
                "recordings": [r for r in recordings if r["artist-credit"][0]["name"].lower()
                               in params["query"].lower()]}):
            return artwork.in_catalog(artist, name)

    def test_the_artists_recording_counts_and_another_artists_does_not(self):
        self.assertIs(self.ask([recording("Monster", "Starset")], "Starset", "Monster (Official Video)"), True)
        artwork._catalog.clear()
        self.assertIs(self.ask([recording("Monster", "Skillet")], "Starset", "Monster"), False)

    def test_a_live_take_counts_only_when_musicbrainz_has_it_and_the_song_itself(self):
        songs = [recording("Numb", "Linkin Park"), recording("Numb", "Linkin Park", note="live, 2003-06-01")]
        self.assertIs(self.ask(songs, "Linkin Park", "Numb (Live)"), True)
        artwork._catalog.clear()
        self.assertIs(self.ask([recording("Numb", "Linkin Park")], "Linkin Park", "Numb (Live)"), False)

    def test_two_artists_in_a_title_count_only_when_both_are_credited(self):
        self.assertIs(self.ask([recording("Numb", "Linkin Park")], "Mashup Channel", "Linkin Park & Eminem - NUMB"),
                      False)
        artwork._catalog.clear()
        self.assertIs(self.ask([recording("Monster", "Starset", "Breaking Benjamin")], "Some Channel",
                               "Starset & Breaking Benjamin - Monster (Lyrics)"), True)

    def test_a_cover_channel_is_not_counted(self):
        self.assertIs(self.ask([recording("Numb", "Linkin Park")], "Cover Channel", "Numb (Linkin Park Cover)"), False)

    def test_musicbrainz_left_alone_for_a_while_leaves_the_song_unknown(self):
        with mock.patch.object(musicbrainz, "get", side_effect=musicbrainz.Unavailable("resting")):
            self.assertIsNone(artwork.in_catalog("A", "B"))


if __name__ == "__main__":
    unittest.main()
