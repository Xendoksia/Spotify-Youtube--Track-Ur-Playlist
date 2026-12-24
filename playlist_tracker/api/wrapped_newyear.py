"""
The summary's New Year theme, the year's summary on New Year's Day (music/wrapped.py YEAR_THEME): a winter
midnight in gold, berry red and pine with snow falling. A countdown opens it and fireworks go up as it ends, the
song of the year plays in a music box, the artist gets a greeting card, the top songs wait behind an advent
calendar's doors, the top artists light up on a string of lights, the new artists fall as snowflakes, the hours
burn in a fireplace, the music age comes as a postcard from its year, the genres fill a cookie jar and fireworks
close the year. Each function gives a slide's parts in place of the classic ones (api/wrapped.py); the phone draws
the same (wrapped_newyear.dart).
"""

from __future__ import annotations

from datetime import datetime

from playlist_tracker.api.sections import decade_name
from playlist_tracker.api.wrapped_ends import _line
from playlist_tracker.api.wrapped_scene import upper
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music.text import plays_text

# Each slide's sky and how many flakes fall on it, by the slide (as the phone's newYearBackdrops): the night, the
# pine forest or the berry red, the slides with snow of their own or a fire without it
BACKDROPS = {"intro": ("night", 40), "song": ("pine", 40), "artist": ("berry", 40), "tracks": ("night", 40),
             "artists": ("night", 40), "discoveries": ("night", 0), "rhythm": ("berry", 0),
             "identity": ("pine", 40), "genres": ("berry", 15), "closing": ("night", 0),
             "months": ("pine", 20)}
# How long the intro's other parts wait for its countdown, which runs down in three seconds (as the apps')
COUNTDOWN_MS = 3400
# The most pins on the music box's cylinder, the snowflakes named and the small ones falling round them, and the
# genres in the cookie jar
MUSICBOX_PINS = 60
SNOW_NAMED = 7
SNOW_SMALL = 100
COOKIE_LAYERS = 4


def countdown(big: dict) -> dict:
    """The intro's big number, after a countdown from ten (the fireworks go up when it ends)."""
    return {"type": "countdown", "value": big["value"], "kind": big["kind"]}


def musicbox(track: dict, cover: str) -> list[dict]:
    """The song of the year in a music box whose lid opens on its cover, a pin on the cylinder for each play."""
    return [{"type": "musicbox", "cover": cover, "pins": min(track["plays"], MUSICBOX_PINS),
             "label": upper(plays_text(track["plays"]))},
            {"type": "heading", "text": track["name"]},
            {"type": "text", "text": t("wrapped.musicbox.text", artist=track["artist"], count=number(track["plays"])),
             "muted": True, "gap": False}]


def greeting_kind(story: dict | None, last: bool) -> str:
    """What the greeting card tells of the top artist's race with the runner-up (music/wrapped.py race)."""
    if story is None:
        return "plain"
    if story["kind"] == "never":
        return "never"
    if story["kind"] == "late":
        return "last" if last else "late"
    return "swaps" if story["changes"] >= 2 else "lead"


def greeting(artist: dict, photo: str, story: dict | None, last: bool, foot: str) -> list[dict]:
    """The artist of the year on a greeting card that opens, a few handwritten lines to it inside."""
    return [{"type": "greeting", "photo": photo, "dear": t("wrapped.greeting.dear", name=artist["name"]),
             "body": t(f"wrapped.greeting.{greeting_kind(story, last)}", count=number(artist["plays"]),
                       changes=number(story["changes"]) if story else ""),
             "foot": upper(foot)}]


def advent(tracks: list[dict], covers: list[str]) -> list[dict]:
    """The top songs behind an advent calendar's doors, the first one the big door, opening from the last to the
    first."""
    return [{"type": "advent", "rows": [{"n": i + 1, "title": row["name"], "plays": number(row["plays"]),
                                         "cover": covers[i]} for i, row in enumerate(tracks)]},
            {"type": "text", "text": t("wrapped.advent.text", name=tracks[0]["name"]), "muted": True, "gap": True}]


def lights_fact(artists: list[dict]) -> str:
    """What the string of lights tells: how close the top three are, else how far the first is from the second."""
    if len(artists) >= 3 and artists[2]["plays"] * 10 >= artists[0]["plays"] * 9:
        return t("wrapped.lights.close", plays=plays_text(artists[0]["plays"] - artists[2]["plays"]))
    gap = artists[0]["plays"] - artists[1]["plays"]
    if gap == 0:
        return t("wrapped.lights.tie", first=artists[0]["name"], second=artists[1]["name"])
    return t("wrapped.lights.gap", first=artists[0]["name"], second=artists[1]["name"], plays=plays_text(gap))


