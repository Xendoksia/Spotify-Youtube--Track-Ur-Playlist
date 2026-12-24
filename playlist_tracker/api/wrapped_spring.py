"""
The summary's spring theme, March's summary opening on the first of April (music/wrapped.py SEASON_THEMES): a fresh
morning after rain in blossom pink, leaf green and sunny yellow, with petals falling. A bud opens on the month's
minutes, the song of the month hatches from an egg, the artist blossoms as a cherry tree, the top songs fill a
honeycomb, the top artists fly as kites, the new artists come as butterflies, the hours fall on a sundial, the music
age is a seed packet, the genres make a bouquet and a pop-up card closes the month. Each function gives a slide's
parts in place of the classic ones (api/wrapped.py); the phone draws the same (wrapped_spring.dart).
"""

from __future__ import annotations

from playlist_tracker.api.sections import decade_name
from playlist_tracker.api.wrapped_ends import _line
from playlist_tracker.api.wrapped_scene import upper
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music.text import plays_text

# Each slide's sky and how many petals fall on it, by the slide (as the phone's springBackdrops): the blossom
# pink, the meadow green or the morning blue
BACKDROPS = {"intro": ("blossom", 22), "song": ("meadow", 10), "artist": ("blossom", 22), "tracks": ("meadow", 0),
             "artists": ("morning", 0), "discoveries": ("blossom", 0), "rhythm": ("morning", 0),
             "identity": ("meadow", 22), "genres": ("blossom", 22), "closing": ("blossom", 22),
             "months": ("meadow", 0)}
# How long the intro's other parts wait for the bud to open
BLOOM_MS = 1800
# The most blossoms on the cherry tree, butterflies named and fluttering round them, seeds in a packet's row and
# stems in the bouquet
CHERRY_BLOOMS = 120
FLIES_NAMED = 7
FLIES_SMALL = 40
SEED_ROW = 17
BOUQUET_STEMS = 24


def bloom(big: dict, parts: list[dict]) -> list[dict]:
    """The intro: the month's minutes in the heart of a bud opening, the rest after it, the line under the number
    saying the month bloomed."""
    listened = t("wrapped.intro.listened")
    rest = [{**part, "text": t("wrapped.bloom.listened")} if part.get("text") == listened else part for part in parts]
    return [{"type": "bloom", "value": big["value"], "kind": big["kind"]}] + rest


def egg(track: dict, cover: str) -> list[dict]:
    """The song of the month hatching from an egg in its nest."""
    return [{"type": "egg", "cover": cover, "name": track["name"], "artist": track["artist"],
             "line": t("wrapped.egg.line", count=number(track["plays"]))}]


def cherry(artist: dict, photo: str, note: str) -> list[dict]:
    """The artist of the month as a cherry tree in blossom, a blossom for each play, its photo in the crown."""
    return [{"type": "cherry", "photo": photo, "name": artist["name"], "blooms": min(artist["plays"], CHERRY_BLOOMS),
             "line": t("wrapped.cherry.line", count=number(artist["plays"])), "note": note}]


def honeycomb(tracks: list[dict], covers: list[str], tie: str) -> list[dict]:
    """The top songs in the cells of a honeycomb, the first in the middle, bees flying round."""
    parts = [{"type": "story", "title": t("wrapped.honey.title", name=tracks[0]["name"]), "text": ""},
             {"type": "honeycomb", "cells": [{"n": i + 1, "title": r["name"], "plays": number(r["plays"]),
                                              "cover": covers[i]} for i, r in enumerate(tracks[:5])]}]
    if tie:
        parts.append({"type": "text", "text": tie, "muted": False, "gap": True})
    return parts


def kites_fact(artists: list[dict]) -> str:
    """What the kites tell: how close the top three fly, else how far the first is above the second."""
    if len(artists) >= 3 and artists[2]["plays"] * 10 >= artists[0]["plays"] * 9:
        return t("wrapped.kites.close", plays=plays_text(artists[0]["plays"] - artists[2]["plays"]))
    gap = artists[0]["plays"] - artists[1]["plays"]
    if gap == 0:
        return t("wrapped.kites.tie", first=artists[0]["name"], second=artists[1]["name"])
    return t("wrapped.lights.gap", first=artists[0]["name"], second=artists[1]["name"], plays=plays_text(gap))


def kites(artists: list[dict], photo) -> list[dict]:
    """The top artists as kites, each as high as its plays."""
    most = artists[0]["plays"]
    return [{"type": "text", "text": t("wrapped.kites.text"), "muted": True, "gap": False},
            {"type": "kites", "kites": [{"name": a["name"], "plays": number(a["plays"]), "photo": photo(a["name"]),
                                         "height": round(a["plays"] / most, 3)} for a in artists]},
            {"type": "text", "text": kites_fact(artists), "muted": False, "gap": True}]


