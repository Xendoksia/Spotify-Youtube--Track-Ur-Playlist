"""
New releases of the artists played (the New releases section, chosen 2026-12-05): their albums, EPs and singles of
the last RECENT_DAYS days and the coming ones already listed. An artist counts once played at least MIN_PLAYS times
across at least MIN_TRACKS songs, so one heard by chance does not fill the list.

They come from MusicBrainz, through ListenBrainz's list of every release of the last RECENT_DAYS days and as many
ahead (music/listenbrainz.py), asked for once a day and matched to the artists by their MusicBrainz id when it is
known, else by name; only the songs of the ones out are asked of MusicBrainz, once for each. With Premium, which looks
further ahead than that list reaches, the coming ones up to AHEAD_DAYS ahead are searched for at MusicBrainz too,
FAR_GROUP artists in one search. With the DEEZER setting on they come from Deezer instead, each artist's up to
AHEAD_DAYS ahead.

Versions of an earlier record (remastered, instrumental, a cappella, deluxe and the like) are not releases of their
own: they are kept apart, to be named in a line. A single that is on an album of the same artist in the list goes
into that album. A release counts as heard when one of its songs was played. Neither needs an account, and the
answers are kept in artwork/releases.json and looked up again once a day.
"""

from __future__ import annotations

import json
import re
import threading
import time
from datetime import date, timedelta
from pathlib import Path
from typing import Callable

from playlist_tracker.music import artwork, cover_policy, listenbrainz, listening, musicbrainz
from playlist_tracker.music.artwork import ART_DIR, SEARCH_URL, _get, _plain_title
from playlist_tracker.music.listening import DB_PATH
from playlist_tracker.music.recommend import _artist_entry, _data, fold, heard_songs, song_key

CACHE_PATH = ART_DIR / "releases.json"
RECENT_DAYS = 30
AHEAD_DAYS = 150
MIN_PLAYS = 5
# The most played artists whose every release brings a notification on its day (Premium)
ALERT_ARTISTS = 20
MIN_TRACKS = 2
# An artist's releases are looked up again after this long
REFRESH_SECONDS = 24 * 3600
# Deezer lists an artist's releases newest first, mostly: enough of them to hold the last month and the coming ones
ALBUMS_READ = 50
TYPES = ("album", "ep", "single")
# The artists searched for together at MusicBrainz for the releases further ahead, so a day's search is a few requests
FAR_GROUP = 20
VERSION = re.compile(r"\b(remaster(ed)?|instrumentals?|a ?cappellas?|acapellas?|deluxe|anniversary|expanded|"
                     r"sped up|slowed|karaoke|re-?recorded|commentary)\b", re.IGNORECASE)

_lock = threading.Lock()
_cache: dict | None = None


