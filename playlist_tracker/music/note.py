"""
The note on top of Discover (Premium step 12, decided 2026-12-05 without an AI): a few lines on the last seven days,
the most played artist, the songs heard for the first time, the part of the day most played in and the change from
the seven days before, with songs to go back to. It is worked out on its day and stays until the next: without
Premium once a week from Monday, with Premium every day (plan "ai_days"). The phone's data/note.dart is the same.
"""

from __future__ import annotations

import math
from datetime import date, datetime, timedelta
from pathlib import Path

from playlist_tracker.music import listening
from playlist_tracker.music.listening import DB_PATH

# The days the note is about, before its day
SPAN_DAYS = 7
# A weekly note comes on Mondays: days are counted from this one
FIRST_MONDAY = date(2026, 1, 5)
BACK_SONGS = 3
# Songs to go back to: played at least this many times but not in these days
BACK_DAYS = 14
BACK_PLAYS = 3


def _round(value: float) -> int:
    """Half away from zero, as Dart's round (Python's goes to the even one)."""
    return int(math.copysign(math.floor(abs(value) + 0.5), value))


def note_day(today: date, every: int) -> date:
    """The day the note showing was worked out: today with a daily note, the last Monday with a weekly one."""
    return today - timedelta(days=(today - FIRST_MONDAY).days % every)


def note_turn(day: date) -> int:
    """The note's days since the first Monday, which picks each line's wording so the note does not read the same
    every time (as the phone's noteTurn)."""
    return (day - FIRST_MONDAY).days


def _midnight(day: date) -> datetime:
    return datetime.combine(day, datetime.min.time()).astimezone()


def hours(start: datetime, end: datetime, db_path: Path = DB_PATH) -> list[int]:
    """The plays of each hour of the day (local time) in the period."""
    found = [0] * 24
    with listening.open_db(db_path) as db:
        for (played_at,) in db.execute("SELECT played_at FROM counted WHERE played_at >= ? AND played_at < ?",
                                       listening._range(start, end)):
            found[listening.from_utc(played_at).astimezone().hour] += 1
    return found


def note(every: int, now: datetime | None = None, db_path: Path = DB_PATH) -> dict | None:
    """{day, next, start, end, plays, top {name, plays}, new, part, change, back [{key, name, artist, album, plays}]}, change
    the percent more (or less, below 0) than the seven days before, None when that week had no plays; None without
    plays in the seven days."""
    from playlist_tracker.api.detail import day_part

    today = (now or datetime.now()).astimezone().date()
    day = note_day(today, every)
    end = _midnight(day)
    start = _midnight(day - timedelta(days=SPAN_DAYS))
    before = _midnight(day - timedelta(days=2 * SPAN_DAYS))
    plays = listening.summary(start, end, db_path)["plays"]
    if not plays:
        return None
    earlier = listening.summary(before, start, db_path)["plays"]
    top = listening.top_artists(start, end, 1, db_path)
    return {
        "day": day.isoformat(), "next": (day + timedelta(days=every)).isoformat(),
        "start": start.date().isoformat(), "end": (day - timedelta(days=1)).isoformat(),
        "plays": plays,
        "top": {"name": top[0]["name"], "plays": top[0]["plays"]} if top else None,
        "new": len(listening.new_tracks(start, end, db_path)),
        "part": day_part(hours(start, end, db_path)),
        "change": _round((plays - earlier) * 100 / earlier) if earlier else None,
        "back": [{"key": r["key"], "name": r["name"], "artist": r["artist"], "album": r["album"], "plays": r["plays"]}
                 for r in listening.forgotten(BACK_DAYS, BACK_PLAYS, BACK_SONGS, now=end,
                                                        db_path=db_path)],
    }
