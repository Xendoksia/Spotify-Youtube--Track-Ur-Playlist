"""
A made up listening history for screenshots (README, Play Store): invented artists, albums and songs, their covers and
"photos" drawn here as flat colors, gradients and shapes, nothing like a real record. It is written to a folder of
its own, never to the real listening.db:

    python tools/demo_data.py [folder]        (default: demo-data next to the repository's files)

Then the app is started on it, with no account, so everything stays on the computer and Premium is on:

    set PLAYLIST_TRACKER_DATA_DIR=<folder>  (the installed window)
    set PLAYLIST_TRACKER_DATA=<folder>      (the backend run from the code)

The caches the app would fill from the catalogs (genres, years, track lists, Discover, the Feed) are written here
too, so it has no reason to ask them about the invented names.
"""

from __future__ import annotations

import hashlib
import json
import math
import os
import random
import sys
import time
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FOLDER = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else ROOT / "demo-data"
if FOLDER.resolve() == Path(os.environ.get("APPDATA", "") or "/nonexistent", "Playlist Tracker").resolve():
    sys.exit("That is the real data folder: pick another one")
# Set before the app's modules are imported, as they read the folder once
os.environ["PLAYLIST_TRACKER_DATA"] = str(FOLDER)
sys.path.insert(0, str(ROOT))

from PIL import Image, ImageDraw, ImageFilter  # noqa: E402

from playlist_tracker.music import artwork, listening  # noqa: E402
from playlist_tracker.music.listening import key  # noqa: E402

# artist, genres, place, (album, year, songs)...
ARTISTS = [
    ("Juniper Static", ["dream pop", "shoegaze"], "Group", [
        ("Glass Orchard", 2023, ["Glass Orchard Lights", "Paper Satellites", "Slow Comet", "Hollow Tide", "Lantern Code"]),
        ("Velvet Weather", 2026, ["Velvet Weather", "Northbound Echo", "Soft Machinery"]),
    ]),
    ("Mira Okonkwo-Lind", ["art pop", "electronic"], "Person", [
        ("Cobalt Hours", 2025, ["Cobalt Hours", "Static Bloom", "Mirror Rooms", "Quiet Engines", "Sugar Radar"]),
    ]),
    ("The Saltmarsh Choir", ["folk", "chamber pop"], "Group", [
        ("Low Country Hymns", 2021, ["Tidewater", "Seven Herons", "Driftwood Psalm", "Lamplighter"]),
        ("Brackish", 2024, ["Brackish", "Oyster Moon", "Harbour Ghosts"]),
    ]),
    ("Kestrel Avenue", ["indie rock", "post-punk"], "Group", [
        ("Concrete Daydream", 2022, ["Concrete Daydream", "Bus Stop Sonnet", "Neon Laundromat", "Rooftop Static"]),
    ]),
    ("Nadia Ferrow", ["neo soul", "jazz"], "Person", [
        ("Amber Signal", 2024, ["Amber Signal", "Late Tram", "Honey Frequency", "Blue Hour Waltz"]),
    ]),
    ("Polar Arcade", ["synthwave", "synth-pop"], "Group", [
        ("Midnight Cartridge", 2020, ["Midnight Cartridge", "Turbo Heart", "Chrome Lagoon", "Pixel Rain", "Night Drive 86"]),
    ]),
    ("Orrin Vale", ["singer-songwriter", "folk"], "Person", [
        ("Small Fires", 2019, ["Small Fires", "Letters to Nobody", "Winter Kitchen"]),
    ]),
    ("Hollow Meridian", ["alternative metal", "post-rock"], "Group", [
        ("Iron Lullaby", 2023, ["Iron Lullaby", "Ashfall", "Cathedral of Wires", "The Long Descent"]),
    ]),
    ("Sunday Atlas", ["city pop", "funk"], "Group", [
        ("Weekend Islands", 2025, ["Weekend Islands", "Pastel Avenue", "Coastline Telephone"]),
    ]),
    ("Ilse Marrow", ["darkwave", "trip hop"], "Person", [
        ("Velour Ghost", 2022, ["Velour Ghost", "Static Saint", "Candle Theory"]),
    ]),
    ("Tamsin Reyes", ["latin pop", "reggaeton"], "Person", [
        ("Fuego Lento", 2026, ["Fuego Lento", "Marea Alta", "Noche de Cobre"]),
    ]),
    ("Brightwater Lab", ["ambient", "downtempo"], "Group", [
        ("Field Notes", 2021, ["Field Notes I", "Field Notes II", "Moss Signal"]),
    ]),
]
# How often each artist is played, the first most
WEIGHTS = [30, 22, 16, 13, 11, 9, 7, 6, 5, 4, 3, 2]
DAYS = 420
COVER = 300
PALETTES = [
    ("#1d3557", "#e63946", "#f1faee"), ("#2a9d8f", "#e9c46a", "#264653"), ("#7b2cbf", "#ff9e00", "#10002b"),
    ("#ef476f", "#ffd166", "#073b4c"), ("#003049", "#fcbf49", "#d62828"), ("#606c38", "#fefae0", "#bc6c25"),
    ("#0b132b", "#5bc0be", "#ffffff"), ("#3d405b", "#f2cc8f", "#e07a5f"), ("#14213d", "#fca311", "#e5e5e5"),
    ("#5f0f40", "#fb8b24", "#0f4c5c"), ("#283618", "#dda15e", "#fefae0"), ("#22223b", "#c9ada7", "#f2e9e4"),
    ("#ff006e", "#3a86ff", "#ffbe0b"), ("#023047", "#8ecae6", "#ffb703"),
]


