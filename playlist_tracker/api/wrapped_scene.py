"""
The summary's "stage" theme (music/wrapped.py THEMES), the slides of a concert: the song of the month as a
polaroid, the artist on a ticket, the top songs on a setlist, the top artists on a festival poster, the new artists
as a card collection, the hours as a pulse, the music age as a receipt and the genres on a mixer. Each function
gives a slide's parts in place of the classic ones (api/wrapped.py); the phone draws the same (wrapped_scene.dart).
"""

from __future__ import annotations

from datetime import datetime, timedelta

from playlist_tracker.core import i18n
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening
from playlist_tracker.music import wrapped
from playlist_tracker.music.text import duration_text, month_name, plays_text

# Above this many plays the setlist writes the number instead of tally marks
TALLY_MOST = 60


def upper(text: str) -> str:
    """Capitals as the language writes them: a Turkish i is İ."""
    if i18n.current() == "tr":
        text = text.replace("i", "İ").replace("ı", "I")
    return text.upper()


def name_upper(name: str) -> str:
    """A song's or an artist's name in capitals: by Turkish rules only when it has Turkish letters, so Linkin Park
    stays LINKIN PARK and Kurşuni Renkler becomes KURŞUNİ RENKLER (as the phone's nameUpper)."""
    if any(letter in "çğıöşüÇĞİÖŞÜ" for letter in name):
        name = name.replace("i", "İ").replace("ı", "I")
    return name.upper()


def moment_text(iso: str) -> str:
    """"1 November 16:19"."""
    moment = listening.from_utc(iso).astimezone()
    return f"{moment.day} {month_name(moment.month)} {moment:%H:%M}"


def song(start: datetime, end: datetime, track: dict, year: bool, cover: str) -> list[dict]:
    """The song of the period as a pinned polaroid with notes round it: on how many days, how long, and when it
    was first played (and whether that opened the period)."""
    days = len(listening.timeline(start, end, "day", "track_key", track["key"]))
    first = listening.first_in(start, end, track["key"])
    opened = first is not None and first == listening.first_in(start, end)
    notes = [t("wrapped.polaroid.days", count=number(days))]
    if track["minutes"]:
        notes.append(duration_text(track["minutes"]))
    if first:
        key = ("wrapped.polaroid.opened.year" if year else "wrapped.polaroid.opened") if opened else "wrapped.polaroid.first"
        notes.append(t(key, date=moment_text(first)))
    return [{"type": "heading", "text": track["name"]},
            {"type": "text", "text": track["artist"], "muted": True, "gap": False},
            {"type": "polaroid", "src": cover, "notes": notes,
             "caption": t("wrapped.polaroid.caption.year" if year else "wrapped.polaroid.caption",
                          count=number(track["plays"]))}]


def ticket(start: datetime, artist: dict, photo: str, race_title: str, year: bool) -> list[dict]:
    """The artist of the period on a concert ticket: its plays, songs and place, and how its race went."""
    tour = t("wrapped.ticket.tour.year" if year else "wrapped.ticket.tour",
             month=month_name(start.month), year=start.year)
    return [{"type": "ticket", "photo": photo, "badge": upper(t("wrapped.artist.caption.year" if year
                                                                 else "wrapped.artist.caption")),
             "tour": upper(tour), "name": name_upper(artist["name"]), "line": race_title,
             "fields": [{"label": upper(t("wrapped.ticket.plays")), "value": number(artist["plays"])},
                        {"label": upper(t("wrapped.ticket.songs")), "value": number(artist["tracks"])},
                        {"label": upper(t("wrapped.ticket.place")), "value": "1"}]}]


def setlist(tracks: list[dict], period: str) -> list[dict]:
    """The top songs on a taped setlist, each play a tally mark (the number past TALLY_MOST), with a handwritten
    note of a tie, else of what the top songs tell."""
    tied = sorted(wrapped.ties(tracks))
    story = wrapped.tracks_story(tracks)
    if len(tied) >= 2:
        note = t("wrapped.setlist.tie", first=tracks[tied[0]]["name"], second=tracks[tied[1]]["name"],
                 count=number(tracks[tied[0]]["plays"]))
    elif story and story["kind"] == "unrivalled":
        note = t("wrapped.top.unrivalled", name=tracks[0]["name"])
    else:
        note = ""
    return [{"type": "setlist", "title": upper(t("wrapped.setlist.title")), "period": upper(period), "note": note,
             "rows": [{"title": name_upper(row["name"]), "artist": row["artist"], "plays": row["plays"],
                       "tally": row["plays"] <= TALLY_MOST} for row in tracks]}]


def festival(start: datetime, end: datetime, artists: list[dict], others: int, year: bool) -> list[dict]:
    """The top artists on a festival poster, the first as the headliner, the rest smaller by their place."""
    days = f"{start.year}" if year else f"1 – {(end - timedelta(days=1)).day} {month_name(start.month)} {start.year}"
    story = wrapped.artists_story(artists)
    line = ""
    if story and story["kind"] == "photo":
        line = t("wrapped.artists.photo.text", plays=plays_text(story["diff"]))
    elif story:
        line = t("wrapped.artists.clear.text", plays=plays_text(story["diff"]))
    return [{"type": "festival", "dates": upper(days), "name": upper(t("wrapped.festival.name")),
             "stage": upper(t("wrapped.festival.stage", plays=plays_text(artists[0]["plays"]))),
             "artists": [name_upper(a["name"]) for a in artists],
             "more": upper(t("wrapped.festival.more", count=number(others))) if others > 0 else "",
             "line": line}]


