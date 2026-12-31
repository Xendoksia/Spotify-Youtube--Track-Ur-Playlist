import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from playlist_tracker.api import overview, sections
from playlist_tracker.core import account
from playlist_tracker.core.account import AccountError
from playlist_tracker.music import artwork, collage, cover_policy, listening, releases
from tests.test_listening import ListeningTestCase, utc


class FakeClient:
    """The app_flags and blocked_covers tables as the public key reads them."""

    def __init__(self, covers: bool | None = True, blocked: list[str] | None = None, fail: bool = False):
        self.covers = covers
        self.blocked = blocked or []
        self.fail = fail

    def public(self, path: str):
        if self.fail:
            raise AccountError("offline")
        if path.startswith("app_flags"):
            return [] if self.covers is None else [{"key": cover_policy.FLAG, "enabled": self.covers}]
        return [{"key": key} for key in self.blocked]


class CoverPolicyCase(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        for target, name, value in ((cover_policy, "STATE_PATH", self.folder / "cover_policy.json"),
                                    (artwork, "ART_DIR", self.folder / "artwork"),
                                    (cover_policy, "_state", None)):
            patcher = mock.patch.object(target, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)

    def rules(self, covers: bool = True, blocked: tuple[str, ...] = ()):
        cover_policy._state = {"covers": covers, "blocked": {cover_policy.normal(k) for k in blocked}}

    def keep_cover(self, artist: str, album: str, name: str) -> Path:
        """A cover saved on this computer, as the media controls leave it."""
        path = artwork.cover_path(artist, album, name)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b"cover")
        return path


class CoverRulesTest(CoverPolicyCase):
    def test_covers_off_hide_a_cover_kept_on_this_computer(self):
        path = self.keep_cover("Linkin Park", "Meteora", "Numb")
        self.assertEqual(artwork.fetch_cover("Linkin Park", "Meteora", "Numb"), path)
        self.rules(covers=False)
        self.assertIsNone(artwork.fetch_cover("Linkin Park", "Meteora", "Numb"))
        self.assertIsNone(artwork.cover_file("Linkin Park", "Meteora", "Numb"))
        self.assertIsNone(artwork.fetch_video_thumbnail("dQw4w9WgXcQ"))

    def test_only_the_blocked_album_is_hidden(self):
        self.keep_cover("Linkin Park", "Meteora (Deluxe)", "Numb")
        other = self.keep_cover("Linkin Park", "Hybrid Theory", "In The End")
        # Typed on the dashboard with another case and spaces, and without the edition note
        self.rules(blocked=("cover:Linkin  Park|METEORA",))
        self.assertIsNone(artwork.fetch_cover("Linkin Park", "Meteora (Deluxe)", "Numb"))
        self.assertEqual(artwork.fetch_cover("Linkin Park", "Hybrid Theory", "In The End"), other)

    def test_a_song_without_an_album_is_blocked_by_its_name(self):
        self.keep_cover("Artist", "", "Song")
        self.rules(blocked=("cover:artist||song",))
        self.assertIsNone(artwork.fetch_cover("Artist", "", "Song"))

    def test_a_blocked_release_has_no_cover(self):
        with mock.patch.object(releases, "cover_url", return_value="https://example.org/a.jpg"), \
                mock.patch.object(artwork, "_fetch_now", return_value=Path("kept.jpg")) as fetch:
            self.rules(blocked=("release:123",))
            self.assertIsNone(releases.fetch_cover("123"))
            self.assertEqual(releases.fetch_cover("456"), Path("kept.jpg"))
            self.assertEqual(fetch.call_count, 1)

    def test_the_shared_cache_key_is_the_blocked_list_s_key(self):
        self.assertEqual(artwork.cover_keys("Linkin Park", "Meteora (Deluxe)", "Numb"),
                         ("cover:linkin park|meteora", "cover:linkin park|meteora (deluxe)"))
        self.assertEqual(artwork.cover_keys("A", "", "Song"), ("cover:a||song",))

    def test_no_new_cover_is_saved_from_the_media_controls_while_covers_are_off(self):
        from playlist_tracker.music import nowplaying
        self.rules(covers=False)
        with mock.patch.object(nowplaying, "_run_async") as read:
            nowplaying.save_cover({"artist": "A", "album": "B", "name": "C"})
        read.assert_not_called()


