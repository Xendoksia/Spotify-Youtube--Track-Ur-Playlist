"""
Artists and songs to discover (music/recommend.py) for the window's Discover section. They are worked out once a
day and saved. When the catalog (ListenBrainz, or Deezer) still had something to look up, it is looked up on a
background thread, at most once an hour, after which arrived() lets the window ask again.
"""

from __future__ import annotations

import os
import threading
import time
import webbrowser
from datetime import date
from typing import Callable
from urllib.parse import quote

from playlist_tracker.api.overview import artist_url, cover_url
from playlist_tracker.core import plan, sync
from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.core.i18n import number, t
from datetime import date, datetime, timedelta, timezone

from playlist_tracker.music import listening, note, recommend, services
from playlist_tracker.music.text import month_name
from playlist_tracker.music.model import loose

# A preview's address is signed for a while, so it is kept this long
PREVIEW_SECONDS = 30 * 60
# An incomplete answer (the catalog unreachable) is tried again after this long, not on every visit
LOOKUP_RETRY_SECONDS = 3600

_lookup: threading.Thread | None = None
_lookup_lock = threading.Lock()
_looked_up_at = 0.0
_previews: dict[tuple[str, str], tuple[str | None, float]] = {}


def because_text(names: list[str], songs: bool = False) -> str:
    """Why an artist or song is suggested: the artists or songs played that led to it, at most two by name."""
    if len(names) == 1:
        return t("recommend.because_one", first=names[0])
    if len(names) == 2:
        return t("recommend.because_two", first=names[0], second=names[1])
    return t("recommend.because_more_songs" if songs else "recommend.because_more",
             first=names[0], second=names[1], count=number(len(names) - 2))


def spotify_search(*words: str) -> str:
    return "https://open.spotify.com/search/" + quote(" ".join(w for w in words if w))


def open_link(*words: str) -> str:
    """The search of an artist or song in the music app chosen on this computer (music/services.py), shown on a
    link's hover"""
    return services.link(services.current(load_config()), *words)


def _spotify_app() -> bool:
    """Whether the Spotify desktop app is installed: it opens spotify: addresses. Only what it plays is recorded
    (music/nowplaying.py), so a suggestion played in the browser would not count."""
    try:
        import winreg
        winreg.CloseKey(winreg.OpenKey(winreg.HKEY_CLASSES_ROOT, "spotify"))
        return True
    except OSError:
        return False


def spotify_uri(artist: str, title: str = "") -> str:
    """The spotify:search: address of a suggested artist or song, which Spotify opens on its own search."""
    return f"spotify:search:{quote(' '.join(w for w in (artist, title) if w))}"


def open_song(artist: str, title: str = "") -> dict:
    """Open an artist or song in the music app chosen on this computer: Spotify's app when it is installed, else
    the chosen service's search in the browser (which opens its app where one takes such links)."""
    service = services.current(load_config())
    if service != "spotify":
        webbrowser.open(services.link(service, artist, title))
        return {"opened": "browser"}
    uri = spotify_uri(artist, title)
    if _spotify_app():
        os.startfile(uri)
        return {"opened": "app"}
    kind, _, rest = uri.removeprefix("spotify:").partition(":")
    webbrowser.open(f"https://open.spotify.com/{kind}/{rest}")
    return {"opened": "browser"}


def previews() -> dict:
    """Whether songs have previews: only from Deezer, so not while it is off (the songs still open in the app)."""
    from playlist_tracker.music import musicbrainz
    return {"on": musicbrainz.deezer_on()}


def preview(artist: str, title: str) -> dict:
    """The address of a suggested song's 30 second preview on Deezer, played in the window, or None (always without
    Deezer)."""
    if not previews()["on"]:
        return {"url": None}
    now = time.monotonic()
    url, at = _previews.get((artist, title), (None, -PREVIEW_SECONDS))
    if now - at >= PREVIEW_SECONDS:
        from playlist_tracker.music import artwork
        try:
            url = artwork.find_preview(artist, title)
        except Exception:  # offline or Deezer's rate limit: asked again on the next click
            return {"url": None}
        _previews[(artist, title)] = (url, now)
    return {"url": url}


def _look_up(arrived: Callable[[], None]) -> None:
    global _lookup
    try:
        limits = plan.limits()
        recommend.discover(limits["discover_artists"], limits["discover_songs"], fetch=True, force=True)
    finally:
        with _lookup_lock:
            _lookup = None
    arrived()


