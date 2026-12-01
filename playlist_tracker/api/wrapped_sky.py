"""
The summary's "sky" theme (music/wrapped.py THEMES), the slides of a night sky: the song of the month as the
moon's phases over its days, the artist as a flower of its songs, the top songs as cover bubbles, the top artists
in orbit round the first, the new songs as a night garden, the hours on a day and night clock, the music age as a
birthday cake and the genres as a weather report. Each function gives a slide's parts in place of the classic
ones (api/wrapped.py); the phone draws the same (wrapped_sky.dart).
"""

from __future__ import annotations

import math
import re
from datetime import datetime, timedelta

from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening
from playlist_tracker.music.text import month_name, plays_text

# The most songs a flower has petals for, the albums with a color of their own and the longest name on a petal
FLOWER_PETALS = 24
FLOWER_ALBUMS = 4
PETAL_NAME = 18
# Where the bubbles sit for two to five songs, in a box 358 wide and 390 high, and the widest one
BUBBLE_SPOTS = {
    2: [(115, 180), (255, 200)],
    3: [(120, 130), (250, 150), (180, 290)],
    4: [(115, 120), (260, 100), (110, 290), (255, 280)],
    5: [(125, 110), (285, 82), (95, 300), (205, 306), (300, 226)],
}
BUBBLE_MOST = 170
# The orbit's centre in a box 358 wide and 440 high, the turn of each artist after the first round it and the
# rings' radius: the nearer, the fewer plays behind
ORBIT_CENTER = (179, 205)
ORBIT_ANGLES = (-25, 205, -120, 80)
# The most new songs in the garden and its ground, 358 wide
GARDEN_FLOWERS = 5
# The most decades the cake has tiers for
CAKE_TIERS = 5
# The weathers of each genre family (api/wrapped.py genre_family), the first its own and the others for a second
# genre of the same family, so the report does not say the same five times
WEATHER = {"metal": ("storm", "rain", "fog", "lightning", "snow"), "rock": ("wind", "cloud", "rain", "storm"),
           "hiphop": ("rain", "fog", "cloud"), "electronic": ("clear", "lightning", "wind"),
           "pop": ("sun", "mild", "clear"), "jazz": ("drizzle", "fog", "cloud"), "calm": ("fog", "snow", "drizzle"),
           "folk": ("cloud", "mild", "drizzle"), "turkish": ("mild", "sun", "hot"), "latin": ("hot", "sun"),
           "other": ("change", "cloud")}
# What an album's name may carry after its title: "(Bonus Edition)", " - Remastered", "20th Anniversary Edition"
ALBUM_EXTRAS = (re.compile(r"\s*[(\[][^)\]]*[)\]]"), re.compile(r"\s+-\s+.*$"),
                re.compile(r"\s+(\d+(st|nd|rd|th)\s+)?(anniversary|deluxe|expanded|remastered|remaster|special|bonus)"
                           r"(\s+(edition|version))?\s*$", re.IGNORECASE))


def album_title(album: str) -> str:
    """An album's name without its edition, so the versions of one album count as one (as the phone's
    albumTitle)."""
    title = album.strip()
    for extra in ALBUM_EXTRAS:
        title = extra.sub("", title).strip()
    return title or album.strip()


def moons(start: datetime, end: datetime, track: dict, cover: str, year: bool) -> list[dict]:
    """The song of the period over its days (a year's months) as moons, as full as the plays that day, with how
    many nights it shone and its full moon."""
    if year:
        counts = listening.timeline(start, end, "month", "track_key", track["key"])
        cells = [{"label": month_name(m, True), "count": counts.get(f"{start.year}-{m:02d}", 0)} for m in range(1, 13)]
        columns, blank, headers = 6, 0, []
    else:
        counts = listening.timeline(start, end, "day", "track_key", track["key"])
        last = (end - timedelta(days=1)).day
        cells = [{"label": str(d), "count": counts.get(f"{start.year}-{start.month:02d}-{d:02d}", 0)}
                 for d in range(1, last + 1)]
        columns, blank = 7, start.weekday()
        headers = [name[:1] for name in t("stats.weekdays").split(",")]
    most = max(range(len(cells)), key=lambda i: cells[i]["count"])
    full = month_name(most + 1) if year else f"{most + 1} {month_name(start.month)}"
    lit = sum(1 for cell in cells if cell["count"])
    return [{"type": "moons", "cover": cover, "name": track["name"],
             "by": t("wrapped.moon.by", artist=track["artist"], count=number(track["plays"])),
             "title": t("wrapped.moon.title.year" if year else "wrapped.moon.title", count=number(lit)),
             "text": t("wrapped.moon.text", date=full, count=number(cells[most]["count"])),
             "columns": columns, "blank": blank, "headers": headers, "full": most,
             "cells": [{**cell, "value": cell["count"] / cells[most]["count"]} for cell in cells]}]


def petal_name(name: str) -> str:
    """A song's name short enough for its petal (as the phone's petalName)."""
    return name if len(name) <= PETAL_NAME else name[:PETAL_NAME - 1].rstrip() + "…"


