"""
The statistics overview as data for the desktop window (desktop/): the same numbers and texts as the earlier
window's overview, with changes named by kind instead of color so the window picks the colors.
"""

from __future__ import annotations

from datetime import datetime, timedelta
from urllib.parse import urlencode

from playlist_tracker.core import plan
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import artwork, collage, listening
from playlist_tracker.music.text import (duration_text, hour_buckets, month_name, period_title, plays_text,
                                            summary_text, tracks_text)

TOP_COUNT = 10
# The longest stretch drawn day by day
DAILY_DAYS = 62
# The whole list a top list card opens, of these kinds
LIST_COUNT = 100
LIST_KINDS = ("tracks", "artists", "albums")
TILES = (("plays", "plays", number), ("time", "minutes", duration_text),
         ("tracks", "tracks", number), ("artists", "artists", number))


def cover_url(artist: str, album: str | None, name: str) -> str:
    return "/api/cover?" + urlencode({"artist": artist or "", "album": album or "", "name": name or ""})


def artist_url(name: str) -> str:
    return "/api/artist-photo?" + urlencode({"name": name or ""})


def history_floor(now: datetime | None = None) -> datetime | None:
    """How far back the statistics reach on this plan: the start of the day history_days ago (the free plan's
    last 12 months), None when they reach all the way."""
    days = plan.limits()["history_days"]
    if days is None:
        return None
    today = (now or datetime.now()).astimezone().replace(hour=0, minute=0, second=0, microsecond=0)
    return today - timedelta(days=days)


def bounds(period: str, offset: int) -> tuple[int, datetime, datetime]:
    """The period's offset and [start, end), all time from its first play, none of it before the plan's reach: a
    period wholly before it gives way to the earliest one it reaches, and one partly before it starts there."""
    if not listening.valid_period(period):
        raise ValueError(period)
    if listening.picked_range(period) and not plan.limits()["custom_range"]:
        raise ValueError("A range of days opens with Premium")
    offset = 0 if period == "all" or listening.picked_range(period) else max(0, offset)
    floor = history_floor()
    while floor and offset > 0 and listening.period_range(period, offset)[1] <= floor:
        offset -= 1
    start, end = listening.period_range(period, offset)
    if period == "all":
        start = listening.first_play() or start
    return offset, clipped(start, floor), end


def clipped(start: datetime, floor: datetime | None = None) -> datetime:
    return max(start, floor) if floor else start


def previous_range(period: str, offset: int) -> tuple[datetime, datetime]:
    """The period before, none of it before the plan's reach (empty when it is wholly before it)."""
    start, end = listening.period_range(period, offset + 1)
    return min(clipped(start, history_floor()), end), end


def can_go_back(period: str, offset: int) -> bool:
    floor = history_floor()
    return (period in ("week", "month", "year")
            and (floor is None or listening.period_range(period, offset + 1)[1] > floor))


def shape(period: str, start: datetime, end: datetime) -> str:
    """The period its charts are drawn as: itself, or for a range of days picked by hand the one its length is
    like, a week by the days of the week, up to two months by day and longer by month"""
    if not listening.picked_range(period):
        return period
    days = (end - start).days
    return "week" if days <= 7 else "month" if days <= DAILY_DAYS else "year"


def title(period: str, start: datetime, end: datetime) -> str:
    """The period's name, the plan's last 12 months standing for all time without Premium"""
    if period == "all" and history_floor():
        return t("stats.recent")
    return period_title(period, start, end)


def overview(period: str, offset: int) -> dict:
    offset, start, end = bounds(period, offset)
    tracks = listening.top_tracks(start, end, TOP_COUNT)
    artists = listening.top_artists(start, end, TOP_COUNT)
    track_change = rank_changes(period, offset, start, "track_key")
    artist_change = rank_changes(period, offset, start, "artist_key")
    return {
        "period": period,
        "offset": offset,
        "title": title(period, start, end),
        "can_previous": can_go_back(period, offset),
        "can_next": period != "all" and offset > 0,
        "tiles": tiles(period, offset, start, end),
        "track_hero": track_hero(tracks[0], track_change, runner_up(tracks)) if tracks else None,
        "artist_hero": artist_hero(artists[0], artist_change, runner_up(artists)) if artists else None,
        "top_tracks": [{
            "key": r["key"], "rank": rank, "title": r["name"], "subtitle": r["artist"],
            "value": r["plays"], "value_text": number(r["plays"]),
            "detail": summary_text(plays_text(r["plays"]), minutes=r["minutes"]),
            "change": track_change(r["key"], rank), "image": cover_url(r["artist"], r["album"], r["name"]),
            "colors": picture_colors(artwork.cover_file(r["artist"], r["album"], r["name"])),
        } for rank, r in enumerate(tracks[1:], start=2)],
        "top_artists": [{
            "key": r["key"], "rank": rank, "title": r["name"], "subtitle": tracks_text(r["tracks"]),
            "value": r["plays"], "value_text": number(r["plays"]),
            "detail": summary_text(plays_text(r["plays"]), tracks_text(r["tracks"]), minutes=r["minutes"]),
            "change": artist_change(r["key"], rank), "image": artist_url(r["name"]),
            "colors": picture_colors(artwork.artist_path(r["name"])),
        } for rank, r in enumerate(artists[1:], start=2)],
        "timeline": timeline(period, start, end, offset),
        "hours": {"title": t("stats.hours"), "buckets": hour_buckets(listening.hours(start, end))},
        "mood": period_mood(tracks[:1], artists[:1]),
    }


