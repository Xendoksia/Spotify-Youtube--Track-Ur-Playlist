"""
The summary's "analog" theme (music/wrapped.py THEMES), the slides of a record shop: the song of the month on a
cassette, the artist on a magazine cover, the top songs on a jukebox, the top artists as record spines on a shelf,
the new artists as passport stamps, the hours on an equalizer, the music age on a radio dial and the genres as
record crates. Each function gives a slide's parts in place of the classic ones (api/wrapped.py); the phone draws
the same (wrapped_analog.dart).
"""

from __future__ import annotations

from datetime import datetime

from playlist_tracker.api.wrapped_scene import day_of, name_upper, upper
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening, wrapped
from playlist_tracker.music.text import duration_text, month_name, plays_text

# The parts of the day, by their first hour, for who the listener is
DAY_PARTS = (("night", 0), ("morning", 6), ("afternoon", 12), ("evening", 18))


def cassette(track: dict, period: str) -> list[dict]:
    """The song of the period on a cassette, its counter at the plays."""
    parts = [{"type": "cassette", "label": f"{track['name']}, {track['artist']}", "side": upper(t("wrapped.cassette.side")),
              "period": upper(period), "counter": track["plays"], "counter_label": upper(t("wrapped.cassette.counter"))},
             {"type": "heading", "text": track["name"]},
             {"type": "text", "text": track["artist"], "muted": True, "gap": False},
             {"type": "text", "text": t("wrapped.cassette.rewound", count=number(track["plays"])), "muted": False,
              "gap": True}]
    if track["minutes"]:
        parts.append({"type": "text", "text": t("wrapped.cassette.time", time=duration_text(track["minutes"])),
                      "muted": True, "gap": False})
    return parts


def magazine(artist: dict, photo: str, race_title: str, best: dict | None, year: bool, start: datetime) -> list[dict]:
    """The artist of the period on a magazine cover, with cover lines of its plays, its race and its songs."""
    lines = [{"big": number(artist["plays"]), "text": t("wrapped.magazine.plays.year" if year else "wrapped.magazine.plays")}]
    if race_title:
        lines.append({"big": "", "text": race_title})
    return [{"type": "magazine", "photo": photo, "masthead": "SONGLOG",
             "issue": upper(f"{start.year}" if year else f"{month_name(start.month)} {start.year}"),
             "badge": upper(t("wrapped.artist.caption.year" if year else "wrapped.artist.caption")),
             "name": name_upper(artist["name"]), "lines": lines,
             "foot": t("wrapped.magazine.songs", count=number(artist["tracks"]), song=best["name"],
                       plays=number(best["plays"])) if best else ""}]


def jukebox(tracks: list[dict], covers: list[str]) -> list[dict]:
    """The top songs as a jukebox's buttons, the first one pressed, with a word on a tie."""
    tied = sorted(wrapped.ties(tracks))
    parts = [{"type": "story", "title": t("wrapped.jukebox.title", code="A1"), "text": ""},
             {"type": "jukebox", "rows": [{"code": f"A{i + 1}", "title": name_upper(row["name"]), "artist": row["artist"],
                                           "plays": number(row["plays"]), "cover": covers[i]}
                                          for i, row in enumerate(tracks)]}]
    if len(tied) >= 2:
        parts.append({"type": "text", "text": t("wrapped.setlist.tie", first=tracks[tied[0]]["name"],
                                                second=tracks[tied[1]]["name"], count=number(tracks[tied[0]]["plays"])),
                      "muted": True, "gap": True})
    return parts


def shelf(start: datetime, end: datetime, artists: list[dict], photo: str) -> list[dict]:
    """The top artists as record spines on a shelf, as thick as their plays, the first pulled out with its photo;
    under it the one-song love among them, if there is one (music/wrapped.py artist_note)."""
    story = wrapped.artists_story(artists)
    text = t("wrapped.shelf.text")
    photo_finish = (t("wrapped.artists.photo.text", plays=plays_text(story["diff"]))
                    if story and story["kind"] == "photo" else "")
    foot = ""
    for artist in artists:
        best = listening.top_tracks(start, end, 1, artist_key=artist["key"])
        kind, args = wrapped.artist_note(artist["plays"], artist["tracks"], best[0] if best else None, False)
        if kind == "one_song":
            foot = t("wrapped.shelf.one_song", artist=artist["name"], song=args["song"], count=number(args["count"]))
            break
    most = artists[0]["plays"] or 1
    parts = [{"type": "story", "title": t("wrapped.shelf.title", name=artists[0]["name"]), "text": text},
             {"type": "shelf", "photo": photo,
              "spines": [{"name": name_upper(a["name"]), "plays": number(a["plays"]), "width": a["plays"] / most}
                         for a in artists]}]
    if photo_finish:
        parts.append({"type": "text", "text": photo_finish, "muted": False, "gap": True})
    if foot:
        parts.append({"type": "text", "text": foot, "muted": True, "gap": not photo_finish})
    return parts


