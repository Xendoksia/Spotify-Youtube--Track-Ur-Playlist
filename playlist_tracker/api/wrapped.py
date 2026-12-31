"""
The monthly and yearly summary as data for the desktop window: its slides, the bell's box of the summaries of
the day, and when one opens by itself. When a summary is there and who saw it follow the rules of
music/wrapped.py, which the phone follows too.

A slide is a caption and parts shown one after another: big (a number counting up), heading, text, image, list,
columns, genre and tiles.
"""

from __future__ import annotations

from datetime import datetime, timedelta

from playlist_tracker.api.overview import artist_url, cover_url, period_mood
from playlist_tracker.api import credits
from playlist_tracker.api import wrapped_analog as analog_parts
from playlist_tracker.api import wrapped_autumn as autumn_parts
from playlist_tracker.api import wrapped_ends as ends
from playlist_tracker.api import wrapped_newyear as newyear_parts
from playlist_tracker.api import wrapped_spring as spring_parts
from playlist_tracker.api import wrapped_summer as summer_parts
from playlist_tracker.api import wrapped_scene as scene
from playlist_tracker.api import wrapped_sky as sky_parts
from playlist_tracker.api.sections import ALL_ROWS, decade_name, percent, share
from playlist_tracker.core import plan
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import artist_info, artwork, listening, years
from playlist_tracker.music import wrapped
from playlist_tracker.music.text import duration_text, month_name, period_title, plays_text

TOP = wrapped.TOP


def summary_id(summary: tuple[datetime, datetime]) -> str:
    """"2026" for a year, "2026-10" for a month (as the settings write them)."""
    start = summary[0]
    return str(start.year) if wrapped.is_year(*summary) else start.strftime("%Y-%m")


