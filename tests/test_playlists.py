import os
import tempfile
import types
import unittest
from datetime import datetime, timedelta
from pathlib import Path
from unittest import mock

from playlist_tracker.core import i18n, plan
from playlist_tracker.core.errors import TrackerError
from playlist_tracker.playlists import auto_check, history, spotify, youtube


def track(key: str, playable: bool = True, name: str | None = None) -> dict:
    return {"key": key, "uri": f"uri:{key}", "name": name or key.upper(), "artist": "Artist", "album": "Album",
            "added_at": "2026-10-01T10:00:00Z", "added_by": "", "playable": int(playable)}


class FakeClient:
    """A playlist service whose playlist holds whatever the test puts in tracks."""

    def __init__(self):
        self.tracks: list[dict] = []

    def playlist_name(self, playlist_id):
        return "My list"

    def playlist_tracks(self, playlist_id):
        return [dict(t) for t in self.tracks]


class DatabaseTestCase(unittest.TestCase):
    def setUp(self):
        self._folder = tempfile.TemporaryDirectory()
        self.addCleanup(self._folder.cleanup)
        self.db = Path(self._folder.name) / "history.db"
        self.client = FakeClient()

    def check(self):
        return history.check_playlist(self.client, "p1", self.db)


class CheckPlaylistTest(DatabaseTestCase):
    def test_first_check_records_a_snapshot_only(self):
        self.client.tracks = [track("a"), track("b", playable=False)]
        result = self.check()
        self.assertTrue(result["first_check"])
        self.assertEqual((result["added"], result["removed"]), ([], []))
        self.assertEqual([t["key"] for t in result["unavailable"]], ["b"])
        [event] = history.get_events(None, self.db)
        self.assertEqual(event["event"], history.EVENT_INITIAL)

    def test_changes_between_checks(self):
        self.client.tracks = [track("a"), track("b"), track("c", playable=False)]
        self.check()
        self.client.tracks = [track("a", playable=False), track("c"), track("d")]
        result = self.check()
        self.assertFalse(result["first_check"])
        self.assertEqual([t["key"] for t in result["added"]], ["d"])
        self.assertEqual([t["key"] for t in result["removed"]], ["b"])
        self.assertEqual([t["key"] for t in result["unplayable"]], ["a"])
        self.assertEqual([t["key"] for t in result["playable_again"]], ["c"])
        events = {(e["event"], e["name"]) for e in history.get_events(None, self.db)}
        self.assertTrue({(history.EVENT_ADDED, "D"), (history.EVENT_REMOVED, "B"),
                         (history.EVENT_UNPLAYABLE, "A"), (history.EVENT_PLAYABLE, "C")} <= events)

    def test_no_changes(self):
        self.client.tracks = [track("a")]
        self.check()
        result = self.check()
        self.assertFalse(any(result[k] for k in ("added", "removed", "unplayable", "playable_again")))

    def test_an_unplayable_track_keeps_its_last_known_name(self):
        # YouTube replaces the title of a deleted video with "Deleted video"
        self.client.tracks = [track("a", name="Real title")]
        self.check()
        self.client.tracks = [track("a", playable=False, name="Deleted video")]
        result = self.check()
        self.assertEqual(result["unplayable"][0]["name"], "Real title")

    def test_tracking_and_summaries(self):
        history.set_tracked("p1", "My list", True, self.db)
        history.set_tracked("p2", "Other", False, self.db)
        self.assertEqual([p["playlist_id"] for p in history.tracked_playlists(self.db)], ["p1"])
        self.client.tracks = [track("a"), track("b")]
        self.check()
        self.client.tracks = [track("a")]
        self.check()
        summary = history.playlist_summaries(self.db)["p1"]
        self.assertEqual(summary["tracks"], 1)
        self.assertEqual(summary["changes"], {history.EVENT_REMOVED: 1})

    def test_export_csv(self):
        self.client.tracks = [track("a")]
        self.check()
        self.client.tracks = []
        self.check()
        path = Path(self._folder.name) / "history.csv"
        self.assertEqual(history.export_csv(str(path), self.db), 2)
        self.assertIn("URI", path.read_text(encoding="utf-8-sig").splitlines()[0])


