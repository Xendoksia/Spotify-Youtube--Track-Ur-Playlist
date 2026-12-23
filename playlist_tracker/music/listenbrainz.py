"""
ListenBrainz, whose listening data is free for any use (CC0), for Discover and New releases while Deezer is off: the
artists alike to an artist the bundled model does not know (its labs similar artists, from the same sessions the
model was trained on), an artist's most listened recordings, and every release MusicBrainz lists of the last days and
the coming ones. None needs an account, and only MusicBrainz artist ids are sent, with the app's name and public page
as the User-Agent. ListenBrainz allows 30 requests in 10 seconds, so they are spaced out here.
"""

from __future__ import annotations

import gzip
import json
import threading
import time
import urllib.parse
import urllib.request

from playlist_tracker.music import musicbrainz

SIMILAR_URL = "https://labs.api.listenbrainz.org/similar-artists/json"
API_URL = "https://api.listenbrainz.org/1"
# The similar artists ListenBrainz shows on its own artist pages
ALGORITHM = "session_based_days_7500_session_300_contribution_5_threshold_10_limit_100_filter_True_skip_30"
REQUEST_GAP = 0.4

_lock = threading.Lock()
_next = 0.0


def _wait_turn() -> None:
    global _next
    with _lock:
        now = time.monotonic()
        wait = _next - now
        _next = max(now, _next) + REQUEST_GAP
    if wait > 0:
        time.sleep(wait)


def _get(url: str, params: dict | None = None):
    _wait_turn()
    return musicbrainz.fetch(url, params)


def _get_zipped(url: str, params: dict):
    """A large answer, asked for gzipped: the fresh releases are about 4 MB plain and 1 MB so."""
    _wait_turn()
    request = urllib.request.Request(f"{url}?{urllib.parse.urlencode(params)}", headers={
        "User-Agent": musicbrainz.USER_AGENT, "Accept-Encoding": "gzip"})
    with musicbrainz.open_url(request, timeout=60) as response:
        body = response.read()
        if response.headers.get("Content-Encoding") == "gzip":
            body = gzip.decompress(body)
    return json.loads(body)


def similar_artists(artist_id: str, limit: int = 50) -> list[dict]:
    """The artists most alike to an artist, best first: [{name, mbid}]. [] when ListenBrainz knows none."""
    answer = _get(SIMILAR_URL, {"artist_mbids": artist_id, "algorithm": ALGORITHM}) or []
    return [{"name": a["name"], "mbid": a.get("artist_mbid")} for a in answer
            if isinstance(a, dict) and a.get("name") and a.get("artist_mbid") != artist_id][:limit]


# An artist's songs are taken from the most listened fifth of its recordings, as ListenBrainz's radio picks them
POPULAR_FROM = 80


def top_recordings(artist_id: str, limit: int = 8) -> list[dict]:
    """Of an artist's most listened recordings, as ListenBrainz's radio picks them, the most listened first:
    [{title, artist, album}]. Their names come from one MusicBrainz search, as ListenBrainz's list of an artist's top
    recordings needs an account."""
    answer = _get(f"{API_URL}/lb-radio/artist/{artist_id}", {
        "mode": "easy", "max_similar_artists": 1, "max_recordings_per_artist": limit,
        "pop_begin": POPULAR_FROM, "pop_end": 100}) or {}
    picked = sorted((r for r in answer.get(artist_id) or [] if r.get("recording_mbid")),
                    key=lambda r: -(r.get("total_listen_count") or 0))
    ids = list(dict.fromkeys(r["recording_mbid"] for r in picked))[:limit]
    if not ids:
        return []
    found = {r.get("id"): r for r in musicbrainz.get(
        "/recording", query=" OR ".join(f"rid:{i}" for i in ids), limit=len(ids)).get("recordings") or []}
    tracks = []
    for recording in (found[i] for i in ids if i in found):
        credits = recording.get("artist-credit") or []
        # Its own, not one it only joins
        if not credits or (credits[0].get("artist") or {}).get("id") != artist_id:
            continue
        releases = recording.get("releases") or []
        tracks.append({"title": recording.get("title") or "", "artist": credits[0].get("name") or "",
                       "album": (releases[0].get("title") or "") if releases else ""})
    return tracks


FRESH_URL = f"{API_URL}/explore/fresh-releases/"
COVER_URL = "https://coverartarchive.org/release"
FRESH_TYPES = {"Album": "album", "EP": "ep", "Single": "single"}


def fresh_releases(days: int) -> list[dict]:
    """The albums, EPs and singles MusicBrainz lists of the last days and of as many days ahead, as ListenBrainz
    gathers them, one per release group (its earliest release): [{id (the release group), release, title, type,
    date, credit (the artists' names as credited), artists (their ids, the main one first), cover}], the cover at the
    Cover Art Archive or ""."""
    answer = _get_zipped(FRESH_URL, {"days": days, "future": "true", "sort": "release_date"})
    found: dict[str, dict] = {}
    for r in (answer.get("payload") or {}).get("releases") or []:
        kind = FRESH_TYPES.get(r.get("release_group_primary_type"))
        group = r.get("release_group_mbid")
        if not kind or not group or not r.get("release_date") or not r.get("release_name"):
            continue
        if group in found and found[group]["date"] <= r["release_date"]:
            continue
        cover = (f"{COVER_URL}/{r['caa_release_mbid']}/{r['caa_id']}-500.jpg"
                 if r.get("caa_id") and r.get("caa_release_mbid") else "")
        found[group] = {"id": group, "release": r.get("release_mbid") or "", "title": r["release_name"],
                        "type": kind, "date": r["release_date"][:10], "credit": r.get("artist_credit_name") or "",
                        "artists": r.get("artist_mbids") or [], "cover": cover}
    return list(found.values())