def _rng(text: str) -> random.Random:
    return random.Random(int(hashlib.sha1(text.encode()).hexdigest()[:12], 16))


def _rgb(color: str) -> tuple[int, int, int]:
    return tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))


def _gradient(size: int, top: str, bottom: str, angle: float) -> Image.Image:
    a, b = _rgb(top), _rgb(bottom)
    image = Image.new("RGB", (size, size))
    pixels = image.load()
    dx, dy = math.cos(angle), math.sin(angle)
    for y in range(size):
        for x in range(size):
            t = max(0.0, min(1.0, ((x / size - 0.5) * dx + (y / size - 0.5) * dy) + 0.5))
            pixels[x, y] = tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))
    return image


def cover(name: str) -> Image.Image:
    """An album's cover: a gradient or a flat ground with circles, stripes, a grid or triangles."""
    rng = _rng(name)
    ground, accent, ink = rng.choice(PALETTES)
    size = COVER
    image = _gradient(size, ground, accent, rng.uniform(0, math.tau)) if rng.random() < 0.5 \
        else Image.new("RGB", (size, size), ground)
    draw = ImageDraw.Draw(image)
    kind = rng.randrange(4)
    if kind == 0:
        for _ in range(rng.randint(2, 4)):
            r = rng.randint(30, 110)
            x, y = rng.randint(0, size), rng.randint(0, size)
            draw.ellipse((x - r, y - r, x + r, y + r), fill=rng.choice((accent, ink)))
    elif kind == 1:
        step = rng.randint(18, 34)
        for i in range(-size, size * 2, step * 2):
            draw.polygon([(i, 0), (i + step, 0), (i + step - size, size), (i - size, size)], fill=ink)
    elif kind == 2:
        cells = rng.randint(3, 6)
        side = size / cells
        for row in range(cells):
            for column in range(cells):
                if rng.random() < 0.45:
                    draw.rectangle((column * side + 4, row * side + 4, (column + 1) * side - 4, (row + 1) * side - 4),
                                   fill=rng.choice((accent, ink)))
    else:
        for _ in range(rng.randint(3, 6)):
            points = [(rng.randint(-40, size + 40), rng.randint(-40, size + 40)) for _ in range(3)]
            draw.polygon(points, fill=rng.choice((accent, ink, ground)))
    # A thin frame line, as some covers have
    if rng.random() < 0.4:
        draw.rectangle((14, 14, size - 15, size - 15), outline=ink, width=3)
    return image


