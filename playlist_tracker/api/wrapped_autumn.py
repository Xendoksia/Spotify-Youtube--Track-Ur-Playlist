"""
The summary's autumn theme, September's summary opening on the first of October (music/wrapped.py SEASON_THEMES):
amber afternoons, rainy windows and forest dusk in maple red, gold and olive, leaves falling. A maple leaf drifts
down on the month's minutes, the song of the month is a drop on a leaf falling into a puddle, the artist is a maple
tree turning red, the top songs are pumpkins in a field, the top artists are books on a library shelf, the new
artists are acorns a squirrel gathers, the hours run down a rainy window with the sound of the rain, the music age is
a library card, the genres are the stripes of a knitted scarf and a sealed letter closes the month. Each function
gives a slide's parts in place of the classic ones (api/wrapped.py); the phone draws the same (wrapped_autumn.dart).
"""

from __future__ import annotations

from playlist_tracker.api.wrapped_ends import _line
from playlist_tracker.api.wrapped_scene import upper
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music.text import month_name, plays_text

# Each slide's sky and how many leaves fall on it, by the slide (as the phone's autumnBackdrops): the amber
# afternoon, the rain, the forest or the dusk
BACKDROPS = {"intro": ("amber", 14), "song": ("rain", 0), "artist": ("amber", 10), "tracks": ("dusk", 12),
             "artists": ("forest", 4), "discoveries": ("forest", 6), "rhythm": ("rain", 0), "identity": ("forest", 8),
             "genres": ("rain", 4), "closing": ("rain", 6), "months": ("dusk", 12)}
# How long the intro's other parts wait for the leaf to land
LEAF_MS = 3000
# The most leaves on the maple, the acorns named and lying round them, and the scarf's stripes
MAPLE_LEAVES = 120
ACORNS_NAMED = 7
ACORNS_SMALL = 40
STRIPES = 4


def leaf(big: dict, parts: list[dict]) -> list[dict]:
    """The intro: a maple leaf drifting down with the month's minutes on it, the rest after it."""
    listened = t("wrapped.intro.listened")
    rest = [{**part, "text": t("wrapped.leaf.listened")} if part.get("text") == listened else part for part in parts]
    return [{"type": "leaf", "value": big["value"], "kind": big["kind"]}] + rest


def drop(track: dict, cover: str) -> list[dict]:
    """The song of the month as a drop on a leaf, falling into the puddle below."""
    return [{"type": "drop", "cover": cover, "name": track["name"], "artist": track["artist"],
             "plays": number(track["plays"]), "line": t("wrapped.drop.line", count=number(track["plays"]))}]


def maple(artist: dict, photo: str, note: str) -> list[dict]:
    """The artist of the month as a maple tree, a leaf turning red for each play, its photo in the crown."""
    return [{"type": "maple", "photo": photo, "name": artist["name"], "leaves": min(artist["plays"], MAPLE_LEAVES),
             "line": t("wrapped.maple.line", count=number(artist["plays"])), "note": note}]


def pumpkins(tracks: list[dict], covers: list[str]) -> list[dict]:
    """The top songs as pumpkins rolling into a field, each as big as its plays."""
    most = tracks[0]["plays"]
    return [{"type": "text", "text": t("wrapped.pumpkins.text"), "muted": True, "gap": False},
            {"type": "pumpkins", "pumpkins": [{"n": i + 1, "title": r["name"], "plays": number(r["plays"]),
                                               "cover": covers[i], "size": round(r["plays"] / most, 3)}
                                              for i, r in enumerate(tracks[:5])]},
            {"type": "text", "text": t("wrapped.pumpkins.foot", name=tracks[0]["name"], count=number(tracks[0]["plays"])),
             "muted": False, "gap": True}]


def shelf_fact(artists: list[dict]) -> str:
    """What the shelf tells: how close the top three are, else how far the first is from the second."""
    if len(artists) >= 3 and artists[2]["plays"] * 10 >= artists[0]["plays"] * 9:
        return t("wrapped.shelf.close", plays=plays_text(artists[0]["plays"] - artists[2]["plays"]))
    gap = artists[0]["plays"] - artists[1]["plays"]
    if gap == 0:
        return t("wrapped.shelf.tie", first=artists[0]["name"], second=artists[1]["name"])
    return t("wrapped.lights.gap", first=artists[0]["name"], second=artists[1]["name"], plays=plays_text(gap))


