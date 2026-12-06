"""
Friends (supabase/migrations/20261206140000_social.sql): the user's profile there, with the username friends find
them by, the name they see and the switches of what they may see. The profile as last read is kept in config.json,
so the Friends section opens at once and offline. The phone's data/social.dart does the same.
"""

from __future__ import annotations

import re
from datetime import datetime, timedelta
from pathlib import Path

from playlist_tracker.core.account import AccountClient, AccountError
from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.music import listening

PROFILE_KEY = "SOCIAL_PROFILE"

# As the profiles table's check: lower case letters, digits, dots and underscores, 3 to 20, starting and ending with
# a letter or digit, and none of the reserved names
USERNAME = re.compile(r"[a-z0-9][a-z0-9._]{1,18}[a-z0-9]")
RESERVED = {"songlog", "admin", "support", "help", "official", "premium"}
NAME_LENGTH = 30

# What friends may see, all on for a new profile ("arkadaşlara açık", chosen 2026-12-06)
SWITCHES = ("share_now", "share_recent", "share_stats", "share_board", "discoverable")
COLUMNS = "username,display_name," + ",".join(SWITCHES)

# Turkish letters a username suggestion spells the Latin way
_LATIN = str.maketrans("çğıöşüâîû", "cgiosuaiu")


# The summaries friends read (social_snapshots): the lists' lengths, the weeks kept for the match line, and how often
# they are sent at most
TOP_ARTISTS = 50
TOP_TRACKS = 100
RECENT = 20
WEEKS = 8
PUSH_EVERY = timedelta(minutes=10)
PUSHED_KEY = "SOCIAL_PUSHED"


class UsernameTaken(AccountError):
    pass


def clean_username(text: str) -> str:
    """What was typed, as it is saved: no spaces or @ in front, lower case."""
    return (text or "").strip().lstrip("@").strip().lower()


def username_problem(name: str) -> str | None:
    """Why a cleaned username cannot be used ("short", "long", "chars", "edge", "reserved"), None when it can."""
    if len(name) < 3:
        return "short"
    if len(name) > 20:
        return "long"
    if not re.fullmatch(r"[a-z0-9._]+", name):
        return "chars"
    if not USERNAME.fullmatch(name):
        return "edge"
    if name in RESERVED:
        return "reserved"
    return None


def suggest_username(name: str) -> str:
    """A username to start from, made of the account's first name: "Deniz Kaya" gives "deniz"."""
    first = (name or "").strip().split(" ")[0].lower().replace("İ", "i").translate(_LATIN)
    found = re.sub(r"[^a-z0-9._]", "", first).strip("._")[:20]
    return found if len(found) >= 3 else ""


def cached() -> dict | None:
    """The profile as last read, None when there is none or it was never read."""
    return load_config().get(PROFILE_KEY)


def _keep(row: dict | None) -> dict | None:
    config = load_config()
    if row:
        config[PROFILE_KEY] = {key: row.get(key) for key in COLUMNS.split(",")}
    else:
        config.pop(PROFILE_KEY, None)
    save_config(config)
    return config.get(PROFILE_KEY)


def read(client: AccountClient, user_id: str) -> dict | None:
    """The user's profile from the database, kept for next time; None when they have not made one."""
    rows = client.rest("GET", f"profiles?user_id=eq.{user_id}&select={COLUMNS}") or []
    return _keep(rows[0] if rows else None)


def free(client: AccountClient, name: str) -> bool:
    """Whether nobody else has the username (public.username_free)."""
    return bool(client.rest("POST", "rpc/username_free", {"name": name}))


def save(client: AccountClient, user_id: str, profile: dict) -> dict:
    """Make or change the profile; raises UsernameTaken when another user got the name first."""
    row = {"user_id": user_id, "username": profile["username"], "display_name": profile["display_name"].strip(),
           **{key: bool(profile.get(key, True)) for key in SWITCHES}}
    try:
        saved = client.rest("POST", f"profiles?on_conflict=user_id&select={COLUMNS}", row,
                            prefer="resolution=merge-duplicates,return=representation")
    except AccountError as error:
        if error.status == 409:
            raise UsernameTaken(str(error), error.status)
        raise
    return _keep(saved[0] if saved else row)


def week_key(start: datetime) -> str:
    """The ISO week a local Monday starts, as "2026-W49"; the phone names weeks the same way."""
    year, week, _ = start.date().isocalendar()
    return f"{year}-W{week:02d}"


def summary_of(start: datetime, end: datetime, db_path: Path = listening.DB_PATH) -> dict:
    """What friends see of a period: totals, the top artists (a collaboration for the artists it credits) and songs."""
    found = listening.summary(start, end, db_path)
    return {
        "ms": found["minutes"] * 60000, "plays": found["plays"],
        "track_count": found["tracks"], "artist_count": found["artists"],
        "artists": [{"k": row["key"], "n": row["name"], "p": row["plays"], "ms": row["minutes"] * 60000}
                    for row in listening.top_artists(start, end, TOP_ARTISTS, db_path)],
        "tracks": [{"k": row["key"], "n": row["name"], "a": row["artist"], "p": row["plays"]}
                   for row in listening.top_tracks(start, end, TOP_TRACKS, db_path=db_path)],
    }


