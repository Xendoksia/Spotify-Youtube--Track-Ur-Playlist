"""
Artists and songs to discover, found from what is played most lately. The artist model (music/model.py) lists
the artists alike to each of the artists played, and an artist alike to several of them, or high in their lists,
comes first. An artist the model does not know is looked up on ListenBrainz instead (music/listenbrainz.py, by its
MusicBrainz id), or with the DEEZER setting on, in Deezer's public API (RECOMMEND_SOURCE: "hybrid", or "model" or
"deezer" alone). The song model does the same from the songs played most. Artists and songs already played are left
out, while an unplayed song of an artist played is kept. Neither needs an account and only artist names and the
catalogs' ids are sent. Their lookups are cached in artwork/related.json.
"""

from __future__ import annotations

import json
import math
import threading
import time
import unicodedata
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from typing import Callable
from urllib.parse import urlencode

from playlist_tracker.core import plan
from playlist_tracker.core.config import load_config
from playlist_tracker.music import listenbrainz, listening, model, musicbrainz
from playlist_tracker.music.model import loose
from playlist_tracker.music.artwork import ART_DIR, RETRY_SECONDS, SEARCH_URL, _get, _plain_title
from playlist_tracker.music.listening import DB_PATH, key

CACHE_PATH = ART_DIR / "related.json"
# The Discover section's suggestions, worked out again once the plan's discover_days have begun since the last time
# (core/plan.py, daily with Premium and weekly without): between two, what is played since is only taken out of them
DISCOVER_PATH = ART_DIR / "discover.json"
# Raised when the models in models/ change, so the saved suggestions are worked out again with them at once
MODEL_VERSION = 6
# The artists suggested each day, kept for the discovery report: which of them were played afterwards
HISTORY_PATH = ART_DIR / "discover_history.json"
# The songs suggested each day, so the next days suggest others
SONG_HISTORY_PATH = ART_DIR / "discover_songs.json"
# What was suggested on this many days before the suggestions are worked out gives its place to the next, so each
# time brings new ones, and comes back only when nothing new is left. Worked out weekly, the two weeks before
ROTATE_DAYS = 2


def rotate_days(discover_days: int) -> int:
    return max(ROTATE_DAYS, 2 * discover_days)
HISTORY_DAYS = 60
REPORT_DAYS = 30
# A suggested artist among this many most played of the report's days has become a favorite
FAVORITE_TOP = 10
# The report is about this many of the artists suggested, the favorites and the played ones first
REPORT_ROWS = 5
# The artists the suggestions start from, by their recent plays
SEEDS = 10
# A play counts half as much after this many days, so the suggestions follow what is played lately
HALF_LIFE_DAYS = 30
# Related artists read for each seed, best first
RELATED = 20
TOP_TRACKS = 3
# Deezer's top list may hold the same song twice (single and album), so more are read than shown
TOP_TRACKS_READ = 8
# Each time a seed's suggestion is picked, what the seed adds to the rest is multiplied by this, so a few
# much played artists do not fill every place and the others get theirs
SEED_DECAY = 0.5
# The model's settings, which did best in its tests (models/README.md): more seeds and more of each one's list
MODEL_SEEDS = 30
MODEL_RELATED = 50
MODEL_SEED_DECAY = 0.75
SONG_SEEDS = 30
# At most this many suggested songs of one artist in a list, so a few artists do not fill it
SONG_PER_ARTIST = 2
# An artist whose top list came back empty is asked again after this long
EMPTY_RETRY_SECONDS = 3600
# Related artists and top tracks change slowly, so they are looked up again after this long
REFRESH_SECONDS = 30 * 24 * 3600

# More artists and songs are worked out than shown: a third of the artists for each fame setting, and enough left
# for the days after when one is hidden or was suggested lately
ARTIST_POOL = 90
SONG_POOL = 40
# The fame setting (DISCOVER_FAME) shows one third of the artists worked out, by how well known they are: the best
# known, the middle or the lesser known third, each in the model's order, so no two settings show the same
FAME_BANDS = {"known": 0, "balanced": 1, "lesser": 2}
# ListenBrainz's listener counts, in the model, are about a hundredth of Deezer's fan counts, and low for many
# artists Deezer knows well (Turkish ones above all), so the larger of the two on one scale is taken
LISTENERS_SCALE = 2.0

_lock = threading.Lock()
_cache: dict | None = None


def fold(text: str) -> str:
    """A name without case, accents or Turkish letters: Deezer spells Göksel as "Goksel"."""
    text = (text or "").replace("ı", "i").replace("İ", "i")
    decomposed = unicodedata.normalize("NFKD", text.casefold())
    return " ".join("".join(c for c in decomposed if not unicodedata.combining(c)).split())


