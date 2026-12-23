import unittest
from datetime import date, datetime
from pathlib import Path
from unittest import mock

from playlist_tracker.api import releases as releases_api
from playlist_tracker.core import i18n, plan
from playlist_tracker.music import listenbrainz, musicbrainz, recommend, releases
from tests.test_listening import ListeningTestCase

TODAY = date(2026, 12, 5)


def deezer(albums: dict[str, list[dict]], tracks: dict[int, list[str]]):
    """A fake Deezer: artists by name with their releases, and each release's songs."""
    def get(url: str):
        if "/search/artist" in url:
            name = next(n for n in albums if n.replace(" ", "+") in url or n.replace(" ", "%20") in url)
            return {"data": [{"id": 100 + list(albums).index(name), "name": name, "nb_fan": 10}]}
        if "/albums" in url:
            artist = list(albums)[int(url.split("/artist/")[1].split("/")[0]) - 100]
            return {"data": albums[artist]}
        album_id = int(url.split("/album/")[1].split("/")[0])
        return {"data": [{"title": title} for title in tracks.get(album_id, [])]}
    return get


def release(album_id: int, title: str, day: str, kind: str = "album") -> dict:
    return {"id": album_id, "title": title, "release_date": day, "record_type": kind,
            "cover_big": f"https://cdn/{album_id}.jpg"}


class ReleasesTestCase(ListeningTestCase):
    def setUp(self):
        super().setUp()
        for module, name in ((releases, "releases.json"), (recommend, "related.json")):
            patcher = mock.patch.object(module, "CACHE_PATH", Path(self._folder.name) / name)
            patcher.start()
            self.addCleanup(patcher.stop)
            module._cache = None
            self.addCleanup(setattr, module, "_cache", None)
        # Deezer on, as most of these tests ask the fake Deezer: FreeReleasesTest turns it off
        patcher = mock.patch.object(musicbrainz, "deezer_on", return_value=self.deezer_on)
        patcher.start()
        self.addCleanup(patcher.stop)
        # No artist's MusicBrainz id known unless a test says so
        patcher = mock.patch.object(releases, "_known_id", lambda artist: self.known_ids.get(artist["name"]))
        patcher.start()
        self.addCleanup(patcher.stop)

    deezer_on = True
    known_ids: dict[str, str] = {}

    def plays(self, artist: str, songs: list[str], times: int):
        for i in range(times):
            self.play(artist, songs[i % len(songs)], f"2026-11-{1 + i:02d} 10:00")


class FollowedArtistsTest(ReleasesTestCase):
    def test_an_artist_counts_from_five_plays_of_two_songs(self):
        self.plays("Starset", ["Monster", "Ricochet"], 5)
        self.plays("Once Only", ["Same"], 9)
        self.plays("Few", ["One", "Two"], 4)
        self.assertEqual([a["name"] for a in releases.artists(self.db)], ["Starset"])
        self.assertEqual(releases.artists(self.db)[0]["rank"], 2)

    def test_versions_of_earlier_records(self):
        for title in ("The Open Door (Deluxe Edition)", "Lithium (Remastered 2026)", "From Zero: A Cappellas",
                      "Papercuts: Instrumentals", "Meteora 20th Anniversary Edition"):
            self.assertTrue(releases.is_version(title), title)
        for title in ("Unshatter Film Soundtrack (Live in São Paulo)", "r e v e l a t 1 0 n s", "Through The White"):
            self.assertFalse(releases.is_version(title), title)


