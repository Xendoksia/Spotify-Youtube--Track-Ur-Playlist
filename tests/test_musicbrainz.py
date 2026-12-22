import email.message
import unittest
import urllib.error
from unittest import mock

from playlist_tracker.music import artwork, musicbrainz


def group(id_, title, artist, kind="Album", secondary=None):
    return {"id": id_, "title": title, "primary-type": kind, "secondary-types": secondary or [],
            "artist-credit": [{"name": artist}]}


class MusicBrainzTest(unittest.TestCase):
    def test_a_phrase_is_quoted_with_the_search_characters_escaped(self):
        self.assertEqual(musicbrainz.quoted('AC/DC: "Live"'), '"AC\\/DC\\: \\"Live\\""')

    def test_deezer_is_off_unless_turned_on(self):
        with mock.patch.object(musicbrainz, "load_config", return_value={}):
            self.assertFalse(musicbrainz.deezer_on())
        with mock.patch.object(musicbrainz, "load_config", return_value={"DEEZER": "on"}):
            self.assertTrue(musicbrainz.deezer_on())

    def test_the_album_cover_comes_before_the_songs_other_releases(self):
        answers = {"/release-group": {"release-groups": [group("other", "Hybrid Theory", "Linkin Park"),
                                                          group("meteora", "Meteora", "Linkin Park")]}}
        with mock.patch.object(musicbrainz, "get", side_effect=lambda path, **_: answers[path]), \
                mock.patch.object(musicbrainz, "_front_cover", side_effect=lambda id_: f"cover/{id_}"):
            found = musicbrainz.cover_url(["Linkin Park"], "Meteora", ["Numb"], artwork._same)
        self.assertEqual(found, "cover/meteora")

    def test_without_the_album_the_earliest_album_with_the_song_is_taken_before_singles_and_compilations(self):
        recording = {"title": "Numb", "artist-credit": [{"name": "Linkin Park"}], "releases": [
            {"date": "2003-09-08", "release-group": group("single", "Numb", "Linkin Park", "Single")},
            {"date": "2002-01-01", "release-group": group("best", "Greatest", "Linkin Park", "Album", ["Compilation"])},
            {"date": "2003-03-25", "release-group": group("meteora", "Meteora", "Linkin Park")},
        ]}
        answers = {"/recording": {"recordings": [recording]}}
        with mock.patch.object(musicbrainz, "get", side_effect=lambda path, **_: answers[path]), \
                mock.patch.object(musicbrainz, "_front_cover", side_effect=lambda id_: f"cover/{id_}"):
            found = musicbrainz.cover_url(["Linkin Park"], "", ["Numb"], artwork._same)
        self.assertEqual(found, "cover/meteora")

    def test_another_artists_song_of_the_same_name_gives_no_cover(self):
        recording = {"title": "Numb", "artist-credit": [{"name": "U2"}],
                     "releases": [{"release-group": group("zooropa", "Zooropa", "U2")}]}
        with mock.patch.object(musicbrainz, "get", return_value={"recordings": [recording]}), \
                mock.patch.object(musicbrainz, "_front_cover", side_effect=lambda id_: f"cover/{id_}"):
            self.assertIsNone(musicbrainz.cover_url(["Linkin Park"], "", ["Numb"], artwork._same))

    def test_a_busy_server_holds_the_whole_queue_as_long_as_it_asks(self):
        headers = email.message.Message()
        headers["Retry-After"] = "5"
        busy = urllib.error.HTTPError("url", 503, "busy", headers, None)
        answers = [busy, {"ok": True}]

        def fetch(*_):
            answer = answers.pop(0)
            if isinstance(answer, Exception):
                raise answer
            return answer

        slept = []
        with mock.patch.object(musicbrainz, "fetch", side_effect=fetch), \
                mock.patch.object(musicbrainz.time, "sleep", side_effect=slept.append), \
                mock.patch.object(musicbrainz, "_next", 0.0), \
                mock.patch.object(musicbrainz.time, "monotonic", return_value=100.0):
            self.assertEqual(musicbrainz.get("/artist/x"), {"ok": True})
            # The next turn for everyone was pushed past the 5 seconds the server asked for
            self.assertGreaterEqual(musicbrainz._next, 105.0)
        self.assertEqual(slept, [5.0])


if __name__ == "__main__":
    unittest.main()
