"""
Album covers and artist photos for the listening statistics, cached in the artwork folder.

Covers are saved from Windows' media controls while a song plays (see nowplaying.py).
Missing covers are looked up once at MusicBrainz and the Cover Art Archive, and artist photos
at Wikimedia Commons through MusicBrainz and Wikidata (musicbrainz.py), each photo with the
credit its licence asks for; with the DEEZER setting on, on Deezer's public search instead.
None needs an account, and only the artist, album and track names are sent. Images need the
Pillow package; without it the statistics show placeholders.
"""

from __future__ import annotations

import hashlib
import io
import json
import math
import re
import ssl
import threading
import time
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Callable

from playlist_tracker.core.config import BASE_DIR
from playlist_tracker.music import apps, cover_policy, listening, musicbrainz, shared_cache
from playlist_tracker.music.listening import key, name_variants

try:
    from PIL import Image
except ImportError:
    Image = None

ART_DIR = BASE_DIR / "artwork"
SEARCH_URL = "https://api.deezer.com"
SAVED_SIZE = 300
# A lookup that found nothing is tried again after this long
RETRY_SECONDS = 7 * 24 * 3600
# Deezer returns this placeholder path for artists without a photo
EMPTY_PICTURE = "/images/artist//"
# Misses from before collaborations were also searched by their main artist (2026-11-12) are tried again
MAIN_ARTIST_SEARCH = 1794486975

# One context for every download: building it reads the whole certificate store each time.
# Some Windows certificate stores still hold an expired root that Wikidata's chain runs into,
# so certifi's up to date list is used when it is installed
try:
    import certifi
    SSL_CONTEXT = ssl.create_default_context(cafile=certifi.where())
except ImportError:
    SSL_CONTEXT = ssl.create_default_context()

available = Image is not None


def _path(kind: str, name: str) -> Path:
    return ART_DIR / kind / (hashlib.sha1(name.encode("utf-8")).hexdigest()[:24] + ".jpg")


def cover_path(artist: str, album: str, name: str) -> Path:
    # Tracks of one album share its cover, so it is stored once per album
    return _path("covers", f"{key(artist)}|{key(album)}" if album else f"{key(artist)}||{key(name)}")


def cover_keys(artist: str, album: str, name: str) -> tuple[str, ...]:
    """The keys an album's cover is known by: the shared cache's (the album without its edition note), then the
    album as played, so one blocked by either name is hidden (cover_policy)."""
    if not album:
        return (shared_cache.cache_key("cover", artist, "", name),)
    return tuple(dict.fromkeys((shared_cache.cache_key("cover", artist, _plain_title(album)),
                                shared_cache.cache_key("cover", artist, album))))


def cover_shown(artist: str, album: str, name: str) -> bool:
    """Whether the cover may show: covers on and this one not blocked (cover_policy)."""
    return cover_policy.allowed(*cover_keys(artist, album, name))


def cover_file(artist: str, album: str, name: str) -> Path | None:
    """Where the cover is kept, for its colors or a collage, or None while it may not show, even when it is kept."""
    return cover_path(artist, album, name) if cover_shown(artist, album, name) else None


def artist_path(artist: str) -> Path:
    return _path("artists", key(artist))


def save_image(data: bytes, path: Path) -> bool:
    if not available:
        return False
    try:
        image = Image.open(io.BytesIO(data)).convert("RGB")
    except OSError:
        return False
    image.thumbnail((SAVED_SIZE, SAVED_SIZE))
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, "JPEG", quality=88)
    return True


def _missing_marker(path: Path) -> Path:
    return path.with_suffix(".none")


def _recently_missed(path: Path) -> bool:
    marker = _missing_marker(path)
    if not marker.exists():
        return False
    missed = marker.stat().st_mtime
    return missed >= MAIN_ARTIST_SEARCH and time.time() - missed < RETRY_SECONDS


# Deezer's API allows 50 requests in 5 seconds and answers more with an error, so its requests are spaced out:
# a page opening with many pictures to look up gets them a little later rather than not at all
DEEZER_GAP_SECONDS = 0.12
_deezer_lock = threading.Lock()
_deezer_next = 0.0