# The seeds named in why a suggestion came, the rest together
WHY_NAMED = 4


def why(item: dict, songs: bool = False) -> list[dict]:
    """What each seed added to a suggestion's score, {name, share, text} with share of the whole, the largest
    WHY_NAMED by name and the rest together."""
    shares = item.get("shares") or []
    total = sum(share for _, share in shares)
    if not total:
        return []
    found = [{"name": name, "share": share / total} for name, share in shares[:WHY_NAMED]]
    if len(shares) > WHY_NAMED:
        rest = sum(share for _, share in shares[WHY_NAMED:]) / total
        found.append({"name": t("discover.why_rest_songs" if songs else "discover.why_rest",
                                count=number(len(shares) - WHY_NAMED)), "share": rest, "rest": True})
    for entry in found:
        entry["text"] = t("discover.why_share", value=number(round(entry["share"] * 100)))
    return found


def _song(song: dict, played_artist: bool) -> dict:
    first = listening._credit_parts(song["artist"])[0]
    return {
        "key": loose(song["key"]), "why": why(song, songs=True),
        "title": song["name"], "subtitle": song["artist"], "because": because_text(song["because"], songs=True),
        "image": cover_url(song["artist"], "", song["name"]),
        "artist_image": artist_url(first),
        "link": open_link(song["artist"], song["name"]),
        # A song of an artist played opens that artist's page
        "artist_key": listening.key(first) if played_artist else None,
    }


def _day(day: str) -> str:
    moment = date.fromisoformat(day)
    return f"{moment.day} {month_name(moment.month, short=True)}"


def discovery_report() -> dict | None:
    """The discovery report for the page: which suggested artists were played since, None before any."""
    found = recommend.report()
    if not found["suggested"]:
        return None
    summary = t("discover.report.summary", listened=number(found["listened"]), suggested=number(found["suggested"]))
    if found["favorites"]:
        summary += t("discover.report.favorites", count=number(found["favorites"]))
    return {
        "title": t("discover.report.title"), "summary": summary,
        "suggested": found["suggested"], "listened": found["listened"], "favorites": found["favorites"],
        "rows": [{
            "title": r["name"], "image": artist_url(r["name"]), "state": r["state"],
            "state_text": t(f"discover.report.{r['state']}"),
            "detail": t("discover.report.plays", count=number(r["plays"])) if r["plays"] else
            t("discover.report.since", day=_day(r["day"])),
            "artist_key": listening.key(r["name"]) if r["plays"] else None,
        } for r in found["rows"]],
    }


def _set(key: str, value) -> None:
    """Keep a Discover setting and send it to the other devices with the next sync."""
    config = load_config()
    config[key] = value
    sync.settings_changed(config)
    save_config(config)


def _hidden() -> list[dict]:
    """The hidden suggestions still left out, kept so when some came back or got their day."""
    stored = load_config().get("DISCOVER_HIDDEN") or []
    live = recommend.live_hidden(stored)
    if live != stored:
        _set("DISCOVER_HIDDEN", live)
    return live


def hide(kind: str, key: str, name: str) -> dict:
    """Leave an artist or a song out of the suggestions for HIDDEN_DAYS days, the next one taking its place."""
    hidden = [h for h in _hidden() if (h["kind"], h["key"]) != (kind, key)]
    _set("DISCOVER_HIDDEN", [*hidden, {"kind": kind, "key": key, "name": name, "at": date.today().isoformat()}])
    return {"ok": True}


def show(kind: str, key: str) -> dict:
    """Suggest a hidden artist or song again at once."""
    _set("DISCOVER_HIDDEN", [h for h in _hidden() if (h["kind"], h["key"]) != (kind, key)])
    return hidden_list()


def hidden_list() -> dict:
    """The hidden suggestions for the settings, the latest hidden first, each with the days until it comes back."""
    today = date.today()
    return {"days": recommend.HIDDEN_DAYS, "items": [
        {**h, "back_in": max(1, (date.fromisoformat(h["at"]) - today).days + recommend.HIDDEN_DAYS)}
        for h in reversed(_hidden())]}


def set_fame(setting: str) -> dict:
    """Suggest the best known third of the artists, the middle one or the lesser known one, the last with Premium
    only."""
    if setting not in plan.limits()["fame"]:
        return {"ok": False, "locked": True}
    _set("DISCOVER_FAME", setting if setting in recommend.FAME_BANDS else "balanced")
    return {"ok": True}