def top_list(kind: str, period: str, offset: int) -> dict:
    """The whole top list of the period a top list card opens, up to LIST_COUNT rows. Without Premium the first
    few show and the rest stay blurred under a lock (open is how many show, None when all do)."""
    if kind not in LIST_KINDS:
        raise ValueError(kind)
    offset, start, end = bounds(period, offset)
    if kind == "tracks":
        rows = [{"key": r["key"], "column": "track_key", "title": r["name"], "subtitle": r["artist"],
                 "plays": r["plays"], "minutes": r["minutes"], "image": cover_url(r["artist"], r["album"], r["name"]),
                 "colors": picture_colors(artwork.cover_file(r["artist"], r["album"], r["name"]))}
                for r in listening.top_tracks(start, end, LIST_COUNT)]
    elif kind == "artists":
        rows = [{"key": r["key"], "column": "artist_key", "title": r["name"], "subtitle": tracks_text(r["tracks"]),
                 "plays": r["plays"], "minutes": r["minutes"], "image": artist_url(r["name"]),
                 "colors": picture_colors(artwork.artist_path(r["name"]))}
                for r in listening.top_artists(start, end, LIST_COUNT)]
    else:
        rows = [{"key": listening.album_key(r["artist_key"], r["album_lower"]), "column": listening.ALBUM,
                 "title": r["album"], "subtitle": r["artist"], "plays": r["plays"], "minutes": r["minutes"],
                 "image": cover_url(r["artist"], r["album"], r["name"]),
                 "colors": picture_colors(artwork.cover_file(r["artist"], r["album"], r["name"]))}
                for r in listening.top_albums(start, end, LIST_COUNT)]
    for rank, row in enumerate(rows, start=1):
        row.update(rank=rank, value_text=number(row["plays"]),
                   time_text=duration_text(row["minutes"]) if row["minutes"] else "—")
    shown = plan.limits()["top_rows"]
    locked = len(rows) - shown if shown is not None and shown < len(rows) else 0
    return {
        "kind": kind, "period": period, "offset": offset, "period_title": title(period, start, end),
        "title": t("list.title"), "head": {"title": t(f"list.head.{kind}"), "plays": t("list.head.plays"),
                                            "time": t("list.head.time")},
        "rows": rows, "open": shown if locked else None,
        "lock": {"title": t(f"list.locked.{kind}", count=number(locked)), "text": t("list.locked.text", last=len(rows)),
                 "action": t("premium.lock.more")} if locked else None,
    }


# The collages page (Premium): its layouts in the order they are offered, and the most albums one of them shows
COLLAGE_LAYOUTS = ("podium", "treemap", "shelf", "polaroid", "film", "fan", "orbit", "spotlight")
COLLAGE_COUNT = 17


def collage_page(period: str, offset: int) -> dict:
    """The period's most played albums, one per cover, for the collages page, which lays them out in the layout
    picked (desktop pages/Collages.tsx, phone screens/listening/collages_screen.dart)."""
    offset, start, end = bounds(period, offset)
    albums = listening.top_albums(start, end, COLLAGE_COUNT * 2)
    if collage.available:
        for album in albums:
            path = artwork.cover_file(album["artist"], album["album"], album["name"])
            album["cover"] = path if path and path.exists() else None
        albums = collage.distinct(albums, COLLAGE_COUNT)
    return {
        "period": period, "offset": offset, "period_title": title(period, start, end), "title": t("collage.title"),
        "empty": t("stats.empty"), "first": t("collage.first"),
        "layouts": [{"id": name, "name": t(f"collage.layout.{name}"), "summary": t(f"collage.layout.{name}.summary")}
                    for name in COLLAGE_LAYOUTS],
        "albums": [{
            "key": listening.album_key(a["artist_key"], a["album_lower"]), "title": a["album"], "artist": a["artist"],
            "plays": a["plays"], "plays_text": plays_text(a["plays"]),
            "image": cover_url(a["artist"], a["album"], a["name"]),
        } for a in albums[:COLLAGE_COUNT]],
    }


