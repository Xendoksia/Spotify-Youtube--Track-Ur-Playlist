"""
"Your week in review is ready: 312 plays, most of all Linkin Park": on Mondays from 10:00, one notification for the
week before, as the phone's WeekNotice.kt, when that week had plays. The note it points to stands on top of Discover
(music/note.py), so a click opens Discover. Told once a week (WEEK_NOTICED holds the Monday it was told).
"""

from datetime import datetime, timedelta

from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening

FROM_HOUR = 10
NOTICED_KEY = "WEEK_NOTICED"


def due(now: datetime | None = None) -> str | None:
    """The message to tell now, or None: not Monday, too early, told already or no plays last week."""
    now = (now or datetime.now()).astimezone()
    if now.weekday() != 0 or now.hour < FROM_HOUR:
        return None
    monday = now.date().isoformat()
    if load_config().get(NOTICED_KEY) == monday:
        return None
    end = datetime(now.year, now.month, now.day).astimezone()
    start = end - timedelta(days=7)
    plays = listening.summary(start, end)["plays"]
    if not plays:
        return None
    top = listening.top_artists(start, end, 1)
    return t("week.notice", plays=number(plays), artist=top[0]["name"]) if top \
        else t("week.notice_plain", plays=number(plays))


def told(now: datetime | None = None) -> None:
    config = load_config()
    config[NOTICED_KEY] = (now or datetime.now()).astimezone().date().isoformat()
    save_config(config)