def _wait_for_deezer() -> None:
    global _deezer_next
    with _deezer_lock:
        now = time.monotonic()
        wait = _deezer_next - now
        _deezer_next = max(now, _deezer_next) + DEEZER_GAP_SECONDS
    if wait > 0:
        time.sleep(wait)


def _get(url: str, as_json: bool = True):
    if url.startswith(SEARCH_URL):
        _wait_for_deezer()
    request = urllib.request.Request(url, headers={"User-Agent": musicbrainz.USER_AGENT})
    # A broken off handshake (the Cover Art Archive's, at times) is tried again at once
    with musicbrainz.open_url(request) as response:
        return json.load(response) if as_json else response.read()


def _search(path: str, query: str) -> list[dict]:
    answer = _get(f"{SEARCH_URL}{path}?" + urllib.parse.urlencode({"q": query, "limit": 5}))
    # An error such as the rate limit is not "nothing found": raised, so the picture is not marked missing
    if "error" in answer:
        raise LookupError(answer["error"])
    return answer.get("data") or []


def _plain_title(name: str) -> str:
    """Drop version notes such as " - Remastered 2026" or " (Deluxe)" that other catalogs spell differently."""
    return re.sub(r"\s*(\(.*?\)|\[.*?\])", "", name.split(" - ")[0]).strip() or name


# The dashes a title puts between two names: "Linkin Park - Numb", "Evanescence – Bring Me To Life"
_DASH = re.compile(r"\s[-–—]\s")


def _title_forms(name: str) -> list[str]:
    """The plain title and, for a title such as "夜と青 - Yoru to Ao" (a video app's original and romanized names), the
    part after the dash too, as the catalog may know the song by either."""
    # "-TV Edit - - All Alone With You (TV Edit)" leaves a dash in front of the second name
    rest = [re.sub(r"^[\s\-–—]+", "", part) for part in _DASH.split(name, maxsplit=1)[1:]]
    return list(dict.fromkeys([_plain_title(name)] + [_plain_title(part) for part in rest if _plain_title(part)]))


# What in_catalog found, by song key, while the app runs, the songs found only under their main artist and the songs
# found under the artist and title written in the video's title, with Deezer's names for them
_catalog: dict[str, bool] = {}
_under_main: set[str] = set()
_renamed: dict[str, tuple[str, str]] = {}

# How video apps list several artists in one name: "supercell & Hideyuki Fukasawa", "A, B & C", "A x B", "A feat. B"
_VIDEO_SEPARATORS = re.compile(r",|&| x | feat(?:uring)?\.? | ft\.? ", flags=re.IGNORECASE)

# Someone else singing or playing the song: its title names the real song, which must not be counted for it, and a
# Deezer track noting it ("Numb (Linkin Park Cover)", "Numb (Karaoke Version)") is not the song either
_NOT_THE_SONG = re.compile(r"(?<!\w)(cover|karaoke|reaction|reacts|reacting|tutorial|parody|how\s+to\s+play)(?!\w)",
                           flags=re.IGNORECASE)

# The takes a title names (apps.versions): a remix, sped up, live or epic take counts only when Deezer has it
_versions = apps.versions


def _not_the_song(title: str) -> bool:
    """Whether a Deezer track's notes (in brackets or after a dash) say it is a cover or karaoke take."""
    notes = re.findall(r"\(.*?\)|\[.*?\]", title) + _DASH.split(title)[1:]
    return bool(_NOT_THE_SONG.search(" ".join(notes)))


def _title_pairs(name: str) -> list[tuple[str, str]]:
    """The artist and title a video's title names, read both ways round: "LiSA - Homura (Lyrics)",
    "「Homura (炎) - LiSA」KAN/ENG LYRICS", "LiSA 『炎』", "Numb by Linkin Park" or "BTS (방탄소년단) 'Dynamite' Official MV"."""
    quoted = re.search(r"(.*?)[「『](.+?)[」』]", name)
    text = quoted.group(2) if quoted else name
    parts = _DASH.split(text, maxsplit=1)
    if len(parts) < 2 and quoted and quoted.group(1).strip():
        parts = [quoted.group(1), quoted.group(2)]
    if len(parts) < 2:
        parts = re.split(r"\s+by\s+", text, maxsplit=1, flags=re.IGNORECASE)
    if len(parts) < 2:
        song = re.match(r"(.+?)\s+[\"“'‘]([^\"”'’]+)[\"”'’](?:\s|$)", text)
        parts = list(song.groups()) if song else parts
    parts = [_title_part(part) for part in parts]
    if len(parts) < 2 or not all(parts):
        return []
    return [(parts[0], parts[1]), (parts[1], parts[0])]


