"""
When the monthly (or yearly) summary is there and who saw it: it is there only on the first day of a month from
FROM_HOUR to midnight, for the month before, and on the first of January for the year before too. It never opens
by itself: a notification says it is ready (notice_due) and opens it, and for the rest of its day it waits behind
the bell (inbox), new until seen. The next day it is gone, to keep it special. The slides are made in
api/wrapped.py.
"""

from __future__ import annotations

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


def was_seen(summary: tuple[datetime, datetime]) -> bool:
    return load_config().get(_setting(summary, "SHOWN")) == _key(summary)


def seen(summary: tuple[datetime, datetime]) -> None:
    """Opened: no longer new in the box, when it was there (another month's summary leaves it as it is)."""
    if _key(summary) in {_key(waiting) for waiting in inbox()} and not was_seen(summary):
        mark_shown(summary)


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