def books(artists: list[dict], photo) -> list[dict]:
    """The top artists as books put on a library shelf, each as tall as its plays."""
    most = artists[0]["plays"]
    return [{"type": "text", "text": t("wrapped.books.text"), "muted": True, "gap": False},
            {"type": "books", "books": [{"name": a["name"], "plays": number(a["plays"]), "photo": photo(a["name"]),
                                         "height": round(a["plays"] / most, 3)} for a in artists[:5]]},
            {"type": "text", "text": shelf_fact(artists), "muted": False, "gap": True}]


def acorns(new_artists: list[dict], shown: list[dict], bright: str, best: dict | None, new_tracks: int,
           year: bool) -> list[dict]:
    """The new artists as acorns a squirrel gathers, the ones played most named and falling in, the one behind the
    period's find golden, and small ones in the pile for the others."""
    named = shown[:ACORNS_NAMED]
    bright_name = next((a["name"] for a in new_artists if a["key"] == bright), "")
    foot = (t("wrapped.acorns.foot.year" if year else "wrapped.acorns.foot", artist=bright_name, song=best["name"],
              count=number(best["plays"])) if best and best["plays"] > 1 and bright_name else "")
    return [{"type": "story", "title": t("wrapped.acorns.title", count=number(len(new_artists))), "text": ""},
            {"type": "acorns", "small": min(len(new_artists) - len(named), ACORNS_SMALL),
             "acorns": [{"name": a["name"], "gold": a["key"] == bright} for a in named], "foot": foot},
            {"type": "text", "text": t("wrapped.new_tracks.and", count=number(new_tracks)), "muted": True,
             "gap": False}]


def window(hours: list[int]) -> list[dict]:
    """The hours as rain running down a window, a trail for each as long as its plays."""
    total = sum(hours)
    peak = max(range(24), key=lambda h: hours[h])
    parts = [{"type": "story", "title": t("wrapped.window.title", hour=f"{peak:02d}:00"), "text": ""},
             {"type": "window", "hours": hours, "peak": peak},
             {"type": "text", "text": t("wrapped.window.text"), "muted": True, "gap": False}]
    if total:
        parts.append({"type": "text", "text": t("wrapped.eq.night", value=number(round(sum(hours[:6]) * 100 / total))),
                      "muted": False, "gap": True})
    return parts


def library(card: dict) -> list[dict]:
    """The music age as a library card, the year borrowed most on it and a stamp for each decade's share."""
    segments = card["segments"]
    most = max(s["value"] for s in segments)
    return [{"type": "story", "title": t("wrapped.library.title", year=card["born"]), "text": ""},
            {"type": "library", "heading": upper(t("wrapped.library.heading")), "year": card["born"],
             "text": t("wrapped.library.text", age=number(card["age"])),
             "columns": [upper(t("wrapped.library.decade")), upper(t("wrapped.library.borrowed")),
                         upper(t("wrapped.library.stamp"))],
             "rows": [{"label": s["label"], "share": s["share"], "value": round(s["value"] / most, 3), "top": s["top"]}
                      for s in segments]}]


def scarf(genres: list[tuple[str, float]], capitalized, leader: str) -> list[dict]:
    """The biggest genres as the stripes of a knitted scarf, each as thick as its share."""
    shown = genres[:STRIPES]
    total = sum(value for _, value in shown)
    parts = [{"type": "story", "title": t("wrapped.scarf.title", genre=capitalized(shown[0][0])), "text": ""},
             {"type": "scarf", "stripes": [{"name": capitalized(name), "share": t("stats.percent", value=round(value)),
                                            "size": round(value / total, 3)} for name, value in shown]}]
    if leader:
        parts.append({"type": "text", "text": t("wrapped.scarf.text", artist=leader), "muted": True, "gap": True})
    return parts


def letter(start, totals: dict, tracks: list[dict], artists: list[dict], genre: str | None, year: bool) -> dict:
    """The close: a letter sealed with wax, the seal breaking and the letter coming out with the month's top
    artists and songs, minutes and genre."""
    return {
        "type": "letter", "title": t("wrapped.letter.title", month=month_name(start.month)),
        "artists_title": upper(t("wrapped.finale.artists")), "songs_title": upper(t("wrapped.finale.songs")),
        "artists": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in artists],
        "songs": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in tracks],
        "minutes_caption": upper(t("wrapped.bloom.minutes")),
        "minutes": number(totals["minutes"]) if totals["minutes"] else plays_text(totals["plays"]),
        "genre_caption": upper(t("wrapped.genre.year" if year else "wrapped.genre")), "genre": genre or "",
        "line": _line(totals),
    }
