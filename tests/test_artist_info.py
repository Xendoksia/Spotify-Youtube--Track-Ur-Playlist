import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from playlist_tracker.music import artist_info, musicbrainz


class GenresTest(unittest.TestCase):
    def test_genres_come_from_wikidata_alone(self):
        with mock.patch.object(musicbrainz, "wikidata_item", return_value={"id": "Q1"}), \
                mock.patch.object(musicbrainz, "wikidata_genres", return_value=["alternative rock", "nu metal"]):
            self.assertEqual(artist_info._genres("mb"),
                             {"genres": ["alternative rock", "nu metal"], "genre_source": "wikidata"})
        # MusicBrainz's genres are its users' tags, non-commercial only: none rather than theirs
        with mock.patch.object(musicbrainz, "wikidata_item", return_value=None):
            self.assertEqual(artist_info._genres("mb"), {"genres": [], "genre_source": "wikidata"})

    def test_wikidata_unreachable_is_asked_again_rather_than_kept_as_none(self):
        with mock.patch.object(musicbrainz, "wikidata_item", side_effect=OSError("offline")):
            with self.assertRaises(OSError):
                artist_info._genres("mb")

    def test_genres_kept_from_musicbrainz_are_dropped_and_read_again(self):
        kept = {"artists": {"a": {"id": "mb", "genres": ["rock"], "genre_source": "musicbrainz"},
                            "b": {"id": "mb2", "genres": ["pop"], "genre_source": "wikidata"}}}
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "artist_info.json"
            path.write_text(json.dumps(kept), encoding="utf-8")
            with mock.patch.object(artist_info, "_cache", None), mock.patch.object(artist_info, "CACHE_PATH", path):
                facts = artist_info._load()["artists"]
        self.assertEqual(facts["a"], {"id": "mb"})
        self.assertTrue(artist_info._needs_genres(facts["a"]))
        self.assertFalse(artist_info._needs_genres(facts["b"]))
        self.assertFalse(artist_info._needs_genres({"missing": 1}))


if __name__ == "__main__":
    unittest.main()