def _load() -> dict:
    global _cache
    if _cache is None:
        try:
            _cache = json.loads(CACHE_PATH.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            _cache = {}
        _cache.setdefault("artists", {})
        _cache.setdefault("covers", {})
        # The songs of the releases out, by MusicBrainz release id: they do not change
        _cache.setdefault("tracks", {})
    return _cache


def _save() -> None:
    CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
    temporary = CACHE_PATH.with_suffix(".tmp")
    temporary.write_text(json.dumps(_cache, ensure_ascii=False), encoding="utf-8")
    temporary.replace(CACHE_PATH)


def artists(db_path: Path = DB_PATH) -> list[dict]:
    """The artists whose releases are followed, most played first, each with its place among every artist played:
    {key, name, rank, plays}."""
    every = listening.credited_artists(db_path)
    return [{"key": a["key"], "name": a["name"], "rank": index, "plays": a["plays"]}
            for index, a in enumerate(every, 1) if a["plays"] >= MIN_PLAYS and a["tracks"] >= MIN_TRACKS]


def is_version(title: str) -> bool:
    """A new version of an earlier record rather than a release of its own."""
    return bool(VERSION.search(title or ""))


def plain(title: str) -> str:
    """A title for matching: without version notes, case or accents, so "Faint - Live" matches "Faint"."""
    return fold(_plain_title(title))


def _stale(entry: dict | None) -> bool:
    return not entry or time.time() - entry["at"] >= REFRESH_SECONDS


def _tracks(get: Callable, album_id: int) -> list[str]:
    return [t.get("title", "") for t in _data(get, f"{SEARCH_URL}/album/{album_id}/tracks?limit=100")]


def look_up(name: str, today: date, get: Callable = _get) -> dict:
    """An artist's releases from RECENT_DAYS ago to AHEAD_DAYS ahead, from Deezer: {at, releases: [{id, title,
    type, date, tracks}]}, the songs of the ones out already. Raises LookupError when Deezer answers an error."""
    artist_id = _artist_entry(name, get, fetch=True)["id"]
    found = []
    if artist_id:
        first, last = (today - timedelta(days=RECENT_DAYS)).isoformat(), (today + timedelta(days=AHEAD_DAYS)).isoformat()
        for album in _data(get, f"{SEARCH_URL}/artist/{artist_id}/albums?limit={ALBUMS_READ}"):
            day = album.get("release_date") or ""
            if not first <= day <= last or album.get("record_type") not in TYPES:
                continue
            released = day <= today.isoformat()
            found.append({"id": album["id"], "title": album.get("title", ""), "type": album["record_type"],
                          "date": day, "tracks": _tracks(get, album["id"]) if released else []})
            if album.get("cover_big"):
                with _lock:
                    _load()["covers"][str(album["id"])] = album["cover_big"]
    return {"at": time.time(), "releases": found}


def _known_id(artist: dict) -> str | None:
    """An artist's MusicBrainz id, when its facts were read (artist_info), so a same named artist is not taken."""
    # Imported here: artist_info reads artwork's folder
    from playlist_tracker.music import artist_info
    facts = artist_info.cached(artist["key"])
    return facts.get("id") if facts else None


def _titles(release_id: str) -> list[str]:
    with _lock:
        kept = _load()["tracks"].get(release_id)
    if kept is None:
        kept = musicbrainz.release_titles(release_id)
        with _lock:
            _load()["tracks"][release_id] = kept
    return kept


# The words joining two artists credited together that the plays' credits keep in one name ("Bring Me the Horizon &
# Sega Bodega"), as a band may carry one in its own ("Simon & Garfunkel")
_JOINED = re.compile(r" (?:&|x|and|with) ", re.IGNORECASE)


def lead_names(credit: str) -> list[str]:
    """The names a release's credit may be an artist's under, folded: its first credited artist, and that name up
    to a joining word, so "Bring Me the Horizon & Sega Bodega" is Bring Me the Horizon's and "Simon & Garfunkel"
    still Simon & Garfunkel's."""
    first = listening._credit_parts(credit)[0] if credit else ""
    return list(dict.fromkeys([fold(first), fold(_JOINED.split(first)[0])]))


def refresh_free(today: date, db_path: Path = DB_PATH) -> bool:
    """Look up every artist's releases at once from ListenBrainz's list, unless looked up in the last day; True
    when they were. A release is an artist's when the artist is its first credited one: by id when the artist's is
    known, else by name. Raises when ListenBrainz or MusicBrainz fails, the songs found so far kept."""
    with _lock:
        if time.time() - _load().get("fresh_at", 0) < REFRESH_SECONDS:
            return False
    found = listenbrainz.fresh_releases(RECENT_DAYS)
    by_name: dict[str, list[dict]] = {}
    for release in found:
        for name in lead_names(release["credit"]):
            by_name.setdefault(name, []).append(release)
    by_id = {}
    for release in found:
        if release["artists"]:
            by_id.setdefault(release["artists"][0], []).append(release)
    entries = {}
    try:
        for artist in artists(db_path):
            known = _known_id(artist)
            kept = []
            for release in by_id.get(known, []) if known else by_name.get(fold(artist["name"]), []):
                out = release["date"] <= today.isoformat()
                kept.append({"id": release["id"], "title": release["title"], "type": release["type"],
                             "date": release["date"], "tracks": _titles(release["release"]) if out else []})
                if release["cover"]:
                    with _lock:
                        _load()["covers"][release["id"]] = release["cover"]
            entries[artist["key"]] = {"at": time.time(), "releases": kept}
    finally:
        with _lock:
            _save()
    with _lock:
        _load()["artists"].update(entries)
        _load()["fresh_at"] = time.time()
        _save()
    return True


def _far_wanted() -> bool:
    """Whether the plan looks further ahead than ListenBrainz's list reaches (Premium)."""
    from playlist_tracker.core import plan
    return plan.limits()["release_ahead_days"] > RECENT_DAYS


def _far_stale() -> bool:
    with _lock:
        return time.time() - (_load().get("far") or {}).get("at", 0) >= REFRESH_SECONDS


def refresh_far(today: date, db_path: Path = DB_PATH) -> bool:
    """Search MusicBrainz for the artists' coming releases past ListenBrainz's list, up to AHEAD_DAYS ahead, unless
    searched in the last day; True when they were. A release is an artist's as in refresh_free. Raises when
    MusicBrainz fails, to be tried again on the next visit."""
    if not _far_stale():
        return False
    followed = artists(db_path)
    first = (today + timedelta(days=RECENT_DAYS + 1)).isoformat()
    last = (today + timedelta(days=AHEAD_DAYS)).isoformat()
    found: dict[str, list[dict]] = {}
    for start in range(0, len(followed), FAR_GROUP):
        group = [(artist, _known_id(artist)) for artist in followed[start:start + FAR_GROUP]]
        coming = musicbrainz.coming_releases([known for _, known in group if known],
                                             [artist["name"] for artist, known in group if not known], first, last)
        for release in coming:
            for artist, known in group:
                if release["artists"][:1] == [known] if known else fold(artist["name"]) in lead_names(release["credit"]):
                    found.setdefault(artist["key"], []).append(
                        {"id": release["id"], "title": release["title"], "type": release["type"],
                         "date": release["date"], "tracks": []})
                    break
    with _lock:
        _load()["far"] = {"at": time.time(), "artists": found}
        _save()
    return True


def refresh(today: date | None = None, get: Callable = _get, db_path: Path = DB_PATH) -> bool:
    """Look up the artists not looked up in the last day; True when any was. Stops at Deezer's first error, as the
    rest would fail too, and keeps what came. Without Deezer, all at once (refresh_free), and with Premium the ones
    further ahead (refresh_far)."""
    today = today or date.today()
    if not musicbrainz.deezer_on():
        changed = False
        try:
            changed = refresh_free(today, db_path)
        except Exception:  # offline, or ListenBrainz or MusicBrainz busy: tried again on the next visit
            pass
        if _far_wanted():
            try:
                changed = refresh_far(today, db_path) or changed
            except Exception:  # MusicBrainz busy: tried again on the next visit
                pass
        return changed
    changed = False
    for artist in artists(db_path):
        with _lock:
            entry = _load()["artists"].get(artist["key"])
        if not _stale(entry):
            continue
        try:
            entry = look_up(artist["name"], today, get)
        except Exception:  # offline or Deezer's limit: tried again on the next visit
            break
        with _lock:
            _load()["artists"][artist["key"]] = entry
            _save()
        changed = True
    return changed


def needs_refresh(db_path: Path = DB_PATH) -> bool:
    if not musicbrainz.deezer_on():
        with _lock:
            fresh_stale = time.time() - _load().get("fresh_at", 0) >= REFRESH_SECONDS
        return fresh_stale or (_far_wanted() and _far_stale())
    with _lock:
        cached = _load()["artists"]
    return any(_stale(cached.get(a["key"])) for a in artists(db_path))


def cover_url(album_id: str) -> str | None:
    with _lock:
        return _load()["covers"].get(str(album_id))


def releases(today: date | None = None, db_path: Path = DB_PATH) -> dict:
    """What the section shows, from the kept lookups: {"out": releases out, newest first, "coming": coming ones,
    soonest first, "versions": new versions of earlier records}. Each {id, title, type, date, artist, artist_key,
    rank, heard, singles (singles of it in the list), songs (how many, 0 before it is out), first_track}."""
    today = today or date.today()
    first = (today - timedelta(days=RECENT_DAYS)).isoformat()
    heard = heard_songs(db_path)
    with _lock:
        cached = dict(_load()["artists"])
        # The ones further ahead, kept apart (refresh_far), only without Deezer
        far = {} if musicbrainz.deezer_on() else dict((_load().get("far") or {}).get("artists") or {})
    out, coming, versions = [], [], []
    for artist in artists(db_path):
        found = [r for r in (cached.get(artist["key"]) or {}).get("releases", []) if r["date"] >= first]
        found += [r for r in far.get(artist["key"], []) if r["id"] not in {f["id"] for f in found}]
        # The songs of each album or EP out already, by its id, to find the singles that are on it
        albums = {str(r["id"]): {plain(song) for song in r["tracks"]} for r in found
                  if r["type"] != "single" and r["date"] <= today.isoformat() and not is_version(r["title"])}
        items, singles = [], {}
        for release in found:
            item = {"id": str(release["id"]), "title": release["title"], "type": release["type"],
                    "date": release["date"], "artist": artist["name"], "artist_key": artist["key"],
                    "rank": artist["rank"], "singles": 0, "songs": len(release["tracks"]),
                    "first_track": release["tracks"][0] if release["tracks"] else release["title"],
                    "heard": any(song_key(artist["name"], song) in heard for song in release["tracks"])}
            on_album = next((album_id for album_id, songs in albums.items() if plain(release["title"]) in songs), None)
            if is_version(release["title"]):
                versions.append(item)
            elif release["date"] > today.isoformat():
                coming.append(item)
            elif release["type"] == "single" and on_album:
                singles[on_album] = singles.get(on_album, 0) + 1
            else:
                items.append(item)
        for item in items:
            item["singles"] = singles.get(item["id"], 0)
        out.extend(items)
    out.sort(key=lambda r: (r["date"], -r["rank"]), reverse=True)
    coming.sort(key=lambda r: (r["date"], r["rank"]))
    versions.sort(key=lambda r: r["date"], reverse=True)
    return {"out": out, "coming": coming, "versions": versions}


def alerts(since: date, today: date, watched: list[dict], db_path: Path = DB_PATH) -> list[dict]:
    """The releases to tell of: out after since up to today, by the ALERT_ARTISTS most played artists, or chosen to
    be told of (watched, by id, any artist). Versions of earlier records are not told of."""
    watched_ids = {str(w.get("id")) for w in watched}
    top = {a["key"] for a in artists(db_path)[:ALERT_ARTISTS]}
    found = releases(today, db_path)["out"]
    return [r for r in found if since.isoformat() < r["date"] <= today.isoformat()
            and (r["artist_key"] in top or r["id"] in watched_ids)]


def fetch_cover(album_id: str) -> Path | None:
    """A release's cover, kept under artwork/releases, or None, also while covers are off or this one is blocked
    (cover_policy)."""
    if not cover_policy.release_allowed(str(album_id)):
        return None
    return artwork._fetch_now(artwork._path("releases", str(album_id)), lambda: cover_url(album_id))