def _title_songs(name: str) -> list[tuple[str, str]]:
    """The artist and title a video's title names when a fan channel uploaded the song, none for a cover."""
    return [] if _NOT_THE_SONG.search(name) else _title_pairs(name)


# Where a fan upload's title goes on past the song: 'Lisa - "HOMURA (炎)" Lyrics _ [ Kan/Rom/Eng ]'
_TITLE_TAIL = re.compile(r"\b(lyrics?|official|video|audio|m/?v|sub(title)?s?|romaji|kan|rom|eng|letra|sözleri|"
                         r"altyaz\w*|hd|4k)\b.*", flags=re.IGNORECASE)


def _title_part(part: str) -> str:
    """One side of a fan upload's title as a plain name: what is in quotes, else what comes before notes such as
    Lyrics, without brackets and the marks left at its ends."""
    quoted = re.search(r"[\"“](.+?)[\"”]", part)
    text = re.sub(r"\s*(\(.*?\)|\[.*?\])", "", quoted.group(1) if quoted else part)
    if not quoted:
        text = _TITLE_TAIL.sub("", text)
    return text.strip(" _|:~-–—\"'“”‘’")


def _song_key(artist: str, name: str) -> str:
    # A remix keeps a key of its own, or it would take the answer found for the song it remixes
    return key(artist) + "|" + key(_plain_title(name)) + "|" + ",".join(sorted(_versions(name)))


def _credits(result: dict, others: list[str]) -> bool:
    """Whether Deezer credits a song with the other artists a video's title names with its artist, among its
    contributors or in its title: "Linkin Park & Eminem - NUMB" is a mashup, as Deezer's Numb is Linkin Park's
    alone."""
    # MusicBrainz's answers carry their credited artists, Deezer's are asked for them
    if "contributors" in result:
        answer = result
    else:
        if not result.get("id"):
            return False
        answer = _get(f"{SEARCH_URL}/track/{result['id']}")
        if "error" in answer:
            raise LookupError(answer["error"])
    names = {key(person.get("name", "")) for person in answer.get("contributors") or []}
    title = key(result.get("title") or "")
    return all(key(other) in names or key(other) in title for other in others)


def _is(result: dict, who: str, titles: list[str]) -> bool:
    """Whether a Deezer track is by the artist under one of the titles, and not a cover or karaoke take."""
    title = result.get("title") or ""
    return (key((result.get("artist") or {}).get("name", "")) == key(who)
            and bool({key(form) for form in titles} & {key(form) for form in _title_forms(title)})
            and not _not_the_song(title))


def recordings(who: str, title: str) -> list[dict]:
    """MusicBrainz's recordings of a song (musicbrainz.recordings), from the cache every user shares when another
    device asked for them already."""
    return shared_cache.lookup(shared_cache.cache_key("recordings", who, title),
                               lambda: musicbrainz.recordings(who, title)) or []


def _results(who: str, title: str):
    """The catalog's answers for a song: MusicBrainz's recordings (musicbrainz.recordings), or with the DEEZER setting
    on, Deezer's exact search first and then a plain one, which finds what the exact one misses now and then, as for
    the covers: asked one at a time, so the plain one only when needed."""
    if not musicbrainz.deezer_on():
        yield recordings(who, title)
        return
    for query in (f'artist:"{who}" track:"{title}"', f"{who} {title}"):
        yield _search("/search", query)


def _original(who: str, titles: list[str], seen: list[dict]) -> bool:
    """Whether Deezer has the song itself under the artist, not only a take on it: "Bring Me To Life (EPIC VERSION)"
    on Boris Harizanov's name is his take on Evanescence's song, as he has no plain Bring Me To Life. The answers
    already fetched are looked at first."""
    own = _versions(" ".join(titles)) | _versions(who)

    def plain(result: dict) -> bool:
        return _is(result, who, titles) and _versions(result.get("title") or "") <= own

    return any(plain(result) for result in seen) or any(
        plain(result) for title in titles for results in _results(who, title) for result in results)


