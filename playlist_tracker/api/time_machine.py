"""
The time machine on the statistics' all time page (canvas "Seçilenler", zm-tel / zm-pc): the years side by side, or
the months while there are not two years of plays yet, so the card is never empty. A unit picked opens its board:
four numbers, its songs, artists, genres and hours, and beside another unit the differences between the two. Under
it the six artists played most and where each stood in every unit. The phone app works out the same in
lib/data/time_machine.dart, and tests/time_machine.json holds the cases both are checked against.
"""

from __future__ import annotations

import math
import threading
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta
from pathlib import Path

from playlist_tracker.api.overview import artist_url, cover_url, history_floor, picture_colors
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import artist_info, artwork, listening
from playlist_tracker.music.text import duration_text, hour_buckets, month_name, plays_text, summary_text, tracks_text

YEAR, MONTH = "year", "month"
# Years go side by side once there are plays in two of them and the first is a year old, else months do
YEAR_DAYS = 365
TOP_ROWS = 5
GENRES = 5
MATRIX_ARTISTS = 6
MATRIX_UNITS = 6
# A rank in the matrix is told only within the top ten, below it the cell is an empty ring
MATRIX_RANKS = 10
TABS = ("songs", "artists", "genres", "hours")


@dataclass
class Tally:
    """One track's or artist's plays in a unit, ordered as the top lists order them"""
    key: str
    name: str
    artist: str = ""
    album: str | None = None
    plays: int = 0
    ms: int = 0
    last: str = ""
    tracks: set = field(default_factory=set)

    def order(self) -> tuple:
        return self.plays, self.ms, self.last


@dataclass
class Unit:
    """A year ("2025") or a month ("2026-11") with its plays"""
    key: str
    start: date
    end: date
    plays: int = 0
    ms: int = 0
    hours: list = field(default_factory=lambda: [0] * 24)
    track_tallies: dict = field(default_factory=dict)
    artist_tallies: dict = field(default_factory=dict)
    new_artists: int = 0
    _tracks: list | None = None
    _artists: list | None = None

    @property
    def minutes(self) -> int:
        return self.ms // 60000

    def tracks(self) -> list[Tally]:
        if self._tracks is None:
            self._tracks = sorted(self.track_tallies.values(), key=Tally.order, reverse=True)
        return self._tracks

    def artists(self) -> list[Tally]:
        if self._artists is None:
            self._artists = sorted(self.artist_tallies.values(), key=Tally.order, reverse=True)
        return self._artists

    def track_ranks(self) -> dict[str, int]:
        return {row.key: rank for rank, row in enumerate(self.tracks(), start=1)}

    def artist_ranks(self) -> dict[str, int]:
        return {row.key: rank for rank, row in enumerate(self.artists(), start=1)}

    def peak(self) -> int:
        """The hour with the most plays, the earliest of equal ones"""
        return max(range(24), key=lambda hour: (self.hours[hour], -hour))


def unit_bounds(kind: str, moment: date) -> tuple[str, date, date]:
    if kind == YEAR:
        return str(moment.year), date(moment.year, 1, 1), date(moment.year + 1, 1, 1)
    end = date(moment.year + 1, 1, 1) if moment.month == 12 else date(moment.year, moment.month + 1, 1)
    return f"{moment.year}-{moment.month:02d}", date(moment.year, moment.month, 1), end


def unit_kind(first: date, last: date, today: date) -> str:
    """Years once the plays fall in two of them and the first is a year old, else months"""
    return YEAR if first.year != last.year and (today - first).days >= YEAR_DAYS else MONTH


def whole(value: float) -> int:
    """Rounded half away from zero, as Dart's round(), so both apps tell the same numbers (Python's round() takes
    halves to the even number)"""
    return int(math.copysign(math.floor(abs(value) + 0.5), value))


# The plays as the card reads them, kept until the plays change: (signature, plays)
_kept: dict = {}
_kept_lock = threading.Lock()