class ReleasesTest(ReleasesTestCase):
    def setUp(self):
        super().setUp()
        self.plays("Starset", ["Monster", "Voyager"], 6)
        self.get = deezer({"Starset": [
            release(1, "Revelations", "2026-12-04"),
            release(2, "Voyager", "2026-11-13", "single"),
            release(3, "Other Single", "2026-11-20", "single"),
            release(4, "Old Album (Deluxe Edition)", "2026-11-10"),
            release(5, "Too Old", "2026-10-01", "single"),
            release(6, "Next", "2027-03-19"),
        ]}, {1: ["Voyager", "Intro"], 2: ["Voyager"], 3: ["Other Single"], 4: ["Monster"]})

    def found(self):
        self.assertTrue(releases.refresh(TODAY, self.get, self.db))
        return releases.releases(TODAY, self.db)

    def test_singles_on_an_album_go_into_it_and_versions_stay_apart(self):
        found = self.found()
        self.assertEqual([r["title"] for r in found["out"]], ["Revelations", "Other Single"])
        self.assertEqual(found["out"][0]["singles"], 1)
        self.assertEqual([r["title"] for r in found["versions"]], ["Old Album (Deluxe Edition)"])
        self.assertEqual([r["title"] for r in found["coming"]], ["Next"])

    def test_a_release_is_heard_when_one_of_its_songs_was_played(self):
        found = self.found()
        self.assertTrue(found["out"][0]["heard"])
        self.assertFalse(found["out"][1]["heard"])
        self.assertEqual(found["out"][0]["first_track"], "Voyager")

    def test_lookups_are_kept_for_a_day(self):
        self.found()
        self.assertFalse(releases.needs_refresh(self.db))
        self.assertFalse(releases.refresh(TODAY, self.get, self.db))
        self.assertEqual(releases.cover_url("1"), "https://cdn/1.jpg")

    def page(self, plan_name: str) -> dict:
        """The section's page from the fake lookups, on a plan."""
        self.found()
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)
        artists, found = releases.artists, releases.releases
        with mock.patch.object(releases, "artists", lambda db_path=None: artists(self.db)),                 mock.patch.object(releases, "needs_refresh", lambda db_path=None: False),                 mock.patch.object(releases, "releases", lambda today=None, db_path=None: found(today, self.db)),                 mock.patch.object(plan, "limits", lambda chosen=None: plan.LIMITS[plan_name]):
            return releases_api.page(lambda: None, TODAY)

    def test_the_page_leads_with_the_week_s_album_and_counts_down_the_coming_ones(self):
        page = self.page(plan.PREMIUM)
        self.assertEqual(page["hero"]["title"], "Revelations")
        self.assertEqual(page["hero"]["caption"], "Out yesterday · Album · 2 songs")
        self.assertEqual([g["title"] for g in page["groups"]], ["November"])
        self.assertEqual(page["coming"][0]["days_left"], 104)
        self.assertEqual(len(page["calendar"]), 3)

    def test_without_premium_the_coming_months_after_the_next_one_are_locked(self):
        page = self.page(plan.FREE)
        self.assertEqual(page["coming"], [])
        self.assertIn("1 more coming later", page["locked_ahead"])
        self.assertIsNone(page["locked_artists"])


    def alerted(self, config: dict, now: datetime) -> str | None:
        """The release notification's text on a day, with the fake lookups and a config held in memory."""
        if not getattr(self, "_looked_up", False):
            self.found()
            self._looked_up = True
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)
        artists, alerts = releases.artists, releases.alerts
        with mock.patch.object(releases, "artists", lambda db_path=None: artists(self.db)),                 mock.patch.object(releases, "refresh", lambda today=None: False),                 mock.patch.object(releases, "alerts",
                                  lambda since, today, watched: alerts(since, today, watched, self.db)),                 mock.patch.object(releases_api, "load_config", lambda: dict(config)),                 mock.patch.object(releases_api, "save_config", config.update),                 mock.patch.object(plan, "limits", lambda chosen=None: plan.LIMITS[plan.PREMIUM]):
            return releases_api.alert(now)

    def test_a_release_of_an_artist_played_most_is_told_of_once_on_its_day_from_ten(self):
        config: dict = {}
        self.assertIsNone(self.alerted(config, datetime(2026, 12, 4, 9)))
        self.assertEqual(self.alerted(config, datetime(2026, 12, 4, 11)), "Starset put out a new album: Revelations")
        self.assertEqual(config["RELEASES_ALERTED"], "2026-12-04")
        self.assertIsNone(self.alerted(config, datetime(2026, 12, 4, 15)))

    def test_a_release_asked_for_leaves_the_list_once_told_of(self):
        config = {"RELEASES_WATCH": [{"id": "1", "title": "Revelations", "artist": "Starset", "date": "2026-12-04"}],
                  "RELEASES_ALERTED": "2026-12-03"}
        with mock.patch.object(releases, "ALERT_ARTISTS", 0):
            self.assertEqual(self.alerted(config, datetime(2026, 12, 4, 11)), "Starset put out a new album: Revelations")
        self.assertEqual(config["RELEASES_WATCH"], [])

    def test_asking_for_a_notification_needs_premium(self):
        config: dict = {}
        with mock.patch.object(releases_api, "load_config", lambda: dict(config)),                 mock.patch.object(releases_api, "save_config", config.update):
            with mock.patch.object(plan, "limits", lambda chosen=None: plan.LIMITS[plan.FREE]):
                self.assertEqual(releases_api.watch({"id": "6", "watch": True}, TODAY), {"ok": False, "locked": True})
            with mock.patch.object(plan, "limits", lambda chosen=None: plan.LIMITS[plan.PREMIUM]):
                releases_api.watch({"id": "6", "title": "Next", "artist": "Starset", "date": "2027-03-19",
                                    "watch": True}, TODAY)
        self.assertEqual([w["id"] for w in config["RELEASES_WATCH"]], ["6"])


