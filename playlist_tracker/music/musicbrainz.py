"""
The free catalogs the app's music facts come from when Deezer is off (the DEEZER setting, off unless turned on).
Wikidata comes first: an artist's item gives its photo (P18, from Wikimedia Commons) and MusicBrainz id (P434), an
album's item its MusicBrainz release group (P436), whose cover the Cover Art Archive gives. MusicBrainz is asked only
for what Wikidata does not have. None needs an account. Only artist, album and song names and these catalogs' own ids
are sent, with the app's name and public page as the User-Agent, never anything about the user.

MusicBrainz allows one request a second from one address (shared with the phone on the same network), so every
request of the app goes through one lock here, a busy answer holds them all, and after a request that still failed
MusicBrainz is left alone for a few minutes (BREAK_SECONDS), the lookups then raising at once to be tried later.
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

# After a MusicBrainz request that still failed, it is not asked for this long
BREAK_SECONDS = 300

_lock = threading.Lock()
_next = 0.0
_closed_until = 0.0


class Unavailable(OSError):
    """MusicBrainz was not asked, as it failed a short while ago: the lookup is tried another time."""


def deezer_on() -> bool:
    """Whether the jobs moved to the free catalogs still ask Deezer (the DEEZER setting, for when Deezer agrees)."""
    try:
        return str(load_config().get("DEEZER", "")).lower() in ("1", "true", "on")
    except Exception:
        return False


# MetaBrainz's gateway (MusicBrainz, ListenBrainz, the Cover Art Archive) now and then breaks off the secure
# handshake or shows another site's certificate, so such a failure is tried again at once, a few times
HANDSHAKE_TRIES = 3


def handshake_failed(error: Exception) -> bool:
    return isinstance(error, ssl.SSLError) or (
        isinstance(error, urllib.error.URLError) and isinstance(error.reason, ssl.SSLError))


def open_url(request: urllib.request.Request, timeout: float = 20):
    for attempt in range(HANDSHAKE_TRIES):
        try:
            return urllib.request.urlopen(request, timeout=timeout, context=SSL_CONTEXT)
        except (ssl.SSLError, urllib.error.URLError) as error:
            if not handshake_failed(error) or attempt == HANDSHAKE_TRIES - 1:
                raise
            time.sleep(0.5)


def fetch(url: str, params: dict | None = None, as_json: bool = True):
    address = f"{url}?{urllib.parse.urlencode(params)}" if params else url
    request = urllib.request.Request(address, headers={"User-Agent": USER_AGENT})
    with open_url(request) as response:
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
    global _closed_until
    for attempt in range(5):
        if time.monotonic() < _closed_until:
            raise Unavailable("MusicBrainz failed a short while ago")
        _wait_turn()
        try:
            return fetch(MUSICBRAINZ_URL + path, {**params, "fmt": "json"})
        except urllib.error.HTTPError as error:
            if error.code == 503 and attempt < 4:
                try:
                    pause = float(error.headers.get("Retry-After") or 0)
                except ValueError:
                    pause = 0
                _hold_everyone(max(pause, 2 ** (attempt + 1)))
                continue
            if error.code >= 500:
                _closed_until = time.monotonic() + BREAK_SECONDS
            raise
        except OSError:
            # Offline, a timeout or the connection dropped (as MusicBrainz does to an address asking too much)
            _closed_until = time.monotonic() + BREAK_SECONDS
            raise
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


def recordings(who: str, title: str) -> list[dict]:
    """MusicBrainz's recordings of a song under an artist, shaped as Deezer's search answers so the catalog check's
    rules read them alike: {id, title, artist: {name}, contributors: [{name}]}. A recording's disambiguation ("live,
    2003-06-01", "acoustic") joins its title in brackets, where the rules look for a take's words, and every credited
    artist is a contributor, so a song two artists share needs no second request."""
    answer = get("/recording", query=f"recording:{quoted(title)} AND artist:{quoted(who)}", limit=25)
    found = []
    for recording in answer.get("recordings") or []:
        credits = recording.get("artist-credit") or []
        if not credits:
            continue
        note = recording.get("disambiguation")
        found.append({
            "id": recording.get("id"),
            "title": (recording.get("title") or "") + (f" ({note})" if note else ""),
            "artist": {"name": credits[0].get("name") or (credits[0].get("artist") or {}).get("name", "")},
            "contributors": [{"name": credit.get("name", "")} for credit in credits],
            "length": recording.get("length") or 0,
        })
    return found


def _wikidata_id(artist_id: str) -> str | None:
    details = get(f"/artist/{artist_id}", inc="url-rels")
    return next((relation["url"]["resource"].rstrip("/").rsplit("/", 1)[-1]
                 for relation in details.get("relations") or [] if relation.get("type") == "wikidata"), None)


def _plain(html: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", "", html or "")).strip()


def _commons_photo(file: str) -> tuple[str, dict] | None:
    """A Commons file's address at PHOTO_WIDTH with the credit its licence asks for: {author, license, source}."""
    answer = fetch(COMMONS_URL, {"action": "query", "titles": f"File:{file}", "prop": "imageinfo",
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


# Wikidata asks for no fixed pace, only not too many requests at once
_wikidata_slots = threading.Semaphore(2)


def _wikidata(**params) -> dict:
    with _wikidata_slots:
        return fetch(WIKIDATA_URL, {**params, "format": "json"})


def _values(entity: dict, prop: str) -> list:
    """A Wikidata item's values of one property: strings as they are, items as their ids."""
    found = []
    for claim in (entity.get("claims") or {}).get(prop) or []:
        value = (claim.get("mainsnak") or {}).get("datavalue", {}).get("value")
        if isinstance(value, dict):
            value = value.get("id")
        if value:
            found.append(value)
    return found


def _names(entity: dict) -> list[str]:
    return ([label["value"] for label in (entity.get("labels") or {}).values()]
            + [alias["value"] for aliases in (entity.get("aliases") or {}).values() for alias in aliases])


def _items_named(name: str, same: callable, filters: str) -> list[dict]:
    """The Wikidata items called `name` (a label or another name in any language, without regard to case) that the
    search `filters` keep, such as "haswbstatement:P434" for items holding a MusicBrainz artist id."""
    answer = _wikidata(action="query", list="search", srsearch=f"{name} {filters}", srnamespace=0, srlimit=10)
    ids = [hit["title"] for hit in (answer.get("query") or {}).get("search") or []]
    if not ids:
        return []
    entities = _wikidata(action="wbgetentities", ids="|".join(ids), props="claims|labels|aliases").get("entities") or {}
    return [entities[item] for item in ids
            if item in entities and any(same(other, name) for other in _names(entities[item]))]


# Wikidata's artists by name, kept while the app runs: every cover of an artist asks for them
_artists: dict[str, list[dict]] = {}
_artists_lock = threading.Lock()


def wikidata_artists(name: str, same: callable) -> list[dict]:
    """Wikidata's artists of this name: items holding a MusicBrainz artist id."""
    with _artists_lock:
        known = _artists.get(name.casefold())
    if known is not None:
        return known
    found = _items_named(name, same, "haswbstatement:P434")
    with _artists_lock:
        if len(_artists) > 2000:
            _artists.clear()
        _artists[name.casefold()] = found
    return found


def wikidata_by_works(items: list[dict], heard: set[str], title_key: callable) -> dict | None:
    """Of same named artists, the one whose works on Wikidata (items it performs, P175) match most of the album and song
    names heard (as `title_key` gives them); None when none matches, so MusicBrainz is asked instead."""
    best, best_hits = None, 0
    for entity in items:
        answer = _wikidata(action="query", list="search", srsearch=f"haswbstatement:P175={entity['id']}",
                           srnamespace=0, srlimit=50)
        ids = [hit["title"] for hit in (answer.get("query") or {}).get("search") or []]
        if not ids:
            continue
        works = _wikidata(action="wbgetentities", ids="|".join(ids), props="labels|aliases").get("entities") or {}
        hits = len({title_key(name) for work in works.values() for name in _names(work)} & heard)
        if hits > best_hits:
            best, best_hits = entity, hits
    return best


def wikidata_photo(entity: dict) -> tuple[str, dict] | None:
    """An artist item's photo (P18) from Commons with its credit; None when it has none."""
    files = _values(entity, "P18")
    return _commons_photo(files[0]) if files else None


def wikidata_release_groups(artists: list[str], album: str, same: callable):
    """The MusicBrainz release groups (P436) of the album's Wikidata items: the same title by one of the artist's
    items. No MusicBrainz request is made."""
    for who in artists:
        performers = {entity["id"] for entity in wikidata_artists(who, same)}
        for performer in sorted(performers):
            for entity in _items_named(album, same, f"haswbstatement:P175={performer} haswbstatement:P436"):
                yield from _values(entity, "P436")


def wikidata_cover(artists: list[str], album: str, same: callable) -> str | None:
    """An album's cover through its Wikidata item's release group, from the Cover Art Archive."""
    for group_id in wikidata_release_groups(artists, album, same):
        found = _front_cover(group_id)
        if found:
            return found
    return None


def _release_groups(artists: list[str], album: str, same: callable):
    """The album's release groups: Wikidata's first, then MusicBrainz's search when Wikidata has none."""
    found = False
    for group_id in wikidata_release_groups(artists, album, same):
        found = True
        yield group_id
    if found:
        return
    for who in artists:
        for group in get("/release-group", query=f"releasegroup:{quoted(album)} AND artist:{quoted(who)}",
                         limit=5).get("release-groups") or []:
            if same(group.get("title", ""), album) and same(_credited(group), who):
                yield group["id"]


def tracklist(artists: list[str], album: str, edition: str, same: callable) -> list[dict] | None:
    """An album's tracks in order with their length ({title, ms}), from one of its official releases at MusicBrainz:
    the one named as the edition played ("Meteora (Bonus Edition)") when there is one, else the earliest. None when
    MusicBrainz does not have the album."""
    for group_id in _release_groups(artists, album, same):
        releases = get("/release", **{"release-group": group_id, "status": "official", "limit": 50}).get("releases") or []
        if not releases:
            continue
        named = [release for release in releases if (release.get("title") or "").casefold() == edition.casefold()]
        release = min(named or releases, key=lambda release: release.get("date") or "9999")
        details = get(f"/release/{release['id']}", inc="recordings")
        tracks = [{"title": track.get("title") or "", "ms": track.get("length") or 0}
                  for medium in details.get("media") or [] for track in medium.get("tracks") or []]
        if tracks:
            return tracks
    return None


_KINDS = {"Album": "album", "EP": "ep", "Single": "single"}


def coming_releases(ids: list[str], names: list[str], first: str, last: str) -> list[dict]:
    """The albums, EPs and singles of some artists (by MusicBrainz id, or by name when the id is not known) whose first
    release falls between two days, in one search: [{id (the release group), title, type, date, credit, artists
    (their ids, the main one first)}]. Only those with a whole date, a month alone not being a day."""
    who = [f"arid:{artist_id}" for artist_id in ids] + [f"artistname:{quoted(name)}" for name in names]
    if not who:
        return []
    query = (f"firstreleasedate:[{first} TO {last}] AND ({' OR '.join(who)}) "
             "AND (primarytype:album OR primarytype:ep OR primarytype:single)")
    found = []
    for group in get("/release-group", query=query, limit=100).get("release-groups") or []:
        kind, day = _KINDS.get(group.get("primary-type")), group.get("first-release-date") or ""
        if not kind or len(day) != 10:
            continue
        found.append({"id": group["id"], "title": group.get("title") or "", "type": kind, "date": day,
                      "credit": _credited(group),
                      "artists": [(c.get("artist") or {}).get("id") for c in group.get("artist-credit") or []]})
    return found


def release_titles(release_id: str) -> list[str]:
    """The song titles of a release, in order."""
    details = get(f"/release/{release_id}", inc="recordings")
    return [track.get("title") or "" for medium in details.get("media") or [] for track in medium.get("tracks") or []]


def wikidata_item(artist_id: str) -> dict | None:
    """The Wikidata item holding a MusicBrainz artist id (P434), found by Wikidata's own search: no MusicBrainz
    request is made."""
    answer = _wikidata(action="query", list="search", srsearch=f"haswbstatement:P434={artist_id}", srnamespace=0,
                       srlimit=1)
    ids = [hit["title"] for hit in (answer.get("query") or {}).get("search") or []]
    if not ids:
        return None
    return (_wikidata(action="wbgetentities", ids=ids[0], props="claims").get("entities") or {}).get(ids[0])


def genre_name(label: str) -> str:
    """A Wikidata genre's English label as the app names genres: lower case, without a closing "music" ("rock music"
    is "rock", "Turkish pop music" is "turkish pop")."""
    name = re.sub(r"\s+music$", "", label.strip(), flags=re.IGNORECASE).casefold()
    return "" if name == "music" else name


def _work_genres(item: str) -> dict[str, int]:
    """How many of an artist's works on Wikidata (items it performs, P175) name each genre (P136)."""
    answer = _wikidata(action="query", list="search", srsearch=f"haswbstatement:P175={item} haswbstatement:P136",
                       srnamespace=0, srlimit=50)
    ids = [hit["title"] for hit in (answer.get("query") or {}).get("search") or []]
    if not ids:
        return {}
    works = _wikidata(action="wbgetentities", ids="|".join(ids), props="claims").get("entities") or {}
    votes: dict[str, int] = {}
    for work in works.values():
        for genre in set(_values(work, "P136")):
            votes[genre] = votes.get(genre, 0) + 1
    return votes


def wikidata_genres(entity: dict) -> list[str]:
    """An artist item's genres (P136), its main genre first. Wikidata keeps no order of them (Linkin Park's list
    starts with hip-hop), so they are ranked by how many of the artist's works name them (alternative rock, then nu
    metal), the ones its editors marked preferred first among equals; an artist without genres of its own takes its
    works' most named. A deprecated one is left out."""
    claims = [claim for claim in (entity.get("claims") or {}).get("P136") or [] if claim.get("rank") != "deprecated"]
    claims.sort(key=lambda claim: claim.get("rank") != "preferred")
    own = list(dict.fromkeys(value["id"] for claim in claims
                             if isinstance(value := (claim.get("mainsnak") or {}).get("datavalue", {}).get("value"),
                                           dict) and value.get("id")))
    try:
        votes = _work_genres(entity["id"]) if entity.get("id") else {}
    except Exception:  # unranked then
        votes = {}
    ids = sorted(own, key=lambda genre: -votes.get(genre, 0)) if own else sorted(votes, key=lambda g: -votes[g])[:3]
    if not ids:
        return []
    labels = _wikidata(action="wbgetentities", ids="|".join(ids[:50]), props="labels",
                       languages="en").get("entities") or {}
    names = [genre_name(((labels.get(item) or {}).get("labels") or {}).get("en", {}).get("value", "")) for item in ids]
    return list(dict.fromkeys(name for name in names if name))


def artist_photo(artist_id: str) -> tuple[str, dict] | None:
    """An artist's photo from Wikimedia Commons, through its MusicBrainz id's Wikidata item (P18), with the credit its
    licence asks for: (address, {author, license, source}). None when the artist has no photo there."""
    item = _wikidata_id(artist_id)
    if not item:
        return None
    entity = (_wikidata(action="wbgetentities", ids=item, props="claims").get("entities") or {}).get(item) or {}
    return wikidata_photo(entity)
