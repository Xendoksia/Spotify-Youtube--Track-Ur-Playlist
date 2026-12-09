"""Deleting a play and the artists and songs not counted (music/listening.py delete_play, IGNORED_KEY), for the
window: each change is kept with the synced settings or the next sync's deletions, so every device follows."""

from typing import Callable

from playlist_tracker.core import sync
from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.music import listening


def _wake() -> None:
    if sync.syncer:
        sync.syncer.wake()


def ignored_list() -> dict:
    return {"items": listening.ignored()}


def delete_play(body: dict, emit: Callable[..., None]) -> dict:
    deleted = listening.delete_play(str(body.get("uid") or ""))
    if deleted:
        _wake()
        emit("plays")
    return {"deleted": deleted}


def ignore(body: dict, emit: Callable[..., None]) -> dict:
    """Leave an artist or a song out of the statistics (on), or count it again."""
    kind, key = body.get("kind"), str(body.get("key") or "")
    if kind not in ("artist", "track") or not key:
        return ignored_list()
    config = load_config()
    items = [item for item in listening.ignored() if (item["kind"], item["key"]) != (kind, key)]
    if body.get("on", True):
        items.append({"kind": kind, "key": key, "name": str(body.get("name") or key)})
    config[listening.IGNORED_KEY] = items
    sync.settings_changed(config)
    save_config(config)
    _wake()
    emit("plays")
    return ignored_list()