def snapshots(now: datetime | None = None, weeks: bool = True,
              db_path: Path = listening.DB_PATH) -> list[tuple[str, str, dict]]:
    """Every summary to send as (period, key, data): this week, month and year, all time, the last 90 days (the match
    score's), the last plays, and with weeks the 7 weeks before this one (the match line's)."""
    now = (now or datetime.now()).astimezone()
    found = []
    for back in range(WEEKS if weeks else 1):
        start, end = listening.period_range("week", back, now)
        found.append(("week", week_key(start), summary_of(start, end, db_path)))
    start, end = listening.period_range("month", 0, now)
    found.append(("month", f"{start:%Y-%m}", summary_of(start, end, db_path)))
    start, end = listening.period_range("year", 0, now)
    found.append(("year", f"{start:%Y}", summary_of(start, end, db_path)))
    found.append(("all", "all", summary_of(*listening.period_range("all", 0, now), db_path)))
    found.append(("quarter", "now", summary_of(now - timedelta(days=90), now + timedelta(minutes=1), db_path)))
    found.append(("recent", "now", {"plays": [
        {"n": row["name"], "a": row["artist"], "al": row.get("album") or "", "at": row["played_at"]}
        for row in listening.recent_plays(RECENT, db_path)]}))
    return found


def push(client: AccountClient, user_id: str, now: datetime | None = None) -> int:
    """Send the summaries when the user has a profile, at most every 10 minutes, the past weeks once a day; weeks
    older than the line's go. Returns how many were sent."""
    if not cached():
        return 0
    now = (now or datetime.now()).astimezone()
    config = load_config()
    pushed = config.get(PUSHED_KEY) or {}
    last = datetime.fromisoformat(pushed["at"]) if pushed.get("at") else None
    if last and now - last < PUSH_EVERY:
        return 0
    weeks = pushed.get("day") != now.date().isoformat()
    rows = [{"user_id": user_id, "period": period, "period_key": key, "data": data}
            for period, key, data in snapshots(now, weeks)]
    client.rest("POST", "social_snapshots?on_conflict=user_id,period,period_key", rows,
                "resolution=merge-duplicates,return=minimal")
    if weeks:
        oldest = week_key(listening.period_range("week", WEEKS - 1, now)[0])
        client.rest("DELETE", f"social_snapshots?period=eq.week&period_key=lt.{oldest}")
    config = load_config()
    config[PUSHED_KEY] = {"at": now.isoformat(), "day": now.date().isoformat()}
    save_config(config)
    return len(rows)


PERIODS = ("week", "month", "year", "all")


def period_key(period: str, now: datetime | None = None) -> str:
    """The key of the current week, month, year or all time, as the summaries are sent."""
    now = (now or datetime.now()).astimezone()
    start = listening.period_range(period, 0, now)[0]
    return {"week": week_key(start), "month": f"{start:%Y-%m}", "year": f"{start:%Y}"}.get(period, "all")


def last_week_key(now: datetime | None = None) -> str:
    """The key of the week before this one, for the podium while this week has hardly begun."""
    return week_key(listening.period_range("week", 1, (now or datetime.now()).astimezone())[0])


def last_weeks(now: datetime | None = None) -> list[str]:
    """The keys of the weeks on the match line, the oldest first."""
    now = (now or datetime.now()).astimezone()
    return [week_key(listening.period_range("week", back, now)[0]) for back in range(WEEKS - 1, -1, -1)]


def my_keys(db_path: Path = listening.DB_PATH) -> tuple[set[str], set[str]]:
    """The artists and songs ever played here, by key, to mark a friend's shared ones and find their new ones."""
    start, end = listening.period_range("all", 0)
    artists = {row["key"] for row in listening.top_artists(start, end, -1, db_path)}
    with listening.open_db(db_path) as db:
        tracks = {row[0] for row in db.execute("SELECT DISTINCT track_key FROM listens")}
    return artists, tracks


# A song told again as playing at most this often; a new song goes at once (the phone's data/social.dart too)
NOW_EVERY = timedelta(minutes=5)
_told: dict = {"key": None, "at": None}


def tell_playing(client: AccountClient, user_id: str, play: dict, now: datetime | None = None) -> bool:
    """Tell friends the song playing on this computer, when the profile shares it; True when it was sent."""
    profile = cached()
    if not profile or not profile.get("share_now") or not play.get("name"):
        return False
    now = (now or datetime.now()).astimezone()
    key = f"{play.get('artist')}|{play['name']}"
    if _told["key"] == key and _told["at"] and now - _told["at"] < NOW_EVERY:
        return False
    client.rest("POST", "now_playing?on_conflict=user_id",
                {"user_id": user_id, "name": play["name"], "artist": play.get("artist") or "",
                 "album": play.get("album") or "", "started_at": now.isoformat()},
                "resolution=merge-duplicates,return=minimal")
    _told.update(key=key, at=now)
    return True