def _load() -> dict:
    global _cache
    if _cache is None:
        try:
            _cache = json.loads(CACHE_PATH.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            _cache = {}
        _cache.setdefault("artists", {})
        _cache.setdefault("tracks", {})
        _cache.setdefault("ids", {})
    return _cache


def _save() -> None:
    CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
    temporary = CACHE_PATH.with_suffix(".tmp")
    temporary.write_text(json.dumps(_cache, ensure_ascii=False), encoding="utf-8")
    temporary.replace(CACHE_PATH)


def _fresh(entry: dict | None) -> bool:
    if not entry:
        return False
    return time.time() - entry["at"] < (RETRY_SECONDS if entry.get("missing") else REFRESH_SECONDS)


def seeds(now: datetime | None = None, limit: int = SEEDS, db_path: Path = DB_PATH) -> list[dict]:
    """The artists played most lately, {key, name, weight}: each play weighs half as much every HALF_LIFE_DAYS
    days, and a collaboration counts for the artists it credits."""
    now = now or datetime.now(timezone.utc)
    with listening.open_db(db_path) as db:
        # Artists and songs not counted (listening.IGNORED_KEY) are no seeds, but still count as heard
        rows = db.execute("SELECT artist, played_at FROM counted").fetchall()
    solo = listening.known_artists(row[0] for row in rows)
    artists: dict[str, dict] = {}
    for artist, played_at in rows:
        age = max(0.0, (now - listening.from_utc(played_at)).total_seconds() / 86400)
        for part in listening.credited(artist, solo):
            entry = artists.setdefault(key(part), {"key": key(part), "name": part, "weight": 0.0})
            entry["weight"] += 0.5 ** (age / HALF_LIFE_DAYS)
    ordered = sorted(artists.values(), key=lambda a: -a["weight"])[:limit]
    return [{**a, "weight": round(a["weight"], 3)} for a in ordered]


def heard(db_path: Path = DB_PATH) -> set[str]:
    """Every artist name in the plays, each artist of a collaboration too, folded and without punctuation for
    matching the model's and Deezer's names."""
    with listening.open_db(db_path) as db:
        names = [row[0] for row in db.execute("SELECT DISTINCT artist FROM listens")]
    return {loose(fold(part)) for name in names for part in listening._credit_parts(name)}


def song_key(artist: str, title: str) -> str:
    """A song as the song model keys it: its first artist and its title without version notes, folded."""
    return loose(fold(listening._credit_parts(artist)[0]) + "|" + fold(_plain_title(title)))


def heard_songs(db_path: Path = DB_PATH) -> set[str]:
    """Every song in the plays as song_key, so a single and its album version count as one."""
    with listening.open_db(db_path) as db:
        return {song_key(artist, name) for artist, name in db.execute("SELECT DISTINCT artist, name FROM listens")}


def source() -> str:
    """Where the related artists come from: "hybrid" (the model, the catalog for an artist it does not know),
    "model" or "deezer". The catalog alone when the model's files are missing. Without Deezer the catalog is
    ListenBrainz, and "deezer" is "hybrid"."""
    chosen = load_config().get("RECOMMEND_SOURCE", "hybrid")
    chosen = chosen if chosen in ("hybrid", "model", "deezer") else "hybrid"
    if chosen == "deezer" and not musicbrainz.deezer_on():
        chosen = "hybrid"
    return chosen if chosen == "deezer" or model.artists.available() else "deezer"


def model_related(name: str) -> list[dict] | None:
    """The model's artists alike to an artist, best first, [{name, fans}], or None when it does not know it."""
    index = model.artists.find(fold(name))
    if index is None:
        return None
    return [{"name": model.artists.items[j]["name"], "fans": model.artists.items[j]["listeners"],
             "listeners": model.artists.items[j]["listeners"]}
            for j in model.artists.neighbours(index)[:MODEL_RELATED]]


def _data(get: Callable, url: str) -> list[dict]:
    """A Deezer list. Deezer answers an error such as its rate limit with an "error" field, which is raised rather
    than kept as an empty list."""
    answer = get(url)
    if "error" in answer:
        raise LookupError(answer["error"])
    return answer.get("data") or []


def _find(name: str, get: Callable) -> dict | None:
    """An artist on Deezer: of the results with the same name, apart from accents, the one with most fans, as
    Deezer may also hold a same named artist with a handful of fans."""
    results = _data(get, f"{SEARCH_URL}/search/artist?" + urlencode({"q": name, "limit": 10}))
    same = [r for r in results if fold(r.get("name", "")) == fold(name)]
    return max(same, key=lambda r: r.get("nb_fan") or 0) if same else None


def _find_id(name: str, get: Callable) -> int | None:
    found = _find(name, get)
    return found["id"] if found else None


def artist_mbid(name: str) -> str | None:
    """A played artist's MusicBrainz id: the one its facts were read with, else Wikidata's artist of the name (told
    apart by the albums and songs heard when several share it), else MusicBrainz's."""
    # Imported here: artist_info reads artwork's folder
    from playlist_tracker.music import artist_info
    from playlist_tracker.music.artwork import _same
    facts = artist_info.cached(key(name))
    if facts and facts.get("id"):
        return facts["id"]
    items = musicbrainz.wikidata_artists(name, _same)
    if len(items) > 1:
        heard = {key(_plain_title(title)) for title in listening.artist_titles(key(name))} - {""}
        picked = musicbrainz.wikidata_by_works(items, heard, lambda title: key(_plain_title(title)))
        items = [picked] if picked else []
    ids = musicbrainz._values(items[0], "P434") if items else []
    return ids[0] if ids else artist_info.find_id(name)


def _free_related(name: str, fetch: bool) -> list[dict] | None:
    """ListenBrainz's artists alike to an artist, best first, [{name, mbid, fans, listeners}], the listeners the
    model's (0 for an artist it does not know either). [] when not found, None when not looked up yet and fetch is
    off."""
    with _lock:
        entry = _load()["artists"].get("lb:" + key(name))
    if not _fresh(entry):
        if not fetch:
            return None
        artist_id = artist_mbid(name)
        found = listenbrainz.similar_artists(artist_id, RELATED) if artist_id else []
        entry = {"at": time.time(), "mbid": artist_id, "related": found}
        if not found:
            entry["missing"] = True
        with _lock:
            _load()["artists"]["lb:" + key(name)] = entry
            _save()
    alike = []
    for artist in entry["related"]:
        index = model.artists.find(fold(artist["name"])) if model.artists.available() else None
        listeners = model.artists.items[index]["listeners"] if index is not None else 0
        alike.append({**artist, "fans": listeners, "listeners": listeners})
    return alike


def free_tracks(artist_id: str, fetch: bool = True) -> list[dict] | None:
    """An artist's most listened recordings on ListenBrainz, [{title, artist, album, link}], or None when not looked
    up yet and fetch is off."""
    with _lock:
        entry = _load()["tracks"].get("mb:" + artist_id)
    empty = entry is not None and not entry["tracks"]
    if not (time.time() - entry["at"] < EMPTY_RETRY_SECONDS if empty else _fresh(entry)):
        if not fetch:
            return None
        tracks: dict[str, dict] = {}
        for t in listenbrainz.top_recordings(artist_id):
            tracks.setdefault(fold(_plain_title(t["title"])), {**t, "link": ""})
            if len(tracks) == TOP_TRACKS_READ:
                break
        entry = {"at": time.time(), "tracks": list(tracks.values())}
        with _lock:
            _load()["tracks"]["mb:" + artist_id] = entry
            _save()
    return entry["tracks"]


def related(name: str, get: Callable = _get, fetch: bool = True) -> list[dict] | None:
    """Deezer's related artists of an artist, best first, [{id, name, fans}], or without Deezer ListenBrainz's
    (_free_related). [] when the catalog does not know it, None when not looked up yet and fetch is off."""
    if not musicbrainz.deezer_on():
        return _free_related(name, fetch)
    with _lock:
        entry = _load()["artists"].get(key(name))
    if not _fresh(entry):
        if not fetch:
            return None
        artist_id = _find_id(name, get)
        found = _data(get, f"{SEARCH_URL}/artist/{artist_id}/related?limit={RELATED}") if artist_id else []
        entry = {"at": time.time(), "id": artist_id,
                 "related": [{"id": a["id"], "name": a["name"], "fans": a.get("nb_fan") or 0} for a in found]}
        if not artist_id:
            entry["missing"] = True
        with _lock:
            _load()["artists"][key(name)] = entry
            _save()
    return entry["related"]


def _artist_entry(name: str, get: Callable, fetch: bool) -> dict:
    """{id, fans} of a suggested artist on Deezer, for its top tracks and how well known it is. Raises LookupError
    when not looked up yet and fetch is off."""
    with _lock:
        entry = _load()["ids"].get(fold(name))
    # Ids kept before the fans were are looked up again
    if not _fresh(entry) or "fans" not in entry:
        if not fetch:
            raise LookupError(name)
        found = _find(name, get)
        entry = {"at": time.time(), "id": found["id"] if found else None,
                 "fans": (found.get("nb_fan") or 0) if found else 0}
        if not entry["id"]:
            entry["missing"] = True
        with _lock:
            _load()["ids"][fold(name)] = entry
            _save()
    return entry


def _artist_id(name: str, get: Callable, fetch: bool) -> int | None:
    """The Deezer id of an artist the model suggested, for its top tracks. Raises LookupError when not looked up
    yet and fetch is off."""
    return _artist_entry(name, get, fetch)["id"]


def fame(listeners: int, fans: int) -> float:
    """How well known an artist is, about 2 to 7: the larger of its Deezer fans and its ListenBrainz listeners
    on the same scale, in powers of ten."""
    return max(math.log10(1 + fans), math.log10(1 + listeners) + LISTENERS_SCALE)


def fame_band(artists: list[dict], limit: int, setting: str = "balanced") -> list[dict]:
    """The setting's third of the artists by how well known they are, in the model's order: the best known, the
    middle or the lesser known third, widened round its middle to at least limit when the list is short."""
    count = len(artists)
    if not count:
        return []
    known = [fame(a.get("listeners", 0), a.get("deezer_fans", 0)) for a in artists]
    order = sorted(range(count), key=lambda i: (-known[i], i))
    band = FAME_BANDS.get(setting, 1)
    start, end = round(count * band / 3), round(count * (band + 1) / 3)
    if end - start < limit:
        start = max(0, min(count - limit, round((start + end - limit) / 2)))
        end = min(count, start + limit)
    chosen = set(order[start:end])
    return [a for i, a in enumerate(artists) if i in chosen]


def pick_artists(artists: list[dict], limit: int, hidden: set[str] = frozenset(), setting: str = "balanced",
                 recent: set[str] = frozenset()) -> list[dict]:
    """The suggested artists to show: without the hidden ones (by key), the setting's third by fame (fame_band) of
    the ones not suggested on the days before today (recent, by key), and of those only when nothing new is left."""
    left = [a for a in artists if loose(fold(a["name"])) not in hidden]
    chosen = fame_band([a for a in left if loose(fold(a["name"])) not in recent], limit, setting)
    if len(chosen) < limit:
        chosen += [a for a in fame_band(left, limit, setting) if a not in chosen]
    return chosen[:limit]


def pick_songs(songs: list[dict], limit: int, hidden: set[str] = frozenset(), recent: set[str] = frozenset()) \
        -> list[dict]:
    """The suggested songs to show: without the hidden ones, the ones suggested lately only when nothing new is
    left (both by key)."""
    left = [s for s in songs if loose(s["key"]) not in hidden]
    return ([s for s in left if loose(s["key"]) not in recent] + [s for s in left if loose(s["key"]) in recent])[:limit]


# The days a hidden suggestion stays left out before it is suggested again (as hiddenDays in the phone app)
HIDDEN_DAYS = 30


def live_hidden(hidden: list[dict], today: date | None = None) -> list[dict]:
    """The hidden suggestions still left out today: each comes back HIDDEN_DAYS days after the day it was hidden
    ("at"), one hidden before the days were kept counting from today."""
    today = today or date.today()
    oldest = (today - timedelta(days=HIDDEN_DAYS)).isoformat()
    stamped = [{**h, "at": h.get("at") or today.isoformat()} for h in hidden]
    return [h for h in stamped if h["at"] > oldest]


def hidden_keys(kind: str) -> set[str]:
    """The keys of the artists or songs hidden from the suggestions now (DISCOVER_HIDDEN)."""
    return {h["key"] for h in live_hidden(load_config().get("DISCOVER_HIDDEN") or []) if h.get("kind") == kind}


def top_tracks(artist_id: int, get: Callable = _get, fetch: bool = True) -> list[dict] | None:
    """An artist's most played tracks on Deezer, [{title, artist, album, link}], or None when not looked up yet and
    fetch is off. Previews are not kept: their addresses expire."""
    with _lock:
        entry = _load()["tracks"].get(str(artist_id))
    # None found, or an error kept before errors were told apart: asked again soon
    empty = entry is not None and not entry["tracks"]
    if not (time.time() - entry["at"] < EMPTY_RETRY_SECONDS if empty else _fresh(entry)):
        if not fetch:
            return None
        found = _data(get, f"{SEARCH_URL}/artist/{artist_id}/top?limit={TOP_TRACKS_READ}")
        tracks: dict[str, dict] = {}
        for t in found:
            title = t.get("title_short") or t["title"]
            tracks.setdefault(fold(_plain_title(title)), {
                "title": title, "artist": (t.get("artist") or {}).get("name", ""),
                "album": (t.get("album") or {}).get("title", ""), "link": t.get("link", "")})
        entry = {"at": time.time(), "tracks": list(tracks.values())[:TOP_TRACKS]}
        with _lock:
            _load()["tracks"][str(artist_id)] = entry
            _save()
    return entry["tracks"]


def model_tracks(name: str, played: set[str]) -> list[dict]:
    """An artist's most listened songs in the song model that are not played yet, [{title, artist, album, link}]."""
    tracks, seen = [], set(played)
    for index in model.songs_of(fold(name)):
        song = model.songs.items[index]
        # The same song may be in the model twice, spelt with different punctuation
        if loose(song["key"]) not in seen:
            seen.add(loose(song["key"]))
            tracks.append({"title": song["title"], "artist": song["artist"], "album": "", "link": ""})
        if len(tracks) == TOP_TRACKS:
            break
    return tracks


def score(seed_list: list[dict], related_of: dict[str, list[dict]], played: set[str], decay: float = SEED_DECAY,
          size: int = RELATED, limit: int | None = None) -> list[dict]:
    """Rank the related artists (or songs, by their "key") not played yet: each seed adds its weight, scaled down
    the lower the item is in its list, so one close to several of the seeds wins. Picked one at a time, and each
    pick lowers what its seeds add to the rest (decay), so the suggestions reach beyond the most played. Each gets
    the seeds that suggested it, most first, and what each added to its score (shares, [name, share])."""
    shares: dict[str, dict] = {}
    for seed in seed_list:
        candidates = related_of.get(seed["key"]) or []
        for place, item in enumerate(candidates):
            item_key = loose(item.get("key") or fold(item["name"]))
            if item_key in played:
                continue
            entry = shares.setdefault(item_key, {**item, "key": item_key, "shares": {}})
            # The same artist from the model and from Deezer: Deezer's id is kept for its top tracks
            if entry.get("id") is None and item.get("id") is not None:
                entry["id"] = item["id"]
            share = seed["weight"] * (1 - place / max(len(candidates), size))
            entry["shares"][seed["name"]] = entry["shares"].get(seed["name"], 0.0) + share
    used = {seed["name"]: 0 for seed in seed_list}
    ranked = []
    while shares and (limit is None or len(ranked) < limit):
        value = lambda a: sum(share * decay ** used[name] for name, share in a["shares"].items())
        best = max(shares.values(), key=lambda a: (value(a), a.get("fans", 0)))
        del shares[best["key"]]
        because = sorted(best["shares"], key=lambda n: -best["shares"][n])
        added = [[name, round(best["shares"][name] * decay ** used[name], 3)] for name in because]
        ranked.append({**{k: v for k, v in best.items() if k != "shares"}, "score": round(value(best), 3),
                       "because": because, "shares": sorted(added, key=lambda s: -s[1])})
        for name in best["shares"]:
            used[name] += 1
    return ranked


def suggestions(limit: int = 12, fetch: bool = True, get: Callable = _get, now: datetime | None = None,
                db_path: Path = DB_PATH) -> dict:
    """{artists, complete}: the artists to discover with their top tracks not played yet, best first. Without fetch
    only what is cached is used, and complete says whether anything is still to be looked up."""
    chosen = source()
    use_model = chosen != "deezer"
    seed_list = seeds(now, MODEL_SEEDS if use_model else SEEDS, db_path)
    complete = True
    related_of: dict[str, list[dict]] = {}
    for seed in seed_list:
        found = model_related(seed["name"]) if use_model else None
        if found is None and chosen != "model":
            try:
                found = related(seed["name"], get, fetch)
            except Exception:  # offline or the catalog unavailable: tried again next time
                found = None
            if found is None:
                complete = False
        related_of[seed["key"]] = found or []
    played_songs = heard_songs(db_path)
    artists = score(seed_list, related_of, heard(db_path), MODEL_SEED_DECAY if use_model else SEED_DECAY,
                    MODEL_RELATED if use_model else RELATED, limit)
    for artist in artists:
        if "listeners" not in artist and use_model:
            index = model.artists.find(fold(artist["name"]))
            artist["listeners"] = model.artists.items[index]["listeners"] if index is not None else 0
        if "listeners" not in artist:
            # A Deezer related artist's fans are Deezer's own
            artist["deezer_fans"] = artist.get("fans", 0)
        elif chosen != "model" and musicbrainz.deezer_on():
            try:
                artist["deezer_fans"] = _artist_entry(artist["name"], get, fetch)["fans"]
            except Exception:  # not looked up yet, offline or Deezer unavailable: tried again next time
                complete = False
        tracks = model_tracks(artist["name"], played_songs) if use_model else []
        if not tracks and chosen != "model":
            try:
                if not musicbrainz.deezer_on():
                    # Without Deezer, an artist ListenBrainz suggested has its id with it
                    tracks = free_tracks(artist["mbid"], fetch) if artist.get("mbid") else []
                else:
                    artist_id = artist.get("id") or _artist_id(artist["name"], get, fetch)
                    tracks = top_tracks(artist_id, get, fetch) if artist_id else []
            except Exception:
                tracks = None
            if tracks is None:
                complete = False
            tracks = [t for t in tracks or [] if song_key(t["artist"], t["title"]) not in played_songs][:TOP_TRACKS]
        artist["tracks"] = tracks or []
    return {"artists": artists, "complete": complete}


def song_seeds(now: datetime | None = None, limit: int = SONG_SEEDS, db_path: Path = DB_PATH) -> list[dict]:
    """The songs played most lately that the song model knows, {key, name, weight}, weighed as seeds() does."""
    now = now or datetime.now(timezone.utc)
    with listening.open_db(db_path) as db:
        rows = db.execute("SELECT artist, name, played_at FROM counted").fetchall()
    found: dict[str, dict] = {}
    for artist, name, played_at in rows:
        age = max(0.0, (now - listening.from_utc(played_at)).total_seconds() / 86400)
        entry = found.setdefault(song_key(artist, name), {"key": song_key(artist, name), "name": _plain_title(name),
                                                          "weight": 0.0})
        entry["weight"] += 0.5 ** (age / HALF_LIFE_DAYS)
    known = [s for s in found.values() if model.songs.find(s["key"]) is not None]
    return sorted(known, key=lambda s: -s["weight"])[:limit]


# The song model's version 2 ranks with its two tables and fuses the two lists' first RRF_TOP by reciprocal rank
RRF_K = 60
RRF_TOP = 50


def fuse(*lists: list[dict]) -> list[dict]:
    """The ranked lists fused: each song gets 1 / (RRF_K + place + 1) from each list's first RRF_TOP it is in, most
    first, the more listened first on a tie. The songs further down follow, fused the same way over the whole lists,
    as the new and known songs need more than the first ones once the played artists' are split off. A song keeps
    the first list's entry, with the seeds of both."""
    found: dict[str, dict] = {}
    for ranking in lists:
        for place, item in enumerate(ranking):
            entry = found.setdefault(item["key"], {**item, "top": 0.0, "score": 0.0, "because": []})
            if place < RRF_TOP:
                entry["top"] += 1 / (RRF_K + place + 1)
            entry["score"] += 1 / (RRF_K + place + 1)
            entry["because"] += [name for name in item["because"] if name not in entry["because"]]
    fused = sorted(found.values(), key=lambda s: (s["top"] == 0, -(s["top"] or s["score"]), -s.get("fans", 0)))
    return [{**{k: v for k, v in song.items() if k != "top"}, "score": round(song["top"] or song["score"], 5)}
            for song in fused]


def song_suggestions(limit: int = 12, now: datetime | None = None, db_path: Path = DB_PATH,
                     skip_artists: set[str] = frozenset()) -> dict:
    """{new, known}: songs not played yet, from the song model alone, so offline. new are by artists not played at
    all, leaving out skip_artists (folded, the artists suggested already), known by artists played. At most
    SONG_PER_ARTIST of one artist in each."""
    if not model.songs.available():
        return {"new": [], "known": []}
    seed_list = song_seeds(now, db_path=db_path)
    played_songs = heard_songs(db_path)

    def ranked(table: Callable[[int], list[int] | None]) -> list[dict] | None:
        related_of = {}
        for seed in seed_list:
            alike = table(model.songs.find(seed["key"]))
            if alike is None:
                return None
            related_of[seed["key"]] = [{"key": model.songs.items[j]["key"], "name": model.songs.items[j]["title"],
                                        "artist": model.songs.items[j]["artist"],
                                        "fans": model.songs.items[j]["listeners"]} for j in alike[:MODEL_RELATED]]
        return score(seed_list, related_of, played_songs, MODEL_SEED_DECAY, MODEL_RELATED)

    knn = ranked(model.songs.neighbours)
    rp3 = ranked(model.songs.neighbours_rp3)
    played_artists = heard(db_path)
    lists: dict[str, list[dict]] = {"new": [], "known": []}
    per_artist: dict[str, int] = {}
    for song in fuse(knn, rp3) if rp3 is not None else knn:
        artists = [loose(fold(part)) for part in listening._credit_parts(song["artist"])]
        target = lists["known" if any(a in played_artists for a in artists) else "new"]
        if len(target) >= limit or per_artist.get(artists[0], 0) >= SONG_PER_ARTIST or (
                target is lists["new"] and artists[0] in skip_artists):
            continue
        per_artist[artists[0]] = per_artist.get(artists[0], 0) + 1
        target.append(song)
        if all(len(songs) >= limit for songs in lists.values()):
            break
    return lists


def _read_discover() -> dict | None:
    try:
        saved = json.loads(DISCOVER_PATH.read_text(encoding="utf-8"))
        return saved if {"at", "complete", "artists", "new", "known"} <= saved.keys() else None
    except (OSError, ValueError):
        return None


def _write_discover(found: dict) -> None:
    DISCOVER_PATH.parent.mkdir(parents=True, exist_ok=True)
    temporary = DISCOVER_PATH.with_suffix(".tmp")
    temporary.write_text(json.dumps(found, ensure_ascii=False), encoding="utf-8")
    temporary.replace(DISCOVER_PATH)


def fame_setting(limits: dict | None = None) -> str:
    """The fame setting in use: the chosen one when the plan offers it, else the balanced one."""
    chosen = load_config().get("DISCOVER_FAME") or "balanced"
    return chosen if chosen in (limits or plan.limits())["fame"] else "balanced"


def discover(limit: int = 12, song_limit: int = 10, fetch: bool = False, force: bool = False, get: Callable = _get,
             now: datetime | None = None, db_path: Path = DB_PATH) -> dict:
    """{at, complete, artists, new, known}: the suggested artists and songs. They are worked out again only once
    the plan's discover_days have begun (or with force, when an incomplete answer is completed), otherwise the saved
    ones are used. Either way the artists and songs played since are left out."""
    limits = plan.limits()
    saved = None if force else _read_discover()
    days = (date.fromtimestamp(time.time()) - date.fromtimestamp(saved["at"])).days if saved else 0
    if saved is None or days >= limits["discover_days"] or saved.get("model") != MODEL_VERSION:
        found = suggestions(max(limit, ARTIST_POOL), fetch, get, now, db_path)
        recent = recent_keys(now, rotate_days(limits["discover_days"]))
        played_artists, played_songs = heard(db_path), heard_songs(db_path)
        shown = pick_artists(found["artists"], limit, hidden_keys("artist"), fame_setting(limits), recent["artists"])
        songs = song_suggestions(max(song_limit, SONG_POOL), now, db_path, skip_artists={a["key"] for a in shown})
        saved = {"at": time.time(), "model": MODEL_VERSION, "complete": found["complete"], "artists": found["artists"],
                 **songs}
        _write_discover(saved)
        _remember([a["name"] for a in shown], now)
        hidden_songs = hidden_keys("song")
        _remember([loose(s["key"]) for kind in ("new", "known")
                   for s in pick_songs([s for s in songs[kind] if loose(s["key"]) not in played_songs], song_limit,
                                       hidden_songs, recent["songs"])], now, SONG_HISTORY_PATH)
    else:
        # An artist saved without songs or fans, as the catalog could not be reached, takes them once they are found
        filled = False
        deezer = musicbrainz.deezer_on()
        for artist in saved["artists"]:
            if "deezer_fans" not in artist and source() == "hybrid" and deezer:
                try:
                    artist["deezer_fans"], filled = _artist_entry(artist["name"], get, fetch=False)["fans"], True
                except LookupError:
                    saved["complete"] = False
            if not artist["tracks"] and (artist.get("id") if deezer else artist.get("mbid")):
                tracks = (top_tracks(artist["id"], get, fetch=False) if deezer
                          else free_tracks(artist["mbid"], fetch=False))
                if tracks:
                    tracks = tracks[:TOP_TRACKS]
                if tracks:
                    artist["tracks"], filled = tracks, True
                elif tracks is None:
                    saved["complete"] = False
        if filled:
            _write_discover(saved)
        # Suggestions saved before the history was kept start it, on the day they were worked out
        if not _read_history():
            _remember([a["name"] for a in pick_artists(saved["artists"], limit)],
                      datetime.fromtimestamp(saved["at"], timezone.utc))
    played_artists, played_songs = heard(db_path), heard_songs(db_path)
    artists = [{**a, "tracks": [t for t in a["tracks"] if song_key(t["artist"], t["title"]) not in played_songs]}
               for a in saved["artists"] if loose(fold(a["name"])) not in played_artists]
    left = lambda songs: [s for s in songs if loose(s["key"]) not in played_songs]
    return {**saved, "artists": artists, "new": left(saved["new"]), "known": left(saved["known"])}


def _read_history(path: Path | None = None) -> dict[str, list[str]]:
    try:
        return json.loads((path or HISTORY_PATH).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def _remember(names: list[str], now: datetime | None = None, path: Path | None = None) -> None:
    """Keep the day's suggested artists (local date → names), or songs (keys) in SONG_HISTORY_PATH, the last
    HISTORY_DAYS days of them. Worked out again the same day, the day keeps the newer ones."""
    path = path or HISTORY_PATH
    today = (now or datetime.now(timezone.utc)).astimezone().date()
    history = {day: kept for day, kept in _read_history(path).items()
               if date.fromisoformat(day) > today - timedelta(days=HISTORY_DAYS)}
    history[today.isoformat()] = names
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(history, ensure_ascii=False), encoding="utf-8")


def recent_keys(now: datetime | None = None, rotate: int = ROTATE_DAYS) -> dict[str, set[str]]:
    """{artists, songs}: the keys of what was suggested on the rotate days before the day of now (the day the
    suggestions were worked out), so that day brings others. That day's own stay, so the page shows the same until
    they are worked out again."""
    today = (now or datetime.now(timezone.utc)).astimezone().date()
    days = lambda history: [names for day, names in history.items()
                            if today - timedelta(days=rotate) <= date.fromisoformat(day) < today]
    return {"artists": {loose(fold(name)) for names in days(_read_history()) for name in names},
            "songs": {key for keys in days(_read_history(SONG_HISTORY_PATH)) for key in keys}}


def report(now: datetime | None = None, db_path: Path = DB_PATH) -> dict:
    """The discovery report of the last REPORT_DAYS days: {suggested, listened, favorites, rows, days}. Each artist
    suggested in them, from the first day it was, is a favorite (among the FAVORITE_TOP most played of the days,
    collaborations counted for the artists they credit), listened (played at least once) or untried. The counts are
    of every artist suggested, rows the first REPORT_ROWS {name, day, plays, state}: favorites, then the played, then
    the untried, the newest suggestion first so the report moves on with the days. days are the suggestions by day,
    newest first."""
    now = now or datetime.now(timezone.utc)
    start = now.astimezone().date() - timedelta(days=REPORT_DAYS - 1)
    first: dict[str, tuple[str, str]] = {}
    history = _read_history()
    for day in sorted(history):
        if date.fromisoformat(day) >= start:
            for name in history[day]:
                first.setdefault(loose(fold(name)), (day, name))
    day_start = lambda day: datetime.combine(date.fromisoformat(day), datetime.min.time()).astimezone()
    with listening.open_db(db_path) as db:
        solo = listening.known_artists(row[0] for row in db.execute("SELECT DISTINCT artist FROM listens"))
        rows = db.execute("SELECT artist, played_at FROM listens WHERE played_at >= ?",
                          (listening.to_utc(day_start(start.isoformat())),)).fetchall()
    counts: dict[str, int] = {}
    plays: dict[str, list[datetime]] = {}
    for artist, played_at in rows:
        for part in listening.credited(artist, solo):
            counts[loose(fold(part))] = counts.get(loose(fold(part)), 0) + 1
            plays.setdefault(loose(fold(part)), []).append(listening.from_utc(played_at))
    top = set(sorted(counts, key=lambda k: -counts[k])[:FAVORITE_TOP])
    found = []
    for key, (day, name) in first.items():
        after = sum(1 for moment in plays.get(key, []) if moment >= day_start(day))
        state = "favorite" if after and key in top else "listened" if after else "untried"
        found.append({"name": name, "day": day, "plays": after, "state": state})
    order = {"favorite": 0, "listened": 1, "untried": 2}
    found.sort(key=lambda r: (order[r["state"]], -r["plays"], -date.fromisoformat(r["day"]).toordinal()))
    days = [{"day": day, "names": history[day]} for day in sorted(history, reverse=True)
            if date.fromisoformat(day) >= start]
    return {"suggested": len(found), "listened": sum(r["state"] != "untried" for r in found),
            "favorites": sum(r["state"] == "favorite" for r in found), "rows": found[:REPORT_ROWS], "days": days}


ALIKE = 12


# The song model finds mostly the same artist's songs alike, so a song's page takes at most this many of its own
# artist's and of any other, and the rest from the artists most alike to its artist
ALIKE_SAME_ARTIST = 2
ALIKE_PER_ARTIST = 2
# The rest come from the artists most alike to the song's artist, the same for all its songs, so each song takes them
# from the first ALIKE_ARTISTS in an order of its own (each moved down by up to ALIKE_SHUFFLE - 1 places) and one of
# each one's ALIKE_CHOICE most listened unplayed songs: an artist's songs show different ones, a song always the same
ALIKE_ARTISTS = 20
ALIKE_SHUFFLE = 8
ALIKE_CHOICE = 3


def mix(text: str) -> int:
    """A number from a text, the same on every run and in the phone app (FNV-1a of its UTF-8 bytes, 32 bits)."""
    found = 2166136261
    for byte in text.encode("utf-8"):
        found = ((found ^ byte) * 16777619) & 0xFFFFFFFF
    return found


def alike_songs(artist: str, name: str, limit: int = ALIKE, db_path: Path = DB_PATH) -> list[dict]:
    """The songs most alike to a song, best first: {artist, title, track_key}, track_key the played song's own key
    or None for one not played. First the song model's (ALIKE_SAME_ARTIST of the song's own artist and
    ALIKE_PER_ARTIST of each other), then one song of each artist the artist model finds most alike to its artist,
    one of the most listened not played yet, both picked by the song (ALIKE_ARTISTS). [] when neither model knows
    the song."""
    index = model.songs.find(song_key(artist, name)) if model.songs.available() else None
    own = loose(fold(listening._credit_parts(artist)[0]))
    with listening.open_db(db_path) as db:
        played = {song_key(a, n): k for a, n, k in db.execute("SELECT DISTINCT artist, name, track_key FROM listens")}
    found, seen, per = [], {song_key(artist, name)}, {}

    def add(j: int) -> bool:
        song = model.songs.items[j]
        by = loose(song["key"].split("|")[0])
        # The same song may be in the model twice, spelt with different punctuation
        if loose(song["key"]) in seen or per.get(by, 0) >= (ALIKE_SAME_ARTIST if by == own else ALIKE_PER_ARTIST):
            return False
        seen.add(loose(song["key"]))
        per[by] = per.get(by, 0) + 1
        found.append({"artist": song["artist"], "title": song["title"], "track_key": played.get(loose(song["key"]))})
        return True

    for j in model.songs.neighbours(index) if index is not None else []:
        if len(found) == limit:
            return found
        add(j)
    seed = song_key(artist, name)
    others = alike_artists(artist, limit=ALIKE_ARTISTS, db_path=db_path)
    order = sorted(range(len(others)), key=lambda i: i + mix(f"{seed}|{others[i]['name']}") % ALIKE_SHUFFLE)
    for other in (others[i] for i in order):
        if len(found) == limit:
            break
        songs = model.songs_of(fold(other["name"]))
        if per.get(loose(fold(other["name"]))) or not songs:
            continue
        choice = [j for j in songs if loose(model.songs.items[j]["key"]) not in played] or songs
        add(choice[mix(f"{seed}#{other['name']}") % min(ALIKE_CHOICE, len(choice))])
    return found


def alike_artists(name: str, limit: int = ALIKE, db_path: Path = DB_PATH) -> list[dict]:
    """The artists the artist model finds most alike to an artist, best first: {name, artist_key}, artist_key the
    page of one played or None. [] when the model does not know the artist."""
    if not model.artists.available() or (index := model.artists.find(fold(name))) is None:
        return []
    with listening.open_db(db_path) as db:
        names = [row[0] for row in db.execute("SELECT DISTINCT artist FROM listens")]
    played = {loose(fold(part)): key(part) for n in names for part in listening._credit_parts(n)}
    return [{"name": model.artists.items[j]["name"],
             "artist_key": played.get(loose(fold(model.artists.items[j]["name"])))}
            for j in model.artists.neighbours(index)[:limit]]
