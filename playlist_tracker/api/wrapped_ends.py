"""
The first and the last slides of the summary in each theme (music/wrapped.py THEMES). The classic and the stage
theme open on a stage whose curtain draws back, the analog and the sky theme on the wall of covers. Each theme
closes on a card of its own with the period at a glance: the classic on a record's back sleeve, the stage on a
backstage pass, the analog on a newspaper's front page and the sky on a star chart. The phone draws the same
(wrapped_ends.dart).
"""

from __future__ import annotations

from datetime import datetime

from playlist_tracker.api.overview import artist_url
from playlist_tracker.api.wrapped_scene import name_upper, upper
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music.text import duration_text, month_name, plays_text

# The themes that open on the curtain
CURTAIN_THEMES = ("classic", "stage")

# The star chart: its size, the circle its dim stars fill and the most dim stars drawn (the bright ones shine
# where the apps place them, WrappedEnds.tsx and wrapped_ends.dart)
CHART = 340
CHART_REACH = 148
CHART_DIM = 140


def marquee(title: str) -> dict:
    """The lit sign over the stage with the period's name, and the line under it."""
    return {"type": "marquee", "sign": upper(title), "caption": upper(t("wrapped.curtain.caption"))}


def typewriter(title: str, parts: list[dict]) -> dict:
    """The analog intro: the classic intro's parts as lines typed on a sheet, the period's name first, the big
    number as the biggest line and a little room after it and after the line under it."""
    lines = [{"text": upper(title), "size": 22, "bold": True, "gap": True}]
    for part in parts:
        if part["type"] == "big":
            value = number(part["value"])
            lines.append({"text": t("wrapped.minutes", minutes=value) if part["kind"] == "minutes"
                          else plays_text(part["value"]), "size": 30, "bold": True, "gap": False})
        elif part["type"] == "text" and not part["muted"]:
            lines.append({"text": part["text"], "size": 20, "bold": False, "gap": True})
        else:
            lines.append({"text": part["text"], "size": 15, "bold": False, "gap": False})
    return {"type": "typewriter", "lines": lines}


def _issue_date(end: datetime) -> str:
    """The day after the period, when its summary comes out: "1 ARALIK 2026"."""
    return upper(f"{end.day} {month_name(end.month)} {end.year}")


def _line(totals: dict) -> str:
    return "  ·  ".join([plays_text(totals["plays"]), t("wrapped.poster.tracks", count=number(totals["tracks"])),
                              t("wrapped.poster.artists", count=number(totals["artists"]))])


def sleeve(title: str, start: datetime, year: bool, totals: dict, tracks: list[dict], artists: list[dict],
           genre: str | None) -> dict:
    """The classic close: the period as a record's back sleeve, the top songs on side A and the top artists on
    side B, the record sliding out above it."""
    notes = []
    if totals["minutes"]:
        notes.append({"label": t("wrapped.sleeve.time"), "value": duration_text(totals["minutes"])})
    if genre:
        notes.append({"label": t("wrapped.sleeve.genre"), "value": genre})
    return {
        "type": "sleeve", "label": upper(t("wrapped.sleeve.label")),
        "code": f"SL-{start.year}" if year else f"SL-{start.year % 100:02d}{start.month:02d}",
        "title": upper(title).split(" "), "line": _line(totals),
        "a_title": upper(t("wrapped.sleeve.a")), "b_title": upper(t("wrapped.sleeve.b")),
        "a": [{"code": f"A{i + 1}", "name": r["name"], "artist": r["artist"], "plays": number(r["plays"]),
               "key": r["key"]} for i, r in enumerate(tracks)],
        "b": [{"code": f"B{i + 1}", "name": r["name"], "plays": number(r["plays"]), "key": r["key"]}
              for i, r in enumerate(artists)],
        "notes": notes,
    }


def backstage(start: datetime, year: bool, totals: dict, tracks: list[dict], artists: list[dict],
              genre: str | None) -> dict:
    """The stage close: a backstage pass on its lanyard, the top artist as the headliner, the others in the
    lineup and the top songs as the setlist."""
    star = artists[0]
    tour = (t("wrapped.ticket.tour.year", year=start.year) if year
            else t("wrapped.ticket.tour", month=month_name(start.month), year=start.year))
    return {
        "type": "pass", "head": upper(t("wrapped.pass.head")), "tour": upper(tour),
        "badge": upper(t("wrapped.pass.badge")), "star_label": upper(t("wrapped.pass.star")),
        "star": {"name": star["name"], "key": star["key"], "image": artist_url(star["name"]),
                 "plays": plays_text(star["plays"])},
        "lineup_label": upper(t("wrapped.pass.lineup")),
        "lineup": [{"name": r["name"], "key": r["key"], "image": artist_url(r["name"]), "plays": number(r["plays"])}
                   for r in artists[1:]],
        "setlist_label": upper(t("wrapped.pass.setlist")),
        "setlist": [{"name": r["name"], "artist": r["artist"], "plays": number(r["plays"]), "key": r["key"]}
                    for r in tracks],
        "minutes_label": upper(t("wrapped.pass.minutes")),
        "minutes": t("wrapped.pass.time", minutes=number(totals["minutes"])) if totals["minutes"]
        else plays_text(totals["plays"]),
        "genre": name_upper(genre) if genre else "", "line": _line(totals),
    }