def cards(new_artists: list[dict], new_tracks: int, best: dict | None, bright: dict | None, photo,
          cover: str | None, year: bool) -> list[dict]:
    """The new artists as a fanned collection of cards, the one behind the new song played most in front."""
    back = [a for a in new_artists if not bright or a["key"] != bright["key"]][:4]
    front = None
    if bright:
        lines = [t("wrapped.cards.met", date=day_of(bright["first_played"])), plays_text(bright["plays"])]
        if best:
            lines[-1] += ", " + t("wrapped.cards.song", song=best["name"], count=number(best["plays"]))
        front = {"name": name_upper(bright["name"]), "src": cover or photo(bright["name"]), "lines": lines,
                 "badge": upper(t("wrapped.cards.badge.year" if year else "wrapped.cards.badge"))}
    return [{"type": "story", "title": t("wrapped.cards.title", count=number(len(new_artists))),
             "text": t("wrapped.cards.text.year" if year else "wrapped.cards.text")},
            {"type": "cards", "front": front,
             "back": [{"name": name_upper(a["name"]), "src": photo(a["name"]), "line": day_of(a["first_played"]) + "  ·  "
                       + plays_text(a["plays"])} for a in back]},
            {"type": "text", "text": t("wrapped.new_tracks.and", count=number(new_tracks)), "muted": False,
             "gap": True}]


def day_of(iso: str) -> str:
    moment = listening.from_utc(iso).astimezone()
    return f"{moment.day} {month_name(moment.month)}"


def flat_run(hours: list[int]) -> tuple[int, int] | None:
    """The longest run of hours without a play, from its first hour to the hour after its last; three at least."""
    best = None
    run_start = None
    for hour in range(25):
        quiet = hour < 24 and hours[hour] == 0
        if quiet and run_start is None:
            run_start = hour
        if not quiet and run_start is not None:
            if hour - run_start >= 3 and (best is None or hour - run_start > best[1] - best[0]):
                best = (run_start, hour)
            run_start = None
    return best


def busiest_window(hours: list[int], width: int = 6) -> tuple[int, int]:
    """The run of width hours with the most plays (not round midnight), and its plays."""
    start = max(range(25 - width), key=lambda h: sum(hours[h:h + width]))
    return start, sum(hours[start:start + width])


def pulse(hours: list[int]) -> list[dict]:
    """The day's hours as a heart monitor's line: the peak hour, the longest flat line and the busiest six hours."""
    peak = max(range(24), key=lambda h: hours[h])
    total = sum(hours)
    parts = [{"type": "story", "title": t("wrapped.pulse.title", hour=f"{peak:02d}:00"), "text": ""},
             {"type": "pulse", "hours": hours, "peak": peak}]
    flat = flat_run(hours)
    if flat:
        parts.append({"type": "text", "text": t("wrapped.pulse.flat", start=f"{flat[0]:02d}:00",
                                                end=f"{flat[1] % 24:02d}:00"), "muted": False, "gap": True})
    if total:
        first, plays = busiest_window(hours)
        parts.append({"type": "text", "text": t("wrapped.pulse.window", value=number(round(plays * 100 / total)),
                                                start=f"{first:02d}:00", end=f"{(first + 6) % 24:02d}:00"),
                      "muted": True, "gap": False})
    return parts


def receipt(card: dict, oldest: dict, oldest_year: int, plays: int, period: str) -> list[dict]:
    """The music age as a till receipt: the decades line by line, the median year, the oldest and the age."""
    return [{"type": "receipt", "shop": upper(t("wrapped.receipt.shop")),
             "head": upper(t("wrapped.receipt.head", period=period, number=number(plays))),
             "lines": [{"label": upper(s["label"]), "value": s["share"]} for s in card["segments"]],
             "totals": [{"label": upper(t("wrapped.receipt.born")), "value": str(card["born"])},
                        {"label": upper(t("wrapped.receipt.oldest")), "value": str(oldest_year)}],
             "age_label": upper(t("wrapped.receipt.age")), "age": card["age"],
             "thanks": upper(t("wrapped.receipt.thanks"))},
            {"type": "text", "text": t("wrapped.receipt.oldest_song", song=oldest["name"], year=oldest_year),
             "muted": True, "gap": True}]


def mixer(genres: list[tuple[str, float]], capitalized, year: bool) -> list[dict]:
    """The biggest genres as a mixing desk's channels, each fader as high as the genre's share."""
    shares = [(capitalized(name), round(value)) for name, value in genres[:5]]
    return [{"type": "story", "title": t("wrapped.mixer.title.year" if year else "wrapped.mixer.title"),
             "text": t("wrapped.mixer.text", genre=shares[0][0], value=number(shares[0][1]))},
            {"type": "mixer", "channels": [{"name": name, "value": value, "text": t("stats.percent", value=value)}
                                         for name, value in shares]},
            {"type": "text", "text": t("wrapped.mixer.total", count=number(len(shares)),
                                       value=number(sum(value for _, value in shares))), "muted": True, "gap": True}]
