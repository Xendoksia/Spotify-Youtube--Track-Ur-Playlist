"""
Covers turned off from afar, without a new version (2026-12-31): the account database's app_flags row covers_enabled
turns every album cover, release cover and video thumbnail off, and blocked_covers names single ones by the key the
shared cache uses ("cover:<artist>|<album>", "cover:<artist>||<song>") or "release:<id>". Only the project's owner
changes the rows, from the Supabase dashboard; the apps read them with the public key, logged out too. The phone's
data/cover_policy.dart does the same.

They are read at start and every six hours, and a cover never waits for them: until the first answer the last one
kept on this computer counts, and without any, or without Supabase settings, covers show as before. Artist photos
(Wikimedia Commons) stay out of it.
"""

from __future__ import annotations

import json
import threading
import time
from typing import Callable

from playlist_tracker.core.config import BASE_DIR
from playlist_tracker.music.listening import key as fold

STATE_PATH = BASE_DIR / "cover_policy.json"
LOOK_SECONDS = 6 * 3600
# After a failed read it is tried again sooner, as the computer may have woken up offline
RETRY_SECONDS = 10 * 60
FLAG = "covers_enabled"

_lock = threading.Lock()
_state: dict | None = None


def normal(key: str) -> str:
    """A key as the apps build it, whatever the case and spaces it was typed with on the dashboard: the kind, then
    each name folded."""
    kind, _, names = (key or "").partition(":")
    return kind.strip().casefold() + ":" + "|".join(fold(name) for name in names.split("|"))


def _load() -> dict:
    global _state
    if _state is None:
        try:
            saved = json.loads(STATE_PATH.read_text(encoding="utf-8"))
            _state = {"covers": saved.get("covers") is not False, "blocked": {normal(k) for k in saved.get("blocked", [])}}
        except (OSError, ValueError, AttributeError):
            # Never read: covers show as before
            _state = {"covers": True, "blocked": set()}
    return _state


def covers_on() -> bool:
    with _lock:
        return _load()["covers"]


def allowed(*keys: str) -> bool:
    """Whether a picture known by these keys may show: covers on and none of them blocked."""
    with _lock:
        state = _load()
        return state["covers"] and not any(normal(k) in state["blocked"] for k in keys)


def release_allowed(release_id: str) -> bool:
    return allowed(f"release:{release_id}")


def read(client=None) -> dict | None:
    """The flag and the blocked keys as the database holds them now, None without Supabase settings. Raises when
    the database cannot be reached."""
    # Imported here: the account module reads the config, which the music modules must not need at import
    from playlist_tracker.core import account
    if client is None:
        if not account.configured():
            return None
        client = account.AccountClient()
    flags = client.public(f"app_flags?select=key,enabled&key=eq.{FLAG}")
    blocked = client.public("blocked_covers?select=key")
    # A missing row keeps covers on
    covers = not any(row.get("key") == FLAG and row.get("enabled") is False for row in flags or [])
    return {"covers": covers, "blocked": {normal(row["key"]) for row in blocked or [] if row.get("key")}}


def refresh(client=None) -> bool | None:
    """Read the rules again and keep them: whether they changed, None when the database could not be reached, which
    keeps the ones kept."""
    try:
        found = read(client)
    except Exception:  # offline or the tables missing: the last answer counts
        return None
    if found is None:
        return False
    global _state
    with _lock:
        changed = found != _load()
        _state = found
    if changed:
        try:
            STATE_PATH.parent.mkdir(parents=True, exist_ok=True)
            temporary = STATE_PATH.with_suffix(".tmp")
            temporary.write_text(json.dumps({"covers": found["covers"], "blocked": sorted(found["blocked"])}),
                                 encoding="utf-8")
            temporary.replace(STATE_PATH)
        except OSError:  # kept in memory until the next start
            pass
    return changed


def watch(changed: Callable[[], None]) -> None:
    """Read the rules now and every six hours while the app runs, telling when they changed."""
    while True:
        try:
            done = refresh()
        except Exception:  # never a reason to stop looking
            done = None
        if done:
            changed()
        time.sleep(RETRY_SECONDS if done is None else LOOK_SECONDS)