class ReadingTest(CoverPolicyCase):
    def test_a_read_is_kept_and_counts_until_the_next_one(self):
        self.assertTrue(cover_policy.refresh(FakeClient(covers=False, blocked=["cover:A|B"])))
        self.assertFalse(cover_policy.covers_on())
        saved = json.loads(cover_policy.STATE_PATH.read_text(encoding="utf-8"))
        self.assertEqual(saved, {"covers": False, "blocked": ["cover:a|b"]})
        # The same answer again is no change
        self.assertFalse(cover_policy.refresh(FakeClient(covers=False, blocked=["cover:a|b"])))

    def test_unreachable_the_last_answer_counts_after_a_restart_too(self):
        cover_policy.refresh(FakeClient(covers=False))
        self.assertIsNone(cover_policy.refresh(FakeClient(fail=True)))
        self.assertFalse(cover_policy.covers_on())
        cover_policy._state = None
        self.assertFalse(cover_policy.covers_on())

    def test_never_read_covers_show(self):
        self.assertTrue(cover_policy.covers_on())
        self.assertTrue(cover_policy.allowed("cover:a|b"))

    def test_a_missing_flag_row_keeps_covers_on(self):
        cover_policy.refresh(FakeClient(covers=None))
        self.assertTrue(cover_policy.covers_on())

    def test_logged_out_the_rules_are_read_with_the_public_key(self):
        with mock.patch.object(account, "configured", return_value=True), \
                mock.patch.object(account, "profile", return_value=None), \
                mock.patch.object(account, "AccountClient", return_value=FakeClient(covers=False)):
            self.assertTrue(cover_policy.refresh())
        self.assertFalse(cover_policy.covers_on())

    def test_without_supabase_settings_nothing_changes(self):
        with mock.patch.object(account, "configured", return_value=False):
            self.assertFalse(cover_policy.refresh())
        self.assertTrue(cover_policy.covers_on())

    def test_the_public_read_sends_no_user_token(self):
        client = account.AccountClient({"SUPABASE_URL": "https://x.supabase.co", "SUPABASE_KEY": "sb_publishable_x"})
        with mock.patch.object(client, "_call", return_value=[]) as call:
            client.public("app_flags?select=key,enabled")
        call.assert_called_once_with("/rest/v1/app_flags?select=key,enabled", method="GET")


class PagesWithoutCoversTest(CoverPolicyCase, ListeningTestCase):
    def setUp(self):
        CoverPolicyCase.setUp(self)
        ListeningTestCase.setUp(self)
        self.addCleanup(ListeningTestCase.tearDown, self)
        self.play("Linkin Park", "Numb", "2026-12-01 10:00", album="Meteora")
        self.play("Starset", "Monster", "2026-12-02 10:00", album="Vessels")
        self.keep_cover("Linkin Park", "Meteora", "Numb")
        self.rules(covers=False)

    def tearDown(self):
        pass

    def test_the_collage_and_the_colors_do_without_covers(self):
        top = listening.top_albums
        with mock.patch.object(listening, "top_albums", lambda s, e, n: top(s, e, n, db_path=self.db)), \
                mock.patch.object(collage, "available", True):
            found = sections.album_collage(utc("2026-11-30 00:00"), utc("2026-12-07 00:00"))
        self.assertEqual(len(found["albums"]), 2)
        self.assertIsNone(overview.picture_colors(artwork.cover_file("Linkin Park", "Meteora", "Numb")))
        self.assertIsNone(artwork.mood(artwork.cover_file("Linkin Park", "Meteora", "Numb")))
        self.assertIsNone(overview.period_mood([{"artist": "Linkin Park", "album": "Meteora", "name": "Numb"}], []))


if __name__ == "__main__":
    unittest.main()