def photo(name: str) -> Image.Image:
    """An artist's "photo": soft rings of light, a stand in with nobody in it."""
    rng = _rng("photo " + name)
    ground, accent, ink = rng.choice(PALETTES)
    size = COVER
    image = _gradient(size, ground, ink, rng.uniform(0, math.tau))
    draw = ImageDraw.Draw(image)
    cx, cy = rng.randint(90, 210), rng.randint(90, 210)
    for r in range(220, 20, -36):
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), outline=accent, width=10)
    return image.filter(ImageFilter.GaussianBlur(6))


def _save(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, "JPEG", quality=90)


def _plays(now: datetime) -> list[dict]:
    rng = random.Random(7)
    songs = []
    for weight, (artist, _, _, albums) in zip(WEIGHTS, ARTISTS):
        for album, year, names in albums:
            for place, name in enumerate(names):
                # The first songs of an album are played most, a new album mostly lately
                songs.append((artist, album, year, name, weight / (1 + place * 0.45)))
    plays = []
    day = now - timedelta(days=DAYS)
    while day < now:
        # A record from this year only after it came out
        out = [song for song in songs if song[2] < 2026 or (now - day).days <= 200]
        total = sum(song[4] for song in out)
        # More on weekends and lately, a quiet day now and then
        busy = (1.4 if day.weekday() >= 5 else 1.0) * (0.6 + 0.8 * (1 - (now - day).days / DAYS))
        count = 0 if rng.random() < 0.06 else int(rng.gauss(16, 6) * busy)
        for _ in range(max(0, count)):
            pick = rng.uniform(0, total)
            for artist, album, year, name, weight in out:
                pick -= weight
                if pick <= 0:
                    break
            hour = rng.choice([8, 9, 12, 13, 17, 18, 19, 20, 21, 22, 23, 0]) if rng.random() < 0.85 else rng.randrange(24)
            moment = day.replace(hour=hour, minute=rng.randrange(60), second=rng.randrange(60))
            if moment < now:
                plays.append({"artist": artist, "album": album, "name": name, "played_at": listening.to_utc(moment),
                              "ms_played": rng.randint(150, 285) * 1000})
        day += timedelta(days=1)
    return plays


