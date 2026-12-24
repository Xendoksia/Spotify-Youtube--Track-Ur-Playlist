"""
The summary's summer theme, June's summary opening on the first of July (music/wrapped.py SEASON_THEMES): a day at
the sea in sunny yellow, coral and turquoise, glints twinkling on the water. The sun rises from the sea on the
month's minutes, the song of the month is the pearl in a shell, the artist is the lighthouse, the top songs are the
scoops of an ice cream cone, the top artists glow as fireflies, the new artists swim as a school of fish, the hours
rise and fall as a tide with the sound of the waves, the music age is a message in a bottle, the genres fill an ice
cream stand and a holiday postcard closes the month. Each function gives a slide's parts in place of the classic
ones (api/wrapped.py); the phone draws the same (wrapped_summer.dart).
"""

from __future__ import annotations

from playlist_tracker.api.wrapped_ends import _line
from playlist_tracker.api.wrapped_newyear import lights_fact
from playlist_tracker.api.wrapped_scene import upper
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music.text import month_name, plays_text

# Each slide's sky and how many glints twinkle on it, by the slide (as the phone's summerBackdrops): the sea, the
# sunset, the warm night or the deep water
BACKDROPS = {"intro": ("sunset", 0), "song": ("sea", 14), "artist": ("night", 20), "tracks": ("sunset", 14),
             "artists": ("night", 0), "discoveries": ("deep", 0), "rhythm": ("sea", 14), "identity": ("sea", 14),
             "genres": ("sunset", 14), "closing": ("sunset", 14), "months": ("sunset", 14)}
# How long the intro's other parts wait for the sun to rise
SUNRISE_MS = 2400
# The fish named and swimming round them, and the tubs in the ice cream stand
FISH_NAMED = 7
FISH_SMALL = 40
TUBS = 4


def sunrise(big: dict, parts: list[dict]) -> list[dict]:
    """The intro: the sun rising from the sea with the month's minutes on it, the rest after it."""
    listened = t("wrapped.intro.listened")
    rest = [{**part, "text": t("wrapped.sunrise.listened")} if part.get("text") == listened else part for part in parts]
    return [{"type": "sunrise", "value": big["value"], "kind": big["kind"]}] + rest


def shell(track: dict, cover: str) -> list[dict]:
    """The song of the month as the pearl in a shell that opens."""
    return [{"type": "shell", "cover": cover, "name": track["name"], "artist": track["artist"],
             "line": t("wrapped.shell.line", count=number(track["plays"]))}]


def lighthouse(artist: dict, photo: str) -> list[dict]:
    """The artist of the month as a lighthouse, its photo the lamp, the beam turning."""
    return [{"type": "lighthouse", "photo": photo, "name": artist["name"],
             "line": t("wrapped.lighthouse.line", count=number(artist["plays"]))}]


def cone(tracks: list[dict], covers: list[str]) -> list[dict]:
    """The top songs as the scoops of an ice cream cone, each as big as its plays, the first at the bottom."""
    most = tracks[0]["plays"]
    return [{"type": "text", "text": t("wrapped.cone.text"), "muted": True, "gap": False},
            {"type": "cone", "scoops": [{"n": i + 1, "title": r["name"], "plays": number(r["plays"]), "cover": covers[i],
                                         "size": round(r["plays"] / most, 3)} for i, r in enumerate(tracks[:5])]}]


def fireflies(artists: list[dict], photo) -> list[dict]:
    """The top artists as fireflies on a summer night, each glowing as much as its plays."""
    most = artists[0]["plays"]
    return [{"type": "text", "text": t("wrapped.fireflies.text"), "muted": True, "gap": False},
            {"type": "fireflies", "flies": [{"name": a["name"], "plays": number(a["plays"]), "photo": photo(a["name"]),
                                             "glow": round(a["plays"] / most, 3)} for a in artists[:5]]},
            {"type": "text", "text": lights_fact(artists), "muted": False, "gap": True}]