def _sung_by_another(who: str, name: str) -> bool:
    """Whether a video's title names another artist who has the song at Deezer, as "EVANESCENCE - BRING ME TO LIFE
    (EPIC VERSION)" on Boris Harizanov's channel: then what the channel finds under its own name is its take on that
    artist's song, which is not counted."""
    mine = {key(variant) for variant in name_variants(who)}
    for artist, title in _title_pairs(name):
        if {key(part) for part in _VIDEO_SEPARATORS.split(artist) if part.strip()} & mine:
            continue
        titles = _title_forms(title)
        if any(_original(variant, titles, []) for variant in name_variants(artist)):
            return True
    return False


def _match(who: str, titles: list[str], takes: set[str], others: list[str]) -> dict | None:
    """The catalog's track (MusicBrainz's recordings come shaped as Deezer's answers) that is this song under the
    artist: one of the titles, the takes wanted ("remix", "live") in its title, the other artists the video's title
    names credited, and when a take is wanted, the artist having the song itself too, as only the artist's own remix
    or live take is that song's."""
    seen = []
    for title in titles:
        for results in _results(who, title):
            seen += results
            for result in results:
                if (_is(result, who, titles) and takes <= _versions(result.get("title") or "")
                        and (not others or _credits(result, others))):
                    if takes - _versions(" ".join(titles)) and not _original(who, titles, seen):
                        return None
                    return result
    return None


def in_catalog(artist: str, name: str) -> bool | None:
    """Whether a song is the song itself as released, found in the catalog under its artist and title (without
    version notes): MusicBrainz's recordings, or with the DEEZER setting on, Deezer's search (_results). What a video
    app plays must be, or it is not recorded. The channel may be the artist's or a fan's whose title names the artist
    and the song ("Linkin Park - Numb (Lyrics)"), as both play the song. A remix, live or sped up take counts only when
    the catalog has that take under the artist, who has the song itself too, artists the video's title names together
    only when the catalog credits them all, and never a cover, nor a channel's own take on a song its title gives to
    another artist. None when the catalog could not be asked (offline), so the caller decides; the phone's
    data/catalog.dart asks the same."""
    song = _song_key(artist, name)
    if song in _catalog:
        return _catalog[song]
    # (who to search, the titles to search, the artist the video's title names when the song comes from there)
    tries = [(who, _title_forms(name), None) for who in name_variants(artist)]
    tries += [(who, _title_forms(title), found_artist) for found_artist, title in _title_songs(name)
              for who in name_variants(found_artist)]
    try:
        found = False
        for who, titles, from_title in tries:
            # Without the artist's own words, so the band Live is not taken for a live take
            takes = _versions(name) - _versions(from_title or artist)
            # Searched under its first artist, a song the video's title names with others must credit them too
            others = [part.strip() for part in _VIDEO_SEPARATORS.split(from_title)
                      if part.strip() and key(part) != key(who)] if from_title and who != from_title else []
            match = _match(who, titles, takes, others)
            if not match:
                continue
            # A channel's own take on another artist's song is not the song, and neither is that artist's
            if not from_title and _sung_by_another(who, name):
                break
            found = True
            if from_title:
                _renamed[song] = (match["artist"]["name"], match.get("title") or titles[0])
            elif who != artist:
                _under_main.add(song)
            break
    except Exception:  # offline, Deezer's limit or MusicBrainz left alone for a while: not known
        return None
    _catalog[song] = found
    return found


def catalog_names(artist: str, name: str) -> tuple[str, str]:
    """The artist and title to store for a video app's song in_catalog found: one found under the names in the
    video's title gets Deezer's ("LiSA", "homura") rather than the fan channel's, and one Deezer knows only under its
    main artist is a collaboration and gets commas as Spotify lists it ("supercell, Hideyuki Fukasawa"), so it is
    credited the same way, while a band found by its whole name such as "Simon & Garfunkel" keeps it."""
    song = _song_key(artist, name)
    if song in _renamed:
        return _renamed[song]
    if song not in _under_main:
        return artist, name
    return ", ".join(part.strip() for part in _VIDEO_SEPARATORS.split(artist) if part.strip()) or artist, name


