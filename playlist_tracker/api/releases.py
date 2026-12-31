"""
The New releases section (music/releases.py) as the window shows it: the most important release of the last week
large, the coming ones with the days left, then the rest by week and month, and every release once more for the
calendar. Without Premium only the most played artists' releases show, and the coming ones of the next month.
The releases are looked up on a background thread at most once an hour while some are older than a day, after which
arrived() lets the window ask again.
"""

from __future__ import annotations

import threading
import time
from datetime import date, datetime, timedelta
from typing import Callable

from playlist_tracker.api.overview import artist_url
from playlist_tracker.api.recommend import open_link
from playlist_tracker.core import plan, sync
from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import cover_policy, releases
from playlist_tracker.music.text import month_name

# The last week's releases are new, and the largest of them leads the page
FRESH_DAYS = 7
# A lookup that ended early (offline, Deezer's limit) is tried again after this long
LOOKUP_RETRY_SECONDS = 3600
# The importance of each kind for the release on top: an album before an EP before a single
KIND_ORDER = {"album": 0, "ep": 1, "single": 2}

# Release notifications come from this hour on, not to wake anyone at midnight
ALERT_HOUR = 10
# Days looked back for releases not told of, when the app was not running on their day
ALERT_DAYS_BACK = 3
# The releases chosen to be told of, synced with the other devices
WATCH = "RELEASES_WATCH"

_lookup: threading.Thread | None = None
_lookup_lock = threading.Lock()
_looked_up_at = 0.0


def _look_up(arrived: Callable[[], None]) -> None:
    global _lookup
    try:
        changed = releases.refresh()
    finally:
        with _lookup_lock:
            _lookup = None
    if changed:
        arrived()


def _date_label(day: date, today: date) -> str:
    if day == today:
        return t("releases.today")
    if day == today - timedelta(days=1):
        return t("releases.yesterday")
    return f"{day.day} {month_name(day.month)}"


def _out_caption(day: date, today: date) -> str:
    days = (today - day).days
    if days == 0:
        return t("releases.out.today")
    if days == 1:
        return t("releases.out.yesterday")
    return t("releases.out.days", count=number(days))


def _kind(release: dict) -> str:
    """"Album · 12 songs": an album's or EP's kind with its songs once out, a single's alone."""
    kind = t(f"releases.kind.{release['type']}")
    if release["type"] == "single" or not release.get("songs"):
        return kind
    return f"{kind} · {t('releases.songs', count=number(release['songs']))}"


def _watched() -> set[str]:
    return {str(w.get("id")) for w in load_config().get(WATCH) or []}


def _item(release: dict, today: date, watched: set[str] = frozenset()) -> dict:
    day = date.fromisoformat(release["date"])
    coming = day > today
    # Not while covers are off or this one is blocked: the artist's photo stands in, as before it has one
    cover = releases.cover_url(release["id"]) if cover_policy.release_allowed(str(release["id"])) else None
    return {
        # A notification on its day was asked for
        "watched": release["id"] in watched,
        "id": release["id"], "title": release["title"], "artist": release["artist"],
        "artist_key": release["artist_key"], "kind": release["type"], "kind_label": _kind(release),
        "date": release["date"], "date_label": _date_label(day, today),
        # How long ago, past yesterday
        "ago": t("releases.ago", count=number((today - day).days)) if (today - day).days > 1 else "",
        "cover": f"/api/release-cover?id={release['id']}" if cover else artist_url(release["artist"]),
        # Without a cover yet the artist's photo stands in, dimmed
        "placeholder": not cover,
        "heard": release["heard"] and not coming, "fresh": not coming and (today - day).days < FRESH_DAYS,
        "rank": t("releases.rank", rank=number(release["rank"])),
        "singles": t("releases.singles", count=number(release["singles"])) if release["singles"] else "",
        "days_left": (day - today).days if coming else None,
        "link": open_link(release["artist"], release["title"]),
        "preview_title": release["first_track"],
    }


def _version(release: dict, today: date) -> str:
    return t("releases.version", title=release["title"], artist=release["artist"],
             day=_date_label(date.fromisoformat(release["date"]), today))