def from_id(value: str) -> tuple[datetime, datetime]:
    if len(value) == 4:
        start = datetime(int(value), 1, 1).astimezone()
        return start, start.replace(year=start.year + 1)
    year, month = int(value[:4]), int(value[5:7])
    start = datetime(year, month, 1).astimezone()
    return start, start.replace(year=year + month // 12, month=month % 12 + 1)


def inbox() -> dict:
    """The summaries waiting behind the bell, each new until seen, and under them the last ones whose day is over:
    as many as the plan opens again, the rest locked."""
    items = []
    for summary in wrapped.inbox():
        year = wrapped.is_year(*summary)
        items.append({"id": summary_id(summary),
                      "title": t("wrapped.inbox.item", name=period_title("year" if year else "month", *summary)),
                      "detail": t("wrapped.inbox.detail.year" if year else "wrapped.inbox.detail"),
                      "seen": wrapped.was_seen(summary)})
    again = plan.limits()["wrapped_again"]
    past = []
    for order, summary in enumerate(wrapped.past()):
        year = wrapped.is_year(*summary)
        locked = order >= again
        past.append({"id": summary_id(summary),
                     "title": t("wrapped.inbox.past_item", name=period_title("year" if year else "month", *summary)),
                     "detail": t("wrapped.inbox.locked") if locked
                     else t("wrapped.inbox.detail.year" if year else "wrapped.inbox.detail"),
                     "locked": locked})
    return {"items": items, "past": past}


def due(force: bool = False) -> dict:
    """The summary a click on the "ready" notification opens: the first one waiting (the year's in January), or
    none once its day is over; force gives the last month with plays on any day (the window's --summary)."""
    if force:
        return {"id": summary_id(wrapped.month_to_show())}
    waiting = wrapped.inbox()
    return {"id": summary_id(waiting[0]) if waiting else None}


def notices() -> list[str]:
    """The "summary ready" notifications to give now, each once."""
    messages = []
    while summary := wrapped.notice_due():
        wrapped.mark_notified(summary)
        messages.append(t("wrapped.year.notice", year=summary[0].year) if wrapped.is_year(*summary)
                        else t("wrapped.notice", month=month_name(summary[0].month)))
    return messages


def day_text(iso: str) -> str:
    """"4 November" for a play's time."""
    moment = listening.from_utc(iso).astimezone()
    return f"{moment.day} {month_name(moment.month)}"


def race_story(start: datetime, end: datetime, top: dict, runner: dict, year: bool) -> tuple[dict, bool, str] | None:
    """What the top artist's race with the runner-up tells (music/wrapped.py race), whether the lead was taken on
    the period's last day (month), and the sentence about it, for the analog theme's front page."""
    parts = race_parts(start, end, top, runner, year)
    if not parts:
        return None
    story = wrapped.race(parts[0]["top"]["values"], parts[0]["runner"]["values"])
    last = story["passed"] == len(parts[0]["top"]["values"]) - 1
    return story, last, parts[1]["text"] if len(parts) > 1 else ""


def race_parts(start: datetime, end: datetime, top: dict, runner: dict, year: bool) -> list[dict]:
    """The top artist's race with the runner-up over the period's days (a year's months), with what it tells: a
    late pass, never behind or the lead changing hands (music/wrapped.py race), and the sentence under it."""
    if year:
        buckets = [f"{start.year}-{month:02d}" for month in range(1, 13)]
        labels = [month_name(month) for month in range(1, 13)]
    else:
        first, last = start.date(), (end - timedelta(days=1)).date()
        days = [first + timedelta(days=offset) for offset in range((last - first).days + 1)]
        buckets = [day.isoformat() for day in days]
        labels = [f"{day.day} {month_name(day.month)}" for day in days]
    totals = listening.running_totals(start, end, [top["key"], runner["key"]], buckets, "month" if year else "day")
    mine, theirs = totals[top["key"]], totals[runner["key"]]
    if not mine or not mine[-1]:
        return []
    story = wrapped.race(mine, theirs)
    period = ".year" if year else ""
    names = {"top": top["name"], "runner": runner["name"]}
    if story["kind"] == "late":
        title = (t(f"wrapped.race.title.late.last{period}") if story["passed"] == len(buckets) - 1
                 else t(f"wrapped.race.title.late{period}", date=labels[story["passed"]]))
        sentence = t(f"wrapped.race.text.late{period}", **names)
    elif story["kind"] == "never":
        title = t(f"wrapped.race.title.never{period}")
        sentence = (t("wrapped.race.text.never", runner=runner["name"], plays=plays_text(story["diff"]))
                    if story["diff"] > 0 else None)
    else:
        title = (t("wrapped.race.title.swaps", count=number(story["changes"])) if story["changes"] >= 2
                 else t("wrapped.race.title.early"))
        one = ".one" if story["runner_days"] == 1 else ""
        sentence = t(f"wrapped.race.text.lead{period}{one}", count=number(story["runner_days"]), **names)
    parts = [{"type": "race", "title": title, "start": labels[0], "end": labels[-1],
              "top": {"name": top["name"], "plays": top["plays"], "values": mine},
              "runner": {"name": runner["name"], "plays": runner["plays"], "values": theirs}}]
    if sentence:
        parts.append({"type": "text", "text": sentence, "muted": True, "gap": True})
    return parts


def tracks_heading(start: datetime, end: datetime, tracks: list[dict], total: int, year: bool) -> list[dict]:
    """What the top songs tell above their podium (music/wrapped.py tracks_story) and the share of all plays the
    five make below it; the podium goes between."""
    story = wrapped.tracks_story(tracks)
    first = tracks[0]
    title = sentence = None
    if story and story["kind"] == "unrivalled":
        days = len(listening.timeline(start, end, "day", "track_key", first["key"]))
        title = t("wrapped.top.unrivalled", name=first["name"])
        sentence = t("wrapped.top.unrivalled.text" + (".year" if year else ""), plays=plays_text(story["diff"]),
                     days=number(days))
    elif story and story["kind"] == "close":
        title = t("wrapped.top.close")
        sentence = t("wrapped.top.close.text", name=first["name"], plays=plays_text(story["diff"]))
    elif story and story["kind"] == "tie":
        title = t("wrapped.top.tie")
        sentence = t("wrapped.top.tie.text", name=first["name"], other=tracks[1]["name"])
    elif story:
        title = t("wrapped.top.owned", artist=story["artist"])
        sentence = t("wrapped.top.owned.text", count=number(story["count"]))
    parts = [{"type": "story", "title": title or "", "text": sentence or ""}]
    if total:
        parts.append({"type": "text", "text": t("wrapped.top.share", value=number(round(
            sum(row["plays"] for row in tracks) * 100 / total))), "muted": True, "gap": True})
    return parts


def artists_parts(start: datetime, end: datetime, artists: list[dict]) -> list[dict]:
    """The top artists on their podium, with what they tell above it (music/wrapped.py artists_story), how far
    behind the first the second and third are, and a word under each (artist_note)."""
    story = wrapped.artists_story(artists)
    widest = max(range(len(artists)), key=lambda i: artists[i]["tracks"])
    widest = widest if sum(1 for a in artists if a["tracks"] == artists[widest]["tracks"]) == 1 else -1
    rows = []
    for i, r in enumerate(artists):
        best = listening.top_tracks(start, end, 1, artist_key=r["key"])
        kind, args = wrapped.artist_note(r["plays"], r["tracks"], best[0] if best else None, i == widest)
        note = (t(f"wrapped.artists.{kind}", **{k: number(v) if isinstance(v, int) else v for k, v in args.items()})
                if kind else "")
        gap = artists[0]["plays"] - r["plays"]
        rows.append({"key": r["key"], "column": "artist_key", "title": r["name"], "subtitle": "",
                     "value_text": plays_text(r["plays"]), "image": artist_url(r["name"]), "plays": r["plays"],
                     "badge": "", "note": note,
                     "gap": t("wrapped.artists.behind", count=number(gap)) if 0 < i < 3 and gap else ""})
    title = sentence = ""
    if story and story["kind"] == "photo":
        title, sentence = t("wrapped.artists.photo"), t("wrapped.artists.photo.text", plays=plays_text(story["diff"]))
    elif story:
        title = t("wrapped.artists.clear", name=artists[0]["name"])
        sentence = t("wrapped.artists.clear.text", plays=plays_text(story["diff"]))
    return [{"type": "story", "title": title, "text": sentence},
            {"type": "podium", "round": True, "rows": rows}]


def identity(start: datetime, end: datetime, year: bool) -> tuple[dict, dict] | None:
    """The period's music age as an ID card (the statistics' music age card, sections.music_age): the plays'
    median release year, its age, the decades' shares, with the oldest song's cover on it. Returns the card, the
    oldest song and the dated songs from the oldest up, the first of them no slide before played being the one the
    slide plays."""
    tracks = listening.top_tracks(start, end, ALL_ROWS)
    dated = [(row, found) for row in tracks if (found := years.cached(row["artist"], row["name"]))]
    total = sum(row["plays"] for row, _ in dated)
    if not total:
        return None
    by_decade: dict[int, int] = {}
    for row, found in dated:
        by_decade[found // 10 * 10] = by_decade.get(found // 10 * 10, 0) + row["plays"]
    plays_years = sorted(found for row, found in dated for _ in range(row["plays"]))
    median = plays_years[len(plays_years) // 2]
    age = max(start.year - median, 0)
    top = max(by_decade, key=lambda decade: by_decade[decade])
    by_age = sorted(dated, key=lambda item: (item[1], -item[0]["plays"]))
    oldest, oldest_year = by_age[0]
    card = {"type": "idcard", "brand": "SONGLOG", "period": period_title("year" if year else "month", start, end),
            "photo": cover_url(oldest["artist"], oldest["album"], oldest["name"]),
            "age_label": t("wrapped.identity.age"), "age": age,
            "born_label": t("wrapped.identity.born"), "born": median,
            "decade_label": t("wrapped.identity.decade"), "decade": decade_name(top),
            "segments": [{"label": decade_name(decade), "decade": decade, "share": percent(share(plays, total)),
                          "value": plays / total,
                          "top": decade == top} for decade, plays in sorted(by_decade.items())],
            "code": f"<<SONGLOG<<{start:%Y%m}<<{age}<<{median}<<<<", "oldest_year": oldest_year,
            "text": t(f"wrapped.identity.text{'.year' if year else ''}", year=median)}
    return card, oldest, [row for row, _ in by_age]


def capitalized(name: str) -> str:
    return name[:1].upper() + name[1:]


# A genre's family by words in its name, for its sigil and its word to the listener, as the phone's genreFamily
# (mobile/lib/screens/listening/wrapped_visuals.dart)
GENRE_FAMILIES = [
    (("turkish", "türk", "anatolian", "arabesk"), "turkish"),
    (("metal", "core", "djent", "grind"), "metal"),
    (("hip hop", "hip-hop", "rap", "trap", "drill"), "hiphop"),
    (("rock", "grunge", "punk", "emo", "alternative", "indie"), "rock"),
    (("electro", "house", "techno", "edm", "trance", "dubstep", "synth", "dance", "drum and bass"), "electronic"),
    (("pop",), "pop"),
    (("jazz", "blues", "soul", "funk", "r&b"), "jazz"),
    (("classical", "soundtrack", "ambient", "lo-fi", "lofi", "piano", "score"), "calm"),
    (("folk", "country", "acoustic", "singer-songwriter"), "folk"),
    (("latin", "reggaeton", "salsa", "bachata"), "latin"),
]

# Pairs of genres, and of families, with a word of their own
GENRE_PAIRS = {
    ("metalcore", "nu metal"): "metalcore_numetal",
    ("metalcore", "post-hardcore"): "metalcore_posthardcore",
    ("alternative rock", "nu metal"): "numetal_altrock",
    ("alternative rock", "post-grunge"): "altrock_postgrunge",
    ("hard rock", "heavy metal"): "hardrock_heavymetal",
    ("hip hop", "trap"): "hiphop_trap",
}
FAMILY_PAIRS = {
    ("metal", "rock"), ("electronic", "metal"), ("metal", "pop"), ("hiphop", "metal"), ("pop", "rock"),
    ("electronic", "rock"), ("hiphop", "rock"), ("folk", "rock"), ("electronic", "pop"), ("hiphop", "pop"),
    ("electronic", "hiphop"), ("hiphop", "jazz"), ("rock", "turkish"), ("pop", "turkish"), ("metal", "metal"),
    ("rock", "rock"),
}


def genre_family(genre: str) -> str:
    name = genre.lower()
    for words, family in GENRE_FAMILIES:
        if any(word in name for word in words):
            return family
    return "other"


def genre_message(first: str, second: str | None) -> str:
    """The text key of the word to the listener of the two biggest genres: one for the pair when there is, else
    for the first genre's family (as the phone's genreMessage)."""
    if second is not None:
        names = tuple(sorted((first.lower(), second.lower())))
        if names in GENRE_PAIRS:
            return f"wrapped.genre.combo.{GENRE_PAIRS[names]}"
        families = tuple(sorted((genre_family(first), genre_family(second))))
        if families in FAMILY_PAIRS:
            return f"wrapped.genre.combo.{'_'.join(families)}"
    return f"wrapped.genre.say.{genre_family(first)}"


def first_year(start: datetime, end: datetime, first: datetime | None) -> bool:
    """Whether a year's summary is of the year recording began, in its second half (FIRST_YEAR_FROM on): told as
    the year the log began, with its months side by side, rather than as a whole year."""
    return wrapped.is_year(start, end) and first is not None and start.replace(month=FIRST_YEAR_FROM) <= first < end


# The month from which a year recording began in counts as its first year (the phone's firstYearFrom)
FIRST_YEAR_FROM = 7


def months_side_by_side(start: datetime, end: datetime, first: datetime) -> list[dict]:
    """The months of the year recording began, from the first one: each with its hours and its number one song,
    the last one picked out."""
    items = []
    month = first.astimezone().replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    while month < end:
        after = month.replace(year=month.year + month.month // 12, month=month.month % 12 + 1)
        totals = listening.summary(month, after)
        if totals["plays"]:
            top = listening.top_tracks(month, after, 1)
            items.append({"name": month_name(month.month),
                          "hours": t("wrapped.first.months.hours", hours=number(totals["minutes"] // 60)),
                          "minutes": totals["minutes"], "song": top[0]["name"] if top else "",
                          "artist": top[0]["artist"] if top else "", "picked": False})
        month = after
    if items:
        items[-1]["picked"] = True
    return items


def summary(value: str) -> dict:
    """The slides of one summary; opening it marks it seen in the box."""
    start, end = from_id(value)
    wrapped.seen((start, end))
    year = wrapped.is_year(start, end)
    # The month's look: its slides between the first and the last are drawn in its theme
    look = wrapped.theme(start, end)
    # The sky's own look this time
    sky_look = wrapped.sky_look(start, end) if look == "sky" else None
    stage, analog, sky = look == "stage", look == "analog", look == "sky"
    newyear, spring, summer, autumn = look == "newyear", look == "spring", look == "summer", look == "autumn"

    first = listening.first_play()
    # The year recording began: "Song of your first year"
    began = first_year(start, end, first)

    def of_period(key: str) -> str:
        # "Song of the year" for "Song of the month"
        return f"{key}.first" if began else f"{key}.year" if year else key

    totals = listening.summary(start, end)
    artists_all = listening.top_artists(start, end, -1)
    tracks = listening.top_tracks(start, end, TOP)
    artists = artists_all[:TOP]
    new_tracks = listening.new_tracks(start, end)
    new_artists = listening.new_artists(start, end)
    # Everything counts as new in the month recording began
    first_month = first is not None and first >= start
    total = sum(a["plays"] for a in artists_all)
    genre_plays: dict[str, int] = {}
    # The most played artists of each genre, for their photos
    genre_artists: dict[str, list[dict]] = {}
    for artist in artists_all:
        facts = artist_info.cached(artist["key"])
        if facts and facts["genres"]:
            genre = facts["genres"][0]
            genre_plays[genre] = genre_plays.get(genre, 0) + artist["plays"]
            their = genre_artists.setdefault(genre, [])
            if len(their) < 4:
                their.append(artist)
    genres = sorted(((name, plays * 100 / total) for name, plays in genre_plays.items()),
                    key=lambda item: -item[1])[:5] if total else []
    days = listening.timeline(start, end, "day")
    title = period_title("year" if year else "month", start, end)

    def text(value: str, muted: bool = True, gap: bool = False) -> dict:
        return {"type": "text", "text": value, "muted": muted, "gap": gap}

    # Each slide with a song plays one the slides before did not
    played: set[tuple[str, str]] = set()

    def song_of(rows: list[dict]) -> dict | None:
        for row in rows:
            if (row["artist"], row["name"]) not in played:
                played.add((row["artist"], row["name"]))
                return {"artist": row["artist"], "title": row["name"]}
        return None

    def song_by(artist: dict) -> dict | None:
        return song_of(listening.top_tracks(start, end, 10, artist_key=artist["key"]))

    slides = []

    def add(kind: str, slide: dict) -> None:
        # Each slide knows which it is, for the seasons' skies
        slides.append({**slide, "kind": kind})

    # Intro, in the theme's own way (api/wrapped_ends.py)
    caption = (t("wrapped.intro.caption.first", year=start.year) if began
               else t("wrapped.intro.caption.year", year=start.year) if year
               else t("wrapped.intro.caption", month=month_name(start.month)))
    parts = []
    if totals["minutes"]:
        parts += [{"type": "big", "value": totals["minutes"], "kind": "minutes"},
                  text(t("wrapped.intro.listened"), muted=False)]
        if totals["minutes"] >= 120:
            parts.append({"type": "chip", "icon": "clock",
                          "text": t("wrapped.hours", hours=number(totals["minutes"] // 60))})
    else:
        parts.append({"type": "big", "value": totals["plays"], "kind": "plays"})
    # How the period compares with the one before, by time listened (by plays when lengths are missing)
    before_start = start.replace(year=start.year - 1) if year else (start - timedelta(days=1)).replace(day=1)
    previous = listening.summary(before_start, start)
    now_value, before_value = ((totals["minutes"], previous["minutes"]) if totals["minutes"] and previous["minutes"]
                               else (totals["plays"], previous["plays"]))
    if before_value:
        change = round((now_value - before_value) * 100 / before_value)
        if change:
            key = ("wrapped.change.up" if change > 0 else "wrapped.change.down") + (".year" if year else "")
            name = str(before_start.year) if year else month_name(before_start.month)
            parts.append({"type": "chip", "icon": "up" if change > 0 else "down",
                          "text": t(key, value=number(abs(change)), previous=name)})
    parts.append(text(t("wrapped.intro.detail", plays=plays_text(totals["plays"]), tracks=number(totals["tracks"]),
                        artists=number(totals["artists"])), gap=True))
    if began:
        met = first.astimezone()
        parts.append(text(t("wrapped.first.met", date=f"{met.day} {month_name(met.month)}")))
    if look in ends.CURTAIN_THEMES:
        # On the stage behind the curtain, under the lit sign that carries the period's name
        add("intro", {"caption": "", "parts": [ends.marquee(title)] + parts, "curtain": True})
    elif analog:
        # Typed out on a sheet coming up out of a typewriter, the same lines as the others' parts
        add("intro", {"caption": caption, "parts": [ends.typewriter(title, parts)]})
    elif newyear:
        # A countdown to the big number, fireworks going up as it ends, and the rest coming after it
        add("intro", {"caption": caption, "parts": [newyear_parts.countdown(parts[0])] + parts[1:],
                      "wait": newyear_parts.COUNTDOWN_MS, "fireworks": True})
    elif spring:
        # A bud opening on the big number, the rest after it
        add("intro", {"caption": caption, "parts": spring_parts.bloom(parts[0], parts[1:]),
                      "wait": spring_parts.BLOOM_MS})
    elif summer:
        # The sun rising from the sea on the big number, the rest after it
        add("intro", {"caption": caption, "parts": summer_parts.sunrise(parts[0], parts[1:]),
                      "wait": summer_parts.SUNRISE_MS})
    elif autumn:
        # A maple leaf drifting down onto the big number, the rest after it
        add("intro", {"caption": caption, "parts": autumn_parts.leaf(parts[0], parts[1:]),
                      "wait": autumn_parts.LEAF_MS})
    else:
        # The clouds part before the moon, or the sun comes up
        add("intro", {"caption": caption, "parts": parts, "sky_intro": sky_look})

    # The year recording began: its months side by side, each with its hours and its number one song
    months = months_side_by_side(start, end, first) if began else []
    if months:
        most = max(months, key=lambda item: item["minutes"])
        add("months", {"caption": t("wrapped.first.months.caption"), "parts": [
            {"type": "months", "items": months},
            text(t("wrapped.first.months.most", month=most["name"], time=duration_text(most["minutes"])), muted=False,
                 gap=True),
        ]})

    if tracks:
        track = tracks[0]
        parts = [
            {"type": "record", "src": cover_url(track["artist"], track["album"], track["name"])},
            {"type": "heading", "text": track["name"]},
            text(track["artist"]),
            {"type": "big", "value": track["plays"], "kind": "times"},
        ]
        if track["minutes"]:
            parts.append({"type": "chip", "icon": "music",
                          "text": t("wrapped.track.time", time=duration_text(track["minutes"]))})
        if stage:
            parts = scene.song(start, end, track, year, cover_url(track["artist"], track["album"], track["name"]))
        elif analog:
            parts = analog_parts.cassette(track, title)
        elif sky:
            parts = sky_parts.moons(start, end, track, cover_url(track["artist"], track["album"], track["name"]), year)
        elif newyear:
            parts = newyear_parts.musicbox(track, cover_url(track["artist"], track["album"], track["name"]))
        elif spring:
            parts = spring_parts.egg(track, cover_url(track["artist"], track["album"], track["name"]))
        elif summer:
            parts = summer_parts.shell(track, cover_url(track["artist"], track["album"], track["name"]))
        elif autumn:
            parts = autumn_parts.drop(track, cover_url(track["artist"], track["album"], track["name"]))
        add("song", {"caption": t(of_period("wrapped.track.caption")), "parts": parts,
                       "open": {"column": "track_key", "key": track["key"]},
                       # Its 30 second preview plays while the slide shows
                       "song": song_of([track]),
                       "mood": artwork.mood(artwork.fetch_cover(track["artist"], track["album"], track["name"]))})
    if artists:
        artist = artists[0]
        detail = plays_text(artist["plays"])
        if artist["minutes"]:
            detail += f"  ·  {duration_text(artist['minutes'])}"
        share = artist["plays"] / totals["plays"] if totals["plays"] else 0
        race = race_parts(start, end, artist, artists_all[1], year) if len(artists_all) > 1 else []
        share_text = t("wrapped.artist.share", value=number(round(share * 100)))
        # Over the race the share is a small line, as on the phone, so the slide fits its screen
        parts = [{"type": "ring", "src": artist_url(artist["name"]), "share": share, "small": bool(race)},
                 {"type": "heading", "text": artist["name"]}, text(detail, muted=False),
                 text(share_text) if race else {"type": "chip", "icon": "artists", "text": share_text}]
        facts = artist_info.cached(artist["key"])
        # The race tells more than the artist's facts, and both would not fit
        if race:
            parts += race
        elif facts:
            parts.append(text(artist_info.describe(facts), gap=True))
        if stage:
            parts = scene.ticket(start, artist, artist_url(artist["name"]), race[0]["title"] if race else "", year)
        elif analog:
            best = listening.top_tracks(start, end, 1, artist_key=artist["key"])
            parts = analog_parts.magazine(artist, artist_url(artist["name"]), race[0]["title"] if race else "",
                                          best[0] if best else None, year, start)
        elif sky:
            parts = sky_parts.flower(start, end, artist, artist_url(artist["name"]))
        elif newyear:
            told = race_story(start, end, artist, artists_all[1], year) if len(artists_all) > 1 else None
            parts = newyear_parts.greeting(artist, artist_url(artist["name"]), told[0] if told else None,
                                           bool(told and told[1]), f"{t(of_period('wrapped.artist.caption'))} · {title}")
        elif spring:
            parts = spring_parts.cherry(artist, artist_url(artist["name"]), race[0]["title"] if race else "")
        elif summer:
            parts = summer_parts.lighthouse(artist, artist_url(artist["name"]))
        elif autumn:
            parts = autumn_parts.maple(artist, artist_url(artist["name"]), race[0]["title"] if race else "")
        # The artist's song played most in the period plays while the slide shows
        song = song_by(artist)
        add("artist", {"caption": t(of_period("wrapped.artist.caption")), "parts": parts,
                       "open": {"column": "artist_key", "key": artist["key"]},
                       "song": song,
                       "mood": artwork.mood(artwork.fetch_artist(artist["name"]))})
    if len(tracks) > 1:
        tied = wrapped.ties(tracks)
        parts = tracks_heading(start, end, tracks, totals["plays"], year)
        parts.insert(1, {"type": "podium", "round": False, "rows": [{
            "key": r["key"], "column": "track_key", "title": r["name"], "subtitle": r["artist"],
            "value_text": plays_text(r["plays"]), "image": cover_url(r["artist"], r["album"], r["name"]),
            "plays": r["plays"], "badge": t("wrapped.top.tie.badge") if i in tied else "", "note": "", "gap": "",
        } for i, r in enumerate(tracks)]})
        if stage:
            parts = scene.setlist(tracks, title)
        elif analog:
            parts = analog_parts.jukebox(tracks, [cover_url(r["artist"], r["album"], r["name"]) for r in tracks])
        elif sky:
            parts = sky_parts.bubbles(tracks, [cover_url(r["artist"], r["album"], r["name"]) for r in tracks], parts[0])
        elif newyear:
            parts = newyear_parts.advent(tracks, [cover_url(r["artist"], r["album"], r["name"]) for r in tracks])
        elif spring:
            pair = sorted(tied)
            parts = spring_parts.honeycomb(tracks, [cover_url(r["artist"], r["album"], r["name"]) for r in tracks],
                                           t("wrapped.setlist.tie", first=tracks[pair[0]]["name"],
                                             second=tracks[pair[1]]["name"], count=number(tracks[pair[0]]["plays"]))
                                           if len(pair) >= 2 else "")
        elif summer:
            parts = summer_parts.cone(tracks, [cover_url(r["artist"], r["album"], r["name"]) for r in tracks])
        elif autumn:
            parts = autumn_parts.pumpkins(tracks, [cover_url(r["artist"], r["album"], r["name"]) for r in tracks])
        # The highest song not played on a slide before
        add("tracks", {"caption": t("wrapped.tracks.caption"), "song": song_of(tracks), "parts": parts})
    if len(artists) > 1:
        add("artists", {"caption": t("wrapped.artists.caption"),
                        # The second artist's song played most, the first artist having its own slide
                        "song": next(filter(None, (song_by(a) for a in artists[1:])), None),
                        "parts": scene.festival(start, end, artists, len(artists_all) - len(artists), year) if stage
                        else analog_parts.shelf(start, end, artists, artist_url(artists[0]["name"])) if analog
                        else sky_parts.orbit(artists, artist_url) if sky
                        else newyear_parts.lights(artists, artist_url) if newyear
                        else spring_parts.kites(artists, artist_url) if spring
                        else summer_parts.fireflies(artists, artist_url) if summer
                        else autumn_parts.books(artists, artist_url) if autumn
                        else artists_parts(start, end, artists)})
    if new_tracks:
        # The new song played most that no slide before played, its artist bright among the others
        best = next((row for row in new_tracks if (row["artist"], row["name"]) not in played), None)
        parts = []
        if new_artists:
            met = ({listening.key(part) for part in listening.credited(best["artist"], {a["key"] for a in new_artists})}
                   if best else set())
            bright = next((a["key"] for a in new_artists if a["key"] in met), new_artists[0]["key"])
            # The most played seven with the bright one among them, joined in the order they were met
            shown = new_artists[:7]
            if all(a["key"] != bright for a in shown):
                shown = shown[:6] + [a for a in new_artists if a["key"] == bright]
            parts.append({"type": "constellation", "items": [
                {"src": artist_url(a["name"]), "title": a["name"], "column": "artist_key", "key": a["key"],
                 "date": day_text(a["first_played"]), "bright": a["key"] == bright}
                for a in sorted(shown, key=lambda a: a["first_played"])]})
            parts += [{"type": "big", "value": len(new_artists), "kind": "new_artists"},
                      text(t("wrapped.new_tracks.and", count=number(len(new_tracks))), muted=False)]
        else:
            parts.append({"type": "big", "value": len(new_tracks), "kind": "new_tracks"})
        if best and best["plays"] > 1:
            parts.append(text(t(of_period("wrapped.discover.met"), track=best["name"],
                                date=day_text(best["first_played"]), count=number(best["plays"])), muted=False, gap=True))
        if first_month:
            parts.append(text(t("stats.discoveries.first_period"), gap=True))
        if analog and new_artists:
            parts = analog_parts.passport(new_artists, sorted(shown, key=lambda a: a["first_played"]), len(new_tracks),
                                          best, bright, title, year)
        if sky:
            parts = sky_parts.garden(new_tracks, best, lambda row: cover_url(row["artist"], row["album"], row["name"]),
                                     len(new_artists), year)
        if stage and new_artists:
            parts = scene.cards(new_artists, len(new_tracks), best, next(a for a in new_artists if a["key"] == bright),
                                artist_url, cover_url(best["artist"], best["album"], best["name"]) if best else None, year)
        if newyear and new_artists:
            parts = newyear_parts.snowflakes(new_artists, sorted(shown, key=lambda a: a["first_played"]), bright, best,
                                             len(new_tracks), year)
        if autumn and new_artists:
            parts = autumn_parts.acorns(new_artists, sorted(shown, key=lambda a: a["first_played"]), bright, best,
                                        len(new_tracks), year)
        if summer and new_artists:
            parts = summer_parts.fish(new_artists, sorted(shown, key=lambda a: a["first_played"]), bright, best,
                                      len(new_tracks), year)
        if spring and new_artists:
            parts = spring_parts.butterflies(new_artists, sorted(shown, key=lambda a: a["first_played"]), bright, best,
                                             len(new_tracks), year)
        add("discoveries", {"caption": t("wrapped.discoveries.caption"), "parts": parts,
                       "song": song_of([best]) if best else None})
    if totals["plays"]:
        day, plays = max(days.items(), key=lambda item: item[1])
        date = datetime.strptime(day, "%Y-%m-%d")
        weekdays = t("stats.weekdays").split(",")
        hours = listening.hours(start, end)
        peak = max(range(24), key=lambda hour: hours[hour])
        # A period gone by has all its days, one still going those up to today
        now = datetime.now().astimezone()
        length = (end - start).days if now >= end else (now - start).days + 1
        if year:
            months = listening.timeline(start, end, "month")
            calendar = {"type": "calendar", "columns": 6, "blank": 0, "headers": [],
                        "counts": [months.get(f"{start.year}-{m:02d}", 0) for m in range(1, 13)]}
        else:
            last = ((end - timedelta(days=1)).day)
            calendar = {"type": "calendar", "columns": 7, "blank": start.weekday(),
                        "headers": [name[:1] for name in weekdays],
                        "counts": [days.get(f"{start.year}-{start.month:02d}-{d:02d}", 0) for d in range(1, last + 1)]}
        busiest_day = f"{date.day} {month_name(date.month)}" if year else \
            f"{date.day} {month_name(date.month)}, {weekdays[date.weekday()]}"
        busiest_text = t("wrapped.busiest", day=busiest_day, plays=plays_text(plays))
        add("rhythm", {"caption": t("wrapped.rhythm.caption"), "parts": scene.pulse(hours) if stage
                       else analog_parts.equalizer(hours) if analog
                       else newyear_parts.fireplace(hours) if newyear
                       else spring_parts.sundial(hours, analog_parts.day_part(hours)) if spring
                       else summer_parts.tide(hours) if summer
                       else autumn_parts.window(hours) if autumn
                       else sky_parts.sky_clock(hours, analog_parts.day_part(hours), calendar, busiest_text) if sky else [
            {"type": "clock", "hours": hours, "peak": f"{peak:02d}:00", "label": t("wrapped.peak_hour.short")},
            calendar,
            text(busiest_text, muted=False, gap=True),
            text(t("wrapped.days_listened", active=number(len(days)), days=number(max(length, len(days))))),
        ]})
    card = identity(start, end, year)
    if card:
        card, oldest, by_age = card
        # The oldest song, the one on the card, or the oldest after it when a slide before played it
        add("identity", {"caption": t("wrapped.identity.caption"), "song": song_of(by_age),
                         "parts": scene.receipt(card, oldest, card["oldest_year"], totals["plays"], title) if stage
                         else analog_parts.radio(card) if analog else sky_parts.cake(card) if sky
                         else newyear_parts.postcard(card) if newyear
                         else spring_parts.seeds(card) if spring
                         else summer_parts.bottle(card) if summer
                         else autumn_parts.library(card) if autumn else [card]})
    def genre_cover(artist: dict) -> str | None:
        """The cover of an artist's song played most in the period, for its genre's crate."""
        best = listening.top_tracks(start, end, 1, artist_key=artist["key"])
        return cover_url(best[0]["artist"], best[0]["album"], best[0]["name"]) if best else None

    if genres:
        name, share = genres[0]
        # A song of the genre's artists played most, one no slide before played
        add("genres", {"caption": t("wrapped.genres.caption"),
                       "song": next(filter(None, (song_by(a) for a in genre_artists.get(name, []))), None),
                       "parts": newyear_parts.cookies(genres, capitalized) if newyear
                       else spring_parts.bouquet(genres, capitalized) if spring
                       else summer_parts.stand(genres, capitalized, genre_artists.get(name, [{}])[0].get("name", ""))
                       if summer
                       else autumn_parts.scarf(genres, capitalized, genre_artists.get(name, [{}])[0].get("name", ""))
                       if autumn else [{
            "type": "spotlight", "name": capitalized(name), "family": genre_family(name),
            "share": t("wrapped.genre.share", value=t("stats.percent", value=round(share))),
            "message": t(genre_message(name, genres[1][0] if len(genres) > 1 else None)),
            "photos": [{"src": artist_url(a["name"]), "title": a["name"], "column": "artist_key", "key": a["key"]}
                       for a in genre_artists.get(name, [])],
            "others": [{"family": genre_family(other), "name": capitalized(other), "value": round(value),
                        "text": t("stats.percent", value=round(value))} for other, value in genres[1:3]],
        }] if not (stage or analog or sky) else scene.mixer(genres, capitalized, year) if stage
            else analog_parts.crates(genres, genre_artists, genre_cover, capitalized) if analog
            else sky_parts.weather(genres, genre_family, capitalized, year)})
    if totals["plays"] and artists:
        # The period on one card in the theme's own way: it carries its own title, so no caption above
        genre = capitalized(genres[0][0]) if genres else None
        if stage:
            end_part = ends.backstage(start, year, totals, tracks, artists, genre)
        elif analog:
            told = race_story(start, end, artists[0], artists_all[1], year) if len(artists_all) > 1 else None
            caption = told[2] if told and told[2] else plays_text(artists[0]["plays"])
            end_part = ends.newspaper(title, end, year, totals, tracks, artists,
                                      ends.headline(artists[0]["name"], told[0] if told else None,
                                                    bool(told and told[1]), year), caption,
                                      (genre, t("wrapped.genre.share", value=t("stats.percent", value=round(genres[0][1]))))
                                      if genre else None)
        elif sky:
            end_part = ends.starmap(title, totals, tracks, artists, genre, year)
        elif newyear:
            end_part = newyear_parts.finale(start, totals, tracks, artists, genre, year)
        elif spring:
            end_part = spring_parts.popup(title, totals, tracks, artists, genre, year)
        elif summer:
            end_part = summer_parts.postcard(start, totals, tracks, artists, genre, year)
        elif autumn:
            end_part = autumn_parts.letter(start, totals, tracks, artists, genre, year)
        else:
            end_part = ends.sleeve(title, start, year, totals, tracks, artists, genre)
        if began and end_part.get("genre_caption"):
            # "Genre of your first year", in capitals where the theme writes its caption so
            caption_text = t("wrapped.genre.first")
            end_part["genre_caption"] = caption_text.upper() if end_part["genre_caption"].isupper() else caption_text
        add("closing", {"caption": "", "parts": [end_part]})
    # A season's sky changes with its slides, each with its own snow (petals) falling
    if newyear or spring or summer or autumn:
        for slide in slides:
            slide["backdrop"], slide["snow"] = (newyear_parts if newyear else spring_parts if spring
                                                else summer_parts if summer else autumn_parts).BACKDROPS[slide["kind"]]
    # The credit of the artist photos on each slide, under it when it is saved (api/credits.py)
    for slide in slides:
        slide["credit"] = credits.line(credits.names_in(slide))
    # The stage takes each slide's color from its picture, and the others turn on from the month's
    return {"id": value, "title": t("wrapped.title", month=title), "slides": slides, "theme": look, "sky": sky_look,
            "season": look if look in wrapped.SEASONS else None, "mood": period_mood(tracks[:1], artists[:1])}