def butterflies(new_artists: list[dict], shown: list[dict], bright: str, best: dict | None, new_tracks: int,
                year: bool) -> list[dict]:
    """The new artists as butterflies, the ones played most named and landing in the order they were met, the one
    behind the period's find golden, and a small one fluttering for each of the others."""
    named = shown[:FLIES_NAMED]
    bright_name = next((a["name"] for a in new_artists if a["key"] == bright), "")
    foot = (t("wrapped.flies.foot.year" if year else "wrapped.flies.foot", artist=bright_name, song=best["name"],
              count=number(best["plays"])) if best and best["plays"] > 1 and bright_name else "")
    return [{"type": "story", "title": t("wrapped.flies.title", count=number(len(new_artists))), "text": ""},
            {"type": "butterflies", "small": min(len(new_artists) - len(named), FLIES_SMALL),
             "flies": [{"name": a["name"], "gold": a["key"] == bright} for a in named], "foot": foot},
            {"type": "text", "text": t("wrapped.new_tracks.and", count=number(new_tracks)), "muted": True,
             "gap": False}]


def sundial(hours: list[int], part: tuple[str, int, int]) -> list[dict]:
    """The hours on a sundial, each mark as strong as its plays, the shadow stopping at the hour played most."""
    name, first, plays = part
    total = sum(hours)
    peak = max(range(24), key=lambda h: hours[h])
    parts = [{"type": "story", "title": t(f"wrapped.eq.title.{name}"), "text": ""},
             {"type": "sundial", "hours": hours, "peak": peak},
             {"type": "text", "text": t("wrapped.sundial.text", hour=f"{peak:02d}:00"), "muted": False, "gap": True}]
    if total:
        parts.append({"type": "text", "text": t("wrapped.eq.text", value=number(round(plays * 100 / total)),
                                                start=f"{first:02d}:00", end=f"{(first + 6) % 24:02d}:00",
                                                peak=f"{peak:02d}:00"), "muted": True, "gap": False})
    return parts


def seeds(card: dict) -> list[dict]:
    """The music age as a packet of seeds of its year, a row of seeds for each decade as long as its share."""
    segments = card["segments"]
    most = max(s["value"] for s in segments)
    top = next(s for s in segments if s["top"])
    return [{"type": "story", "title": t("wrapped.seeds.title", year=card["born"]), "text": ""},
            {"type": "seeds", "brand": upper(t("wrapped.seeds.brand")), "label": t("wrapped.seeds.label"),
             "year": card["born"], "harvest": t("wrapped.seeds.harvest", age=number(card["age"])),
             "rows": [{"label": s["label"], "share": s["share"], "seeds": max(1, round(SEED_ROW * s["value"] / most)),
                       "top": s["top"]} for s in segments],
             "foot": t("wrapped.seeds.foot")},
            {"type": "text", "text": t("wrapped.seeds.text", decade=decade_name(top["decade"], of=True)),
             "muted": False, "gap": True}]


def bouquet(genres: list[tuple[str, float]], capitalized) -> list[dict]:
    """The biggest genres as a bouquet, a stem for each share of it in the genre's color."""
    shown = genres[:4]
    total = sum(value for _, value in shown)
    return [{"type": "story", "title": t("wrapped.bouquet.title", genre=capitalized(shown[0][0])), "text": ""},
            {"type": "bouquet", "genres": [{"name": capitalized(name), "share": t("stats.percent", value=round(value)),
                                            "stems": max(1, round(BOUQUET_STEMS * value / total))}
                                           for name, value in shown]}]


def popup(title: str, totals: dict, tracks: list[dict], artists: list[dict], genre: str | None, year: bool) -> dict:
    """The close: a card opening with flowers popping up from it, the month's top artists and songs, its minutes
    and its genre."""
    return {
        "type": "popup", "title": t("wrapped.popup.title"), "period": upper(t("wrapped.popup.period", period=title)),
        "artists_title": upper(t("wrapped.finale.artists")), "songs_title": upper(t("wrapped.finale.songs")),
        "artists": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in artists],
        "songs": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in tracks],
        "minutes_caption": upper(t("wrapped.poster.minutes")),
        "minutes": number(totals["minutes"]) if totals["minutes"] else plays_text(totals["plays"]),
        "genre_caption": upper(t("wrapped.genre.year" if year else "wrapped.genre")), "genre": genre or "",
        "line": _line(totals),
    }
