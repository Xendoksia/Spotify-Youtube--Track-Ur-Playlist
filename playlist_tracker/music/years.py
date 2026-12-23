"""
The year each played song first came out, for the "music age" card: its first release at MusicBrainz. With the
DEEZER setting on, the earliest year of its studio versions' albums at Deezer comes first (MusicBrainz has none, or
did not answer in time), Deezer giving reissues their own dates. Looked up one song at a time on a background thread. Found years and misses are
kept in artwork/years.json: Deezer's year comes first, as MusicBrainz often answers slowly, and MusicBrainz is then
asked about each song in turn (again after a week when it did not answer). A miss is tried again after a week. The
phone reads them from the account (core/sync.py push_years, the song_years table).
"""

from __future__ import annotations

import json
import queue
import re
import threading
import time
import urllib.parse
from typing import Callable

from playlist_tracker.music import artist_info, artwork, listening, musicbrainz, shared_cache

CACHE_PATH = artwork.ART_DIR / "years.json"
RETRY_SECONDS = 7 * 24 * 3600
# Albums of a song's versions looked at, the search's best matches first
ALBUMS = 6
EARLIEST = 1900

_lock = threading.Lock()
_cache: dict[str, dict] | None = None
_queue: queue.Queue = queue.Queue()
_waiting: set[str] = set()
_callbacks: list[Callable[[], None]] = []
_worker: threading.Thread | None = None


def song_key(artist: str, name: str) -> str:
    """The same song under its versions' names: the main artist and the title without version notes."""
    return f"{listening.key(listening._credit_parts(artist)[0])}|{listening.key(artwork._plain_title(name))}"