def fish(new_artists: list[dict], shown: list[dict], bright: str, best: dict | None, new_tracks: int,
         year: bool) -> list[dict]:
    """The new artists as a school of fish, the ones played most named and swimming in, the one behind the period's
    find golden, and small ones swimming by for the others."""
    named = shown[:FISH_NAMED]
    bright_name = next((a["name"] for a in new_artists if a["key"] == bright), "")
    foot = (t("wrapped.fish.foot.year" if year else "wrapped.fish.foot", artist=bright_name, song=best["name"],
              count=number(best["plays"])) if best and best["plays"] > 1 and bright_name else "")
    return [{"type": "story", "title": t("wrapped.fish.title", count=number(len(new_artists))), "text": ""},
            {"type": "fish", "small": min(len(new_artists) - len(named), FISH_SMALL),
             "fish": [{"name": a["name"], "gold": a["key"] == bright} for a in named], "foot": foot},
            {"type": "text", "text": t("wrapped.new_tracks.and", count=number(new_tracks)), "muted": True,
             "gap": False}]


def tide(hours: list[int]) -> list[dict]:
    """The hours as the tide, a column of water for each as high as its plays."""
    total = sum(hours)
    peak = max(range(24), key=lambda h: hours[h])
    parts = [{"type": "story", "title": t("wrapped.tide.title", hour=f"{peak:02d}:00"), "text": ""},
             {"type": "tide", "hours": hours, "peak": peak},
             {"type": "text", "text": t("wrapped.tide.text"), "muted": True, "gap": False}]
    if total:
        parts.append({"type": "text", "text": t("wrapped.eq.night", value=number(round(sum(hours[:6]) * 100 / total))),
                      "muted": False, "gap": True})
    return parts


def bottle(card: dict) -> list[dict]:
    """The music age as a letter in a bottle sent from the year the songs were born."""
    segments = card["segments"]
    most = max(s["value"] for s in segments)
    return [{"type": "story", "title": t("wrapped.bottle.title", year=card["born"]), "text": ""},
            {"type": "bottle", "dear": t("wrapped.bottle.dear"),
             "text": t("wrapped.bottle.text", year=card["born"], age=number(card["age"])), "year": card["born"],
             "bars": [{"label": s["label"], "share": s["share"], "value": round(s["value"] / most, 3), "top": s["top"]}
                      for s in segments]}]


def stand(genres: list[tuple[str, float]], capitalized, leader: str) -> list[dict]:
    """The biggest genres as the tubs of an ice cream stand, each as big as its share, the first on the board."""
    shown = genres[:TUBS]
    most = shown[0][1]
    parts = [{"type": "stand", "board": t("wrapped.stand.board"), "genre": capitalized(shown[0][0]),
              "share": t("wrapped.stand.share", value=number(round(shown[0][1]))),
              "tubs": [{"name": capitalized(name), "share": t("stats.percent", value=round(value)),
                        "size": round(value / most, 3)} for name, value in shown]}]
    if leader:
        parts.append({"type": "text", "text": t("wrapped.stand.text", artist=leader), "muted": True, "gap": True})
    return parts


def postcard(start, totals: dict, tracks: list[dict], artists: list[dict], genre: str | None, year: bool) -> dict:
    """The close: a holiday postcard from the month, its sunset on the front and the month's top artists and songs,
    minutes and genre on the back."""
    return {
        "type": "vacation", "from": t("wrapped.vacation.from", month=month_name(start.month)),
        "love": t("wrapped.vacation.love"),
        "artists_title": upper(t("wrapped.finale.artists")), "songs_title": upper(t("wrapped.finale.songs")),
        "artists": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in artists],
        "songs": [{"name": r["name"], "plays": number(r["plays"]), "key": r["key"]} for r in tracks],
        "minutes_caption": upper(t("wrapped.bloom.minutes")),
        "minutes": number(totals["minutes"]) if totals["minutes"] else plays_text(totals["plays"]),
        "genre_caption": upper(t("wrapped.genre.year" if year else "wrapped.genre")), "genre": genre or "",
        "line": _line(totals),
    }