def _same(a: str, b: str) -> bool:
    return key(_plain_title(a)) == key(_plain_title(b))


def _free_cover(artist: str, album: str, name: str) -> str | None:
    # Wikidata first, which needs no MusicBrainz request, then MusicBrainz for what it does not have
    if album:
        found = musicbrainz.wikidata_cover(name_variants(artist), _plain_title(album), _same)
        if found:
            return found
    return musicbrainz.cover_url(name_variants(artist), _plain_title(album) if album else "",
                                 list(dict.fromkeys((name, _plain_title(name)))), _same)


def _find_cover(artist: str, album: str, name: str) -> str | None:
    if not musicbrainz.deezer_on():
        # An album's cover is the same for every song of it, and for everyone (shared_cache)
        return shared_cache.lookup(cover_keys(artist, album, name)[0], lambda: _free_cover(artist, album, name))
    # A collaboration such as "Pera, Işıl Ayman" is under its main artist at Deezer, so that is searched second
    for who in name_variants(artist):
        for title in dict.fromkeys((name, _plain_title(name))):
            results = _search("/search", f'artist:"{who}" track:"{title}"') or _search("/search", f"{who} {title}")
            for result in results:
                if key((result.get("artist") or {}).get("name", "")) == key(who):
                    return (result.get("album") or {}).get("cover_big")
    return None


PHOTO_CREDITS_PATH = ART_DIR / "photo_credits.json"
_credits_lock = threading.Lock()


