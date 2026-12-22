import unittest
from unittest import mock

from playlist_tracker.music import artist_info, musicbrainz

DETAILS = {"genres": [{"name": "nu metal", "count": 5}, {"name": "rock", "count": 9}, {"name": "pop", "count": 0}]}


class GenresTest(unittest.TestCase):
    def test_wikidatas_genres_come_first(self):
        with mock.patch.object(musicbrainz, "wikidata_item", return_value={"id": "Q1"}), \
                mock.patch.object(musicbrainz, "wikidata_genres", return_value=["alternative rock", "nu metal"]):
            self.assertEqual(artist_info._genres("mb", DETAILS),
                             {"genres": ["alternative rock", "nu metal"], "genre_source": "wikidata"})

    def test_without_wikidata_genres_musicbrainz_votes_are_taken(self):
        with mock.patch.object(musicbrainz, "wikidata_item", return_value=None):
            self.assertEqual(artist_info._genres("mb", DETAILS),
                             {"genres": ["rock", "nu metal"], "genre_source": "musicbrainz"})
        with mock.patch.object(musicbrainz, "wikidata_item", side_effect=OSError("offline")):
            self.assertEqual(artist_info._genres("mb", DETAILS)["genre_source"], "musicbrainz")

    def test_facts_kept_from_before_wikidata_get_their_genres_read_again(self):
        self.assertTrue(artist_info._needs_genres({"id": "mb", "genres": ["rock"]}))
        self.assertFalse(artist_info._needs_genres({"id": "mb", "genres": ["rock"], "genre_source": "wikidata"}))
        self.assertFalse(artist_info._needs_genres({"missing": 1}))
        # Kept genres stay when a refresh finds none on Wikidata, as MusicBrainz is not asked again
        with mock.patch.object(musicbrainz, "wikidata_item", return_value=None):
            self.assertEqual(artist_info._genres("mb", None), {"genre_source": "musicbrainz"})


if __name__ == "__main__":
    unittest.main()