def main() -> None:
    if (FOLDER / "listening.db").exists():
        sys.exit(f"{FOLDER} already has a listening.db: delete the folder first")
    FOLDER.mkdir(parents=True, exist_ok=True)
    now = datetime.now().astimezone()
    (FOLDER / "config.json").write_text(json.dumps({
        # No account: nothing leaves the computer, and the app has Premium (core/plan.py)
        "LANGUAGE": "en", "LOCAL_TRACKING": False, "OPEN_IN": "spotify", "BROWSER_ASKED": True,
    }, indent=2), encoding="utf-8")

    db = FOLDER / "listening.db"
    with listening.open_db(db) as connection:
        for play in _plays(now):
            listening._insert(connection, play, listening.SOURCE_LOCAL)

    art = artwork.ART_DIR
    stamp = time.time()
    facts, years, tracklists = {}, {}, {}
    for artist, genres, kind, albums in ARTISTS:
        _save(photo(artist), artwork.artist_path(artist))
        facts[key(artist)] = {"id": "", "type": kind, "area": None, "begin_area": None, "begin": "", "end": "",
                              "ended": False, "genres": genres, "members": [], "genre_source": "wikidata"}
        for album, year, names in albums:
            picture = cover(f"{artist}|{album}")
            _save(picture, artwork.cover_path(artist, album, names[0]))
            tracklists[f"{key(artist)}|{key(album)}"] = {
                "at": stamp, "tracks": [{"title": name, "ms": 200_000 + 9_000 * i} for i, name in enumerate(names)]}
            for name in names:
                years[f"{key(artist)}|{key(name)}"] = {"year": year, "at": int(stamp), "artist": artist, "name": name,
                                                       "plays": 1, "asked": int(stamp), "synced": True,
                                                       "confirmed": True}
    (art / "artist_info.json").write_text(json.dumps({"artists": facts, "areas": {}}), encoding="utf-8")
    (art / "years.json").write_text(json.dumps(years), encoding="utf-8")
    (art / "tracklists.json").write_text(json.dumps(tracklists), encoding="utf-8")

    # The Feed: a release out last week and two coming, by the artists played
    releases = {}
    covers = {}
    for index, (artist, title, kind, days) in enumerate([
        ("Juniper Static", "Afterglow Tapes", "ep", -6), ("Mira Okonkwo-Lind", "Satellite Garden", "album", 12),
        ("Kestrel Avenue", "Night Bus", "single", 30), ("Nadia Ferrow", "Copper Lanes", "single", -18),
    ]):
        release_id = f"demo-release-{index}"
        when = (date.today() + timedelta(days=days)).isoformat()
        releases.setdefault(key(artist), {"at": stamp, "releases": []})["releases"].append(
            {"id": release_id, "title": title, "type": kind, "date": when, "tracks": [title] if days <= 0 else []})
        covers[release_id] = "demo"
        _save(cover(f"{artist}|{title}"), art / "releases" / artwork._path("releases", release_id).name)
    for artist, *_ in ARTISTS:
        releases.setdefault(key(artist), {"at": stamp, "releases": []})
    (art / "releases.json").write_text(json.dumps({"artists": releases, "covers": covers, "tracks": {},
                                                   "fresh_at": stamp, "far": {"at": stamp, "artists": {}}}),
                                       encoding="utf-8")

    # Discover: invented artists and songs never played, each with the played ones it came from
    from playlist_tracker.music import recommend
    suggested = [("Lumen Fathoms", ["Juniper Static", "Brightwater Lab"], ["Undertow Choir", "Pale Lighthouse"]),
                 ("Corvid Motel", ["Kestrel Avenue"], ["Vacancy Sign", "Ice Machine"]),
                 ("Ada Silvermoon", ["Mira Okonkwo-Lind", "Ilse Marrow"], ["Prism Wires", "Velvet Circuit"]),
                 ("Harbor Lights Society", ["The Saltmarsh Choir"], ["Fog Bell", "Lantern Row"]),
                 ("Velocity Bloom", ["Polar Arcade"], ["Laser Orchard", "Arcade Sunrise"]),
                 ("June Calloway", ["Nadia Ferrow", "Orrin Vale"], ["Velvet Ferry", "Porch Light"])]
    artists = []
    for place, (name, because, top) in enumerate(suggested):
        _save(photo(name), artwork.artist_path(name))
        facts[key(name)] = {"id": "", "type": "Group", "area": None, "begin_area": None, "begin": "", "end": "",
                            "ended": False, "genres": [], "members": [], "genre_source": "wikidata"}
        artists.append({"name": name, "fans": 4000 - place * 500, "listeners": 4000 - place * 500, "key": key(name),
                        "score": 50.0 - place * 6, "because": because, "mbid": "",
                        "tracks": [{"title": title, "artist": name, "album": "", "link": ""} for title in top],
                        "shares": [[b, round(20.0 / (i + 1), 3)] for i, b in enumerate(because)]})
    songs = []
    for place, (artist, name, because) in enumerate([
        ("Lumen Fathoms", "Undertow Choir", ["Glass Orchard Lights"]), ("Corvid Motel", "Vacancy Sign", ["Neon Laundromat"]),
        ("Ada Silvermoon", "Prism Wires", ["Static Bloom", "Velour Ghost"]), ("Velocity Bloom", "Laser Orchard", ["Turbo Heart"]),
        ("June Calloway", "Velvet Ferry", ["Late Tram"]),
    ]):
        _save(cover(f"{artist}|{name}"), artwork.cover_path(artist, "", name))
        songs.append({"key": f"{key(artist)}|{key(name)}", "name": name, "artist": artist, "fans": 900 - place * 100,
                      "score": 0.05 - place * 0.005, "because": because,
                      "shares": [[b, round(3.0 / (i + 1), 3)] for i, b in enumerate(because)]})
    (art / "artist_info.json").write_text(json.dumps({"artists": facts, "areas": {}}), encoding="utf-8")
    (art / "discover.json").write_text(json.dumps({"at": stamp, "model": recommend.MODEL_VERSION, "complete": True,
                                                   "artists": artists, "new": songs, "known": []}), encoding="utf-8")
    print(f"Demo data in {FOLDER}")


if __name__ == "__main__":
    main()