def picture_colors(path) -> dict | None:
    """A ranked row's two colors for its bar, from its cover or photo once it is downloaded (the window asks for
    the picture itself, so a row without it yet keeps the charts' green until the next refresh). A picture without
    any color gives two greys, as its bar would look odd in green among the colored ones. None (a cover that may not
    show, artwork.cover_file) keeps the green."""
    if path is None or not path.exists():
        return None
    return artwork.palette(path) or {"hue": 0, "chroma": 0, "hue2": None, "chroma2": None, "lift": 0}


def period_mood(tracks: list[dict], artists: list[dict]) -> dict | None:
    """The color of the number one track's cover (else of the number one artist's photo) for the page's accents."""
    for top in tracks:
        if found := artwork.mood(artwork.fetch_cover(top["artist"], top["album"], top["name"])):
            return found
    for top in artists:
        return artwork.mood(artwork.fetch_artist(top["name"]))
    return None


def tiles(period: str, offset: int, start: datetime, end: datetime) -> list[dict]:
    current = listening.summary(start, end)
    previous = None
    if period != "all":
        previous_start, previous_end = previous_range(period, offset)
        if offset == 0:
            # The current period is still running, so compare with the same stretch of the previous one
            previous_end = min(previous_end, previous_start + (datetime.now().astimezone() - start))
        previous = listening.summary(previous_start, previous_end)
    bucket, points = trend_points(period, start, end)
    by_bucket = listening.summary_by(start, end, bucket) if len(points) > 1 else {}
    result = []
    for name, key, text in TILES:
        label = t(f"stats.tile.{name}")
        delta = None
        if previous and previous[key]:
            change = round((current[key] - previous[key]) * 100 / previous[key])
            arrow = "▲" if change > 0 else "▼" if change < 0 else "="
            delta = {"text": f"{arrow} {t('stats.percent', value=abs(change))}  {t(f'stats.vs.{listening.period_kind(period)}')}",
                     "kind": "up" if change > 0 else "down" if change < 0 else "same"}
        result.append({"name": name, "label": label, "value": current[key],
                       "text": text(current[key]), "kind": "duration" if name == "time" else "number",
                       "delta": delta,
                       "trend": trend(by_bucket, points, key, label, text)})
    return result


def trend(by_bucket: dict[str, dict], points: list[tuple[str, str]], key: str, label: str, text) -> list[dict]:
    """A tile's value per day, month or year of the period, for its trend line."""
    result = []
    for point, when in points if by_bucket else []:
        value = by_bucket.get(point, {}).get(key, 0)
        result.append({"value": value, "tooltip": f"{when}\n{label}: {text(value)}"})
    return result


def trend_points(period: str, start: datetime, end: datetime) -> tuple[str, list[tuple[str, str]]]:
    """The tiles' trend lines: the period's days (or months, or years) up to now as (bucket, label)."""
    last = min(end, datetime.now().astimezone()) - timedelta(seconds=1)
    if shape(period, start, end) in ("week", "month") or (last - start).days < DAILY_DAYS:
        days = [start + timedelta(days=i) for i in range((last - start).days + 1)]
        return "day", [(day.strftime("%Y-%m-%d"), f"{day.day} {month_name(day.month)}") for day in days]
    months = []
    year, month = start.year, start.month
    while (year, month) <= (last.year, last.month):
        months.append((year, month))
        year, month = (year + 1, 1) if month == 12 else (year, month + 1)
    if len(months) > 36:
        return "year", [(str(year), str(year)) for year in range(start.year, last.year + 1)]
    return "month", [(f"{year}-{month:02d}", f"{month_name(month)} {year}") for year, month in months]


def runner_up(rows: list[dict]) -> int:
    """The plays of the second in a top list, 0 without one: where the Hi-Fi layout's meter turns red."""
    return rows[1]["plays"] if len(rows) > 1 else 0


def track_hero(top: dict, change, second: int = 0) -> dict:
    return {"key": top["key"], "caption": t("stats.hero.track"), "title": top["name"], "subtitle": top["artist"],
            "detail": summary_text(plays_text(top["plays"]), minutes=top["minutes"]),
            "change": change(top["key"], 1), "image": cover_url(top["artist"], top["album"], top["name"]),
            "plays": top["plays"], "second": second}


def artist_hero(top: dict, change, second: int = 0) -> dict:
    return {"key": top["key"], "caption": t("stats.hero.artist"), "title": top["name"],
            "subtitle": tracks_text(top["tracks"]),
            "detail": summary_text(plays_text(top["plays"]), minutes=top["minutes"]),
            "change": change(top["key"], 1), "image": artist_url(top["name"]),
            "plays": top["plays"], "second": second}