def fresh(release_id: int, title: str, day: str, kind: str = "Album", credit: str = "Starset",
          artists: tuple[str, ...] = ("starset-id",)) -> dict:
    """A release as ListenBrainz's fresh releases list it."""
    return {"release_group_mbid": str(release_id), "release_mbid": f"r{release_id}", "release_name": title,
            "release_date": day, "release_group_primary_type": kind, "artist_credit_name": credit,
            "artist_mbids": list(artists), "caa_id": release_id, "caa_release_mbid": f"r{release_id}"}


class FreeReleasesTest(ReleasesTest):
    """Every test of ReleasesTest again without Deezer: the same releases from ListenBrainz's fresh releases, their
    songs from MusicBrainz."""

    deezer_on = False

    def setUp(self):
        super().setUp()
        self.listed = [
            fresh(1, "Revelations", "2026-12-04"),
            fresh(2, "Voyager", "2026-11-13", "Single"),
            fresh(3, "Other Single", "2026-11-20", "Single"),
            fresh(4, "Old Album (Deluxe Edition)", "2026-11-10"),
            fresh(6, "Next", "2027-03-19"),
            # Another edition of the album, later: one per release group, the earliest
            {**fresh(1, "Revelations", "2026-12-11"), "release_mbid": "r1b"},
            # Of other artists: a same named one is taken by name alone, a collaboration led by another is not
            fresh(7, "Broadcast", "2026-12-01", "Broadcast"),
            fresh(8, "Their Song", "2026-12-02", "Single", "Another feat. Starset", ("another-id", "starset-id")),
        ]
        self.titles = {"r1": ["Voyager", "Intro"], "r2": ["Voyager"], "r3": ["Other Single"], "r4": ["Monster"]}
        self.asked: list[str] = []

        def zipped(url: str, params: dict):
            self.asked.append(url)
            return {"payload": {"releases": self.listed}}

        def titles(release_id: str):
            self.asked.append(release_id)
            return self.titles[release_id]

        self.far = [{"id": "far1", "title": "Far Away", "type": "album", "date": "2027-03-19", "credit": "Starset",
                     "artists": ["starset-id"]},
                    {"id": "far2", "title": "Someone Else's", "type": "album", "date": "2027-03-20",
                     "credit": "Someone Else", "artists": ["else-id"]}]
        self.far_asked: list[tuple] = []

        def coming(ids, names, first, last):
            self.far_asked.append((tuple(ids), tuple(names), first, last))
            return self.far

        for module, name, fake in ((listenbrainz, "_get_zipped", zipped), (musicbrainz, "release_titles", titles),
                                   (musicbrainz, "coming_releases", coming),
                                   # Without Premium unless a test says so: only ListenBrainz's list
                                   (releases, "_far_wanted", lambda: self.far_wanted)):
            patcher = mock.patch.object(module, name, fake)
            patcher.start()
            self.addCleanup(patcher.stop)

    far_wanted = False

    def test_with_premium_the_coming_ones_further_ahead_come_from_musicbrainz_once_a_day(self):
        self.far_wanted = True
        found = self.found()
        self.assertEqual([r["title"] for r in found["coming"]], ["Next", "Far Away"])
        # One search for the followed artists, by name as no id is known, from the 31st day to the 150th
        self.assertEqual(self.far_asked, [((), ("Starset",), "2027-01-05", "2027-05-04")])
        self.assertFalse(releases.needs_refresh(self.db))
        releases.refresh(TODAY, self.get, self.db)
        self.assertEqual(len(self.far_asked), 1)

    def test_without_premium_no_search_is_made(self):
        self.found()
        self.assertEqual(self.far_asked, [])
        self.assertFalse(releases.needs_refresh(self.db))

    def test_a_far_search_that_fails_leaves_the_list_and_is_tried_again(self):
        self.far_wanted = True
        with mock.patch.object(musicbrainz, "coming_releases", side_effect=musicbrainz.Unavailable("busy")):
            self.assertTrue(releases.refresh(TODAY, self.get, self.db))
        self.assertIn("Revelations", [r["title"] for r in releases.releases(TODAY, self.db)["out"]])
        self.assertTrue(releases.needs_refresh(self.db))

    def test_lookups_are_kept_for_a_day(self):
        self.found()
        self.assertFalse(releases.needs_refresh(self.db))
        asked = len(self.asked)
        self.assertFalse(releases.refresh(TODAY, self.get, self.db))
        self.assertEqual(len(self.asked), asked)
        self.assertEqual(releases.cover_url("1"), "https://coverartarchive.org/release/r1/1-500.jpg")
        # One list for every artist, and the songs of the four out, once each
        self.assertEqual(self.asked.count(listenbrainz.FRESH_URL), 1)
        self.assertEqual(sorted(a for a in self.asked if a != listenbrainz.FRESH_URL), ["r1", "r2", "r3", "r4"])

    def test_an_artist_whose_id_is_known_takes_only_its_own_releases(self):
        self.listed.append(fresh(9, "Same Name's Album", "2026-12-03", artists=("other-starset-id",)))
        self.known_ids = {"Starset": "starset-id"}
        self.titles["r9"] = ["Elsewhere"]
        self.assertNotIn("Same Name's Album", [r["title"] for r in self.found()["out"]])
        self.known_ids = {}
        releases._cache = None
        releases.CACHE_PATH.unlink()
        self.assertIn("Same Name's Album", [r["title"] for r in self.found()["out"]])

    def test_a_release_two_artists_share_is_the_first_one_s(self):
        self.listed.append(fresh(10, "Together", "2026-12-03", "Single", "Starset & Sega Bodega",
                                 ("starset-id", "sega-id")))
        self.titles["r10"] = ["Together"]
        self.assertIn("Together", [r["title"] for r in self.found()["out"]])
        self.assertEqual(releases.lead_names("Simon & Garfunkel"), ["simon & garfunkel", "simon"])
        self.assertEqual(releases.lead_names("Another feat. Starset"), ["another"])

    def test_a_failed_lookup_keeps_the_songs_found_and_is_tried_again(self):
        def busy(release_id: str):
            if release_id == "r3":
                raise musicbrainz.Unavailable("busy")
            self.asked.append(release_id)
            return self.titles[release_id]
        with mock.patch.object(musicbrainz, "release_titles", busy):
            self.assertFalse(releases.refresh(TODAY, self.get, self.db))
        self.assertTrue(releases.needs_refresh(self.db))
        self.asked.clear()
        self.found()
        self.assertEqual(sorted(a for a in self.asked if a != listenbrainz.FRESH_URL), ["r3", "r4"])


if __name__ == "__main__":
    unittest.main()