def page(arrived: Callable[[], None], today: date | None = None) -> dict:
    global _lookup, _looked_up_at
    today = today or date.today()
    limits = plan.limits()
    followed = releases.artists()
    looking = False
    if releases.needs_refresh():
        with _lookup_lock:
            if _lookup is None and time.time() - _looked_up_at >= LOOKUP_RETRY_SECONDS:
                _looked_up_at = time.time()
                _lookup = threading.Thread(target=_look_up, args=(arrived,), name="releases", daemon=True)
                _lookup.start()
            looking = _lookup is not None
    found = releases.releases(today)
    watched = _watched()

    # Without Premium only the most played artists, and only the next month ahead
    most = limits["release_artists"]
    open_keys = {a["key"] for a in (followed if most is None else followed[:most])}
    last = today + timedelta(days=limits["release_ahead_days"])
    out = [r for r in found["out"] if r["artist_key"] in open_keys]
    coming = [r for r in found["coming"] if r["artist_key"] in open_keys and date.fromisoformat(r["date"]) <= last]
    versions = [r for r in found["versions"] if r["artist_key"] in open_keys and date.fromisoformat(r["date"]) <= last]
    locked_artists = len(found["out"]) - len(out)
    locked_ahead = sum(1 for r in found["coming"] if r["artist_key"] in open_keys) - len(coming)

    fresh = [r for r in out if (today - date.fromisoformat(r["date"])).days < FRESH_DAYS]
    # An album before an EP before a single, then the artist played most, then the newest
    hero = min(fresh, key=lambda r: (KIND_ORDER[r["type"]], r["rank"], -date.fromisoformat(r["date"]).toordinal()),
               default=None)
    groups: list[dict] = []
    for release in out:
        if hero and release["id"] == hero["id"]:
            continue
        day = date.fromisoformat(release["date"])
        title = t("releases.this_week") if (today - day).days < FRESH_DAYS else month_name(day.month)
        if not groups or groups[-1]["title"] != title:
            groups.append({"title": title, "rows": []})
        groups[-1]["rows"].append(_item(release, today))
    out_versions = [v for v in versions if v["date"] <= today.isoformat()]
    coming_versions = [v for v in versions if v["date"] > today.isoformat()]

    hero_item = None
    if hero:
        hero_item = {**_item(hero, today), "caption": t("releases.hero_caption", when=_out_caption(
            date.fromisoformat(hero["date"]), today), kind=_kind(hero))}
    empty = None
    if not followed:
        empty = t("releases.no_artists")
    elif not out and not coming and not looking and not locked_artists and not locked_ahead:
        empty = t("releases.empty")
    return {
        "loading": looking and not (out or coming),
        "empty": empty,
        "hero": hero_item,
        "coming": [_item(r, today, watched) for r in coming],
        "coming_versions": [_version(v, today) for v in coming_versions],
        "groups": groups,
        "versions": [_version(v, today) for v in out_versions],
        "calendar": [_item(r, today, watched) for r in out + coming],
        "today": today.isoformat(),
        "first": (today - timedelta(days=releases.RECENT_DAYS)).isoformat(),
        "last": last.isoformat(),
        "locked_artists": t("releases.locked_artists", count=number(locked_artists)) if locked_artists else None,
        "locked_ahead": t("releases.locked_ahead", count=number(locked_ahead)) if locked_ahead else None,
    }


def watch(body: dict, today: date | None = None) -> dict:
    """Ask for a notification on a coming release's day, or no longer (Premium); kept with the other devices."""
    if not plan.limits()["release_alerts"]:
        return {"ok": False, "locked": True}
    today = today or date.today()
    oldest = (today - timedelta(days=ALERT_DAYS_BACK)).isoformat()
    config = load_config()
    watched = [w for w in config.get(WATCH) or [] if w.get("id") != body["id"] and w.get("date", "") >= oldest]
    if body.get("watch"):
        watched.append({key: body.get(key, "") for key in ("id", "title", "artist", "date")})
    config[WATCH] = watched
    sync.settings_changed(config)
    save_config(config)
    if sync.syncer:
        sync.syncer.wake()
    return {"ok": True}


def _alert_text(found: list[dict]) -> str:
    if len(found) == 1:
        release = found[0]
        return t("releases.alert.one", artist=release["artist"], title=release["title"],
                 kind=t(f"releases.alert_kind.{release['type']}"))
    names = list(dict.fromkeys(r["artist"] for r in found))
    return t("releases.alert.many", count=number(len(found)), names=", ".join(names))


def alert(now: datetime | None = None) -> str | None:
    """Once a day from ALERT_HOUR on, with Premium: what the most played artists and the releases asked for put
    out since the last time, looked up anew, as a notification's text, or None. The releases asked for that came
    out leave the list."""
    now = now or datetime.now()
    if not plan.limits()["release_alerts"] or now.hour < ALERT_HOUR:
        return None
    today = now.date()
    config = load_config()
    last = config.get("RELEASES_ALERTED")
    if last == today.isoformat():
        return None
    releases.refresh(today)
    since = today - timedelta(days=1)
    if last:
        since = max(date.fromisoformat(last), today - timedelta(days=ALERT_DAYS_BACK))
    found = releases.alerts(since, today, config.get(WATCH) or [])
    config = load_config()
    config["RELEASES_ALERTED"] = today.isoformat()
    told = {r["id"] for r in found}
    watched = config.get(WATCH) or []
    if any(w.get("id") in told for w in watched):
        config[WATCH] = [w for w in watched if w.get("id") not in told]
        sync.settings_changed(config)
    save_config(config)
    return _alert_text(found) if found else None