class PlaylistLinkTest(unittest.TestCase):
    def test_spotify_links(self):
        playlist_id = "37i9dQZF1DXcBWIGoYBM5M"
        for link in (f"https://open.spotify.com/playlist/{playlist_id}?si=abc", f"spotify:playlist:{playlist_id}",
                     playlist_id):
            self.assertEqual(spotify.parse_playlist_id(link), playlist_id)
        with self.assertRaises(TrackerError):
            spotify.parse_playlist_id("https://open.spotify.com/album/xyz")

    def test_youtube_links(self):
        playlist_id = "PLMNGvg2CMabcdefghijklmnop"
        self.assertEqual(youtube.parse_playlist_id(f"https://www.youtube.com/playlist?list={playlist_id}"),
                         playlist_id)
        self.assertEqual(youtube.parse_playlist_id(f"https://www.youtube.com/watch?v=x&list={playlist_id}"),
                         playlist_id)
        with self.assertRaises(TrackerError):
            youtube.parse_playlist_id("https://www.youtube.com/watch?v=dQw4w9WgXcQ")


class AutoCheckTest(DatabaseTestCase):
    def setUp(self):
        super().setUp()
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, None)

        class LoginRequired(TrackerError):
            pass

        self.service = types.SimpleNamespace(__name__="tests.spotify", DB_PATH=self.db, connect=lambda: self.client,
                                             LoginRequired=LoginRequired)
        self.notes: list[str] = []
        self.checked: list[tuple] = []
        # Without Premium: a check a day, the first three playlists
        patches = [mock.patch.object(auto_check, "SERVICES", (self.service,)),
                   mock.patch.object(auto_check, "load_config", lambda: {"AUTO_CHECK": "24h"}),
                   mock.patch.dict(os.environ, {plan.FORCED_ENV: plan.FREE})]
        for patch in patches:
            patch.start()
            self.addCleanup(patch.stop)
        self.checker = auto_check.AutoChecker(self.notes.append, lambda s, r: self.checked.append((s, r)))
        history.set_tracked("p1", "My list", True, self.db)

    def make_due(self):
        long_ago = (datetime.now().astimezone() - timedelta(days=2)).isoformat(timespec="seconds")
        with history.open_db(self.db) as db:
            db.execute("UPDATE playlists SET last_checked = ?", (long_ago,))

    def test_never_checked_playlist_is_checked_without_a_notification(self):
        self.client.tracks = [track("a")]
        self.checker.look()
        self.assertEqual(len(self.checked), 1)
        self.assertEqual(self.notes, [], "a first snapshot is nothing to report")

    def test_not_checked_again_before_the_interval(self):
        self.client.tracks = [track("a")]
        self.checker.look()
        self.checker.look()
        self.assertEqual(len(self.checked), 1)

    def test_removed_and_unplayable_tracks_are_reported(self):
        self.client.tracks = [track("a"), track("b"), track("c")]
        self.checker.look()
        self.make_due()
        self.client.tracks = [track("a", playable=False), track("c"), track("d")]
        self.checker.look()
        self.assertEqual(self.notes, ["Spotify\nMy list: 1 removed, 1 became unplayable"])

    def test_added_tracks_alone_are_not_reported(self):
        self.client.tracks = [track("a")]
        self.checker.look()
        self.make_due()
        self.client.tracks = [track("a"), track("b")]
        self.checker.look()
        self.assertEqual(self.notes, [])
        self.assertEqual(len(self.checked), 2)

    def test_logged_out_service_waits_and_stays_quiet(self):
        def logged_out():
            raise self.service.LoginRequired("log in")
        self.client.playlist_name = lambda playlist_id: logged_out()
        wait = self.checker.look()
        self.assertEqual((self.notes, self.checked), ([], []))
        self.assertGreater(wait, 0)
        self.assertIn("spotify", self.checker._failed)

    def test_turned_off(self):
        with mock.patch.object(auto_check, "load_config", lambda: {"AUTO_CHECK": "off"}):
            self.checker.look()
        self.assertEqual(self.checked, [])

    def test_long_notifications_are_shortened(self):
        results = [{"name": f"List {i}", "first_check": False, "removed": [{}], "unplayable": [],
                    "playable_again": []} for i in range(6)]
        lines = auto_check.notification("Spotify", results).splitlines()
        self.assertEqual(lines[0], "Spotify")
        self.assertEqual(len(lines), 1 + auto_check.NOTIFY_PLAYLISTS)
        self.assertEqual(lines[-1], "and 3 more playlists")


