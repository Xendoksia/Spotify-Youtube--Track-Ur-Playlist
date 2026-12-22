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

    def test_after_a_dropped_connection_musicbrainz_is_left_alone_for_a_while(self):
        calls = []

        def fetch(*_):
            calls.append(1)
            raise ConnectionResetError("dropped")

        with mock.patch.object(musicbrainz, "fetch", side_effect=fetch), \
                mock.patch.object(musicbrainz.time, "sleep"), \
                mock.patch.object(musicbrainz, "_next", 0.0), \
                mock.patch.object(musicbrainz, "_closed_until", 0.0), \
                mock.patch.object(musicbrainz.time, "monotonic", return_value=100.0):
            with self.assertRaises(ConnectionResetError):
                musicbrainz.get("/artist/x")
            with self.assertRaises(musicbrainz.Unavailable):
                musicbrainz.get("/artist/y")
            self.assertEqual(len(calls), 1)

    def test_an_album_cover_found_on_wikidata_needs_no_musicbrainz_request(self):
        def entity(id_, name, **claims):
            return {"id": id_, "labels": {"en": {"value": name}},
                    "claims": {prop: [{"mainsnak": {"datavalue": {"value": value}}}] for prop, value in claims.items()}}

        def wikidata(**params):
            if params["action"] == "query":
                return {"query": {"search": [{"title": "Q2"}] if "P175" in params["srsearch"] else [{"title": "Q1"}]}}
            return {"entities": {"Q1": entity("Q1", "Linkin Park", P434="mb-artist"),
                                 "Q2": entity("Q2", "Meteora", P436="meteora", P175={"id": "Q1"})}}

        with mock.patch.object(musicbrainz, "_wikidata", side_effect=wikidata), \
                mock.patch.object(musicbrainz, "_front_cover", side_effect=lambda id_: f"cover/{id_}"), \
                mock.patch.object(musicbrainz, "get", side_effect=AssertionError("MusicBrainz asked")), \
                mock.patch.object(musicbrainz, "_artists", {}):
            self.assertEqual(musicbrainz.wikidata_cover(["Linkin Park"], "Meteora", artwork._same), "cover/meteora")

    def test_same_named_artists_are_told_apart_by_the_works_heard(self):
        def wikidata(**params):
            if params["action"] == "query":
                works = {"Q1": [{"title": "W1"}], "Q2": [{"title": "W2"}, {"title": "W3"}]}
                return {"query": {"search": works[params["srsearch"].rsplit("=", 1)[1]]}}
            names = {"W1": "Other Record", "W2": "Record", "W3": "Song"}
            return {"entities": {id_: {"labels": {"en": {"value": names[id_]}}} for id_ in params["ids"].split("|")}}

        with mock.patch.object(musicbrainz, "_wikidata", side_effect=wikidata):
            picked = musicbrainz.wikidata_by_works([{"id": "Q1"}, {"id": "Q2"}], {"record", "song"}, str.lower)
            nothing = musicbrainz.wikidata_by_works([{"id": "Q1"}, {"id": "Q2"}], {"elsewhere"}, str.lower)
        self.assertEqual(picked, {"id": "Q2"})
        self.assertIsNone(nothing)

    def test_a_track_list_comes_from_the_edition_played_or_else_the_earliest_release(self):
        releases = {"releases": [{"id": "late", "title": "Record", "date": "2010"},
                                 {"id": "deluxe", "title": "Record (Deluxe)", "date": "2005"},
                                 {"id": "first", "title": "Record", "date": "2003"}]}

        def get(path, **params):
            if path == "/release":
                return releases
            return {"media": [{"tracks": [{"title": f"{path} one", "length": 1000}]},
                              {"tracks": [{"title": f"{path} two", "length": None}]}]}

        with mock.patch.object(musicbrainz, "wikidata_release_groups", return_value=iter(["group"])), \
                mock.patch.object(musicbrainz, "get", side_effect=get):
            deluxe = musicbrainz.tracklist(["Band"], "Record", "Record (Deluxe)", artwork._same)
        with mock.patch.object(musicbrainz, "wikidata_release_groups", return_value=iter(["group"])), \
                mock.patch.object(musicbrainz, "get", side_effect=get):
            plain = musicbrainz.tracklist(["Band"], "Record", "Record", artwork._same)
        self.assertEqual(deluxe, [{"title": "/release/deluxe one", "ms": 1000}, {"title": "/release/deluxe two", "ms": 0}])
        self.assertEqual(plain[0]["title"], "/release/first one")

    def test_genre_names_drop_a_closing_music(self):
        self.assertEqual(musicbrainz.genre_name("Rock music"), "rock")
        self.assertEqual(musicbrainz.genre_name("Turkish pop music"), "turkish pop")
        self.assertEqual(musicbrainz.genre_name("nu metal"), "nu metal")
        self.assertEqual(musicbrainz.genre_name("music"), "")

    def test_an_artists_genres_are_ranked_by_its_works(self):
        def claim(genre, rank="normal"):
            return {"rank": rank, "mainsnak": {"datavalue": {"value": {"id": genre}}}}

        artist = {"id": "Q1", "claims": {"P136": [claim("hiphop"), claim("altrock"), claim("numetal"),
                                                  claim("old", "deprecated")]}}
        labels = {"hiphop": "hip-hop", "altrock": "alternative rock", "numetal": "nu metal", "old": "old"}

        def wikidata(**params):
            if params["action"] == "query":
                return {"query": {"search": [{"title": "W1"}, {"title": "W2"}]}}
            if params.get("props") == "claims":
                return {"entities": {"W1": {"claims": {"P136": [claim("altrock"), claim("numetal")]}},
                                     "W2": {"claims": {"P136": [claim("altrock")]}}}}
            return {"entities": {id_: {"labels": {"en": {"value": labels[id_]}}} for id_ in params["ids"].split("|")}}

        with mock.patch.object(musicbrainz, "_wikidata", side_effect=wikidata):
            self.assertEqual(musicbrainz.wikidata_genres(artist), ["alternative rock", "nu metal", "hip-hop"])


if __name__ == "__main__":
    unittest.main()