def flower(start: datetime, end: datetime, artist: dict, photo: str) -> list[dict]:
    """The artist of the period as a flower, a petal for each of its songs as long as its plays, colored by its
    album, the most played album told under it."""
    songs = listening.top_tracks(start, end, FLOWER_PETALS, artist_key=artist["key"])
    albums: dict[str, int] = {}
    names: dict[str, str] = {}
    for song in songs:
        album = album_title(song["album"] or "")
        if album:
            albums[album.lower()] = albums.get(album.lower(), 0) + song["plays"]
            names.setdefault(album.lower(), album)
    colored = sorted(albums, key=lambda a: -albums[a])[:FLOWER_ALBUMS]

    def tone(song: dict) -> int:
        album = album_title(song["album"] or "").lower()
        return colored.index(album) if album in colored else -1

    most = songs[0]["plays"] if songs else 1
    labelled = {song["key"] for song in songs[:5]}
    # Petals of an album together, the albums by their plays and the songs without a color last
    ordered = sorted(songs, key=lambda s: (tone(s) if tone(s) >= 0 else FLOWER_ALBUMS, -s["plays"]))
    total = sum(song["plays"] for song in songs)
    parts = [{"type": "flower", "photo": photo, "name": artist["name"],
              "title": (t("wrapped.flower.title.one") if len(songs) == 1
                        else t("wrapped.flower.title", count=number(len(songs)))),
              "petals": [{"value": s["plays"] / most, "tone": tone(s),
                          "label": f"{petal_name(s['name'])} {number(s['plays'])}" if s["key"] in labelled else ""}
                         for s in ordered],
              "albums": [{"name": names[a], "tone": i} for i, a in enumerate(colored)]
                        + ([{"name": t("wrapped.flower.other"), "tone": -1}]
                           if colored and any(tone(s) < 0 for s in songs) else [])}]
    if colored and len(songs) > 1:
        parts.append({"type": "text", "text": t("wrapped.flower.album", album=names[colored[0]],
                                                count=number(albums[colored[0]]), total=number(total)),
                      "muted": False, "gap": True})
    return parts


def bubble_sizes(plays: list[int]) -> list[float]:
    """The bubbles' widths for two to five songs: each one's area as its plays, as wide as they can be without
    two of them covering each other much (as the phone's bubbleSizes)."""
    spots = BUBBLE_SPOTS[len(plays)]
    scales = [math.sqrt(p / plays[0]) for p in plays]
    widest = float(BUBBLE_MOST)
    for i in range(len(plays)):
        for j in range(i + 1, len(plays)):
            apart = math.dist(spots[i], spots[j])
            widest = min(widest, 2 * apart / (scales[i] + scales[j]) * 1.04)
    return [round(widest * s, 1) for s in scales]


def bubbles(tracks: list[dict], covers: list[str], story: dict) -> list[dict]:
    """The top songs as cover bubbles, each one's area its plays, an equals sign between two that tie, with what
    they tell above them (api/wrapped.py tracks_heading) and the list under them."""
    rows = tracks[:5]
    spots = BUBBLE_SPOTS[len(rows)]
    sizes = bubble_sizes([row["plays"] for row in rows])
    ties = [[round((spots[i][0] + spots[i + 1][0]) / 2), round((spots[i][1] + spots[i + 1][1]) / 2)]
            for i in range(len(rows) - 1) if rows[i]["plays"] == rows[i + 1]["plays"]]
    return [{"type": "story", "title": story["title"] or t("wrapped.bubbles.title"),
             "text": story["text"] or t("wrapped.bubbles.text")},
            {"type": "bubbles", "ties": ties,
             "bubbles": [{"n": i + 1, "title": row["name"], "artist": row["artist"], "plays": number(row["plays"]),
                          "cover": covers[i], "size": sizes[i], "x": spots[i][0], "y": spots[i][1]}
                         for i, row in enumerate(rows)]}]


def orbit_radius(behind: int) -> float:
    """How far from the first an artist circles: the fewer plays behind, the nearer."""
    return round(66 + min(math.sqrt(behind) * 18, 110), 1)


def orbit(artists: list[dict], photo) -> list[dict]:
    """The top artists in orbit round the first, each as far out as it is behind, with the nearest told of."""
    first = artists[0]
    planets = []
    for i, artist in enumerate(artists[1:5]):
        behind = first["plays"] - artist["plays"]
        radius = orbit_radius(behind)
        angle = math.radians(ORBIT_ANGLES[i])
        planets.append({"photo": photo(artist["name"]), "name": artist["name"], "radius": radius,
                        "x": round(ORBIT_CENTER[0] + math.cos(angle) * radius, 1),
                        "y": round(ORBIT_CENTER[1] + math.sin(angle) * radius, 1),
                        "gap": t("wrapped.artists.behind", count=number(behind)) if behind else t("wrapped.orbit.level")})
    near = artists[1]
    behind = first["plays"] - near["plays"]
    foot = (t("wrapped.orbit.tie", name=near["name"]) if behind == 0
            else t("wrapped.orbit.near", name=near["name"], plays=plays_text(behind)))
    return [{"type": "story", "title": t("wrapped.orbit.title", name=first["name"]), "text": t("wrapped.orbit.text")},
            {"type": "orbit", "photo": photo(first["name"]), "name": first["name"], "planets": planets},
            {"type": "text", "text": foot, "muted": False, "gap": True}]