if __name__ == "__main__":
    unittest.main()


class PlaylistCardsTest(DatabaseTestCase):
    """The playlists page of the desktop app (api/playlists.py)."""

    def setUp(self):
        super().setUp()
        import dataclasses
        from playlist_tracker.api import playlists as api
        from playlist_tracker.playlists.services import SPOTIFY
        service = dataclasses.replace(SPOTIFY, db_path=self.db)
        for patch in (mock.patch.object(api, "SERVICES", (service,)), mock.patch.object(api, "load_config", dict)):
            patch.start()
            self.addCleanup(patch.stop)
        self.api = api

    def test_a_playlist_added_by_link_keeps_its_card_untracked_after_a_restart(self):
        history.set_tracked("p1", "My list", True, self.db)
        # A new run has loaded nothing from the account: the playlist is known only from the database
        page = self.api.Playlists(lambda *args, **kwargs: None).toggle("Spotify", "p1")
        self.assertEqual([(card["id"], card["tracked"]) for card in page["playlists"]], [("p1", False)])
        page = self.api.Playlists(lambda *args, **kwargs: None).toggle("Spotify", "p1")
        self.assertEqual([(card["id"], card["tracked"]) for card in page["playlists"]], [("p1", True)])


class TrackingPageTest(PlaylistCardsTest):
    """The one page for both services (api/playlists.py tracking)."""

    def setUp(self):
        super().setUp()
        self.page = self.api.Playlists(lambda *args, **kwargs: None)
        self.page.find_in_background = lambda force=False: None

    def test_a_playlist_found_in_the_account_is_asked_about_once_and_sent_as_the_oldest_change(self):
        self.assertEqual(history.remember_found([{"id": "p2", "name": "Found", "track_count": 12}], self.db), 1)
        lists = self.page.tracking()["lists"]
        self.assertEqual([item["key"] for item in lists["found"]], ["spotify:p2"])
        [sent] = history.unsynced_playlists(self.db)
        self.assertEqual((sent["changed_at"], sent["seen"], sent["size"]), (history.NEVER, 0, 12))
        lists = self.page.skip_found(["spotify:p2"])["lists"]
        [sent] = history.unsynced_playlists(self.db)
        self.assertEqual((sent["seen"], sent["tracked"]), (1, 0))
        self.assertGreater(sent["changed_at"], history.NEVER)
        self.assertEqual(([i["key"] for i in lists["found"]], [i["key"] for i in lists["others"]]),
                         ([], ["spotify:p2"]))
        self.assertEqual(history.remember_found([{"id": "p2", "name": "Found", "track_count": 13}], self.db), 0)
        self.assertEqual(self.page.tracking()["lists"]["found"], [])
        self.assertEqual(self.page.tracking()["lists"]["others"][0]["meta"].split()[0], "13")

    def test_a_playlist_found_on_another_computer_is_asked_about_here(self):
        history.merge_remote_playlists([{"playlist_id": "p3", "name": "Elsewhere", "tracked": False, "seen": False,
                                         "size": 7, "found_at": "2026-11-25T10:00:00Z",
                                         "changed_at": history.NEVER + "1"}], self.db)
        [found] = self.page.tracking()["lists"]["found"]
        self.assertEqual((found["key"], found["meta"].split()[0]), ("spotify:p3", found["meta"].split()[0]))
        self.assertEqual(history.known_playlists(self.db)[0]["size"], 7)

    def test_a_playlist_added_on_the_phone_takes_its_name_at_the_first_check_and_sends_it(self):
        history.merge_remote_playlists([{"playlist_id": "p1", "name": None, "tracked": True,
                                         "changed_at": "2026-11-25T10:00:00.000000Z"}], self.db)
        self.client.tracks = [track("a")]
        self.check()
        [sent] = history.unsynced_playlists(self.db)
        self.assertEqual((sent["name"], sent["tracked"]), ("My list", 1))

    def test_tracking_a_found_playlist_sends_it(self):
        history.remember_found([{"id": "p2", "name": "Found", "track_count": 12}], self.db)
        lists = self.page.set_tracking("spotify:p2", True)["lists"]
        self.assertEqual(([i["key"] for i in lists["found"]], [i["key"] for i in lists["tracked"]]),
                         ([], ["spotify:p2"]))
        self.assertEqual([p["playlist_id"] for p in history.unsynced_playlists(self.db)], ["p2"])

    def test_the_last_check_and_its_new_tracks_lead(self):
        history.set_tracked("p1", "My list", True, self.db)
        self.client.tracks = [track("a")]
        self.check()
        self.client.tracks = [track("a"), track("b", name="Lacrymosa")]
        self.check()
        page = self.page.tracking()
        self.assertEqual([(r["title"], r["fresh"]) for r in page["hero"]["recent"]], [("Lacrymosa", True)])
        self.assertIn("Lacrymosa", page["hero"]["detail"])
        self.assertEqual([k["count"] for k in page["filter"]["kinds"] if k["event"] == history.EVENT_ADDED], [1])
        self.assertEqual(self.page.tracking(q="lacry")["filter"]["all"], 1)
        self.assertEqual(self.page.tracking(q="nothing")["days"], [])

    def test_a_link_of_no_service_is_refused(self):
        self.assertEqual(self.page.add_link("https://example.com/list")["reason"], "error")