def load_plays(floor: datetime | None, db_path: Path = listening.DB_PATH) -> list[tuple]:
    """Every counted play the plan reaches, oldest first: (local time, artist, name, album, track_key, ms, the
    artists it credits, UTC text)."""
    since = listening.to_utc(floor) if floor else ""
    with listening.open_db(db_path) as db:
        signature = (str(db_path), since, *db.execute("SELECT COUNT(*), MAX(id), TOTAL(ms_played) FROM counted").fetchone())
        with _kept_lock:
            if _kept.get("signature") == signature:
                return _kept["plays"]
        known = listening.known_artists(r[0] for r in db.execute("SELECT DISTINCT artist FROM counted"))
        rows = db.execute("SELECT played_at, artist, name, album, track_key, COALESCE(ms_played, 0) FROM counted "
                          "WHERE played_at >= ? ORDER BY played_at", (since,)).fetchall()
    credits: dict[str, list[tuple[str, str]]] = {}
    plays = []
    for played_at, artist, name, album, track_key, ms in rows:
        if artist not in credits:
            credits[artist] = [(listening.key(part), part) for part in listening.credited(artist, known)]
        plays.append((listening.from_utc(played_at).astimezone(), artist, name, album, track_key, ms, credits[artist],
                      played_at))
    with _kept_lock:
        _kept.clear()
        _kept.update(signature=signature, plays=plays)
    return plays


def build_units(plays: list[tuple], today: date) -> tuple[str, list[Unit]]:
    """The units with plays, oldest first, each with its plays counted"""
    if not plays:
        return MONTH, []
    kind = unit_kind(plays[0][0].date(), plays[-1][0].date(), today)
    units: dict[str, Unit] = {}
    first_heard: set[str] = set()
    for moment, artist, name, album, track_key, ms, credits, played_at in plays:
        unit_key, start, end = unit_bounds(kind, moment.date())
        unit = units.get(unit_key)
        if unit is None:
            unit = units[unit_key] = Unit(unit_key, start, end)
        unit.plays += 1
        unit.ms += ms
        unit.hours[moment.hour] += 1
        track = unit.track_tallies.get(track_key)
        if track is None:
            track = unit.track_tallies[track_key] = Tally(track_key, name, artist, album)
        track.plays += 1
        track.ms += ms
        track.last = played_at
        for artist_key, part in credits:
            tally = unit.artist_tallies.get(artist_key)
            if tally is None:
                tally = unit.artist_tallies[artist_key] = Tally(artist_key, part)
            tally.plays += 1
            tally.ms += ms
            tally.last = played_at
            tally.tracks.add(track_key)
            if artist_key not in first_heard:
                first_heard.add(artist_key)
                unit.new_artists += 1
    return kind, list(units.values())


def main_genre(artist_key: str) -> str | None:
    facts = artist_info.cached(artist_key)
    return facts["genres"][0] if facts and facts["genres"] else None


def genre_plays(unit: Unit) -> dict[str, int]:
    """The unit's plays by its artists' main genres, as far as they are known"""
    found: dict[str, int] = {}
    for tally in unit.artist_tallies.values():
        if genre := main_genre(tally.key):
            found[genre] = found.get(genre, 0) + tally.plays
    return found


def top_genres(plays: dict[str, int], count: int) -> list[str]:
    return [name for name, _ in sorted(plays.items(), key=lambda item: (-item[1], item[0]))[:count]]


def capitalized(name: str) -> str:
    return name[:1].upper() + name[1:]


def unit_days(unit: Unit, first: date, today: date) -> int:
    """The unit's days from its first play up to today"""
    return max((min(unit.end, today + timedelta(days=1)) - max(unit.start, first)).days, 1)


def daily_minutes(unit: Unit, first: date, today: date) -> int:
    return whole(unit.minutes / unit_days(unit, first, today))


