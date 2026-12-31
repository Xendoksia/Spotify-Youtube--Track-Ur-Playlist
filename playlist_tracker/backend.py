"""
The app behind the desktop window (desktop/, Electron), which starts it: records listening and syncs, and serves the window's data through api/server.py.

Events go to the window as JSON lines on stdout ({"event": "ready", "port": ...} first); the backend stops
when stdin closes, which happens when the window's process ends. The token for the API is read from the
PLAYLIST_TRACKER_TOKEN environment variable.

When another copy of the app is already recording, only the data is served, so no song is recorded twice.
"""

from __future__ import annotations

import json
import os
import sys
import threading
import time

from playlist_tracker import background, migrate
from playlist_tracker.api import admin as api_admin, releases as api_releases, server, social as api_social, wrapped as api_wrapped
from playlist_tracker.api.account import Account
from playlist_tracker.core import account, i18n, social, sync
from playlist_tracker.core.config import BASE_DIR, load_config, save_config
from playlist_tracker.music import artwork, cover_policy, nowplaying, week_notice

_emit_lock = threading.Lock()
# How often the recorder is looked at for new plays
PLAYS_LOOK_SECONDS = 2
SUMMARY_FIRST_SECONDS = 60
SUMMARY_LOOK_SECONDS = 600
RELEASES_FIRST_SECONDS = 120
RELEASES_LOOK_SECONDS = 1800
# Friends looked at for news: requests, accepted requests, reactions
FRIENDS_FIRST_SECONDS = 60
FRIENDS_LOOK_SECONDS = 180
PLAYING_LOOK_SECONDS = 30


def emit(event: str, **values) -> None:
    with _emit_lock:
        sys.stdout.write(json.dumps({"event": event, **values}, ensure_ascii=False) + "\n")
        sys.stdout.flush()


def tracking_enabled() -> bool:
    return load_config().get("LOCAL_TRACKING", True) is not False


def set_tracking(tracker: nowplaying.LocalTracker, enabled: bool) -> None:
    config = load_config()
    config["LOCAL_TRACKING"] = enabled
    save_config(config)
    if enabled:
        tracker.start()
    else:
        tracker.stop()
    emit("recording", enabled=enabled)


def forward(commands) -> None:
    """Requests of later copies and results of the background work, as events for the window."""
    while True:
        command = commands.get()
        if command == "show":
            emit("show")
        elif isinstance(command, tuple) and command[0] == "synced":
            # What the sync brought: plays and settings
            result = command[1] or {}
            if result.get("settings"):
                # Language or theme changed on another device
                i18n.set_language(load_config().get("LANGUAGE"))
                emit("appearance")
            emit("synced", **{key: bool(result.get(key)) for key in ("received", "settings")})


def watch_plays(tracker: nowplaying.LocalTracker) -> None:
    """Tell the window when a play was recorded or its listening time grew, so its pages count again."""
    version = tracker.version
    while True:
        time.sleep(PLAYS_LOOK_SECONDS)
        if tracker.version != version:
            version = tracker.version
            emit("plays")


def notify_summaries() -> None:
    """On the first day of a month from 10:00, say once that the summary of the month before (and in January, of
    the year before) is ready; looked at every 10 minutes, so the bell also empties when its day is over."""
    time.sleep(SUMMARY_FIRST_SECONDS)
    waiting: list[dict] | None = None
    while True:
        try:
            messages = api_wrapped.notices()
            now_waiting = api_wrapped.inbox()["items"]
        except Exception:  # never a reason to stop looking
            messages, now_waiting = [], waiting
        for message in messages:
            emit("notify", message=message, open="summary")
        if messages or (waiting is not None and now_waiting != waiting):
            emit("inbox")
        waiting = now_waiting
        time.sleep(SUMMARY_LOOK_SECONDS)


def notify_releases() -> None:
    """Once a day from 10:00, with Premium, say what the most played artists and the releases asked for put out
    (api/releases.py alert); looked at every half hour, as the window may open later in the day."""
    time.sleep(RELEASES_FIRST_SECONDS)
    while True:
        try:
            message = api_releases.alert()
            if message:
                emit("notify", message=message, open="releases")
        except Exception:  # offline or Deezer unavailable: looked at again later
            pass
        time.sleep(RELEASES_LOOK_SECONDS)


def notify_week() -> None:
    """On Mondays from 10:00, once, say that the week before is in review (music/week_notice.py); looked at every
    half hour, as the window may open later in the day."""
    time.sleep(RELEASES_FIRST_SECONDS)
    while True:
        try:
            message = week_notice.due()
            if message:
                emit("notify", message=message, open="discover")
                week_notice.told()
        except Exception:  # the plays unreadable for a moment: looked at again later
            pass
        time.sleep(RELEASES_LOOK_SECONDS)


