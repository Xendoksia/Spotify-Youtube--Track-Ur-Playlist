import unittest
from datetime import date, datetime
from pathlib import Path
from unittest import mock

from playlist_tracker.api import releases as releases_api
from playlist_tracker.core import i18n, plan
from playlist_tracker.music import recommend, releases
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

if __name__ == "__main__":
    unittest.main()
