"""
What the free catalogs answered, shared by every user in the account database (the catalog_cache table), so an
album's cover, track list and year and a song's recordings are asked of MusicBrainz once for everyone rather than
once on every device. A lookup reads there first and writes what it found; nothing about who asked is kept.

Logged out, or with the database unreachable, the lookups go to the catalogs as before. An answer that found nothing
is asked about again after a week.
"""

from __future__ import annotations

import threading
import time
from datetime import datetime
from typing import Any, Callable
from urllib.parse import quote

from playlist_tracker.music.listening import key as fold

# Nothing found is asked about again after this long (as artwork's RETRY_SECONDS)
RETRY_SECONDS = 7 * 24 * 3600
# After the database failed, it is not asked for this long, so every lookup is not held up by it
BREAK_SECONDS = 300

_lock = threading.Lock()
_closed_until = 0.0


def cache_key(kind: str, *names: str) -> str:
    """A key as both apps build it: the kind, then the names folded and joined with "|"."""
    return kind + ":" + "|".join(fold(name) for name in names)


def _client():
    # Imported here: the account module reads the config, which the music modules must not need at import
    from playlist_tracker.core import account
    if not account.profile():
        return None
    return account.AccountClient()


def _usable() -> bool:
    with _lock:
        return time.monotonic() >= _closed_until


def _failed() -> None:
    global _closed_until
    with _lock:
        _closed_until = time.monotonic() + BREAK_SECONDS


def _age(found_at: str) -> float:
    try:
        return time.time() - datetime.fromisoformat(found_at.replace("Z", "+00:00")).timestamp()
    except ValueError:
        return float("inf")


def lookup(key: str, find: Callable[[], Any]) -> Any:
    """What the shared cache holds for the key, else find() (whose errors are raised, so it is tried again later),
    written there for everyone. None means nothing was found."""
    client = None
    if _usable():
        try:
            client = _client()
            if client is not None:
                rows = client.rest("GET", f"catalog_cache?select=value,found_at&key=eq.{quote(key, safe='')}")
                if rows and (rows[0]["value"] is not None or _age(rows[0]["found_at"]) < RETRY_SECONDS):
                    return rows[0]["value"]
        except Exception:  # offline, logged out or the table missing: the catalogs as before
            client = None
            _failed()
    value = find()
    if client is not None:
        try:
            client.rest("POST", "catalog_cache?on_conflict=key", [{"key": key, "value": value}],
                        "resolution=merge-duplicates,return=minimal")
        except Exception:  # a value the table refuses, or the database gone meanwhile: kept on this computer only
            pass
    return value