def notify_friends() -> None:
    """Say what is new with friends (api/social.py notices): a request, a request accepted, a reaction; looked at
    every few minutes while the app runs, in the tray too."""
    time.sleep(FRIENDS_FIRST_SECONDS)
    while True:
        try:
            for message in api_social.notices():
                emit("notify", message=message, open="friends")
        except Exception:  # offline or logged out: looked at again later
            pass
        time.sleep(FRIENDS_LOOK_SECONDS)


def notify_messages() -> None:
    """Messages from Songlog (api/admin.py): each new one told once in a notification that opens the bell, and the
    bell read again; looked at every few minutes while the app runs, in the tray too."""
    time.sleep(FRIENDS_FIRST_SECONDS)
    while True:
        try:
            fresh = api_admin.notices()
            for message in fresh:
                emit("notify", title=message["title"], message=message["body"], open="messages")
            if fresh:
                emit("inbox")
        except Exception:  # offline or logged out: looked at again later
            pass
        time.sleep(FRIENDS_LOOK_SECONDS)


def tell_friends_playing(tracker) -> None:
    """Tell friends what plays on this computer (core/social.py tell_playing), looked at every half minute."""
    while True:
        time.sleep(PLAYING_LOOK_SECONDS)
        try:
            user = account.profile()
            status = tracker.status()
            if user and status["state"] == "playing" and status["play"]:
                social.tell_playing(account.AccountClient(), user["id"], status["play"])
        except Exception:  # offline or logged out: told with the next song
            pass


def take_over_earlier_program() -> str | None:
    """In the installed desktop window: copy the earlier program's data the first time, and start this window
    with Windows in its place when the earlier one was. Returns what to tell about the copy."""
    if not os.environ.get("PLAYLIST_TRACKER_DATA"):
        return None
    message = None
    source = migrate.migrate(BASE_DIR)
    if source is not None:
        i18n.set_language(load_config().get("LANGUAGE"))
        message = i18n.t("migrate.done", path=str(source))
    command = os.environ.get(background.AUTOSTART_ENV)
    if command and background.autostart_enabled() and background.autostart_value() != command:
        try:
            background.set_autostart(True)
        except OSError:  # it stays as it was; the setting can be changed by hand
            pass
    return message


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    token = os.environ.get("PLAYLIST_TRACKER_TOKEN")
    if not token:
        sys.exit("PLAYLIST_TRACKER_TOKEN is not set")
    i18n.set_language(load_config().get("LANGUAGE"))
    instance = background.SingleInstance()
    owner = instance.acquire()
    # Told once the window listens, after "ready"
    migrated = take_over_earlier_program() if owner else None
    tracker = None
    if owner:
        account.end_unremembered_session()
        tracker = nowplaying.LocalTracker()
        if tracking_enabled():
            tracker.start()
        threading.Thread(target=watch_plays, args=(tracker,), name="plays", daemon=True).start()
        threading.Thread(target=notify_summaries, name="summaries", daemon=True).start()
        threading.Thread(target=notify_releases, name="release-alerts", daemon=True).start()
        threading.Thread(target=notify_week, name="week-notice", daemon=True).start()
        threading.Thread(target=notify_friends, name="friend-notices", daemon=True).start()
        threading.Thread(target=notify_messages, name="messages", daemon=True).start()
        threading.Thread(target=tell_friends_playing, args=(tracker,), name="friends-playing", daemon=True).start()
        # Plays stored without a listening time by an early version get their track's length
        threading.Thread(target=artwork.fill_missing_lengths, args=(lambda: emit("plays"),), name="lengths",
                         daemon=True).start()
        commands = instance.requests
        sync.syncer = sync.Syncer(lambda result: commands.put(("synced", result)))
        sync.syncer.start()
        threading.Thread(target=forward, args=(commands,), name="events", daemon=True).start()

    # Covers turned off from afar: read now and every six hours, the window showing the pages again when they change
    threading.Thread(target=cover_policy.watch, args=(lambda: emit("covers"),), name="cover-policy",
                     daemon=True).start()
    api = server.start(server.Api(token, tracker, lambda enabled: set_tracking(tracker, enabled), emit, Account(emit)))
    emit("ready", port=api.server_address[1], recording=owner)
    if migrated:
        emit("notify", message=migrated)
    try:
        # Until the window's process ends and closes our stdin
        while sys.stdin.readline():
            pass
    finally:
        api.shutdown()
        if owner:
            sync.syncer.stop()
            tracker.stop()
            instance.release()


if __name__ == "__main__":
    main()
