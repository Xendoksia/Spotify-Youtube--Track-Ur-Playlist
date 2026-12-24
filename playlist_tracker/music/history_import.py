"""
Spotify's own listening history brought in (Premium): the extended streaming history (Streaming_History_Audio_*.json,
endsong_*.json, years back) or the account data's last year (StreamingHistory*.json), as the ZIP Spotify sends or
its JSON files. A play counts from 30 seconds, as recorded ones, podcasts and videos are left out, and a play already
here, recorded by the app or brought in before, is not counted again.
"""

from __future__ import annotations

import json
import zipfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

from playlist_tracker.music import listening

SOURCE_IMPORT = "import"


def import_uid(played_at: str, track_key: str) -> str:
    """The id of an imported play, the same on every device (the phone's data/history_import.dart importUid), so a
    history imported on the computer and on the phone is one set of plays in the account."""
    return f"{SOURCE_IMPORT}|{played_at}|{track_key}"


def _entries(path: Path) -> list[dict]:
    """Every entry of the history files in a ZIP or a JSON file; a file of another kind gives none."""
    if zipfile.is_zipfile(path):
        entries = []
        with zipfile.ZipFile(path) as archive:
            for name in archive.namelist():
                base = name.rsplit("/", 1)[-1]
                if base.lower().endswith(".json") and _history_file(base):
                    entries += _list(archive.read(name))
        return entries
    return _list(path.read_bytes())


def _history_file(name: str) -> bool:
    return name.startswith(("Streaming_History_Audio", "endsong", "StreamingHistory"))


def _list(data: bytes) -> list[dict]:
    try:
        value = json.loads(data.decode("utf-8-sig"))
    except (UnicodeDecodeError, ValueError):
        return []
    return [entry for entry in value if isinstance(entry, dict)] if isinstance(value, list) else []


def _play(entry: dict) -> dict | None:
    """A song's play as stored here, with its start as the time; None for a podcast, a video or another file's row."""
    if "ts" in entry:  # extended streaming history: the moment it ended, in UTC
        artist, name = entry.get("master_metadata_album_artist_name"), entry.get("master_metadata_track_name")
        album = entry.get("master_metadata_album_album_name")
        ended = _time(entry["ts"], "%Y-%m-%dT%H:%M:%SZ")
        ms = entry.get("ms_played")
    elif "endTime" in entry:  # the account data's last year, to the minute
        artist, name, album = entry.get("artistName"), entry.get("trackName"), None
        ended = _time(entry["endTime"], "%Y-%m-%d %H:%M")
        ms = entry.get("msPlayed")
    else:
        return None
    if not artist or not name or ended is None or not isinstance(ms, int):
        return None
    return {"artist": artist, "name": name, "album": album or None, "ms_played": ms,
            "played_at": listening.to_utc(ended - timedelta(milliseconds=ms))}


def _time(text, form: str) -> datetime | None:
    try:
        return datetime.strptime(str(text), form).replace(tzinfo=timezone.utc)
    except ValueError:
        return None


def import_history(paths: list[Path], db_path: Path = listening.DB_PATH) -> dict:
    """Bring in the history files; {found, added, known, short, first, last}: songs' plays in them, how many are
    new here, how many were here already, how many were under 30 seconds, and the new plays' first and last time."""
    plays = [play for path in paths for play in map(_play, _entries(path)) if play]
    added, known, short, times = 0, 0, 0, []
    with listening.open_db(db_path) as db:
        # Plays brought in before (another file, the other kind of history) count as already here; those of this
        # time do not, so a song played many times in a row stays many plays
        before = db.execute("SELECT COALESCE(MAX(id), 0) FROM listens").fetchone()[0]
        for play in sorted(plays, key=lambda p: p["played_at"]):
            if play["ms_played"] < listening.MIN_PLAY_MS:
                short += 1
                continue
            track_key = listening.track_key(play["artist"], play["name"])
            # The uid keeps the name as written, so the phone's import of the same file makes the same uids
            written_key = listening.key(play["artist"]) + "|" + listening.key(play["name"])
            moment = listening.from_utc(play["played_at"])
            window = listening.MATCH_MARGIN + timedelta(milliseconds=play["ms_played"])
            if db.execute("SELECT 1 FROM listens WHERE track_key = ? AND played_at BETWEEN ? AND ? "
                          "AND (source != ? OR id <= ?) LIMIT 1",
                          (track_key, listening.to_utc(moment - window), listening.to_utc(moment + window),
                           SOURCE_IMPORT, before)).fetchone() \
                    or not listening._insert(db, {**play, "uid": import_uid(play["played_at"], written_key)}, SOURCE_IMPORT):
                known += 1
                continue
            added += 1
            times.append(play["played_at"])
    return {"found": len(plays), "added": added, "known": known, "short": short,
            "first": times[0] if times else None, "last": times[-1] if times else None}
