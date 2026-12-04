"""
When the monthly (or yearly) summary is there and who saw it: it is there only on the first day of a month from
FROM_HOUR to midnight, for the month before, and on the first of January for the year before too. It never opens
by itself: a notification says it is ready (notice_due) and opens it, and for the rest of its day it waits behind
the bell (inbox), new until seen. The next day it is gone, to keep it special. The slides are made in
api/wrapped.py.
"""

from __future__ import annotations

import os
from datetime import datetime

from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.music import listening

# The day of the month on which the summary of the previous month can be seen, from this hour to midnight
SHOW_DAY = 1
FROM_HOUR = 10
TOP = 5


def showing(now: datetime) -> bool:
    """The first day of a month from FROM_HOUR, not to come at midnight; the next day it is gone."""
    return now.day == SHOW_DAY and now.hour >= FROM_HOUR


def available_month() -> tuple[datetime, datetime] | None:
    """The previous month on the first day of a month, if it has plays; otherwise there is no summary."""
    if not showing(datetime.now()):
        return None
    previous = listening.period_range("month", 1)
    return previous if listening.summary(*previous)["plays"] else None


def available_year() -> tuple[datetime, datetime] | None:
    """The previous year on the first day of January, if it has plays."""
    now = datetime.now()
    if now.month != 1 or not showing(now):
        return None
    previous = listening.period_range("year", 1)
    return previous if listening.summary(*previous)["plays"] else None


def available() -> list[tuple[datetime, datetime]]:
    """The summaries there are today, the year's first."""
    return [summary for summary in (available_year(), available_month()) if summary]


def is_year(start: datetime, end: datetime) -> bool:
    return start.month == 1 and end.month == 1 and end.year == start.year + 1


def _key(summary: tuple[datetime, datetime]) -> str:
    start = summary[0]
    return str(start.year) if is_year(*summary) else start.strftime("%Y-%m")


def _setting(summary: tuple[datetime, datetime], what: str) -> str:
    """WRAPPED_SHOWN / WRAPPED_NOTIFIED for a month, WRAPPED_YEAR_... for a year."""
    return f"WRAPPED_YEAR_{what}" if is_year(*summary) else f"WRAPPED_{what}"


def inbox() -> list[tuple[datetime, datetime]]:
    """The summaries ready, behind the bell for the rest of their day, seen or not, so one whose notification was
    missed is still there and one seen can be opened again until midnight."""
    return available()


# How many summaries whose day is over the bell lists under the day's: Premium opens them again (plan
# wrapped_again), without it they show locked
PAST = 3
# How far back past summaries are looked for, in months
PAST_MONTHS = 36


def past(count: int = PAST, now: datetime | None = None) -> list[tuple[datetime, datetime]]:
    """The last summaries with plays whose day is over, newest first, the year's before the month's of the same day
    (as available). A summary's day is the one its period ends on."""
    now = now or datetime.now()
    found: list[tuple[datetime, datetime]] = []
    for offset in range(1, PAST_MONTHS + 1):
        month = listening.period_range("month", offset, now)
        if month[1].date() >= now.date():
            continue
        candidates = [month]
        if month[1].month == 1:
            candidates.insert(0, listening.period_range("year", 1, month[1]))
        for summary in candidates:
            if listening.summary(*summary)["plays"]:
                found.append(summary)
                if len(found) == count:
                    return found
    return found


def was_seen(summary: tuple[datetime, datetime]) -> bool:
    return load_config().get(_setting(summary, "SHOWN")) == _key(summary)


def seen(summary: tuple[datetime, datetime]) -> None:
    """Opened: no longer new in the box, when it was there (another month's summary leaves it as it is)."""
    if _key(summary) in {_key(waiting) for waiting in inbox()} and not was_seen(summary):
        mark_shown(summary)


# The summary's looks, one a month in turn and the same on the phone (wrapped_screen.dart themeOf): every slide
# but the first and the last takes the month's theme's design
THEMES = ("classic", "stage", "analog", "sky")


# The sky theme's two looks, in turn each time the theme comes round (as the phone's skyLookOf): moonlit clouds that
# part on the first slide, then a sunrise over the first slide and the milky way behind the rest
SKY_LOOKS = ("moon", "dawn")

# The seasons' looks, each in place of the turn of THEMES: the year's summary on New Year's Day always has the New
# Year's, and the months whose summaries open on the first day of a season have that season's: March's on the
# first of April spring's, June's on the first of July summer's, September's on the first of October autumn's
YEAR_THEME = "newyear"
SEASON_THEMES: dict[int, str] = {3: "spring", 6: "summer", 9: "autumn"}
SEASONS = (YEAR_THEME, *SEASON_THEMES.values())

# The looks the bell's test list offers, the sky in both of its looks ("sky2" is the second) and the seasons
TEST_LOOKS = THEMES + ("sky2",) + SEASONS


def _turn(start: datetime, end: datetime) -> int:
    return start.year if is_year(start, end) else start.year * 12 + start.month - 1


