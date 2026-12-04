import json
import tempfile
import unittest
import zipfile
from pathlib import Path

from playlist_tracker.music import history_import, listening


def extended(artist, name, ended, ms=200_000, album="Album"):
    return {"ts": ended, "ms_played": ms, "master_metadata_track_name": name,
            "master_metadata_album_artist_name": artist, "master_metadata_album_album_name": album,
            "episode_name": None}


class ImportTest(unittest.TestCase):
    def setUp(self):
        self._folder = tempfile.TemporaryDirectory()
        self.folder = Path(self._folder.name)
        self.db = self.folder / "listening.db"

    def tearDown(self):
        self._folder.cleanup()

    def file(self, name: str, entries: list) -> Path:
        path = self.folder / name
        path.write_text(json.dumps(entries), encoding="utf-8")
        return path

    def bring(self, *paths: Path) -> dict:
        return history_import.import_history(list(paths), self.db)

    def test_extended_history_starts_when_the_play_began(self):
        result = self.bring(self.file("Streaming_History_Audio_2020.json", [
            extended("Muse", "Uprising", "2020-05-01T10:05:00Z", ms=300_000),
            extended("Muse", "Short", "2020-05-01T10:06:00Z", ms=10_000),
            {**extended(None, None, "2020-05-01T11:00:00Z"), "episode_name": "A podcast"},
        ]))
        self.assertEqual((result["found"], result["added"], result["short"]), (2, 1, 1))
        [play] = listening.recent_plays(db_path=self.db)
        self.assertEqual((play["played_at"], play["source"], play["album"]), ("2020-05-01T10:00:00Z", "import", "Album"))
        # The same id the phone gives the same play
        self.assertEqual(play["uid"], "import|2020-05-01T10:00:00Z|muse|uprising")

    def test_zip_reads_only_the_audio_history(self):
        archive = self.folder / "my_spotify_data.zip"
        with zipfile.ZipFile(archive, "w") as out:
            out.writestr("Spotify Extended Streaming History/Streaming_History_Audio_2021_1.json",
                         json.dumps([extended("A", "Song", "2021-01-01T10:00:00Z")]))
            out.writestr("Spotify Extended Streaming History/Streaming_History_Video_2021.json",
                         json.dumps([extended("A", "Video", "2021-01-01T12:00:00Z")]))
            out.writestr("Spotify Extended Streaming History/ReadMeFirst.pdf", b"%PDF")
        self.assertEqual(self.bring(archive)["added"], 1)

    def test_account_data_has_no_album(self):
        self.bring(self.file("StreamingHistory_music_0.json", [
            {"endTime": "2025-03-01 10:04", "artistName": "A", "trackName": "Song", "msPlayed": 240_000}]))
        [play] = listening.recent_plays(db_path=self.db)
        self.assertEqual((play["played_at"], play["album"]), ("2025-03-01T10:00:00Z", None))

    def test_a_song_on_repeat_stays_many_plays(self):
        result = self.bring(self.file("endsong_0.json", [
            extended("A", "Song", f"2022-01-01T10:0{minute}:00Z", ms=60_000) for minute in range(1, 6)]))
        self.assertEqual(result["added"], 5)

    def test_plays_already_here_are_not_counted_again(self):
        with listening.open_db(self.db) as db:
            listening._insert(db, {"artist": "A", "name": "Song", "album": "Album", "ms_played": 200_000,
                                   "played_at": "2026-11-05T10:00:10Z"}, "local")
        history = self.file("Streaming_History_Audio_2026.json", [extended("A", "Song", "2026-11-05T10:03:20Z"),
                                                                   extended("A", "Song", "2026-11-05T18:00:00Z")])
        self.assertEqual((self.bring(history)["added"], self.bring(history)["known"]), (1, 2))
        # The account data's copy of the same plays, to the minute, is not counted either
        result = self.bring(self.file("StreamingHistory_music_0.json", [
            {"endTime": "2026-11-05 18:00", "artistName": "A", "trackName": "Song", "msPlayed": 200_000}]))
        self.assertEqual((result["added"], result["known"]), (0, 1))
        self.assertEqual(len(listening.recent_plays(db_path=self.db)), 2)

    def test_another_file_gives_nothing(self):
        result = self.bring(self.file("notes.json", {"not": "a history"}))
        self.assertEqual((result["found"], result["added"], result["first"]), (0, 0, None))


if __name__ == "__main__":
    unittest.main()
