"""
The free catalogs the app's music facts come from when Deezer is off (the DEEZER setting, off unless turned on):
MusicBrainz for releases and recordings, the Cover Art Archive for covers, Wikidata and Wikimedia Commons for artist
photos. None needs an account. Only artist, album and song names and these catalogs' own ids are sent, with the app's
name and public page as the User-Agent MusicBrainz asks for, never anything about the user.

MusicBrainz allows one request a second from one address, so every request of the app goes through one lock here
(artist facts, years, covers and photos alike).
"""

from __future__ import annotations

import json
import re
import ssl
import threading
import time
import urllib.error
import urllib.parse
import urllib.request

from playlist_tracker.core.config import load_config

MUSICBRAINZ_URL = "https://musicbrainz.org/ws/2"
COVER_ART_URL = "https://coverartarchive.org"
WIKIDATA_URL = "https://www.wikidata.org/w/api.php"
COMMONS_URL = "https://commons.wikimedia.org/w/api.php"
USER_AGENT = "Songlog/1.0 ( https://xendoksia.github.io/songlog-site/ )"
# MusicBrainz allows one request per second
REQUEST_GAP = 1.1
PHOTO_WIDTH = 500

# One context for every download; certifi's list when installed, as some Windows stores hold an expired root
try:
    import certifi
    SSL_CONTEXT = ssl.create_default_context(cafile=certifi.where())
except ImportError:
    SSL_CONTEXT = ssl.create_default_context()

_lock = threading.Lock()
_next = 0.0


def deezer_on() -> bool:
    """Whether the jobs moved to the free catalogs still ask Deezer (the DEEZER setting, for when Deezer agrees)."""
    try:
        return str(load_config().get("DEEZER", "")).lower() in ("1", "true", "on")
    except Exception:
        return False


def fetch(url: str, params: dict | None = None, as_json: bool = True):
    address = f"{url}?{urllib.parse.urlencode(params)}" if params else url
    request = urllib.request.Request(address, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=20, context=SSL_CONTEXT) as response:
        return json.load(response) if as_json else response.read()


def _wait_turn() -> None:
    global _next
    with _lock:
        now = time.monotonic()
        wait = _next - now
        _next = max(now, _next) + REQUEST_GAP
    if wait > 0:
        time.sleep(wait)


def _hold_everyone(seconds: float) -> None:
    """Push the whole queue's next turn back: after a 503 every waiting lookup pauses, not just the one refused."""
    global _next
    with _lock:
        _next = max(_next, time.monotonic() + seconds)


def get(path: str, **params) -> dict:
    """A MusicBrainz answer, waiting for this address's turn. A 503 (too many requests, also when the phone on the
    same network asks at the same time) holds the whole queue for as long as the server's Retry-After asks, else 2, 4,
    8 and 16 seconds, then is raised, so the lookup is tried another time rather than taken as found nothing."""
    for attempt in range(5):
        _wait_turn()
        try:
            return fetch(MUSICBRAINZ_URL + path, {**params, "fmt": "json"})
        except urllib.error.HTTPError as error:
            if error.code != 503 or attempt == 4:
                raise
            try:
                pause = float(error.headers.get("Retry-After") or 0)
            except ValueError:
                pause = 0
            _hold_everyone(max(pause, 2 ** (attempt + 1)))
    return {}


def quoted(text: str) -> str:
    """A phrase for a MusicBrainz search, with the search language's own characters escaped."""
    return '"' + re.sub(r'([+\-&|!(){}\[\]^"~*?:\\/])', r"\\\1", text) + '"'


def _credited(item: dict) -> str:
    return "".join(part.get("name", "") + part.get("joinphrase", "") for part in item.get("artist-credit") or [])


def _front_cover(group_id: str) -> str | None:
    """The address of a release group's front cover at the Cover Art Archive, or None when it has none."""
    try:
        answer = fetch(f"{COVER_ART_URL}/release-group/{group_id}")
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise
    for image in answer.get("images") or []:
        if image.get("front"):
            thumbnails = image.get("thumbnails") or {}
            return thumbnails.get("500") or thumbnails.get("large") or image.get("image")
    return None


# Release group types in the order a cover is taken from: the album before a single, a compilation last
_TYPE_ORDER = {"Album": 0, "EP": 1, "Single": 2}


def cover_url(artists: list[str], album: str, titles: list[str], same: callable) -> str | None:
    """A cover for a song: its album's release group when the album is known, else the earliest album or single
    holding the recording. `artists` are the names to try (a collaboration's main artist second), `titles` the song's
    title forms, and `same(a, b)` compares two names as the app does."""
    for who in artists:
        if album:
            for group in get("/release-group", query=f"releasegroup:{quoted(album)} AND artist:{quoted(who)}",
                             limit=5).get("release-groups") or []:
                if same(group.get("title", ""), album) and same(_credited(group), who):
                    found = _front_cover(group["id"])
                    if found:
                        return found
        for title in titles:
            recordings = get("/recording", query=f"recording:{quoted(title)} AND artist:{quoted(who)}",
                             limit=10).get("recordings") or []
            groups = []
            for recording in recordings:
                if not (same(recording.get("title", ""), title) and same(_credited(recording), who)):
                    continue
                for release in recording.get("releases") or []:
                    group = release.get("release-group") or {}
                    if group.get("id") and not group.get("secondary-types"):
                        groups.append((_TYPE_ORDER.get(group.get("primary-type"), 3), release.get("date") or "9999",
                                       group["id"]))
            for _, _, group_id in sorted(set(groups))[:4]:
                found = _front_cover(group_id)
                if found:
                    return found
    return None


def _wikidata_id(artist_id: str) -> str | None:
    details = get(f"/artist/{artist_id}", inc="url-rels")
    return next((relation["url"]["resource"].rstrip("/").rsplit("/", 1)[-1]
                 for relation in details.get("relations") or [] if relation.get("type") == "wikidata"), None)


def _plain(html: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", "", html or "")).strip()


def artist_photo(artist_id: str) -> tuple[str, dict] | None:
    """An artist's photo from Wikimedia Commons, through its Wikidata item (P18), with the credit its licence asks
    for: (address, {author, license, source}). None when the artist has no photo there."""
    item = _wikidata_id(artist_id)
    if not item:
        return None
    entity = fetch(WIKIDATA_URL, {"action": "wbgetentities", "ids": item, "props": "claims", "format": "json"})
    claims = ((entity.get("entities") or {}).get(item) or {}).get("claims") or {}
    files = [claim["mainsnak"]["datavalue"]["value"] for claim in claims.get("P18") or []
             if claim.get("mainsnak", {}).get("datavalue")]
    if not files:
        return None
    answer = fetch(COMMONS_URL, {"action": "query", "titles": f"File:{files[0]}", "prop": "imageinfo",
                                 "iiprop": "url|extmetadata", "iiurlwidth": PHOTO_WIDTH, "format": "json"})
    for page in (answer.get("query") or {}).get("pages", {}).values():
        for info in page.get("imageinfo") or []:
            meta = info.get("extmetadata") or {}
            credit = {
                "author": _plain((meta.get("Artist") or {}).get("value", "")),
                "license": _plain((meta.get("LicenseShortName") or {}).get("value", "")),
                "source": info.get("descriptionurl") or "",
            }
            return info.get("thumburl") or info.get("url"), credit
    return None
