import unittest
from unittest import mock

from playlist_tracker.api import sections
from playlist_tracker.core import i18n
from playlist_tracker.music import years


class YearsTest(unittest.TestCase):
    def test_live_recordings_are_told_apart(self):
        self.assertTrue(years._live("One (Live)"))
        self.assertTrue(years._live("Live Sh*t: Binge & Purge"))
        self.assertFalse(years._live("Oliver delivers"))

    def test_versions_of_a_song_share_one_key(self):
        self.assertEqual(years.song_key("Metallica", "One - Remastered"), years.song_key("Metallica", "One"))
        self.assertEqual(years.song_key("Pera, Işıl Ayman", "Uyanmayalım"), years.song_key("Pera", "Uyanmayalım"))

    def test_the_earliest_album_year_and_singles_only_without_albums(self):
        found = [{"artist": {"name": "Band"}, "title": "Song", "album": {"id": 1, "title": "Single"}},
                 {"artist": {"name": "Band"}, "title": "Song", "album": {"id": 2, "title": "Album"}},
                 {"artist": {"name": "Band"}, "title": "Song (Live)", "album": {"id": 3, "title": "Live"}},
                 {"artist": {"name": "Band"}, "title": "Song", "album": {"id": 4, "title": "Hits"}}]
        albums = {1: {"record_type": "single", "release_date": "1994-01-01"},
                  2: {"record_type": "album", "release_date": "2005-09-01"},
                  3: {"record_type": "album", "release_date": "1990-01-01"},
                  4: {"record_type": "compile", "release_date": "1999-01-01"}}
        with mock.patch.object(years, "_deezer_search", return_value=found), \
                mock.patch.object(years.artwork, "_get", side_effect=lambda url: albums[int(url.rsplit("/", 1)[1])]):
            self.assertEqual(years._deezer_year("Band", "Song"), 2005)

    def test_decade_names_follow_the_language(self):
        i18n.set_language("tr")
        self.assertEqual((sections.decade_name(1980), sections.decade_name(1990), sections.decade_name(2010)),
                         ("80'ler", "90'lar", "2010'lar"))
        self.assertEqual((sections.decade_name(1980, of=True), sections.decade_name(2010, of=True)),
                         ("80'lerin", "2010'ların"))
        self.assertEqual((sections.age_when("month", 0), sections.age_when("week", 1), sections.age_when("all", 0)),
                         ("this_month", "that_week", "all"))
        i18n.set_language("en")
        self.assertEqual(sections.decade_name(2000), "2000s")


if __name__ == "__main__":
    unittest.main()