def rank_changes(period: str, offset: int, start: datetime, column: str):
    """change(key, rank) → {kind, short, long} compared with the whole previous period, or None."""
    if period == "all":
        return lambda key, rank: None
    previous_start, previous_end = previous_range(period, offset)
    previous = listening.ranks(previous_start, previous_end, column)
    known = listening.heard_before(start, column)
    # Songs heard before recording began look new too, so new and back are only told apart
    # once the whole previous period was recorded
    first = listening.first_play()
    recorded_before = first is not None and first <= previous_start

    def change(key, rank):
        before = previous.get(key)
        if before is None:
            if not recorded_before:
                return None
            # New means heard for the first time ever, like the discoveries; one heard before
            # but not in the previous period is back
            if key in known:
                return {"kind": "back", "short": t("stats.change.back"), "long": t("stats.change.back_long")}
            return {"kind": "new", "short": t("stats.change.new"), "long": t("stats.change.new_long")}
        if before == rank:
            return {"kind": "same", "short": "=", "long": t("stats.change.same")}
        arrow = "▲" if before > rank else "▼"
        return {"kind": "up" if before > rank else "down", "short": f"{arrow}{abs(before - rank)}",
                "long": t("stats.change.moved", arrow=arrow, count=abs(before - rank), rank=before)}
    return change


def timeline(period: str, start: datetime, end: datetime, offset: int = 0) -> dict:
    drawn = shape(period, start, end)
    if drawn in ("week", "month"):
        counts = listening.timeline(start, end, "day")
        days = [start + timedelta(days=i) for i in range((end - start).days)]
        buckets = [{
            "label": t("stats.weekdays").split(",")[day.weekday()] if drawn == "week" else str(day.day),
            "value": counts.get(day.strftime("%Y-%m-%d"), 0),
            "tooltip": f"{day.day} {month_name(day.month)}\n{plays_text(counts.get(day.strftime('%Y-%m-%d'), 0))}",
        } for day in days]
        return {"title": t("stats.per_day"), "buckets": buckets, **previous_timeline(period, offset, len(buckets))}
    counts = listening.timeline(start, end, "month")
    months = []
    year, month = start.year, start.month
    last = end - timedelta(days=1)
    while (year, month) <= (last.year, last.month):
        months.append((year, month))
        year, month = (year + 1, 1) if month == 12 else (year, month + 1)
    if len(months) > 36:
        totals: dict[int, int] = {}
        for (year, month) in months:
            totals[year] = totals.get(year, 0) + counts.get(f"{year}-{month:02d}", 0)
        return {"title": t("stats.per_year"),
                "buckets": [{"label": str(year), "value": value, "tooltip": f"{year}\n{plays_text(value)}"}
                            for year, value in totals.items()]}
    buckets = []
    for year, month in months:
        value = counts.get(f"{year}-{month:02d}", 0)
        label = month_name(month, True)
        if period == "all" or (drawn != period and start.year != last.year):
            label += f" {year % 100:02d}"
        buckets.append({"label": label, "value": value, "tooltip": f"{month_name(month)} {year}\n{plays_text(value)}"})
    result = {"title": t("stats.per_month"), "buckets": buckets}
    if period == "year":
        result.update(previous_timeline(period, offset, len(buckets)))
    return result


def previous_timeline(period: str, offset: int, count: int) -> dict:
    """The previous week's days, month's days or year's months beside the period's own, by their place in it (the
    first day by the first day), with the legend's names; a day the previous month did not have is None. Nothing
    when the previous period has no plays."""
    start, end = previous_range(period, offset)
    if period == "year":
        counts = listening.timeline(start, end, "month")
        values = [(f"{month_name(month)} {start.year}", counts.get(f"{start.year}-{month:02d}", 0))
                  for month in range(1, 13)]
    else:
        counts = listening.timeline(start, end, "day")
        days = [start + timedelta(days=i) for i in range((end - start).days)]
        values = [(f"{day.day} {month_name(day.month)}", counts.get(day.strftime("%Y-%m-%d"), 0)) for day in days]
    if not any(value for _, value in values):
        # Nothing to set beside the period, as before the first plays were recorded
        return {}
    previous = [{"value": value, "tooltip": f"{when}\n{plays_text(value)}"} for when, value in values[:count]]
    return {"previous": previous + [None] * (count - len(previous)),
            "legend": {"current": t(f"stats.this.{listening.period_kind(period)}"),
                       "previous": t(f"stats.previous.{listening.period_kind(period)}")}}