def hours_text(minutes: int) -> str:
    return number(whole(minutes / 60))


class Names:
    """How a unit is named: on the strip and the chips, in a sentence ("2025 yılında", "Kasım ayında") and in the
    matrix's narrow columns"""

    def __init__(self, kind: str, units: list[Unit]):
        self.kind = kind
        # Months are named without their year while all of them are in one
        self.one_year = len({unit.start.year for unit in units}) == 1

    def label(self, unit: Unit) -> str:
        if self.kind == YEAR:
            return unit.key
        name = month_name(unit.start.month)
        return name if self.one_year else f"{name} {unit.start.year}"

    def short(self, unit: Unit) -> str:
        return unit.key if self.kind == YEAR else month_name(unit.start.month, True)

    def phrase(self, which: str, unit: Unit) -> str:
        """"in" ("2025 yılında", "in 2025") or "against" ("2025 yılına göre", "against 2025")"""
        return t(f"stats.time_machine.{which}.{self.kind}", unit=self.label(unit))


def sentence(text: str) -> str:
    return text[:1].upper() + text[1:]


def percent_diff(a: int, b: int) -> dict:
    if not b:
        return {"diff": t("stats.time_machine.diff.none"), "kind": "same"}
    change = whole((a - b) * 100 / b)
    sign = "+" if change > 0 else "−" if change < 0 else ""
    return {"diff": sign + t("stats.percent", value=abs(change)),
            "kind": "up" if change > 0 else "down" if change < 0 else "same"}


def peak_shift(a: int, b: int) -> int:
    """How many hours a's busiest hour is after b's, across midnight the short way (-12 to 11)"""
    return (a - b + 12) % 24 - 12


def hour_text(hour: int) -> str:
    return f"{hour:02d}:00"


def rank_change(rank: int, before: int | None, earlier: bool, other: str) -> dict | None:
    """A row's place against the compared unit's, as the top lists' change pills; one not played there is new when
    that unit came before, else it has none"""
    if before is None:
        return {"kind": "new", "short": t("stats.change.new"),
                "long": t("stats.time_machine.rank.none", unit=other)} if earlier else None
    long = t("stats.time_machine.rank", unit=other, rank=number(before))
    if before == rank:
        return {"kind": "same", "short": "=", "long": long}
    arrow = "▲" if before > rank else "▼"
    return {"kind": "up" if before > rank else "down", "short": f"{arrow}{abs(before - rank)}", "long": long}


def place_text(before: int | None, other: str) -> str:
    return (t("stats.time_machine.rank", unit=other, rank=number(before)) if before
            else t("stats.time_machine.rank.none", unit=other))


