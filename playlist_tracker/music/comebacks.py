"""
The songs and artists come back to (canvas "Seçilenler", donus-tel / donus-pc): played at least three times, then
not once for thirty days, then again at least twice, as a single play after a break may be chance. Each is told by
its longest such break, the longest breaks first. The phone app works out the same in lib/data/stats.dart
(comebacks), and tests/comebacks.json holds the cases both are checked against.
"""

from __future__ import annotations

from datetime import datetime, timedelta
from pathlib import Path

from playlist_tracker.music import listening

MIN_BEFORE = 3
GAP = timedelta(days=30)
MIN_AFTER = 2


def months_between(left: datetime, back: datetime) -> int:
    """Whole calendar months from one day to another"""
    months = (back.year - left.year) * 12 + back.month - left.month
    return months - 1 if back.day < left.day else months


def comeback_of(times: list[datetime]) -> dict | None:
    """The longest break that counts in one song's or artist's plays (oldest first): the plays before and after it,
    the last play before it and the first one after"""
    best = None
    for index in range(MIN_BEFORE, len(times) - MIN_AFTER + 1):
        gap = times[index] - times[index - 1]
        if gap >= GAP and (best is None or gap > best[0]):
            best = (gap, index)
    if best is None:
        return None
    gap, index = best
    return {"before": index, "after": len(times) - index, "left": times[index - 1], "back": times[index],
            "gap": gap, "days": gap.days, "months": months_between(times[index - 1], times[index])}


def comebacks(artists: bool, floor: datetime | None = None, db_path: Path = listening.DB_PATH) -> list[dict]:
    """The songs (or artists, a collaboration for the artists it credits) come back to, the longest break first,
    each with key, name, artist and album of its first play and its comeback_of"""
    since = listening.to_utc(floor) if floor else ""
    with listening.open_db(db_path) as db:
        known = listening.known_artists(r[0] for r in db.execute("SELECT DISTINCT artist FROM counted"))
        rows = db.execute("SELECT played_at, artist, name, album, track_key FROM counted WHERE played_at >= ? "
                          "ORDER BY played_at", (since,)).fetchall()
    found: dict[str, dict] = {}
    for played_at, artist, name, album, track_key in rows:
        moment = listening.from_utc(played_at).astimezone()
        if artists:
            for part in listening.credited(artist, known):
                entry = found.setdefault(listening.key(part), {"name": part, "artist": part, "album": None, "times": []})
                entry["times"].append(moment)
        else:
            entry = found.setdefault(track_key, {"name": name, "artist": artist, "album": album, "times": []})
            entry["times"].append(moment)
    result = []
    for key, entry in found.items():
        if comeback := comeback_of(entry.pop("times")):
            result.append({"key": key, **entry, **comeback})
    result.sort(key=lambda item: (-item["gap"].total_seconds(), -item["back"].timestamp(), item["key"]))
    return result