def lights(artists: list[dict], photo) -> list[dict]:
    """The top artists as bulbs on a string of lights, lighting up one after another, each as bright as its
    plays."""
    most = artists[0]["plays"]
    return [{"type": "lights", "bulbs": [{"name": a["name"], "plays": number(a["plays"]), "photo": photo(a["name"]),
                                          "glow": round(a["plays"] / most, 3)} for a in artists]},
            {"type": "text", "text": t("wrapped.lights.text"), "muted": True, "gap": False},
            {"type": "text", "text": lights_fact(artists), "muted": False, "gap": True}]


def snowflakes(new_artists: list[dict], shown: list[dict], bright: str, best: dict | None, new_tracks: int,
               year: bool) -> list[dict]:
    """The new artists as snowflakes, the seven played most named and settling in the order they were met, the one
    behind the period's find golden, and one small flake falling for each of the others."""
    named = shown[:SNOW_NAMED]
    bright_name = next((a["name"] for a in new_artists if a["key"] == bright), "")
    foot = (t("wrapped.snow.foot.year" if year else "wrapped.snow.foot", artist=bright_name, song=best["name"],
              count=number(best["plays"])) if best and best["plays"] > 1 and bright_name else "")
    return [{"type": "story", "title": t("wrapped.snow.title", count=number(len(new_artists))), "text": ""},
            {"type": "snowflakes", "small": min(len(new_artists) - len(named), SNOW_SMALL),
             "flakes": [{"name": a["name"], "gold": a["key"] == bright} for a in named], "foot": foot},
            {"type": "text", "text": t("wrapped.new_tracks.and", count=number(new_tracks)), "muted": True,
             "gap": False}]


def fireplace(hours: list[int]) -> list[dict]:
    """The hours as the flames of a fire, each as tall as its plays."""
    peak = max(range(24), key=lambda h: hours[h])
    return [{"type": "story", "title": t("wrapped.fire.title", hour=f"{peak:02d}:00"), "text": ""},
            {"type": "fireplace", "hours": hours, "peak": peak},
            {"type": "text", "text": t("wrapped.fire.text"), "muted": True, "gap": False}]


def postcard(card: dict) -> list[dict]:
    """The music age as a postcard from the year the songs were born, the decades' shares written on it and the
    age in its postmark."""
    segments = card["segments"]
    most = max(s["value"] for s in segments)
    top = next(s for s in segments if s["top"])
    return [{"type": "story", "title": t("wrapped.postcard.title"), "text": ""},
            {"type": "postcard", "hello": t("wrapped.postcard.hello", year=card["born"]),
             "bars": [{"label": s["label"], "share": s["share"], "value": round(s["value"] / most, 3), "top": s["top"]}
                      for s in segments],
             "year": card["born"], "stamp": upper(t("wrapped.postcard.stamp")),
             "age_label": upper(t("wrapped.postcard.age")), "age": card["age"]},
            {"type": "text", "text": t("wrapped.postcard.foot", decade=decade_name(top["decade"], of=True)),
             "muted": False, "gap": True}]


def cookies(genres: list[tuple[str, float]], capitalized) -> list[dict]:
    """The biggest genres as layers of cookies in a jar, each as thick as its share and in a shape of its own."""
    shown = genres[:COOKIE_LAYERS]
    total = sum(value for _, value in shown)
    return [{"type": "story", "title": t("wrapped.cookies.title", genre=capitalized(shown[0][0])), "text": ""},
            {"type": "cookies", "layers": [{"name": capitalized(name), "share": t("stats.percent", value=round(value)),
                                            "value": round(value / total, 3)} for name, value in shown]}]


def finale(start: datetime, totals: dict, tracks: list[dict], artists: list[dict], genre: str | None,
           year: bool) -> dict:
    """The close: the new year's number in fireworks, with the year's top artists and songs, its minutes and its
    genre."""
    return {
        "type": "finale", "year": str(start.year + 1), "text": t("wrapped.finale.text", year=start.year),
        "artists_title": upper(t("wrapped.finale.artists")), "songs_title": upper(t("wrapped.finale.songs")),
        "artists": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in artists],
        "songs": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in tracks],
        "minutes_caption": t("wrapped.poster.minutes"),
        "minutes": number(totals["minutes"]) if totals["minutes"] else plays_text(totals["plays"]),
        "genre_caption": t("wrapped.genre.year" if year else "wrapped.genre"), "genre": genre or "",
        "line": _line(totals),
    }