def _load_credits() -> dict:
    try:
        return json.loads(PHOTO_CREDITS_PATH.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def photo_credit(artist: str) -> dict | None:
    """Who took an artist's photo and under which licence ({author, license, source}), for a photo from Wikimedia
    Commons; None for one from Deezer or the media controls."""
    with _credits_lock:
        return _load_credits().get(artist_path(artist).name)


def all_photo_credits() -> dict[str, dict]:
    """Every credit kept, by the photo's file name (artist_path)."""
    with _credits_lock:
        return _load_credits()


def _free_artist_photo(artist: str) -> str | None:
    """Wikidata's artist of the name gives the photo; only when several share it is MusicBrainz asked which one the
    history's albums and songs belong to, and only when Wikidata has none is the artist looked up there."""
    # Imported here: artist_info reads this module's folder
    from playlist_tracker.music import artist_info
    # A collaboration gets its main artist's photo
    for who in name_variants(artist):
        items = musicbrainz.wikidata_artists(who, _same)
        if len(items) > 1:
            # Told apart on Wikidata by the albums and songs heard, MusicBrainz only when that does not settle it
            heard = {key(_plain_title(title)) for title in listening.artist_titles(key(who))} - {""}
            picked = musicbrainz.wikidata_by_works(items, heard, lambda title: key(_plain_title(title)))
            if picked:
                items = [picked]
            else:
                artist_id = artist_info.find_id(who)
                items = [item for item in items if artist_id in musicbrainz._values(item, "P434")]
        if items:
            found = musicbrainz.wikidata_photo(items[0])
        else:
            artist_id = artist_info.find_id(who)
            found = musicbrainz.artist_photo(artist_id) if artist_id else None
        if found:
            url, credit = found
            with _credits_lock:
                credits = _load_credits()
                # With the artist's name, for the photo credits page (api/credits.py)
                credits[artist_path(artist).name] = {**credit, "artist": artist}
                PHOTO_CREDITS_PATH.parent.mkdir(parents=True, exist_ok=True)
                PHOTO_CREDITS_PATH.write_text(json.dumps(credits, ensure_ascii=False), encoding="utf-8")
            return url
    return None


def _find_artist_photo(artist: str) -> str | None:
    if not musicbrainz.deezer_on():
        return _free_artist_photo(artist)
    # A collaboration gets its main artist's photo
    for who in name_variants(artist):
        for result in _search("/search/artist", who):
            picture = result.get("picture_big") or ""
            if key(result.get("name", "")) == key(who) and EMPTY_PICTURE not in picture:
                return picture
    return None


_fetch_locks: dict[Path, threading.Lock] = {}
_fetch_locks_lock = threading.Lock()


def _fetch_now(path: Path, find: Callable[[], str | None]) -> Path | None:
    """The cached image, or downloaded now on the calling thread; None when there is none (also recently)."""
    with _fetch_locks_lock:
        lock = _fetch_locks.setdefault(path, threading.Lock())
    # One download per image when several requests ask for it at once
    with lock:
        if path.exists():
            return path
        if not available or _recently_missed(path):
            return None
        try:
            url = find()
            if url and save_image(_get(url, as_json=False), path):
                return path
            path.parent.mkdir(parents=True, exist_ok=True)
            _missing_marker(path).touch()
        except Exception:  # offline or the catalog unavailable: try again next time
            pass
        return None


def fetch_cover(artist: str, album: str, name: str) -> Path | None:
    # Asked before the kept file, so a cover turned off does not show from this computer either
    if not cover_shown(artist, album, name):
        return None
    return _fetch_now(cover_path(artist, album, name), lambda: _find_cover(artist, album, name))


def fetch_artist(artist: str) -> Path | None:
    return _fetch_now(artist_path(artist), lambda: _find_artist_photo(artist))


def fetch_video_thumbnail(video_id: str) -> Path | None:
    """A YouTube video's thumbnail, from YouTube's public image address (no account or key)."""
    if not re.fullmatch(r"[\w-]{6,20}", video_id or "") or not cover_policy.covers_on():
        return None
    return _fetch_now(_path("videos", video_id), lambda: f"https://i.ytimg.com/vi/{video_id}/mqdefault.jpg")


TRACKLISTS_PATH = ART_DIR / "tracklists.json"
_tracklists: dict | None = None
_tracklists_lock = threading.Lock()


def _load_tracklists() -> dict:
    global _tracklists
    if _tracklists is None:
        try:
            _tracklists = json.loads(TRACKLISTS_PATH.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            _tracklists = {}
    return _tracklists


def cached_tracklist(artist: str, album: str) -> list[dict] | None:
    """The tracks of an album looked up before ([] when Deezer did not have it), or None when not yet."""
    with _tracklists_lock:
        entry = _load_tracklists().get(f"{key(artist)}|{key(album)}")
    missing = entry and entry.get("missing")
    if entry is None or (missing and (missing < MAIN_ARTIST_SEARCH or time.time() - missing > RETRY_SECONDS)):
        return None
    return entry.get("tracks", [])


def fetch_tracklist(artist: str, album: str) -> None:
    """Look up the tracks of an album (title and length, in album order) at MusicBrainz, its release group found
    through Wikidata first (musicbrainz.tracklist), or with the DEEZER setting on at Deezer, and cache them."""
    tracks = None
    if not musicbrainz.deezer_on():
        tracks = shared_cache.lookup(shared_cache.cache_key("tracklist", artist, album),
                                     lambda: musicbrainz.tracklist(name_variants(artist), _plain_title(album), album,
                                                                   _same))
    else:
        for who, title in ((who, title) for who in name_variants(artist)
                           for title in dict.fromkeys((album, _plain_title(album)))):
            results = (_search("/search/album", f'artist:"{who}" album:"{title}"')
                       or _search("/search/album", f"{who} {title}"))
            for result in results:
                if (key((result.get("artist") or {}).get("name", "")) == key(who)
                        and key(_plain_title(result.get("title", ""))) == key(_plain_title(album))):
                    data = _get(f"{SEARCH_URL}/album/{result['id']}/tracks?limit=200").get("data") or []
                    tracks = [{"title": t["title"], "ms": (t.get("duration") or 0) * 1000} for t in data]
                    break
            if tracks:
                break
    entry = {"tracks": tracks} if tracks else {"missing": time.time()}
    with _tracklists_lock:
        _load_tracklists()[f"{key(artist)}|{key(album)}"] = entry
        TRACKLISTS_PATH.parent.mkdir(parents=True, exist_ok=True)
        TRACKLISTS_PATH.write_text(json.dumps(_tracklists, ensure_ascii=False), encoding="utf-8")


def same_title(a: str, b: str) -> bool:
    """Whether two track titles are the same song, apart from version notes."""
    return key(_plain_title(a)) == key(_plain_title(b))


def find_length(artist: str, name: str) -> int | None:
    """The length of a track in milliseconds from MusicBrainz (or Deezer with the DEEZER setting on), or None."""
    if not musicbrainz.deezer_on():
        for result in recordings(artist, _plain_title(name)):
            if key(result["artist"]["name"]) == key(artist) and result["length"] and same_title(result["title"], name):
                return result["length"]
        return None
    for title in dict.fromkeys((name, _plain_title(name))):
        results = _search("/search", f'artist:"{artist}" track:"{title}"') or _search("/search", f"{artist} {title}")
        for result in results:
            # Only the same track: same artist and the same title apart from version notes
            if (key((result.get("artist") or {}).get("name", "")) == key(artist) and result.get("duration")
                    and key(_plain_title(result.get("title", ""))) == key(_plain_title(name))):
                return result["duration"] * 1000
    return None


def find_preview(artist: str, name: str) -> str | None:
    """The address of Deezer's 30 second preview of a track, or None. The address carries a signature that runs
    out after a while, so it is looked up when it is played, not saved."""
    for who in name_variants(artist):
        for title in dict.fromkeys((name, _plain_title(name))):
            results = _search("/search", f'artist:"{who}" track:"{title}"') or _search("/search", f"{who} {title}")
            for result in results:
                if (key((result.get("artist") or {}).get("name", "")) == key(who) and result.get("preview")
                        and same_title(result.get("title", ""), name)):
                    return result["preview"]
    return None


def fill_missing_lengths(done: Callable[[], None]) -> None:
    """Give plays stored without a listening time (by an earlier version) their track's length, so they
    count in the listening time; the longest time recorded for the track is used when Deezer has none.
    Runs once on a background thread; done is called when something changed."""
    changed = False
    for track in listening.plays_without_length():
        try:
            length = find_length(track["artist"], track["name"])
        except Exception:  # offline: tried again next start
            continue
        listening.set_missing_length(track["key"], length or track["known_ms"] or 0)
        changed = True
    if changed:
        done()


# The colors of a picture: the hue its vivid parts share most, as OKLCH so the window can set the lightness
_MOOD_BINS = 24


def _oklch(r: int, g: int, b: int) -> tuple[float, float, float]:
    def linear(c: int) -> float:
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = linear(r), linear(g), linear(b)
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    lightness = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    b = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return lightness, (a * a + b * b) ** 0.5, math.degrees(math.atan2(b, a)) % 360


# A second color of a picture: a hue at least this many bins from the first, with this share of its weight
_SECOND_APART = 3
_SECOND_SHARE = 0.15
# Without such a hue, its greys and whites are its second color when they cover this much of it
_NEUTRAL_SHARE = 0.2
_NEUTRAL_CHROMA = 0.015
# A mostly grey picture still lends its few colored pixels (a logo, a title) to the curves from this share
_ACCENT_SHARE = 0.01
# A dark picture without vivid parts still has a color when its dark pixels share one hue (Metallica's black album
# is a very dark green): their mean chroma from this, this much of it in one direction, from this share of dark
# pixels, shown at this chroma
_TINT_LEAST = 0.01
_TINT_SAME = 0.85
_TINT_DARK = 0.7
_TINT_CHROMA = 0.1
_analyses: dict[tuple[Path, float], dict | None] = {}


def _group_hue(group: list[list]) -> float:
    return math.degrees(math.atan2(sum(s[1] for s in group), sum(s[2] for s in group))) % 360


def _analyse(path: Path | None) -> dict | None:
    """The picture's vivid pixels per hue (weight, sin and cos of the hue, highest chroma, pixels), its light
    enough grey and white pixels, all its pixels and the tint of its other pixels (sin and cos sums, chroma sum,
    pixels, dark ones), or None for a missing picture."""
    if not available or path is None or not path.exists():
        return None
    cache_key = (path, path.stat().st_mtime)
    if cache_key in _analyses:
        return _analyses[cache_key]
    try:
        with Image.open(path) as image:
            pixels = image.convert("RGB").resize((40, 40)).getdata()
    except OSError:
        return None
    result = _analyse_pixels(pixels)
    _analyses[cache_key] = result
    return result


def _analyse_pixels(pixels) -> dict:
    bins = [[0.0, 0.0, 0.0, 0.0, 0] for _ in range(_MOOD_BINS)]
    tint = [0.0, 0.0, 0.0, 0, 0]
    total = neutral = 0
    for r, g, b in pixels:
        lightness, chroma, hue = _oklch(r, g, b)
        total += 1
        # Near black, white or grey pixels say little about the picture's color
        if chroma < 0.04 or not 0.2 < lightness < 0.92:
            # Greys and whites can still be its second color; near black would vanish on the dark page
            if lightness > 0.35:
                neutral += 1
            # Pure black has no hue to lend
            if lightness > 0.05:
                tint[0] += chroma * math.sin(math.radians(hue))
                tint[1] += chroma * math.cos(math.radians(hue))
                tint[2] += chroma
                tint[3] += 1
                tint[4] += lightness < 0.4
            continue
        slot = bins[int(hue / 360 * _MOOD_BINS) % _MOOD_BINS]
        slot[0] += chroma
        slot[1] += chroma * math.sin(math.radians(hue))
        slot[2] += chroma * math.cos(math.radians(hue))
        slot[3] = max(slot[3], chroma)
        slot[4] += 1
    return {"bins": bins, "neutral": neutral, "total": total, "tint": tint}


def _tinted(analysis: dict) -> dict | None:
    """The hue a dark picture's pixels share, or None."""
    sin, cos, chroma, count, dark = analysis["tint"]
    length = math.hypot(sin, cos)
    if not count or dark / analysis["total"] < _TINT_DARK or length / count < _TINT_LEAST             or length / chroma < _TINT_SAME:
        return None
    hue = math.degrees(math.atan2(sin, cos)) % 360
    return {"hue": round(hue, 1), "chroma": _TINT_CHROMA, "hue2": None, "chroma2": None, "lift": _lift(hue)}


def _colors(analysis: dict, least_share: float) -> dict | None:
    """{hue, chroma, hue2, chroma2, lift}: the most common vivid hue and the second color (another hue, or the
    greys as a faintly tinted grey, or None when the window should turn the first a little), or None when the
    first covers less than least_share of the picture."""
    bins, total = analysis["bins"], analysis["total"]
    weight = lambda i: sum(bins[(i + d) % _MOOD_BINS][0] for d in (-1, 0, 1))
    # A hue and its two neighbours together, so a color split over two bins still wins
    best = max(range(_MOOD_BINS), key=weight)
    group = [bins[(best + d) % _MOOD_BINS] for d in (-1, 0, 1)]
    if not total or sum(slot[4] for slot in group) / total <= least_share:
        return _tinted(analysis)
    hue = _group_hue(group)
    colors = {"hue": round(hue, 1), "chroma": round(min(0.16, max(s[3] for s in group)), 3),
              "hue2": None, "chroma2": None, "lift": _lift(hue)}
    apart = [i for i in range(_MOOD_BINS)
             if min((i - best) % _MOOD_BINS, (best - i) % _MOOD_BINS) >= _SECOND_APART]
    second = max(apart, key=weight)
    if weight(second) >= weight(best) * _SECOND_SHARE:
        second_group = [bins[(second + d) % _MOOD_BINS] for d in (-1, 0, 1)]
        colors.update(hue2=round(_group_hue(second_group), 1),
                      chroma2=round(min(0.16, max(s[3] for s in second_group)), 3))
    elif analysis["neutral"] / total >= _NEUTRAL_SHARE:
        colors.update(hue2=colors["hue"], chroma2=_NEUTRAL_CHROMA)
    return colors


def _lift(hue: float) -> float:
    """How much lighter a yellow or olive hue is shown than the others: at the window's even lightness they turn
    to mustard and mud, most of all on the dark page."""
    return round(0.14 * max(0.0, 1 - abs(hue - 95) / 55), 3)


def mood(path: Path | None) -> dict | None:
    """The picture's colors as _colors gives them, or None for a grey or missing picture: a few colored pixels
    in a grey picture are not its color."""
    analysis = _analyse(path)
    return _colors(analysis, 0.06) if analysis else None


def palette(path: Path | None) -> dict | None:
    """The two colors of a page's curves: as mood(), but a mostly grey picture's few colored pixels count, with
    its greys as the second color. None for a picture without any color."""
    analysis = _analyse(path)
    return _colors(analysis, _ACCENT_SHARE) if analysis else None