def headline(name: str, story: dict | None, last: bool, year: bool) -> str:
    """The front page's headline from the top artist's race (music/wrapped.py race)."""
    period = ".year" if year else ""
    if story is None:
        return t(f"wrapped.news.top{period}", name=name)
    if story["kind"] == "late":
        return t(f"wrapped.news.late.last{period}", name=name) if last else t("wrapped.news.late", name=name)
    if story["kind"] == "never":
        return t(f"wrapped.news.never{period}", name=name)
    return t("wrapped.news.swaps", name=name) if story["changes"] >= 2 else t("wrapped.news.early", name=name)


def newspaper(title: str, end: datetime, year: bool, totals: dict, tracks: list[dict], artists: list[dict],
              news: str, caption: str, genre: tuple[str, str] | None) -> dict:
    """The analog close: the period as a newspaper's front page, the top artist's race as the headline."""
    star = artists[0]
    minutes = totals["minutes"]
    return {
        "type": "newspaper", "name": t("wrapped.news.name"), "date": _issue_date(end),
        "issue": upper(t("wrapped.news.issue", period=title)),
        "price": upper(t("wrapped.news.price", minutes=number(minutes))) if minutes else "",
        "headline": news, "photo": artist_url(star["name"]), "key": star["key"], "caption": caption,
        "songs_title": upper(t("wrapped.news.songs")), "artists_title": upper(t("wrapped.news.artists")),
        "songs": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in tracks],
        "artists": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in artists],
        "number_title": upper(t("wrapped.news.number.year" if year else "wrapped.news.number")),
        "number": t("wrapped.pass.time", minutes=number(minutes)) if minutes else plays_text(totals["plays"]),
        "weather_title": upper(t("wrapped.news.weather")),
        "weather": genre[0] if genre else "", "weather_text": genre[1] if genre else "",
        "line": _line(totals),
    }


def dim_stars(count: int) -> list[list[float]]:
    """The dim stars of the chart, one per artist after the top five (at most CHART_DIM): spread over its circle
    the same way every time, by a generator the phone runs too (wrapped_ends.dart dimStars)."""
    state = 12345

    def draw() -> float:
        nonlocal state
        state = (state * 1103515245 + 12345) % 2147483648
        return state / 2147483648

    stars = []
    middle = CHART / 2
    while len(stars) < min(count, CHART_DIM):
        x, y = draw() * 2 - 1, draw() * 2 - 1
        size, light = draw(), draw()
        if x * x + y * y > 1:
            continue
        stars.append([round(middle + x * CHART_REACH, 1), round(middle + y * CHART_REACH, 1),
                      round(0.7 + size * 0.6, 2), round(0.3 + light * 0.45, 2)])
    return stars


def starmap(title: str, totals: dict, tracks: list[dict], artists: list[dict], genre: str | None,
            year: bool) -> dict:
    """The sky close: the top artists as the bright stars of a chart, as bright as their plays and joined into a
    constellation, the period's other artists as the dim ones, and the top songs under it."""
    most = artists[0]["plays"]
    return {
        "type": "starmap", "title": upper(t("wrapped.stars.title", period=title)),
        "text": t("wrapped.stars.text", count=number(totals["artists"])),
        "stars": [{"name": r["name"], "key": r["key"], "plays": plays_text(r["plays"]),
                   "size": round(3 + 5 * r["plays"] / most, 1)} for r in artists],
        "dim": dim_stars(totals["artists"] - len(artists)),
        "songs_title": upper(t("wrapped.stars.songs")),
        "songs": [{"name": r["name"], "artist": r["artist"], "plays": number(r["plays"]), "key": r["key"]}
                  for r in tracks],
        "minutes_caption": t("wrapped.poster.minutes"), "minutes": totals["minutes"],
        "genre_caption": t("wrapped.genre.year" if year else "wrapped.genre"), "genre": genre or "",
    }