def sky_look(start: datetime, end: datetime) -> str:
    """Which of the sky theme's looks a summary in it takes: the other one than the sky's summary before."""
    return SKY_LOOKS[(_turn(start, end) // len(THEMES)) % len(SKY_LOOKS)]


def theme(start: datetime, end: datetime) -> str:
    """The theme of a month's summary by its place in the calendar, or its season's, and a year's the New Year's.
    For checking the designs, PLAYLIST_TRACKER_WRAPPED_THEME names one."""
    forced = os.environ.get("PLAYLIST_TRACKER_WRAPPED_THEME")
    if forced in THEMES + SEASONS:
        return forced
    if is_year(start, end):
        return YEAR_THEME
    return SEASON_THEMES.get(start.month) or THEMES[_turn(start, end) % len(THEMES)]


def main_artist(artist: str) -> str:
    return listening.key(listening.credited(artist, set())[0])


def tracks_story(rows: list[dict]) -> dict | None:
    """What the top songs tell, the first rule that holds (as the phone's tracksStory): a tie at the top, no rival
    (the first at least half as much again as the second), first by a whisker (2 plays or fewer), or one artist
    with three of the five. rows have plays and artist, most played first."""
    if len(rows) < 2:
        return None
    first, second = rows[0]["plays"], rows[1]["plays"]
    if first == second:
        return {"kind": "tie"}
    if first * 2 >= second * 3:
        return {"kind": "unrivalled", "diff": first - second}
    if first - second <= 2:
        return {"kind": "close", "diff": first - second}
    owners: dict[str, int] = {}
    for row in rows[:5]:
        owners[main_artist(row["artist"])] = owners.get(main_artist(row["artist"]), 0) + 1
    owner = max(owners, key=lambda name: owners[name])
    if owners[owner] >= 3:
        return {"kind": "owned", "artist": next(row["artist"] for row in rows if main_artist(row["artist"]) == owner),
                "count": owners[owner]}
    return None


def artists_story(rows: list[dict]) -> dict | None:
    """What the top artists tell (as the phone's artistsStory): a photo finish (the third within a tenth of the
    first) or ahead by a mile (the first at least half as much again as the second)."""
    if len(rows) >= 3 and rows[2]["plays"] * 10 >= rows[0]["plays"] * 9:
        return {"kind": "photo", "diff": rows[0]["plays"] - rows[2]["plays"]}
    if len(rows) >= 2 and rows[0]["plays"] * 2 >= rows[1]["plays"] * 3:
        return {"kind": "clear", "diff": rows[0]["plays"] - rows[1]["plays"]}
    return None


def ties(rows: list[dict]) -> set[int]:
    """The places that share their plays with a neighbour."""
    return {i for i, row in enumerate(rows)
            if any(0 <= j < len(rows) and rows[j]["plays"] == row["plays"] for j in (i - 1, i + 1))}


def artist_note(plays: int, songs: int, best: dict | None, widest: bool) -> tuple[str, dict]:
    """The word under a top artist: one song nearly all its plays (four in five, from five plays), the most
    different songs of the five, else its song played most."""
    if best and plays >= 5 and best["plays"] * 5 >= plays * 4:
        return "one_song", {"song": best["name"], "count": best["plays"]}
    if widest:
        return "widest", {"count": songs}
    return ("best", {"song": best["name"]}) if best else ("", {})


def race(top: list[int], runner: list[int]) -> dict:
    """How the top artist's lead went, from its and the runner-up's running totals over the period's days (a year's
    months): "never" behind, "late" (the runner-up was ahead most of the time) or "lead" (it was ahead most of the
    time). passed is the day it went ahead for good, changes how often the lead changed hands, runner_days the days
    the runner-up was ahead. A tie keeps the one ahead before, as the phone's raceOf."""
    leader = None
    leaders = []
    for mine, theirs in zip(top, runner):
        if mine != theirs:
            leader = "top" if mine > theirs else "runner"
        leaders.append(leader)
    runner_days = leaders.count("runner")
    changes = sum(1 for before, after in zip(leaders, leaders[1:]) if before and after and before != after)
    passed = len(leaders) - 1
    if leaders[passed] == "top":
        while passed > 0 and leaders[passed - 1] == "top":
            passed -= 1
    kind = "never" if runner_days == 0 else "late" if runner_days * 2 > len(leaders) else "lead"
    return {"kind": kind, "passed": passed, "changes": changes, "runner_days": runner_days,
            "diff": top[-1] - runner[-1]}


def month_to_show() -> tuple[datetime, datetime]:
    """For looking at the summary on any day (the window's --summary): the previous month, or this one while the
    previous has no plays."""
    previous = listening.period_range("month", 1)
    return previous if listening.summary(*previous)["plays"] else listening.period_range("month")


def notice_due() -> tuple[datetime, datetime] | None:
    """The summary to tell about with a notification, once: it is there and was not seen yet."""
    config = load_config()
    return next((s for s in available() if _key(s) not in (config.get(_setting(s, "SHOWN")),
                                                            config.get(_setting(s, "NOTIFIED")))), None)


def _mark(summary: tuple[datetime, datetime], what: str) -> None:
    config = load_config()
    config[_setting(summary, what)] = _key(summary)
    save_config(config)


def mark_notified(summary: tuple[datetime, datetime]) -> None:
    _mark(summary, "NOTIFIED")


def mark_shown(summary: tuple[datetime, datetime]) -> None:
    _mark(summary, "SHOWN")