def passport(new_artists: list[dict], shown: list[dict], new_tracks: int, best: dict | None, bright: str,
             period: str, year: bool) -> list[dict]:
    """The new artists as stamps on a passport page, in the order they were met, the find of the period the big
    one."""
    stamps = []
    for i, a in enumerate(shown):
        moment = listening.from_utc(a["first_played"]).astimezone()
        stamp = {"name": name_upper(a["name"]), "date": upper(f"{moment.day:02d} {month_name(moment.month, True)} {moment.year}"),
                 "shape": "big" if a["key"] == bright else ("circle" if i % 2 == 0 else "rect")}
        if a["key"] == bright:
            stamp["label"] = upper(t("wrapped.cards.badge.year" if year else "wrapped.cards.badge"))
            if best:
                stamp["date"] += " · " + upper(t("wrapped.cards.song", song=best["name"], count=number(best["plays"])))
        else:
            stamp["label"] = upper(t("wrapped.passport.entry" if stamp["shape"] == "circle" else "wrapped.passport.new"))
        stamps.append(stamp)
    return [{"type": "story", "title": t("wrapped.passport.title", count=number(len(new_artists))), "text": ""},
            {"type": "passport", "page": upper(t("wrapped.passport.page", period=period)), "stamps": stamps},
            {"type": "text", "text": t("wrapped.new_tracks.and", count=number(new_tracks)), "muted": False, "gap": True}]


def day_part(hours: list[int]) -> tuple[str, int, int]:
    """The part of the day with the most plays: its name, first hour and plays."""
    name, first = max(DAY_PARTS, key=lambda part: sum(hours[part[1]:part[1] + 6]))
    return name, first, sum(hours[first:first + 6])


def equalizer(hours: list[int]) -> list[dict]:
    """The hours as an equalizer's bars, the busiest part of the day bright, its peak gold."""
    total = sum(hours)
    peak = max(range(24), key=lambda h: hours[h])
    name, first, plays = day_part(hours)
    parts = [{"type": "story", "title": t(f"wrapped.eq.title.{name}"), "text": ""},
             {"type": "equalizer", "hours": hours, "peak": peak, "from": first}]
    if total:
        parts.append({"type": "text", "text": t("wrapped.eq.text", value=number(round(plays * 100 / total)),
                                                start=f"{first:02d}:00", end=f"{(first + 6) % 24:02d}:00",
                                                peak=f"{peak:02d}:00"), "muted": False, "gap": True})
        if name != "night":
            parts.append({"type": "text", "text": t("wrapped.eq.night", value=number(round(sum(hours[:6]) * 100 / total))),
                          "muted": True, "gap": False})
    return parts


def radio(card: dict) -> list[dict]:
    """The music age on a radio's dial: the needle at the median year, the decades as signal bars."""
    top = max(card["segments"], key=lambda s: s["value"])
    decades = [int(s["decade"]) for s in card["segments"]]
    return [{"type": "story", "title": t("wrapped.radio.title", year=card["born"]),
             "text": t("wrapped.radio.text", decade=top["label"], value=top["share"].strip("%"))},
            {"type": "radio", "brand": "SONGLOG FM", "display": upper(t("wrapped.radio.age", age=card["age"])),
             "born": card["born"], "first": min(decades) - 5, "last": max(max(decades) + 10, card["born"] + 5),
             "segments": [{"decade": s["decade"], "value": s["value"]} for s in card["segments"]]}]


def crates(genres: list[tuple[str, float]], leaders: dict[str, list[dict]], covers, capitalized) -> list[dict]:
    """The biggest genres as record crates, a divider with the genre's share in front of its artists' records."""
    name, share = genres[0]
    first = leaders.get(name, [])
    return [{"type": "story", "title": t("wrapped.crates.title", genre=capitalized(name)),
             "text": t("wrapped.crates.text", value=number(round(share)), artist=first[0]["name"]) if first else ""},
            {"type": "crates", "crates": [{"name": name_upper(capitalized(g)),
                                           "share": t("stats.percent", value=round(v)), "value": round(v),
                                           "covers": [c for c in (covers(a) for a in leaders.get(g, [])[:3]) if c]}
                                          for g, v in genres[:4]]}]
