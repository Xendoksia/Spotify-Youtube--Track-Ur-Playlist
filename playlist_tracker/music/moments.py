"""
A period's moments (chosen 2026-12-24): at most three things that really happened in it, in this order. Its biggest
milestone (the whole count first, then an artist's, then a song's, the larger first), the artist first heard in it
and played most, at least DISCOVERY_PLAYS times, and the device most of it was played on, when both a phone and a
computer were used and one had at least DEVICE_SHARE percent. The same as the phone's lib/data/moments.dart, both
tested by tests/moments.json.
"""

from __future__ import annotations

from datetime import datetime
from pathlib import Path

from playlist_tracker.music import listening

DISCOVERY_PLAYS = 5
DEVICE_SHARE = 60
MILESTONE_ORDER = {"total": 0, "artist": 1, "track": 2}
PHONE_SOURCES = {"android"}
COMPUTER_SOURCES = {listening.SOURCE_LOCAL, listening.SOURCE_SPOTIFY}


def moments(start: datetime, end: datetime, db_path: Path = listening.DB_PATH) -> list[dict]:
    """The period's moments: {"kind": "milestone", "type", "count", "name", "artist", "at"},
    {"kind": "discovery", "name", "plays"} and {"kind": "device", "where": "phone" or "computer", "share", "plays"}."""
    found: list[dict] = []
    stones = [stone for stone in listening.milestones(db_path) if stone["kind"] in MILESTONE_ORDER
              and start <= listening.from_utc(stone["at"]) < end]
    if stones:
        best = min(stones, key=lambda stone: (MILESTONE_ORDER[stone["kind"]], -stone["count"]))
        found.append({"kind": "milestone", "type": best["kind"], "count": best["count"],
                      "name": best.get("name", ""), "artist": best.get("artist", ""), "at": best["at"]})
    new = [artist for artist in listening.new_artists(start, end, db_path) if artist["plays"] >= DISCOVERY_PLAYS]
    if new:
        found.append({"kind": "discovery", "name": new[0]["name"], "plays": new[0]["plays"]})
    since, until = listening.to_utc(start), listening.to_utc(end)
    with listening.open_db(db_path) as db:
        sources = dict(db.execute("SELECT source, COUNT(*) FROM counted WHERE played_at >= ? AND played_at < ? "
                                  "GROUP BY source", (since, until)).fetchall())
    phone = sum(count for source, count in sources.items() if source in PHONE_SOURCES)
    computer = sum(count for source, count in sources.items() if source in COMPUTER_SOURCES)
    if phone and computer:
        where, plays = ("phone", phone) if phone >= computer else ("computer", computer)
        share = round(plays * 100 / (phone + computer))
        if share >= DEVICE_SHARE:
            found.append({"kind": "device", "where": where, "share": share, "plays": plays})
    return found