def _load() -> dict[str, dict]:
    global _cache
    if _cache is None:
        try:
            _cache = json.loads(CACHE_PATH.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            _cache = {}
    return _cache


def _save() -> None:
    CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
    CACHE_PATH.write_text(json.dumps(_load(), ensure_ascii=False), encoding="utf-8")


def cached(artist: str, name: str) -> int | None:
    """The year found for the song, or None (not looked up yet, or not found)."""
    with _lock:
        entry = _load().get(song_key(artist, name))
    return entry.get("year") if entry else None


def _deezer_search(query: str) -> list[dict]:
    answer = artwork._get(f"{artwork.SEARCH_URL}/search?" + urllib.parse.urlencode({"q": query, "limit": 25}))
    if "error" in answer:
        raise LookupError(answer["error"])
    return answer.get("data") or []


def _first_release(main: str, title: str) -> int | None:
    """The song's first release year at MusicBrainz, None when it has none; raises when it cannot be asked."""
    answer = artist_info._musicbrainz("/recording", query=f'recording:"{title}" AND artist:"{main}"', limit=15)
    found = []
    for recording in answer.get("recordings") or []:
        date = recording.get("first-release-date") or ""
        names = " ".join(credit.get("name", "") for credit in recording.get("artist-credit") or []
                         if isinstance(credit, dict))
        if (recording.get("score", 0) >= 85 and date[:4].isdigit() and int(date[:4]) >= EARLIEST
                and listening.key(main) in listening.key(names)
                and listening.key(recording.get("title", "")) == listening.key(title)):
            found.append(int(date[:4]))
    return min(found) if found else None


def _live(text: str) -> bool:
    return bool(re.search(r"(?<![a-z])live(?![a-z])", text, re.IGNORECASE))


def _deezer_year(main: str, title: str) -> int | None:
    """The earliest year of the song's studio versions' albums at Deezer, albums and EPs before singles (a
    single's date is at times wrong by years); compilations and live recordings are left out. Deezer gives
    reissues their own dates, so this is the second choice."""
    albums: list[int] = []
    # Deezer's field search finds nothing for some songs its plain search finds
    for query in (f'artist:"{main}" track:"{title}"', f"{main} {title}"):
        for result in _deezer_search(query):
            album = result.get("album") or {}
            if (listening.key((result.get("artist") or {}).get("name", "")) != listening.key(main)
                    or listening.key(artwork._plain_title(result.get("title", ""))) != listening.key(title)
                    or _live(f"{result.get('title', '')} {album.get('title', '')}")):
                continue
            if album.get("id") and album["id"] not in albums:
                albums.append(album["id"])
        if albums:
            break
    full, singles = [], []
    for album in albums[:ALBUMS]:
        details = artwork._get(f"{artwork.SEARCH_URL}/album/{album}")
        year = (details.get("release_date") or "")[:4]
        if "error" in details or details.get("record_type") == "compile" or not year.isdigit() or int(year) < EARLIEST:
            continue
        (singles if details.get("record_type") == "single" else full).append(int(year))
    return min(full or singles) if full or singles else None


def _confirm(entry: dict) -> bool:
    """Ask MusicBrainz for a song Deezer gave a year (or none): its first release year replaces Deezer's when it
    has one. Returns whether the year changed; the entry is left to try again later when it did not answer."""
    try:
        first = _first_release(listening._credit_parts(entry["artist"])[0], artwork._plain_title(entry["name"]))
    except Exception:  # MusicBrainz is slow at times: tried again after a while
        entry["asked"] = int(time.time())
        return False
    entry["confirmed"] = True
    if first and first != entry.get("year"):
        entry["year"] = first
        # Sent to the phone again (core/sync.py push_years)
        entry["synced"] = False
        return True
    return False


def _unconfirmed() -> dict | None:
    """A song whose Deezer year MusicBrainz has not confirmed and was not asked about lately, most played first."""
    now = time.time()
    entries = [entry for entry in _load().values()
               if not entry.get("confirmed") and "artist" in entry and now - entry.get("asked", 0) > RETRY_SECONDS]
    return max(entries, key=lambda entry: entry.get("plays", 0)) if entries else None


def _work() -> None:
    """First every waiting song's year at Deezer (fast), then one by one MusicBrainz's word on them (slow)."""
    while True:
        try:
            artist, name, plays = _queue.get(timeout=2)
        except queue.Empty:
            with _lock:
                entry = _unconfirmed()
            if entry is None:
                time.sleep(30)
                continue
            changed = _confirm(entry)
            with _lock:
                _save()
                callbacks = list(_callbacks) if changed else []
            for callback in callbacks:
                callback()
            continue
        key = song_key(artist, name)
        deezer = musicbrainz.deezer_on()
        try:
            main, title = listening._credit_parts(artist)[0], artwork._plain_title(name)
            # The year of a song is the same for everyone (shared_cache)
            year = _deezer_year(main, title) if deezer else shared_cache.lookup(
                shared_cache.cache_key("year", main, title), lambda: _first_release(main, title))
        except Exception:  # offline, Deezer's limit or MusicBrainz busy: asked again when the card is next shown
            with _lock:
                _waiting.discard(key)
            # MusicBrainz is left alone for minutes after a failure, so the queue waits longer for it
            time.sleep(5 if deezer else 60)
            continue
        with _lock:
            _load()[key] = {"year": year, "at": int(time.time()), "artist": artist, "name": name, "plays": plays,
                            # MusicBrainz's own year needs no confirming
                            **({} if deezer else {"confirmed": True})}
            _waiting.discard(key)
            _save()
            callbacks = list(_callbacks)
        for callback in callbacks:
            callback()


def request(songs: list[tuple[str, str, int]], done: Callable[[], None]) -> int:
    """Look up in the background the songs (artist, name, plays) not known yet, calling done() as each is found;
    returns how many are still being looked up."""
    global _worker
    with _lock:
        if done not in _callbacks:
            _callbacks.append(done)
        missing = 0
        for artist, name, plays in songs:
            key = song_key(artist, name)
            entry = _load().get(key)
            if entry and (entry.get("year") is not None or time.time() - entry.get("at", 0) < RETRY_SECONDS):
                continue
            missing += 1
            if key not in _waiting:
                _waiting.add(key)
                _queue.put((artist, name, plays))
        if _worker is None:
            _worker = threading.Thread(target=_work, name="years", daemon=True)
            _worker.start()
    return missing


def unsynced(limit: int) -> list[tuple[str, int | None]]:
    """Song keys and years not sent to the account yet (the phone reads them from there)."""
    with _lock:
        return [(key, entry.get("year")) for key, entry in _load().items() if not entry.get("synced")][:limit]


def mark_synced(keys: list[str]) -> None:
    with _lock:
        cache = _load()
        for key in keys:
            if key in cache:
                cache[key]["synced"] = True
        _save()


def mark_all_unsynced() -> None:
    """Another account logged in: it gets every year."""
    with _lock:
        for entry in _load().values():
            entry["synced"] = False
        _save()
