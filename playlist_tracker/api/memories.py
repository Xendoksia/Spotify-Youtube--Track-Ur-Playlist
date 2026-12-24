"""
The memory card at the top of the statistics and the day page it opens (canvas "Seçilenler", ani-tel / ani-pc /
ani-gun): on a day a month, three, six or twelve months after another one with plays, that day comes back, and on
the day as long after the first play of an artist played since, that artist does. The card stays closed until
opened, and can be hidden for the day. The phone app works out the same in lib/data/memories.dart, and
tests/memories.json holds the cases both are checked against.
"""

from __future__ import annotations

from datetime import date, datetime, timedelta
from pathlib import Path

from playlist_tracker.api.overview import artist_url, cover_url, history_floor, picture_colors
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import artwork, listening
from playlist_tracker.music.text import duration_text, hour_buckets, month_name, plays_text, summary_text

# How many months back a day or a meeting comes back, nearest first
MONTHS = (1, 3, 6, 12)
# An artist comes back only once played this often
ARTIST_PLAYS = 5
DAY_ARTISTS = 5
# The songs of a day listed before "more"
DAY_ORDER = 10


def months_back(day: date, months: int) -> date | None:
    """The same day of the month that many months earlier, None when that month has no such day (31 March)"""
    index = day.year * 12 + day.month - 1 - months
    try:
        return date(index // 12, index % 12 + 1, day.day)
    except ValueError:
        return None


def load(floor: datetime | None, db_path: Path) -> list[dict]:
    """The plays the plan reaches, oldest first, each with its local time and the artists it credits"""
    since = listening.to_utc(floor) if floor else ""
    with listening.open_db(db_path) as db:
        known = listening.known_artists(r[0] for r in db.execute("SELECT DISTINCT artist FROM counted"))
        rows = db.execute("SELECT played_at, artist, name, album, track_key, COALESCE(ms_played, 0) FROM counted "
                          "WHERE played_at >= ? ORDER BY played_at", (since,)).fetchall()
    credits: dict[str, list[tuple[str, str]]] = {}
    plays = []
    for played_at, artist, name, album, track_key, ms in rows:
        if artist not in credits:
            credits[artist] = [(listening.key(part), part) for part in listening.credited(artist, known)]
        plays.append({"at": listening.from_utc(played_at).astimezone(), "artist": artist, "name": name, "album": album,
                      "track_key": track_key, "ms": ms, "credits": credits[artist], "played_at": played_at})
    return plays


def weekday(day: date) -> str:
    return t("memory.weekdays").split(",")[day.weekday()]


def day_text(day: date, today: date) -> str:
    """"21 Kasım, Cumartesi", with the year when it is another one"""
    year = f" {day.year}" if day.year != today.year else ""
    return f"{day.day} {month_name(day.month)}{year}, {weekday(day)}"


def full_date(day: date) -> str:
    return f"{day.day} {month_name(day.month)} {day.year}"


def clock(moment: datetime) -> str:
    return f"{moment.hour:02d}:{moment.minute:02d}"


def ordered_tracks(plays: list[dict]) -> list[tuple[str, list[dict]]]:
    """The plays grouped by track, most played first, as the top lists order them"""
    groups: dict[str, list[dict]] = {}
    for play in plays:
        groups.setdefault(play["track_key"], []).append(play)
    return sorted(groups.items(), key=lambda item: (len(item[1]), sum(p["ms"] for p in item[1]),
                                                     item[1][-1]["played_at"]), reverse=True)


def ordered_artists(plays: list[dict]) -> list[tuple[str, str, list[dict]]]:
    """The plays grouped by credited artist, most played first: (key, name, plays)"""
    groups: dict[str, tuple[str, list[dict]]] = {}
    for play in plays:
        for key, name in play["credits"]:
            groups.setdefault(key, (name, []))[1].append(play)
    return [(key, name, group) for key, (name, group) in
            sorted(groups.items(), key=lambda item: (len(item[1][1]), sum(p["ms"] for p in item[1][1]),
                                                      item[1][1][-1]["played_at"]), reverse=True)]


def day_memory(day: date, months: int, plays: list[dict], first: date, today: date) -> dict:
    """A day come back: its songs and time, how it began and ended and the song played most"""
    tracks = ordered_tracks(plays)
    begin, end = plays[0], plays[-1]
    words = []
    if day == first:
        words.append(t("memory.day.first"))
    if len(plays) == 1:
        words.append(t("memory.day.one", first=begin["name"], start=clock(begin["at"])))
    else:
        words.append(t("memory.day.text", first=begin["name"], start=clock(begin["at"]), last=end["name"],
                       end=clock(end["at"])))
    top_key, top = tracks[0]
    if len(top) > 1:
        words.append(t("memory.day.top", name=top[0]["name"], count=number(len(top))))
    return {
        "kind": "day", "months": months, "label": t(f"memory.day.{months}"), "strip": t(f"memory.day.{months}"),
        "date": day_text(day, today), "day": day.isoformat(),
        "title": t("memory.day.title_one" if len(plays) == 1 else "memory.day.title", count=number(len(plays)),
                   time=duration_text(sum(p["ms"] for p in plays) // 60000)),
        "text": " ".join(words), "action": t("memory.open_day"),
        "covers": [cover_url(group[0]["artist"], group[0]["album"], group[0]["name"]) for _, group in tracks[:3]],
    }


def artist_memory(months: int, key: str, name: str, plays: list[dict]) -> dict:
    """An artist met that many months ago: the first song heard, the plays since and the song played most"""
    tracks = ordered_tracks(plays)
    return {
        "kind": "artist", "months": months, "label": t(f"memory.met.{months}"),
        "strip": t(f"memory.met.title.{months}", name=name),
        "date": full_date(plays[0]["at"].date()), "key": key,
        "title": t(f"memory.met.title.{months}", name=name),
        "text": t("memory.met.text", song=plays[0]["name"], count=number(len(plays)), top=tracks[0][1][0]["name"]),
        "action": t("memory.open_artist"), "covers": [artist_url(name)],
    }


def find(plays: list[dict], today: date) -> list[dict]:
    """Today's memories: the days come back, nearest first, then the artists met"""
    if not plays:
        return []
    first = plays[0]["at"].date()
    by_day: dict[date, list[dict]] = {}
    for play in plays:
        by_day.setdefault(play["at"].date(), []).append(play)
    found = []
    for months in MONTHS:
        day = months_back(today, months)
        if day and day in by_day:
            found.append(day_memory(day, months, by_day[day], first, today))
    artists = ordered_artists(plays)
    for months in MONTHS:
        day = months_back(today, months)
        if day is None:
            continue
        for key, name, group in artists:
            if len(group) >= ARTIST_PLAYS and group[0]["at"].date() == day:
                found.append(artist_memory(months, key, name, group))
                break
    return found


def memories(now: datetime | None = None, db_path: Path = listening.DB_PATH) -> dict:
    """The card at the top of the statistics: today's memories with its words, none when there are no memories"""
    today = (now or datetime.now()).astimezone().date()
    items = find(load(history_floor(now), db_path), today)
    return {
        "today": today.isoformat(), "items": items,
        "strip": t("memory.strip.one") if len(items) == 1 else t("memory.strip.many", count=number(len(items))),
        "look": t("memory.look"), "close": t("memory.close"), "hide": t("memory.hide"),
        "hidden": t("memory.hidden"), "undo": t("memory.undo"), "inbox": t("memory.inbox"),
        "previous": t("memory.previous"), "next": t("memory.next"),
    }


def day_page(day: str, months: int, now: datetime | None = None, db_path: Path = listening.DB_PATH) -> dict:
    """One day's page: its four numbers, its hours, its artists and its songs in the order they played"""
    when = date.fromisoformat(day)
    plays = [play for play in load(history_floor(now), db_path) if play["at"].date() == when]
    tracks = ordered_tracks(plays)
    artists = ordered_artists(plays)
    times = {key: len(group) for key, group in tracks}
    hours = [0] * 24
    for play in plays:
        hours[play["at"].hour] += 1
    peak = max(range(24), key=lambda hour: (hours[hour], -hour))
    ago = t(f"memory.ago.{months}") if months in MONTHS else ""
    page = {
        "title": full_date(when), "subtitle": f"{weekday(when)} · {ago}" if ago else weekday(when),
        "figures": [
            {"label": t("day.figure.plays"), "text": number(len(plays))},
            {"label": t("day.figure.time"), "text": duration_text(sum(p["ms"] for p in plays) // 60000)},
            {"label": t("day.figure.tracks"), "text": number(len(tracks))},
            {"label": t("day.figure.artists"), "text": number(len(artists))},
        ],
        "hours": {"title": t("day.hours"), "buckets": [
            {**bucket, "peak": t("day.hours.peak", hour=f"{hour:02d}:00", count=number(bucket["value"]))}
            for hour, bucket in enumerate(hour_buckets(hours))], "text": ""},
        "artists": {"title": t("day.artists"), "rows": []},
        "order": {"title": t("day.order"), "shown": DAY_ORDER, "rows": [],
                  "more": t("day.more", count=number(max(len(plays) - DAY_ORDER, 0)))},
        "empty": t("stats.empty"),
    }
    if not plays:
        return page
    page["hours"]["text"] = t("day.hours.text", start=clock(plays[0]["at"]), end=clock(plays[-1]["at"]),
                              hour=f"{peak:02d}:00", count=number(hours[peak]))
    page["artists"]["rows"] = [{
        "key": key, "rank": rank, "title": name, "subtitle": "", "value": len(group), "value_text": number(len(group)),
        "detail": summary_text(plays_text(len(group)), minutes=sum(p["ms"] for p in group) // 60000),
        "image": artist_url(name), "colors": picture_colors(artwork.artist_path(name)),
    } for rank, (key, name, group) in enumerate(artists[:DAY_ARTISTS], start=1)]
    seen: set[str] = set()
    for play in plays:
        count = times[play["track_key"]]
        page["order"]["rows"].append({
            "time": clock(play["at"]), "key": play["track_key"], "title": play["name"], "artist": play["artist"],
            "image": cover_url(play["artist"], play["album"], play["name"]),
            # A song played more than once that day says so at its first play
            "times": t("day.times", count=number(count)) if count > 1 and play["track_key"] not in seen else None,
        })
        seen.add(play["track_key"])
    return page