def weekly_note() -> dict | None:
    """The note on top of Discover (music/note.py) as its lines: a title, the days it is about, sentences and the
    songs to go back to, and without Premium when the next one comes."""
    every = plan.limits()["ai_days"]
    found = note.note(every)
    if not found:
        return None
    lines = []
    # The wording turns with the note's day: three ways to tell the top artist and two the new songs
    turn = note.note_turn(date.fromisoformat(found["day"]))
    if found["top"]:
        lines.append(t(f"note.top.{turn % 3}", artist=found["top"]["name"], count=number(found["top"]["plays"])))
    if found["new"]:
        lines.append(t(f"note.new_one.{turn % 2}") if found["new"] == 1
                     else t(f"note.new.{turn % 2}", count=number(found["new"])))
    if found["part"]:
        lines.append(t(f"note.part.{found['part']}"))
    if found["change"] is not None and found["change"] != 0:
        lines.append(t("note.more" if found["change"] > 0 else "note.less", value=number(abs(found["change"]))))
    return {
        "title": t("note.daily" if every == 1 else "note.weekly"),
        "span": t("note.span", start=_day(found["start"]), end=_day(found["end"])),
        "lines": lines,
        "back_title": t("note.back"),
        "back": [{"title": r["name"], "subtitle": r["artist"], "track_key": r["key"],
                  "image": cover_url(r["artist"], r["album"], r["name"]),
                  "detail": t("note.back_plays", count=number(r["plays"]))} for r in found["back"]],
        "next": None if every == 1 else t("note.next", day=_day(found["next"])),
    }


def recommendations(arrived: Callable[[], None]) -> dict:
    """{title, artists, new_songs, known_songs, loading, empty}: the suggested artists with the reason and their
    top tracks, and the suggested songs by new artists and by artists played."""
    global _lookup, _looked_up_at
    limits = plan.limits()
    _hidden()
    found = recommend.discover(limits["discover_artists"], limits["discover_songs"])
    looking = False
    if not found["complete"]:
        with _lookup_lock:
            if _lookup is None and time.time() - _looked_up_at >= LOOKUP_RETRY_SECONDS:
                _looked_up_at = time.time()
                _lookup = threading.Thread(target=_look_up, args=(arrived,), name="recommend", daemon=True)
                _lookup.start()
            looking = _lookup is not None
    fame = recommend.fame_setting(limits)
    hidden_songs = recommend.hidden_keys("song")
    worked_out = datetime.fromtimestamp(found["at"], timezone.utc)
    recent = recommend.recent_keys(worked_out, recommend.rotate_days(limits["discover_days"]))
    left = lambda songs: recommend.pick_songs(songs, limits["discover_songs"], hidden_songs, recent["songs"])
    # Without Premium: when the next ones come, and what Premium would bring
    next_day = worked_out.astimezone().date() + timedelta(days=limits["discover_days"])
    return {
        "title": t("recommend.title"), "empty": t("recommend.none"), "loading": looking, "why": t("discover.why"),
        "fame": fame,
        "locked_fames": [f for f in recommend.FAME_BANDS if f not in limits["fame"]],
        "lesser_lock": t("discover.lesser_locked"),
        "premium_note": None if plan.current() == plan.PREMIUM
        else t("discover.premium_note", day=_day(next_day.isoformat())),
        "artists": [{
            "key": loose(recommend.fold(a["name"])), "why": why(a),
            "title": a["name"], "subtitle": because_text(a["because"]), "because": a["because"],
            "image": artist_url(a["name"]), "round": True, "link": open_link(a["name"]),
            "tracks": [{"title": tr["title"], "subtitle": tr["artist"],
                        "image": cover_url(tr["artist"], tr["album"], tr["title"]),
                        "link": open_link(tr["artist"], tr["title"]), "deezer": tr["link"]}
                       for tr in a["tracks"]],
        } for a in recommend.pick_artists(found["artists"], limits["discover_artists"],
                                          recommend.hidden_keys("artist"), fame, recent["artists"])],
        "new_songs": [_song(s, False) for s in left(found["new"])],
        "known_songs": [_song(s, True) for s in left(found["known"])],
        "report": discovery_report(),
        "note": weekly_note(),
    }