def song_rows(unit: Unit, other: Unit | None, names: Names) -> dict:
    ranks = other.track_ranks() if other else {}
    other_name = names.short(other) if other else ""
    rows = []
    for rank, row in enumerate(unit.tracks()[:TOP_ROWS], start=1):
        subtitle = row.artist
        change = None
        if other:
            before = ranks.get(row.key)
            subtitle = f"{row.artist}  ·  {place_text(before, other_name)}"
            change = rank_change(rank, before, other.start < unit.start, other_name)
        rows.append({
            "key": row.key, "rank": rank, "title": row.name, "subtitle": subtitle, "value": row.plays,
            "value_text": number(row.plays), "detail": summary_text(plays_text(row.plays), minutes=row.ms // 60000),
            "image": cover_url(row.artist, row.album, row.name),
            "colors": picture_colors(artwork.cover_path(row.artist, row.album, row.name)),
            **({"change": change} if other else {}),
        })
    return {"rows": rows, "drop": drop_text(unit.tracks(), other.tracks() if other else [], other, names)}


def artist_rows(unit: Unit, other: Unit | None, names: Names) -> dict:
    ranks = other.artist_ranks() if other else {}
    other_name = names.short(other) if other else ""
    rows = []
    for rank, row in enumerate(unit.artists()[:TOP_ROWS], start=1):
        subtitle = tracks_text(len(row.tracks))
        change = None
        if other:
            before = ranks.get(row.key)
            subtitle = place_text(before, other_name)
            change = rank_change(rank, before, other.start < unit.start, other_name)
        rows.append({
            "key": row.key, "rank": rank, "title": row.name, "subtitle": subtitle, "value": row.plays,
            "value_text": number(row.plays),
            "detail": summary_text(plays_text(row.plays), tracks_text(len(row.tracks)), minutes=row.ms // 60000),
            "image": artist_url(row.name), "colors": picture_colors(artwork.artist_path(row.name)),
            **({"change": change} if other else {}),
        })
    return {"rows": rows, "drop": drop_text(unit.artists(), other.artists() if other else [], other, names)}


def drop_text(mine: list[Tally], theirs: list[Tally], other: Unit | None, names: Names) -> str | None:
    """The other unit's top five not in this one's"""
    if not other:
        return None
    shown = {row.key for row in mine[:TOP_ROWS]}
    left = [row.name for row in theirs[:TOP_ROWS] if row.key not in shown]
    if not left:
        return None
    return sentence(t("stats.time_machine.drop", within=names.phrase("in", other), names=", ".join(left)))


def genre_part(unit: Unit, other: Unit | None, names: Names) -> dict:
    """The unit's biggest genres and the rest as a bar, beside the other unit's bar of the same genres, with each
    genre's share and its change in points"""
    mine = genre_plays(unit)
    result = {"bars": [], "legend": [], "text": "", "empty": t("stats.genres.none")}
    if not mine:
        return result
    chosen = top_genres(mine, GENRES)
    theirs = genre_plays(other) if other else {}

    def bar(source: Unit, plays: dict[str, int]) -> dict:
        known = sum(plays.values())
        shares = [plays.get(name, 0) / known if known else 0 for name in chosen]
        rest = 1 - sum(shares) if known else 0
        parts = [{"series": index, "share": value} for index, value in enumerate(shares)]
        if rest > 0.0005:
            parts.append({"series": "other", "share": rest})
        return {"label": names.short(source), "parts": parts,
                "tooltip": "\n".join([names.label(source)] + [
                    f"{capitalized(name)}: {t('stats.percent', value=whole(100 * value))}"
                    for name, value in zip(chosen, shares) if value])}

    result["bars"].append(bar(unit, mine))
    if other and theirs:
        result["bars"].append(bar(other, theirs))
    known_mine = sum(mine.values())
    known_theirs = sum(theirs.values())
    deltas = []
    for index, name in enumerate(chosen):
        share = whole(100 * mine[name] / known_mine)
        entry = {"series": index, "name": capitalized(name), "share": t("stats.percent", value=share)}
        if other and theirs:
            delta = share - whole(100 * theirs.get(name, 0) / known_theirs)
            deltas.append((delta, name))
            entry.update(delta=f"+{delta}" if delta > 0 else f"−{-delta}" if delta < 0 else "0",
                         kind="up" if delta > 0 else "down" if delta < 0 else "same")
        result["legend"].append(entry)
    if not (other and theirs):
        result["text"] = t("stats.time_machine.genres.top", genre=capitalized(chosen[0]),
                           percent=t("stats.percent", value=whole(100 * mine[chosen[0]] / known_mine)))
        return result
    # The genre gone up most and the one gone down most, the first of equal ones
    up = max(deltas, key=lambda item: item[0])
    down = min(deltas, key=lambda item: item[0])
    against = names.phrase("against", other)
    if up[0] > 0 and down[0] < 0:
        text = t("stats.time_machine.genres.both", against=against, up=capitalized(up[1]), up_points=number(up[0]),
                 down=capitalized(down[1]), down_points=number(-down[0]))
    elif up[0] > 0:
        text = t("stats.time_machine.genres.up", against=against, up=capitalized(up[1]), up_points=number(up[0]))
    elif down[0] < 0:
        text = t("stats.time_machine.genres.down", against=against, down=capitalized(down[1]),
                 down_points=number(-down[0]))
    else:
        text = t("stats.time_machine.genres.same", against=against)
    result["text"] = sentence(text)
    return result


def hour_part(unit: Unit, other: Unit | None, names: Names, first: date, today: date) -> dict:
    """The unit's plays by hour of the day as the charts' columns, and the other unit's beside them as the timeline
    sets the previous period beside its own"""
    peak = unit.peak()
    result = {"buckets": hour_buckets(unit.hours), "previous": None, "legend": None}
    if other:
        result["previous"] = [{"value": bucket["value"], "tooltip": bucket["tooltip"]}
                              for bucket in hour_buckets(other.hours)]
        result["legend"] = {"current": names.label(unit), "previous": names.label(other)}
    if other:
        other_peak = other.peak()
        text = (t("stats.time_machine.hours.same", hour=hour_text(peak)) if peak == other_peak
                else t("stats.time_machine.hours.both", in_a=names.phrase("in", unit), in_b=names.phrase("in", other),
                       a=hour_text(peak), b=hour_text(other_peak)))
    else:
        text = t("stats.time_machine.hours.one", hour=hour_text(peak),
                 daily=duration_text(daily_minutes(unit, first, today)))
    return {**result, "text": sentence(text)}


def compare_part(unit: Unit, other: Unit, names: Names, first: date, today: date) -> dict:
    """The two units' numbers side by side with the change, and two sentences on them"""
    def row(name: str, a_text: str, b_text: str, a: int, b: int) -> dict:
        return {"label": t(f"stats.time_machine.row.{name}"), "a": a_text, "b": b_text, **percent_diff(a, b)}

    a_daily, b_daily = daily_minutes(unit, first, today), daily_minutes(other, first, today)
    shift = peak_shift(unit.peak(), other.peak())
    rows = [
        row("time", duration_text(unit.minutes), duration_text(other.minutes), unit.minutes, other.minutes),
        row("plays", number(unit.plays), number(other.plays), unit.plays, other.plays),
        row("tracks", number(len(unit.track_tallies)), number(len(other.track_tallies)), len(unit.track_tallies),
            len(other.track_tallies)),
        row("artists", number(len(unit.artist_tallies)), number(len(other.artist_tallies)), len(unit.artist_tallies),
            len(other.artist_tallies)),
        row("new", number(unit.new_artists), number(other.new_artists), unit.new_artists, other.new_artists),
        row("daily", duration_text(a_daily), duration_text(b_daily), a_daily, b_daily),
        {"label": t("stats.time_machine.row.peak"), "a": hour_text(unit.peak()), "b": hour_text(other.peak()),
         "kind": "same",
         "diff": t("stats.time_machine.peak.same") if shift == 0
         else t(f"stats.time_machine.peak.{'later' if shift > 0 else 'earlier'}", hours=number(abs(shift)))},
    ]
    gap = whole(abs(unit.minutes - other.minutes) / 60)
    which = "even" if gap == 0 else "more" if unit.minutes > other.minutes else "less"
    words = [t(f"stats.time_machine.compare.{which}", in_a=names.phrase("in", unit), than_b=names.phrase("than", other),
               as_b=names.phrase("as", other), hours=number(gap))]
    top_a, top_b = unit.artists()[0], other.artists()[0]
    if top_a.key == top_b.key:
        words.append(t("stats.time_machine.compare.top_same", artist=top_a.name))
    else:
        words.append(t("stats.time_machine.compare.top", in_a=names.phrase("in", unit), in_b=names.phrase("in", other),
                       a=top_a.name, b=top_b.name))
    return {"head": [names.label(unit), names.label(other), t("stats.time_machine.diff")], "rows": rows,
            "sentence": " ".join(sentence(word) for word in words)}


def matrix_part(units: list[Unit], pick: Unit, other: Unit | None, names: Names) -> dict:
    """The six artists played most, and where each stood in each of the last six units"""
    shown = units[-MATRIX_UNITS:]
    totals: dict[str, Tally] = {}
    for unit in units:
        for tally in unit.artist_tallies.values():
            total = totals.get(tally.key)
            if total is None:
                total = totals[tally.key] = Tally(tally.key, tally.name)
            total.plays += tally.plays
            total.ms += tally.ms
            total.last = max(total.last, tally.last)
    artists = sorted(totals.values(), key=Tally.order, reverse=True)[:MATRIX_ARTISTS]
    ranks = [unit.artist_ranks() for unit in shown]
    rows = []
    for artist in artists:
        cells = []
        for unit, unit_ranks in zip(shown, ranks):
            rank = unit_ranks.get(artist.key)
            cells.append({"rank": rank if rank and rank <= MATRIX_RANKS else None,
                          "tooltip": f"{names.label(unit)}: " + (t("stats.time_machine.rank.place", rank=number(rank))
                                                                  if rank else t("stats.time_machine.rank.away"))})
        rows.append({"key": artist.key, "name": artist.name, "image": artist_url(artist.name), "cells": cells})
    return {
        "title": t(f"stats.time_machine.matrix.{names.kind}"),
        "summary": t(f"stats.time_machine.matrix.summary.{names.kind}"),
        "heads": [{"key": unit.key, "label": names.short(unit), "selected": unit is pick, "compared": unit is other}
                  for unit in shown],
        "rows": rows,
        "text": " ".join(matrix_sentences(artists, shown, ranks, names)),
    }


def matrix_sentences(artists: list[Tally], shown: list[Unit], ranks: list[dict[str, int]], names: Names) -> list[str]:
    """One artist in the top three (else the top ten) of every unit, and one that climbed to number one"""
    words = []
    count = len(shown)
    steady = None
    for limit, level in ((3, "three"), (MATRIX_RANKS, "ten")):
        for artist in artists:
            places = [unit_ranks.get(artist.key) for unit_ranks in ranks]
            if all(place and place <= limit for place in places):
                steady = artist
                words.append(t(f"stats.time_machine.matrix.steady.{level}.{'two' if count == 2 else 'many'}.{names.kind}",
                               name=artist.name, count=number(count)))
                break
        if steady:
            break
    # The longest climb to number one: from the lowest place (outside the top ten counts as below it) to the top later
    best = None
    for artist in artists:
        if artist is steady:
            continue
        places = [unit_ranks.get(artist.key) for unit_ranks in ranks]
        for top in range(1, count):
            if places[top] != 1:
                continue
            for low in range(top):
                place = places[low]
                depth = place if place and place <= MATRIX_RANKS else MATRIX_RANKS + 1
                if depth > 1 and (best is None or depth > best[0]):
                    best = (depth, artist, low, place)
    if best:
        depth, artist, low, place = best
        # These begin with the artist's name, written as it is
        if depth > MATRIX_RANKS:
            words.append(t("stats.time_machine.matrix.rise.away", name=artist.name,
                           within=names.phrase("in", shown[low])))
        else:
            words.append(t("stats.time_machine.matrix.rise", name=artist.name, within=names.phrase("in", shown[low]),
                           rank=number(place)))
    return words


def strip(units: list[Unit], names: Names, today: date) -> list[dict]:
    """The units newest first, each with its hours, number one song and artist and its biggest genre"""
    result = []
    for unit in reversed(units):
        song = unit.tracks()[0]
        genres = genre_plays(unit)
        genre = capitalized(top_genres(genres, 1)[0]) if genres else ""
        current = unit.start <= today < unit.end
        if current:
            genre = t("stats.time_machine.ongoing.genre", genre=genre) if genre else t("stats.time_machine.ongoing")
        result.append({
            "key": unit.key, "label": names.label(unit), "short": names.short(unit),
            "hours": t("stats.time_machine.hours_short", hours=hours_text(unit.minutes)),
            "song": {"key": song.key, "title": song.name, "artist": song.artist,
                     "image": cover_url(song.artist, song.album, song.name)},
            "artist": unit.artists()[0].name, "genre": genre, "current": current,
        })
    return result


def waiting(units: list[Unit], first: date | None, today: date) -> dict:
    """Before there are two months: when the recording began and when the second month opens"""
    _, start, end = unit_bounds(MONTH, today)
    began = first or today
    return {
        "text": t("stats.time_machine.wait", date=f"{began.day} {month_name(began.month)} {began.year}",
                  next=f"{end.day} {month_name(end.month)} {end.year}"),
        "progress": (today - start).days / (end - start).days,
        "progress_text": t("stats.time_machine.wait.days", done=number((today - start).days + 1),
                           total=number((end - start).days)),
        "import": t("stats.time_machine.wait.import"), "action": t("stats.time_machine.wait.action"),
    }


def time_machine(pick: str | None = None, compare: str | None = None, now: datetime | None = None,
                 db_path: Path = listening.DB_PATH) -> dict:
    """The card for all time: the units, the picked one's board (beside the compared one when there is) and the
    matrix; with fewer than two units only what it waits for"""
    today = (now or datetime.now()).astimezone().date()
    plays = load_plays(history_floor(now), db_path)
    kind, units = build_units(plays, today)
    first = plays[0][0].date() if plays else None
    card = {"kind": kind, "title": t("stats.time_machine"), "summary": "", "waiting": None, "units": [],
            "pick": None, "compare": None, "board": None, "matrix": None}
    if len(units) < 2:
        card["waiting"] = waiting(units, first, today)
        return card
    names = Names(kind, units)
    by_key = {unit.key: unit for unit in units}
    chosen = by_key.get(pick or "") or units[-1]
    other = by_key.get(compare or "")
    if other is chosen:
        other = None
    total = sum(unit.minutes for unit in units)
    card["summary"] = t(f"stats.time_machine.summary.{kind}", count=number(len(units)), hours=hours_text(total))
    card["units"] = strip(units, names, today)
    card["pick"], card["compare"] = chosen.key, other.key if other else None
    current = chosen.start <= today < chosen.end
    if other:
        note = t("stats.time_machine.note.compare")
    elif current:
        note = t("stats.time_machine.note.current", day=number((today - chosen.start).days + 1))
    else:
        note = t("stats.time_machine.note.top", artist=chosen.artists()[0].name)
    first_unit = chosen is units[0]
    card["board"] = {
        "title": t("stats.time_machine.pair", a=names.label(chosen), b=names.label(other)) if other
        else names.label(chosen),
        "note": note,
        "compare_title": t("stats.time_machine.compare_with"), "close": t("stats.time_machine.compare.close"),
        "figures": [
            {"label": t("stats.time_machine.figure.time"), "text": duration_text(chosen.minutes)},
            {"label": t("stats.time_machine.figure.plays"), "text": number(chosen.plays)},
            {"label": t("stats.time_machine.figure.tracks"), "text": number(len(chosen.track_tallies))},
            {"label": t("stats.time_machine.figure.new_all" if first_unit else "stats.time_machine.figure.new"),
             "text": number(chosen.new_artists)},
        ],
        "compare": compare_part(chosen, other, names, first, today) if other else None,
        "tabs": [{"id": name, "label": t(f"stats.time_machine.tab.{name}")} for name in TABS],
        "songs": song_rows(chosen, other, names),
        "artists": artist_rows(chosen, other, names),
        "genres": genre_part(chosen, other, names),
        "hours": hour_part(chosen, other, names, first, today),
    }
    card["matrix"] = matrix_part(units, chosen, other, names)
    return card
