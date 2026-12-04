"""
What the plan lets playlist tracking do (core/plan.py "playlists" and "check_hours", decided 2026-12-04): without
Premium the first playlists tracked, by when their tracking began, across Spotify and YouTube, are checked and the
others wait locked until Premium, and a check runs once a day, the automatic one and the one asked for alike.
"""

from __future__ import annotations

from datetime import datetime, timedelta
from pathlib import Path

from playlist_tracker.core import plan
from playlist_tracker.playlists import history, spotify, youtube

DATABASES = (spotify.DB_PATH, youtube.DB_PATH)
# A playlist tracked before tracking times were kept counts as tracked first
EARLIEST = "0000"


def _tracked(databases=DATABASES) -> list[tuple[Path, dict]]:
    return [(Path(db), p) for db in databases for p in history.tracked_playlists(db)]


def open_keys(databases=DATABASES) -> set[tuple[str, str]] | None:
    """The tracked playlists the plan checks, as (database, playlist id); None when it checks them all."""
    most = plan.limits()["playlists"]
    if most is None:
        return None
    tracked = sorted(_tracked(databases), key=lambda item: (item[1].get("changed_at") or EARLIEST, item[1]["name"] or ""))
    return {(str(db), p["playlist_id"]) for db, p in tracked[:most]}


def is_open(db_path, playlist_id: str, keys: set[tuple[str, str]] | None) -> bool:
    return keys is None or (str(Path(db_path)), playlist_id) in keys


def open_tracked(db_path, databases=DATABASES) -> list[dict]:
    """The playlists of this database the plan checks."""
    keys = open_keys(databases)
    return [p for p in history.tracked_playlists(db_path) if is_open(db_path, p["playlist_id"], keys)]


def can_track_more(databases=DATABASES) -> bool:
    most = plan.limits()["playlists"]
    return most is None or len(_tracked(databases)) < most


def next_check(now: datetime, databases=DATABASES) -> datetime | None:
    """When a check may run again: the last check of an open playlist and the plan's hours on, None when it may
    now. With Premium a check may always run (the hourly automatic one keeps its own time)."""
    hours = plan.limits()["check_hours"]
    if hours <= 1:
        return None
    keys = open_keys(databases)
    checked = [datetime.fromisoformat(p["last_checked"]).astimezone() for db, p in _tracked(databases)
               if p["last_checked"] and is_open(db, p["playlist_id"], keys)]
    if not checked:
        return None
    following = max(checked) + timedelta(hours=hours)
    return following if following > now else None