def garden(new_tracks: list[dict], best: dict | None, covers, new_artists: int, year: bool) -> list[dict]:
    """The new songs as a night garden: the most played five, planted left to right on the day they were first
    played and as tall as their plays, the find of the period bright, with how far it grew."""
    shown = new_tracks[:GARDEN_FLOWERS]
    if best and all(row["key"] != best["key"] for row in shown):
        shown = shown[:GARDEN_FLOWERS - 1] + [best]
    shown = sorted(shown, key=lambda row: row["first_played"])
    most = max(row["plays"] for row in shown)
    bright = best["key"] if best else None

    def day(row: dict) -> str:
        moment = listening.from_utc(row["first_played"]).astimezone()
        return f"{moment.day} {month_name(moment.month, True)}"

    parts = [{"type": "story", "title": t("wrapped.garden.title", count=number(len(new_tracks))),
              "text": t("wrapped.garden.text")},
             {"type": "garden",
              "flowers": [{"cover": covers(row), "plays": number(row["plays"]), "date": day(row),
                           "height": row["plays"] / most, "bright": row["key"] == bright} for row in shown]}]
    if best and best["plays"] > 1:
        moment = listening.from_utc(best["first_played"]).astimezone()
        parts.append({"type": "text", "text": t("wrapped.garden.foot", song=best["name"],
                                                date=f"{moment.day} {month_name(moment.month)}",
                                                count=number(best["plays"])), "muted": False, "gap": True})
    if new_artists:
        parts.append({"type": "text", "text": t("wrapped.garden.artists", count=number(new_artists)),
                      "muted": True, "gap": False})
    return parts


def sky_clock(hours: list[int], part: tuple[str, int, int], calendar: dict, busiest: str) -> list[dict]:
    """The hours on a day and night clock, the sun at the hour played most, the part of the day named, and the
    days (a year's months) as dots, the busiest one ringed."""
    name, first, plays = part
    total = sum(hours)
    peak = max(range(24), key=lambda h: hours[h])
    counts = calendar["counts"]
    parts = [{"type": "story", "title": t(f"wrapped.eq.title.{name}"),
              "text": t("wrapped.eq.text", value=number(round(plays * 100 / total)), start=f"{first:02d}:00",
                        end=f"{(first + 6) % 24:02d}:00", peak=f"{peak:02d}:00") if total else ""},
             {"type": "skyclock", "hours": hours, "peak": peak, "counts": counts, "columns": calendar["columns"],
              "blank": calendar["blank"], "busiest": max(range(len(counts)), key=lambda i: counts[i])},
             {"type": "text", "text": busiest, "muted": False, "gap": True}]
    return parts


def cake(card: dict) -> list[dict]:
    """The music age as a birthday cake: a tier for each decade played most, from the oldest at the bottom, as
    thick as its share, and a candle for each digit of the age."""
    segments = sorted(card["segments"], key=lambda s: -s["value"])[:CAKE_TIERS]
    top = segments[0]
    return [{"type": "story", "title": t("wrapped.cake.title", age=number(card["age"])),
             "text": ""},
            {"type": "cake", "age": card["age"],
             "tiers": [{"label": s["label"], "share": s["share"], "value": s["value"], "top": s is top}
                       for s in sorted(segments, key=lambda s: s["decade"])]},
            {"type": "text", "text": t("wrapped.cake.text", decade=top["label"]), "muted": False, "gap": True},
            {"type": "text", "text": t("wrapped.cake.born", year=card["born"]), "muted": True, "gap": False}]


def weathers(families: list[str]) -> list[str]:
    """The weather of each genre by its family, the first of its family's not given to a genre before it (as the
    phone's weathersOf)."""
    given: list[str] = []
    for family in families:
        choices = WEATHER[family]
        given.append(next((kind for kind in choices if kind not in given), choices[0]))
    return given


def weather(genres: list[tuple[str, float]], family, capitalized, year: bool) -> list[dict]:
    """The biggest genres as a weather report, each family its weather: the first big, the next four in a row,
    and what the weather was most of the period."""
    kinds = weathers([family(name) for name, _ in genres[:5]])

    def report(i: int) -> dict:
        name, value = genres[i]
        return {"icon": kinds[i], "name": capitalized(name), "share": t("stats.percent", value=round(value)),
                "word": capitalized(t(f"wrapped.weather.{kinds[i]}"))}

    kind = kinds[0]
    return [{"type": "story", "title": t("wrapped.weather.title.year" if year else "wrapped.weather.title"), "text": ""},
            {"type": "weather", "main": {**report(0), "say": t(f"wrapped.weather.say.{kind}")},
             "others": [report(i) for i in range(1, len(kinds))]},
            {"type": "text", "text": t("wrapped.weather.total.year" if year else "wrapped.weather.total",
                                       weather=t(f"wrapped.weather.{kind}")), "muted": True, "gap": True}]