def lockup(video_id: str, title: str | None, channel: str = "Channel") -> dict:
    metadata = {"metadata": {"contentMetadataViewModel": {"metadataRows": [
        {"metadataParts": [{"text": {"content": channel}}, {"text": {"content": "1M views"}}]}]}}}
    if title is not None:
        metadata["title"] = {"content": title}
    return {"lockupViewModel": {"contentId": video_id, "contentType": "LOCKUP_CONTENT_TYPE_VIDEO",
                                "metadata": {"lockupMetadataViewModel": metadata}}}


def continuation(token: str) -> dict:
    return {"continuationItemViewModel": {"continuationCommand": {"innertubeCommand": {
        "continuationCommand": {"token": token}}}}}


class YouTubePageTest(DatabaseTestCase):
    """A YouTube playlist read from its page without a key or a login."""

    def setUp(self):
        super().setUp()
        self.pages = {
            None: {"metadata": {"playlistMetadataRenderer": {"title": "Page list"}},
                   "contents": {"twoColumnBrowseResultsRenderer": {"tabs": [{"tabRenderer": {"content": {
                       "sectionListRenderer": {"contents": [{"itemSectionRenderer": {"contents": [
                           lockup("v1", "One"), lockup("v2", None), continuation("next")]}}]}}}}]}}},
            "next": {"onResponseReceivedActions": [{"appendContinuationItemsAction": {"continuationItems": [
                lockup("v3", "Three"), lockup("v1", "One again")]}}]},
        }
        patch = mock.patch.object(youtube.PageReader, "_browse",
                                  lambda reader, body: self.pages[body.get("continuation")])
        patch.start()
        self.addCleanup(patch.stop)

    def test_all_pages_with_unavailable_videos_and_repeats(self):
        tracks = youtube.PageReader().playlist_tracks("PL1")
        self.assertEqual([(t["key"], t["artist"], t["playable"]) for t in tracks],
                         [("v1", "Channel", 1), ("v2", "", 0), ("v3", "Channel", 1), ("v1#2", "Channel", 1)])
        self.assertEqual(youtube.PageReader().playlist_name("PL1"), "Page list")

    def test_a_private_playlist(self):
        self.pages[None] = {"alerts": []}
        with self.assertRaises(youtube.YouTubeError):
            youtube.PageReader().playlist_name("PL1")

    def test_entries_read_through_the_api_before_keep_their_keys(self):
        self.client.tracks = [{**track("api-1"), "uri": "v1"}, {**track("api-2"), "uri": "v2"}]
        self.check()
        result = history.check_playlist(youtube.PageReader(), "p1", self.db)
        self.assertEqual([t["name"] for t in result["added"]], ["Three", "One again"])
        self.assertEqual(result["removed"], [])
        self.assertEqual([t["name"] for t in result["unplayable"]], ["API-2"])
