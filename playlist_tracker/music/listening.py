"""
Listening history: nowplaying.py records what the Spotify desktop app plays on this computer, without
the Spotify API, and stores the plays in listening.db. All statistics are counted from these plays.
"""

from __future__ import annotations

import re
import sqlite3
import threading
import uuid
from collections.abc import Callable, Iterator
from contextlib import contextmanager
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

from playlist_tracker.core.config import BASE_DIR, load_config

DB_PATH = BASE_DIR / "listening.db"
PERIODS = ("week", "month", "year", "all")
UTC_FORMAT = "%Y-%m-%dT%H:%M:%SZ"
SOURCE_LOCAL = "local"
SOURCE_SPOTIFY = "spotify"  # plays read from Spotify's recently played list by an earlier version
# Like Spotify, a track counts as played after 30 seconds
MIN_PLAY_MS = 30_000
# Sources record slightly different times for the same play (its start or end), so plays of the same
# track closer than its length plus this margin are matched
MATCH_MARGIN = timedelta(minutes=3)

SCHEMA = """
CREATE TABLE IF NOT EXISTS listens (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    played_at TEXT NOT NULL,
    source TEXT NOT NULL,
    artist TEXT, name TEXT, album TEXT,
    artist_key TEXT NOT NULL,
    track_key TEXT NOT NULL,
    ms_played INTEGER,
    uid TEXT,
    device TEXT,
    synced INTEGER NOT NULL DEFAULT 0,
    UNIQUE (source, played_at, track_key)
);
CREATE INDEX IF NOT EXISTS listens_time ON listens (played_at);
CREATE INDEX IF NOT EXISTS listens_track ON listens (track_key, played_at);
CREATE INDEX IF NOT EXISTS listens_artist ON listens (artist_key);
CREATE TABLE IF NOT EXISTS deleted_plays (
    uid TEXT PRIMARY KEY,
    synced INTEGER NOT NULL DEFAULT 0
);
"""

# The artists and songs the user asked not to count (a list of {kind: "artist" | "track", key, name}), kept with the
# synced settings so every device leaves out the same. Statistics read the plays through the counted view, which
# leaves them out. The plays stay recorded and listed, so taking one off the list counts it again.
IGNORED_KEY = "IGNORED"


def ignored() -> list[dict]:
    return [item for item in load_config().get(IGNORED_KEY) or []
            if isinstance(item, dict) and item.get("kind") in ("artist", "track") and item.get("key")]


# The edition note some apps add to the same album, "Meteora (Deluxe Edition)" on Apple Music and "(Bonus Edition)"
# on Spotify, the clean and explicit, expanded, extended, special and fan editions, and " - Single", left out so each
# app's edition counts as one album (as plainAlbum in the phone app). A remaster too, "Metallica (Remastered 2021)"
# and its "(Remastered Deluxe Box Set)". Other notes such as "20th Anniversary Edition" or "Live" stay.
_EDITION_NAME = (r"(?:(?:(?:super|extended)\s+)?(?:deluxe|bonus(?:\s+track)?|expanded|fan|clean|explicit|extended|special)"
                 r"(?:\s+(?:edition|version|tracks?|track\s+version))?"
                 r"|(?:\d{4}\s+)?remaster(?:ed)?(?:\s+(?:\d{4}|deluxe|super|box\s+set|edition|version))*)")
EDITION = re.compile(rf"\s*[(\[]\s*{_EDITION_NAME}\s*[)\]]\s*$|\s+-\s+(?:{_EDITION_NAME}|single|ep)\s*$",
                     re.IGNORECASE)


# An album a song is on again: a single counts under the original album before one of these
REISSUE = re.compile(r"anniversary|live|edition|remaster|greatest|hits|best of|collection|essentials|"
                     r"anthology|deluxe|version|soundtrack|the album", re.IGNORECASE)


def plain_album(album: str | None) -> str | None:
    """The album without its deluxe or bonus edition note."""
    if not album:
        return album
    return EDITION.sub("", album).strip() or album


# The notes an app adds to the same recording of a song: a remaster ("- Remastered 2021", "(2011 Remaster)",
# "- Remastered Version"), the single, album or US version, mono and stereo. Its plays count as one song and its page
# lists them as versions. Notes naming another recording (Live, Acoustic, a Remix, Demo, Instrumental) stay. Kept the
# same as plainTrack in the phone app, both tested by tests/track_names.json
_VERSION_NAME = (r"(?:(?:\d{4}\s+)?(?:digital(?:ly)?\s+)?remaster(?:ed)?(?:\s+(?:\d{4}|version|edition|mix))*"
                 r"|(?:single|album|us)\s+version|(?:mono|stereo)(?:\s+(?:version|mix))?)")
VERSION = re.compile(rf"\s*[(\[]\s*{_VERSION_NAME}\s*[)\]]\s*$|\s+-\s+{_VERSION_NAME}\s*$", re.IGNORECASE)


def plain_track(name: str | None) -> str | None:
    """The song's name without the version notes of the same recording: "Lacrymosa - Remastered 2026" is
    "Lacrymosa"."""
    if not name:
        return name
    plain = name
    for _ in range(3):
        shorter = VERSION.sub("", plain).strip()
        if shorter == plain:
            break
        plain = shorter
    return plain or name


def track_key(artist: str, name: str) -> str:
    """The key a song's plays are counted under: its artist and its name without version notes, folded."""
    return key(artist) + "|" + key(plain_track(name) or "")


def plain_track_key(stored: str) -> str:
    """A track key saved before version notes were left out ("evanescence|lacrymosa - remastered 2026", in the
    list of songs not counted) as it is counted now."""
    artist, _, name = stored.partition("|")
    return artist + "|" + key(plain_track(name) or "") if name else stored


def _capitals(name: str) -> bool:
    return name == name.upper() and name != name.lower()


def artist_names(spellings: list[tuple[str, str, int]]) -> dict[str, str]:
    """The one spelling of each artist written more than one way ([(artist_key, artist, plays)]): the most played
    one not all in capitals, so "LINKIN PARK" from Apple Music shows as the "Linkin Park" of its other plays."""
    found: dict[str, list[tuple[str, int]]] = {}
    for artist_key, artist, plays in spellings:
        found.setdefault(artist_key, []).append((artist, plays))
    return {artist_key: min(each, key=lambda s: (_capitals(s[0]), -s[1], s[0]))[0]
            for artist_key, each in found.items() if len(each) > 1}


def _title(name: str) -> str:
    """A track or album title without version notes, to compare (as artwork.same_title)."""
    return key(re.sub(r"\s*(\(.*?\)|\[.*?\])", "", name.split(" - ")[0]).strip() or name)


# A single may bring a few songs ("Lithium (Remastered 2026)" with Like You too): an album named after one of the
# artist's songs is taken for a single while no more of its songs than this were played
SINGLE_SONGS = 3


def album_moves(rows: list[tuple[str, str, str, str, str | None, int]],
                tracklist: Callable[[str, str], list[dict] | None]) -> tuple[dict[tuple[str, str], str], set[tuple[str, str]]]:
    """The album a single's plays count under ([(track_key, artist_key, artist, name, album, plays)] for each track
    and album it was played under), as the phone app's singlesInAlbums. A single is an album named after the song
    ("The Emptiness Machine"), or after another of the artist's songs with at most SINGLE_SONGS songs played, or no
    album at all (a video app). Its play counts under the album the same song was played under most, else under one
    of the artist's albums whose Deezer tracklist has it ("From Zero"), the originals before reissues. An album is
    its first artist's, so a collaboration's single finds the artist's album too. Returns {(track_key, album as
    stored): album} and the (artist, album) whose tracklist is not looked up yet."""
    def main(artist: str) -> str:
        return _credit_parts(artist)[0]

    songs: dict[str, set[str]] = {}
    album_songs: dict[tuple[str, str], set[str]] = {}
    for track_key, _, artist, name, album, _ in rows:
        songs.setdefault(key(main(artist)), set()).add(_title(name))
        album_songs.setdefault((key(main(artist)), plain_album(album or "") or ""), set()).add(_title(name))

    def single(artist: str, name: str, album: str) -> bool:
        if not album:
            return True
        title = _title(album)
        return title == _title(name) or (title in songs[key(main(artist))]
                                         and len(album_songs[(key(main(artist)), album)]) <= SINGLE_SONGS)

    track_albums: dict[str, dict[str, int]] = {}
    artist_albums: dict[str, dict[str, int]] = {}
    for track_key, _, artist, name, album, plays in rows:
        plain = plain_album(album or "") or ""
        if not single(artist, name, plain):
            each = track_albums.setdefault(track_key, {})
            each[plain] = each.get(plain, 0) + plays
            each = artist_albums.setdefault(key(main(artist)), {})
            each[plain] = each.get(plain, 0) + plays
    moves: dict[tuple[str, str], str] = {}
    unknown: set[tuple[str, str]] = set()
    for track_key, _, artist, name, album, _ in rows:
        plain = plain_album(album or "") or ""
        # A title track ("Disguise" on Disguise) is on an album other songs were played from
        if not single(artist, name, plain) or plain in artist_albums.get(key(main(artist)), {}):
            continue
        if track_key in track_albums:
            moves[(track_key, album or "")] = max(track_albums[track_key].items(), key=lambda a: (a[1], a[0]))[0]
            continue
        # The original albums before a reissue, live album or collection that has the song too
        for other, _ in sorted(artist_albums.get(key(main(artist)), {}).items(),
                               key=lambda a: (bool(REISSUE.search(a[0])), -a[1], a[0])):
            tracks = tracklist(main(artist), other)
            if tracks is None:
                unknown.add((main(artist), other))
            elif any(_title(t["title"]) == _title(name) for t in tracks):
                moves[(track_key, album or "")] = other
                break
    return moves, unknown


# The tracklists asked for once while this runs, so a single finds its album
_asked: set[tuple[str, str]] = set()
_asked_lock = threading.Lock()


def _look_up_tracklists(albums: set[tuple[str, str]]) -> None:
    from playlist_tracker.music import artwork
    with _asked_lock:
        albums = albums - _asked
        _asked.update(albums)
    if albums:
        threading.Thread(target=lambda: [artwork.fetch_tracklist(*each) for each in sorted(albums)],
                         name="tracklists", daemon=True).start()


# What _derived worked out last, with what it was worked out from: the plays change rarely, the window reads them
# many times a second (each statistic opens the database), and working it out again took most of each opening
_derived_cache: dict = {}
_derived_lock = threading.Lock()


def _derived(db: sqlite3.Connection, db_path: Path) -> dict:
    """The rows of the shown view's tables: each artist's one spelling (artist_names), the album each single's plays
    count under (album_moves, from the tracklists known) with the tracklists still to look up, and the first artist
    each album belongs to. Worked out again only when the plays or the tracklists known changed."""
    from playlist_tracker.music import artwork
    with artwork._tracklists_lock:
        known = len(artwork._load_tracklists())
    plays = db.execute("SELECT COUNT(*), MAX(id), TOTAL(LENGTH(artist) + LENGTH(name) + LENGTH(COALESCE(album, ''))) "
                       "FROM main.listens").fetchone()
    stamp = (str(db_path), tuple(plays), known)
    with _derived_lock:
        if _derived_cache.get("stamp") == stamp:
            return _derived_cache
    names = artist_names(
        db.execute("SELECT artist_key, artist, COUNT(*) FROM main.listens GROUP BY artist_key, artist").fetchall())
    rows = db.execute("SELECT track_key, artist_key, MAX(artist), MAX(name), album, COUNT(*) FROM main.listens "
                      "GROUP BY track_key, album").fetchall()
    moves, unknown = album_moves([tuple(r) for r in rows], artwork.cached_tracklist)
    # An album belongs to its first artist, so a collaboration's plays of it ("Motionless In White, Skylar Grey")
    # count with the artist's own
    firsts = {artist_key: _credit_parts(names.get(artist_key, artist))[0]
              for artist_key, artist in db.execute("SELECT artist_key, MAX(artist) FROM main.listens GROUP BY artist_key")}
    derived = {"stamp": stamp, "names": list(names.items()),
               "moves": [(track_key, album, moved) for (track_key, album), moved in moves.items()],
               "unknown": unknown,
               "album_artists": [(artist_key, names.get(key(first), first), key(first))
                                 for artist_key, first in firsts.items()]}
    with _derived_lock:
        _derived_cache.clear()
        _derived_cache.update(derived)
    return derived


def _counted(db: sqlite3.Connection, look_up: bool = False, db_path: Path = DB_PATH) -> None:
    """The views the window reads: shown, the plays with one spelling for each artist, albums without their edition
    note and singles under their albums, and counted, the statistics', without the artists and songs not counted too.
    The tracklists not known yet are looked up for the real plays only (look_up), not a test's."""
    db.create_function("plain_album", 1, plain_album, deterministic=True)
    db.create_function("plain_track", 1, plain_track, deterministic=True)
    derived = _derived(db, db_path)
    db.execute("CREATE TEMP TABLE IF NOT EXISTS names (artist_key TEXT PRIMARY KEY, artist TEXT NOT NULL)")
    db.execute("DELETE FROM temp.names")
    db.executemany("INSERT INTO temp.names VALUES (?, ?)", derived["names"])
    db.execute("CREATE TEMP TABLE IF NOT EXISTS moves (track_key TEXT NOT NULL, album TEXT NOT NULL, "
               "moved TEXT NOT NULL, PRIMARY KEY (track_key, album))")
    db.execute("DELETE FROM temp.moves")
    db.executemany("INSERT INTO temp.moves VALUES (?, ?, ?)", derived["moves"])
    if look_up:
        _look_up_tracklists(derived["unknown"])
    db.execute("CREATE TEMP TABLE IF NOT EXISTS album_artists (artist_key TEXT PRIMARY KEY, album_artist TEXT NOT NULL, "
               "album_artist_key TEXT NOT NULL)")
    db.execute("DELETE FROM temp.album_artists")
    db.executemany("INSERT INTO temp.album_artists VALUES (?, ?, ?)", derived["album_artists"])
    db.execute("CREATE TEMP TABLE IF NOT EXISTS ignored (kind TEXT NOT NULL, key TEXT NOT NULL)")
    db.execute("DELETE FROM temp.ignored")
    db.executemany("INSERT INTO temp.ignored VALUES (?, ?)",
                   [(item["kind"], plain_track_key(item["key"]) if item["kind"] == "track" else item["key"])
                    for item in ignored()])
    db.execute("CREATE TEMP VIEW IF NOT EXISTS shown AS SELECT l.id, l.played_at, l.source, "
               "COALESCE(n.artist, l.artist) AS artist, plain_track(l.name) AS name, "
               "COALESCE(m.moved, plain_album(l.album)) AS album, "
               "l.artist_key, l.track_key, l.ms_played, l.uid, l.device, l.synced, l.app, "
               "COALESCE(a.album_artist, l.artist) AS album_artist, "
               "COALESCE(a.album_artist_key, l.artist_key) AS album_artist_key, l.name AS full_name, "
               "l.album AS full_album "
               "FROM main.listens l LEFT JOIN temp.names n ON n.artist_key = l.artist_key "
               "LEFT JOIN temp.album_artists a ON a.artist_key = l.artist_key "
               "LEFT JOIN temp.moves m ON m.track_key = l.track_key AND m.album = COALESCE(l.album, '')")
    db.execute("CREATE TEMP VIEW IF NOT EXISTS counted AS SELECT * FROM temp.shown "
               "WHERE artist_key NOT IN (SELECT key FROM temp.ignored WHERE kind = 'artist') "
               "AND track_key NOT IN (SELECT key FROM temp.ignored WHERE kind = 'track')")


@contextmanager
def open_db(db_path: Path = DB_PATH) -> Iterator[sqlite3.Connection]:
    """A connection for a with block: committed at its end (rolled back on an error) and always closed.
    sqlite3's own with block does not close it, so the file stayed open until garbage collection."""
    db = sqlite3.connect(db_path)
    try:
        db.row_factory = sqlite3.Row
        db.executescript(SCHEMA)
        _migrate(db)
        _counted(db, look_up=Path(db_path) == DB_PATH, db_path=Path(db_path))
        with db:
            yield db
    finally:
        db.close()


def _migrate(db: sqlite3.Connection) -> None:
    _add_sync_columns(db)
    _move_spotify_plays(db)
    # The music app of a play (music/apps.py), unknown for those before, which were all Spotify's
    if "app" not in {row[1] for row in db.execute("PRAGMA table_info(listens)")}:
        db.execute("ALTER TABLE listens ADD COLUMN app TEXT")
    if db.execute("PRAGMA user_version").fetchone()[0] < KEYS_VERSION:
        _rekey_tracks(db)


# The version of the stored track keys: 1 leaves a remaster's or a single version's note out (track_key)
KEYS_VERSION = 1


def _rekey_tracks(db: sqlite3.Connection) -> None:
    """Store every play's track key as track_key makes it now, once. A play whose new key meets another of the same
    moment and source keeps its old one (OR IGNORE)."""
    changed = [(new, row_id) for row_id, artist, name, old in
               db.execute("SELECT id, artist, name, track_key FROM listens").fetchall()
               if (new := track_key(artist, name)) != old]
    db.executemany("UPDATE OR IGNORE listens SET track_key = ? WHERE id = ?", changed)
    db.execute(f"PRAGMA user_version = {KEYS_VERSION}")
    db.commit()


def _add_sync_columns(db: sqlite3.Connection) -> None:
    """Give plays stored before syncing an id that is the same on every device (uid), the device that recorded
    them (device, NULL for this computer) and whether they still have to be sent (synced)."""
    columns = {row[1] for row in db.execute("PRAGMA table_info(listens)")}
    if "uid" not in columns:
        db.execute("ALTER TABLE listens ADD COLUMN uid TEXT")
        db.execute("ALTER TABLE listens ADD COLUMN device TEXT")
        db.execute("ALTER TABLE listens ADD COLUMN synced INTEGER NOT NULL DEFAULT 0")
        db.executemany("UPDATE listens SET uid = ? WHERE id = ?",
                       [(str(uuid.uuid4()), row[0]) for row in db.execute("SELECT id FROM listens")])
        db.commit()
    db.execute("CREATE UNIQUE INDEX IF NOT EXISTS listens_uid ON listens (uid)")
    db.execute("CREATE INDEX IF NOT EXISTS listens_unsynced ON listens (synced) WHERE synced = 0")


def _move_spotify_plays(db: sqlite3.Connection) -> None:
    """Move plays stored by the earlier Spotify-only version into the listens table."""
    if not db.execute("SELECT 1 FROM sqlite_master WHERE name = 'plays'").fetchone():
        return
    for p in db.execute("SELECT * FROM plays").fetchall():
        first_artist = db.execute("SELECT artist_name FROM play_artists WHERE played_at = ? ORDER BY position",
                                  (p["played_at"],)).fetchone()
        _insert(db, {"played_at": p["played_at"], "artist": first_artist[0] if first_artist else p["artist"],
                     "name": p["name"], "album": p["album"], "ms_played": None,
                     "length_ms": p["duration_ms"]}, SOURCE_SPOTIFY)
    db.executescript("DROP TABLE plays; DROP TABLE play_artists; DROP TABLE IF EXISTS meta;")
    db.commit()


def key(text: str) -> str:
    return " ".join((text or "").casefold().split())


def name_variants(artist: str) -> list[str]:
    """Media controls sometimes list several artists in one name; the first is the main one."""
    first = re.split(r",|&| feat\.? | ft\.? | x ", artist, maxsplit=1, flags=re.IGNORECASE)[0].strip()
    return list(dict.fromkeys(name for name in (artist, first) if name))


# Collaborations list their artists with commas (or "feat."); an ampersand is left alone, as bands such as
# "Judge & Jury" or "Simon & Garfunkel" carry one in their name
_CREDIT_SEPARATORS = re.compile(r",| feat\.? | ft\.? ", flags=re.IGNORECASE)


def _credit_parts(artist: str) -> list[str]:
    return [part.strip() for part in _CREDIT_SEPARATORS.split(artist or "") if part.strip()] or [artist]


def known_artists(names) -> set[str]:
    """The keys of artists heard on their own or first in a collaboration: the others of a collaboration are
    credited only when they are among them."""
    return {key(_credit_parts(name)[0]) for name in names}


def credited(artist: str, known: set[str]) -> list[str]:
    """The artists one artist name credits: a collaboration such as "Şanışer, Sena Şener" goes to its first artist,
    and to its others too when they are known artists (known_artists) themselves."""
    parts = _credit_parts(artist)
    return [parts[0]] + [part for part in parts[1:] if key(part) in known]


def _artist_names(db: sqlite3.Connection) -> list[tuple[str, str]]:
    return [(r[0], r[1]) for r in db.execute("SELECT DISTINCT artist, artist_key FROM counted")]


def artist_keys(artist_key: str, db_path: Path = DB_PATH) -> list[str]:
    """The stored artist keys whose plays belong to an artist: its own and those of collaborations crediting it."""
    with open_db(db_path) as db:
        names = _artist_names(db)
    solo = known_artists(name for name, _ in names)
    found = {stored for name, stored in names
             if stored == artist_key or artist_key in {key(part) for part in credited(name, solo)}}
    return sorted(found) or [artist_key]


def artist_links(artist: str, db_path: Path = DB_PATH) -> list[dict]:
    """The artists of a track's artist line, each with the key of their page, or None for one without a page of
    their own (a collaboration's artist heard nowhere else)."""
    with open_db(db_path) as db:
        known = known_artists(name for name, _ in _artist_names(db))
    pages = {key(part) for part in credited(artist, known)}
    return [{"name": part, "key": key(part) if key(part) in pages else None} for part in _credit_parts(artist)]


def main_artist_key(artist_key: str, db_path: Path = DB_PATH) -> str:
    """The artist a stored artist key stands for: a collaboration's first artist, else the key itself."""
    with open_db(db_path) as db:
        names = _artist_names(db)
    known = known_artists(name for name, _ in names)
    for name, stored in names:
        if stored == artist_key:
            return key(credited(name, known)[0])
    return artist_key


def artist_name(artist_key: str, db_path: Path = DB_PATH) -> str | None:
    """An artist's name as written, also when it is only heard in collaborations."""
    with open_db(db_path) as db:
        names = _artist_names(db)
    solo = known_artists(name for name, _ in names)
    for name, stored in names:
        for part in credited(name, solo):
            if key(part) == artist_key:
                return part
    return None


def credited_artists(db_path: Path = DB_PATH) -> list[dict]:
    """Every artist with their plays, collaborations counted for each artist they credit, most played first."""
    with open_db(db_path) as db:
        rows = db.execute("SELECT artist, artist_key, track_key FROM counted").fetchall()
    solo = known_artists(r[0] for r in rows)
    artists: dict[str, dict] = {}
    for artist, _, track in rows:
        for part in credited(artist, solo):
            entry = artists.setdefault(key(part), {"key": key(part), "name": part, "plays": 0, "track_keys": set()})
            entry["plays"] += 1
            entry["track_keys"].add(track)
    result = [{"key": a["key"], "name": a["name"], "plays": a["plays"], "tracks": len(a["track_keys"])}
              for a in artists.values()]
    return sorted(result, key=lambda a: -a["plays"])


def _artist_where(artist_key: str | None, db_path: Path) -> tuple[str, tuple]:
    """The WHERE condition for an artist's plays (collaborations crediting them included), or all plays."""
    if artist_key is None:
        return "1", ()
    keys = artist_keys(artist_key, db_path)
    return f"artist_key IN ({', '.join('?' * len(keys))})", tuple(keys)


def to_utc(moment: datetime) -> str:
    return moment.astimezone(timezone.utc).strftime(UTC_FORMAT)


def from_utc(text: str) -> datetime:
    return datetime.strptime(text, UTC_FORMAT).replace(tzinfo=timezone.utc)


def _insert(db: sqlite3.Connection, play: dict, source: str) -> bool:
    """Store a play unless it is already recorded, by this or another source; return True if stored."""
    artist_key, song_key = key(play["artist"]), track_key(play["artist"], play["name"])
    moment = from_utc(play["played_at"])
    window = MATCH_MARGIN + timedelta(milliseconds=play.get("length_ms") or play.get("ms_played") or 0)
    duplicate = db.execute(
        "SELECT 1 FROM listens WHERE track_key = ? AND source != ? AND played_at BETWEEN ? AND ? LIMIT 1",
        (song_key, source, to_utc(moment - window), to_utc(moment + window))).fetchone()
    if duplicate:
        return False
    cursor = db.execute(
        "INSERT OR IGNORE INTO listens (played_at, source, artist, name, album, artist_key, track_key, ms_played, "
        "uid, device, synced, app) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        (play["played_at"], source, play["artist"], play["name"], play["album"], artist_key, song_key,
         play.get("ms_played"), play.get("uid") or str(uuid.uuid4()), play.get("device"),
         1 if play.get("device") else 0, play.get("app")))
    return cursor.rowcount > 0


def record_local(play: dict, db_path: Path = DB_PATH) -> int | None:
    """Store a play detected on this computer; return its id, or None if it is already recorded."""
    with open_db(db_path) as db:
        if _insert(db, {**play, "ms_played": play["ms"]}, SOURCE_LOCAL):
            return db.execute("SELECT last_insert_rowid()").fetchone()[0]
    return None


def update_local(play_id: int, ms_played: int, db_path: Path = DB_PATH) -> None:
    with open_db(db_path) as db:
        db.execute("UPDATE listens SET ms_played = ?, synced = 0 WHERE id = ?", (ms_played, play_id))


# Syncing between devices (see core/sync.py)

def unsynced(limit: int, db_path: Path = DB_PATH) -> list[dict]:
    """Plays recorded or changed since they were last sent."""
    with open_db(db_path) as db:
        return [dict(r) for r in db.execute(
            "SELECT uid, device, played_at, source, artist, name, album, ms_played, app FROM listens "
            "WHERE synced = 0 ORDER BY id LIMIT ?", (limit,))]


def unsynced_count(db_path: Path = DB_PATH) -> int:
    with open_db(db_path) as db:
        return db.execute("SELECT COUNT(*) FROM listens WHERE synced = 0").fetchone()[0]


def mark_synced(plays: list[dict], db_path: Path = DB_PATH) -> None:
    """Note plays as sent, unless their listening time changed in the meantime (then they go again)."""
    with open_db(db_path) as db:
        db.executemany("UPDATE listens SET synced = 1 WHERE uid = ? AND ms_played IS ?",
                       [(p["uid"], p["ms_played"]) for p in plays])


def all_uids(db_path: Path = DB_PATH) -> set[str]:
    """The ids of every play stored here, for comparing with the cloud."""
    with open_db(db_path) as db:
        return {r[0] for r in db.execute("SELECT uid FROM listens WHERE uid IS NOT NULL")}


def mark_unsynced(uids: set[str], db_path: Path = DB_PATH) -> None:
    """Plays the cloud turned out not to have: they go again with the next send."""
    with open_db(db_path) as db:
        db.executemany("UPDATE listens SET synced = 0 WHERE uid = ?", [(uid,) for uid in uids])


def mark_all_unsynced(db_path: Path = DB_PATH) -> None:
    """After logging out: every play goes to the next account logged in."""
    with open_db(db_path) as db:
        db.execute("UPDATE listens SET synced = 0")


def merge_remote(plays: list[dict], db_path: Path = DB_PATH) -> int:
    """Store plays recorded on other devices; return how many were new. A play already here keeps the longest
    listening time and takes the names the cloud has now, as a name mended there (a collaboration written with
    commas) must reach this computer too. A play deleted on another device (deleted_at) is deleted here too, and one deleted here does
    not come back."""
    added = 0
    with open_db(db_path) as db:
        for play in plays:
            if play.get("deleted_at"):
                db.execute("DELETE FROM listens WHERE uid = ?", (play["uid"],))
                db.execute("INSERT OR IGNORE INTO deleted_plays (uid, synced) VALUES (?, 1)", (play["uid"],))
                continue
            if db.execute("SELECT 1 FROM deleted_plays WHERE uid = ?", (play["uid"],)).fetchone():
                continue
            if db.execute("SELECT 1 FROM listens WHERE uid = ?", (play["uid"],)).fetchone():
                db.execute("UPDATE listens SET ms_played = MAX(COALESCE(ms_played, 0), ?) WHERE uid = ?",
                           (play["ms_played"] or 0, play["uid"]))
                if play.get("artist") and play.get("name"):
                    # OR IGNORE: a play of the new names at the same moment is already here, this one stays as it is
                    db.execute("UPDATE OR IGNORE listens SET artist = ?, name = ?, album = COALESCE(NULLIF(?, ''), album), "
                               "artist_key = ?, track_key = ? WHERE uid = ? AND (artist IS NOT ? OR name IS NOT ?)",
                               (play["artist"], play["name"], play.get("album") or "", key(play["artist"]),
                                track_key(play["artist"], play["name"]), play["uid"], play["artist"],
                                play["name"]))
            elif _insert(db, play, play["source"]):
                added += 1
    return added


def delete_play(uid: str, db_path: Path = DB_PATH) -> bool:
    """Delete a play here and note it, so the next sync deletes it on the other devices; True if it was here."""
    with open_db(db_path) as db:
        gone = db.execute("DELETE FROM listens WHERE uid = ?", (uid,)).rowcount > 0
        if gone:
            db.execute("INSERT OR REPLACE INTO deleted_plays (uid, synced) VALUES (?, 0)", (uid,))
    return gone


def unsent_deletions(limit: int, db_path: Path = DB_PATH) -> list[str]:
    with open_db(db_path) as db:
        return [row[0] for row in db.execute("SELECT uid FROM deleted_plays WHERE synced = 0 LIMIT ?", (limit,))]


def mark_deletions_sent(uids: list[str], db_path: Path = DB_PATH) -> None:
    with open_db(db_path) as db:
        db.executemany("UPDATE deleted_plays SET synced = 1 WHERE uid = ?", [(uid,) for uid in uids])


def first_play(db_path: Path = DB_PATH) -> datetime | None:
    with open_db(db_path) as db:
        first = db.execute("SELECT MIN(played_at) FROM counted").fetchone()[0]
    return from_utc(first).astimezone() if first else None


def devices(db_path: Path = DB_PATH) -> list[str]:
    """The other devices whose plays came here, by id (this computer's own plays have none)."""
    with open_db(db_path) as db:
        return [r[0] for r in db.execute("SELECT DISTINCT device FROM listens WHERE device IS NOT NULL")]


def device_plays(db_path: Path = DB_PATH) -> list[dict]:
    """The plays of each device, most first: device (None for this computer), whether they were recorded on a phone,
    how many and the last one's time."""
    with open_db(db_path) as db:
        rows = db.execute("SELECT device, MAX(source = 'android') AS phone, COUNT(*) AS plays, MAX(played_at) AS last "
                          "FROM listens GROUP BY device ORDER BY plays DESC").fetchall()
    return [{"device": r["device"], "phone": bool(r["phone"]), "plays": r["plays"], "last": r["last"]} for r in rows]


def device_days(days: int, now: datetime | None = None, db_path: Path = DB_PATH) -> dict[str | None, dict[str, int]]:
    """Each device's plays per local day ("2026-12-24") over the last days, by device (None for this computer)."""
    since = to_utc((now or datetime.now(timezone.utc)) - timedelta(days=days))
    found: dict[str | None, dict[str, int]] = {}
    with open_db(db_path) as db:
        for device, day, count in db.execute("SELECT device, date(played_at, 'localtime'), COUNT(*) FROM listens "
                                             "WHERE played_at >= ? GROUP BY 1, 2", (since,)):
            found.setdefault(device, {})[day] = count
    return found


def counts(db_path: Path = DB_PATH) -> dict[str, int]:
    with open_db(db_path) as db:
        return {r[0]: r[1] for r in db.execute("SELECT source, COUNT(*) FROM listens GROUP BY source")}


def recent_plays(limit: int = 200, db_path: Path = DB_PATH) -> list[dict]:
    with open_db(db_path) as db:
        return [dict(r) for r in db.execute("SELECT * FROM shown ORDER BY played_at DESC LIMIT ?", (limit,))]


RANGE = "range"


def picked_range(period: str) -> tuple[datetime, datetime] | None:
    """The local [start, end) of a range of days picked by hand, written "range:2026-11-04:2026-11-20" (both days
    in it); None for another period. Raises ValueError for a range that is not one."""
    if not period.startswith(RANGE + ":"):
        return None
    _, first, last = period.split(":")
    start = datetime.strptime(first, "%Y-%m-%d").astimezone()
    end = datetime.strptime(last, "%Y-%m-%d").astimezone() + timedelta(days=1)
    if end <= start:
        raise ValueError(period)
    return start, end


def period_kind(period: str) -> str:
    """The period's kind, "range" for one picked by hand"""
    return RANGE if period.startswith(RANGE + ":") else period


def valid_period(period: str) -> bool:
    try:
        return period in PERIODS or picked_range(period) is not None
    except ValueError:
        return False


def period_range(period: str, offset: int = 0, now: datetime | None = None) -> tuple[datetime, datetime]:
    """Return the local [start, end) of the current week/month/year, or `offset` periods back from it; for a range
    picked by hand its days, or as many days just before it `offset` times back."""
    if picked := picked_range(period):
        start, end = picked
        back = (end.date() - start.date()).days * offset
        return (datetime.combine(start.date() - timedelta(days=back), datetime.min.time()).astimezone(),
                datetime.combine(end.date() - timedelta(days=back), datetime.min.time()).astimezone())
    now = (now or datetime.now()).astimezone()
    day = now.replace(hour=0, minute=0, second=0, microsecond=0)
    if period == "week":
        start = day - timedelta(days=day.weekday()) - timedelta(weeks=offset)
        return start, start + timedelta(weeks=1)
    if period == "month":
        index = day.year * 12 + day.month - 1 - offset
        start = day.replace(year=index // 12, month=index % 12 + 1, day=1)
        index += 1
        return start, start.replace(year=index // 12, month=index % 12 + 1)
    if period == "year":
        start = day.replace(year=day.year - offset, month=1, day=1)
        return start, start.replace(year=start.year + 1)
    return datetime(2000, 1, 1).astimezone(), now + timedelta(days=1)


def _range(start: datetime, end: datetime) -> tuple[str, str]:
    return to_utc(start), to_utc(end)


def _credited_count(names, known: set[str]) -> int:
    """How many different artists some artist names credit, a collaboration counting for its artists."""
    return len({key(part) for name in names for part in credited(name, known)})


def summary(start: datetime, end: datetime, db_path: Path = DB_PATH) -> dict:
    with open_db(db_path) as db:
        row = dict(db.execute(
            "SELECT COUNT(*) AS plays, COALESCE(SUM(ms_played), 0) / 60000 AS minutes, "
            "COUNT(DISTINCT track_key) AS tracks "
            "FROM counted WHERE played_at >= ? AND played_at < ?", _range(start, end)).fetchone())
        known = known_artists(name for name, _ in _artist_names(db))
        names = [r[0] for r in db.execute("SELECT DISTINCT artist FROM counted WHERE played_at >= ? AND played_at < ?",
                                          _range(start, end))]
    row["artists"] = _credited_count(names, known)
    return row


def summary_by(start: datetime, end: datetime, bucket: str, db_path: Path = DB_PATH) -> dict[str, dict]:
    """summary() per local day ('%Y-%m-%d'), month ('%Y-%m') or year ('%Y')."""
    pattern = {"day": "%Y-%m-%d", "month": "%Y-%m", "year": "%Y"}[bucket]
    with open_db(db_path) as db:
        buckets = {r["bucket"]: {name: r[name] for name in ("plays", "minutes", "tracks")}
                   for r in db.execute(
            "SELECT strftime(?, played_at, 'localtime') AS bucket, COUNT(*) AS plays, "
            "COALESCE(SUM(ms_played), 0) / 60000 AS minutes, COUNT(DISTINCT track_key) AS tracks "
            "FROM counted WHERE played_at >= ? AND played_at < ? GROUP BY bucket", (pattern, *_range(start, end)))}
        known = known_artists(name for name, _ in _artist_names(db))
        names: dict[str, set[str]] = {}
        for bucket, artist in db.execute(
                "SELECT DISTINCT strftime(?, played_at, 'localtime'), artist FROM counted "
                "WHERE played_at >= ? AND played_at < ?", (pattern, *_range(start, end))):
            names.setdefault(bucket, set()).add(artist)
    for bucket, values in buckets.items():
        values["artists"] = _credited_count(names.get(bucket, ()), known)
    return buckets


def top_tracks(start: datetime, end: datetime, limit: int = 10, artist_key: str | None = None,
               album: str | None = None, db_path: Path = DB_PATH) -> list[dict]:
    """Most played tracks of the period, optionally of one artist or one album (an album_key) only."""
    where, params = _filter(ALBUM, album) if album else _artist_where(artist_key, db_path)
    with open_db(db_path) as db:
        return [dict(r) for r in db.execute(
            "SELECT track_key AS key, MAX(name) AS name, MAX(artist) AS artist, MAX(album) AS album, "
            "COUNT(*) AS plays, COALESCE(SUM(ms_played), 0) / 60000 AS minutes, MAX(played_at) AS last_played "
            f"FROM counted WHERE played_at >= ? AND played_at < ? AND {where} "
            "GROUP BY track_key ORDER BY plays DESC, SUM(ms_played) DESC, last_played DESC LIMIT ?",
            (*_range(start, end), *params, limit))]


def rank_history(key: str, ends: list[datetime], db_path: Path = DB_PATH) -> list[tuple[int, int, int] | None]:
    """The track's place among all tracks, how many tracks there were and its own plays, counting the plays before
    each of the moments in ends (in order), ranked as top_tracks ranks them; None before its first play."""
    with open_db(db_path) as db:
        rows = db.execute("SELECT track_key, played_at, COALESCE(ms_played, 0) FROM counted ORDER BY played_at").fetchall()
    # Per track: plays, milliseconds and last play so far, compared as top_tracks orders them
    tallies: dict[str, list] = {}
    places: list[tuple[int, int, int] | None] = []
    index = 0
    for end in ends:
        until = to_utc(end)
        while index < len(rows) and rows[index][1] < until:
            track, played_at, ms = rows[index]
            tally = tallies.setdefault(track, [0, 0, ""])
            tally[0] += 1
            tally[1] += ms
            tally[2] = played_at
            index += 1
        mine = tallies.get(key)
        if mine is None:
            places.append(None)
            continue
        ahead = sum(1 for tally in tallies.values() if tally > mine)
        places.append((ahead + 1, len(tallies), mine[0]))
    return places


def top_albums(start: datetime, end: datetime, limit: int = 10, artist_key: str | None = None,
               db_path: Path = DB_PATH) -> list[dict]:
    """Most played albums of the period, optionally of one artist only; plays without an album name are left out."""
    where, params = _artist_where(artist_key, db_path)
    with open_db(db_path) as db:
        return [dict(r) for r in db.execute(
            "SELECT album_artist_key AS artist_key, LOWER(album) AS album_lower, MAX(album_artist) AS artist, "
            "MAX(album) AS album, "
            "MAX(name) AS name, COUNT(*) AS plays, COALESCE(SUM(ms_played), 0) / 60000 AS minutes, "
            "MAX(played_at) AS last_played "
            "FROM counted WHERE played_at >= ? AND played_at < ? AND COALESCE(album, '') != '' "
            f"AND {where} "
            "GROUP BY album_artist_key, LOWER(album) ORDER BY plays DESC, SUM(ms_played) DESC, last_played DESC LIMIT ?",
            (*_range(start, end), *params, limit))]


def top_artists(start: datetime, end: datetime, limit: int = 10, db_path: Path = DB_PATH) -> list[dict]:
    """Most played artists of the period (all of them for a negative limit); a collaboration counts for the artists
    it credits (credited), not as an artist of its own."""
    with open_db(db_path) as db:
        solo = known_artists(name for name, _ in _artist_names(db))
        rows = db.execute("SELECT artist, track_key, COALESCE(ms_played, 0), played_at FROM counted "
                          "WHERE played_at >= ? AND played_at < ?", _range(start, end)).fetchall()
    artists: dict[str, dict] = {}
    for artist, track, ms, played_at in rows:
        for part in credited(artist, solo):
            entry = artists.setdefault(key(part), {"key": key(part), "name": part, "plays": 0, "ms": 0, "last": "",
                                                   "track_keys": set()})
            entry["plays"] += 1
            entry["ms"] += ms
            entry["last"] = max(entry["last"], played_at)
            entry["track_keys"].add(track)
    ordered = sorted(artists.values(), key=lambda a: (a["plays"], a["ms"], a["last"]), reverse=True)
    return [{"key": a["key"], "name": a["name"], "plays": a["plays"], "tracks": len(a["track_keys"]),
             "minutes": a["ms"] // 60000} for a in (ordered if limit < 0 else ordered[:limit])]


def first_in(start: datetime, end: datetime, track_key: str | None = None, db_path: Path = DB_PATH) -> str | None:
    """The time of the period's first play, or of one track's first play in it."""
    where, params = ("track_key = ?", (track_key,)) if track_key else ("1", ())
    with open_db(db_path) as db:
        row = db.execute(f"SELECT MIN(played_at) FROM counted WHERE played_at >= ? AND played_at < ? AND {where}",
                         (*_range(start, end), *params)).fetchone()
    return row[0] if row else None


def running_totals(start: datetime, end: datetime, keys: list[str], buckets: list[str], bucket: str,
                   db_path: Path = DB_PATH) -> dict[str, list[int]]:
    """Each artist's plays up to the end of each local day ('%Y-%m-%d') or month ('%Y-%m') of the period, a
    collaboration counting for the artists it credits (as top_artists)."""
    pattern = "%Y-%m-%d" if bucket == "day" else "%Y-%m"
    with open_db(db_path) as db:
        solo = known_artists(name for name, _ in _artist_names(db))
        rows = db.execute("SELECT artist, played_at FROM counted WHERE played_at >= ? AND played_at < ?",
                          _range(start, end)).fetchall()
    per = {k: dict.fromkeys(buckets, 0) for k in keys}
    for artist, played_at in rows:
        when = from_utc(played_at).astimezone().strftime(pattern)
        for part in credited(artist, solo):
            counts = per.get(key(part))
            if counts is not None and when in counts:
                counts[when] += 1
    totals = {}
    for k in keys:
        running = 0
        totals[k] = [running := running + per[k][when] for when in buckets]
    return totals


def _first_heard(start: datetime, end: datetime, column: str, fields: str, db_path: Path) -> list[dict]:
    """Tracks or artists whose very first recorded play falls in the period, most played first."""
    with open_db(db_path) as db:
        return [dict(r) for r in db.execute(
            f"WITH firsts AS (SELECT {column} AS key, MIN(played_at) AS first_played FROM counted GROUP BY {column}) "
            f"SELECT l.{column} AS key, {fields}, COUNT(*) AS plays, "
            "COALESCE(SUM(l.ms_played), 0) / 60000 AS minutes, MIN(f.first_played) AS first_played "
            f"FROM counted l JOIN firsts f ON f.key = l.{column} "
            "WHERE f.first_played >= ? AND f.first_played < ? AND l.played_at >= ? AND l.played_at < ? "
            f"GROUP BY l.{column} ORDER BY plays DESC, SUM(l.ms_played) DESC, first_played DESC", _range(start, end) * 2)]


def new_tracks(start: datetime, end: datetime, db_path: Path = DB_PATH) -> list[dict]:
    return _first_heard(start, end, "track_key",
                        "MAX(l.name) AS name, MAX(l.artist) AS artist, MAX(l.album) AS album", db_path)


def new_artists(start: datetime, end: datetime, db_path: Path = DB_PATH) -> list[dict]:
    """Artists whose very first recorded play falls in the period, most played in it first; a collaboration counts
    for the artists it credits (credited), not as an artist of its own."""
    with open_db(db_path) as db:
        rows = db.execute("SELECT artist, track_key, COALESCE(ms_played, 0), played_at FROM counted").fetchall()
    known = known_artists(r[0] for r in rows)
    since, until = _range(start, end)
    firsts: dict[str, str] = {}
    inside: dict[str, dict] = {}
    for artist, track, ms, played_at in rows:
        for part in credited(artist, known):
            k = key(part)
            firsts[k] = min(firsts.get(k, played_at), played_at)
            if since <= played_at < until:
                entry = inside.setdefault(k, {"key": k, "name": part, "plays": 0, "ms": 0, "track_keys": set()})
                entry["plays"] += 1
                entry["ms"] += ms
                entry["track_keys"].add(track)
    found = [{"key": k, "name": e["name"], "tracks": len(e["track_keys"]), "plays": e["plays"],
              "minutes": e["ms"] // 60000, "first_played": firsts[k], "ms": e["ms"]}
             for k, e in inside.items() if since <= firsts[k] < until]
    found.sort(key=lambda a: (a["plays"], a["ms"], a["first_played"]), reverse=True)
    for artist in found:
        del artist["ms"]
    return found


def forgotten(days: int = 30, min_plays: int = 3, limit: int = 10, now: datetime | None = None,
              since: datetime | None = None, db_path: Path = DB_PATH) -> list[dict]:
    """Tracks played at least `min_plays` times but not once in the last `days` days, most played first; with
    since, counting only the plays from then on."""
    lately = to_utc((now or datetime.now()).astimezone() - timedelta(days=days))
    first = to_utc(since) if since else ""
    with open_db(db_path) as db:
        return [dict(r) for r in db.execute(
            "SELECT track_key AS key, MAX(name) AS name, MAX(artist) AS artist, MAX(album) AS album, "
            "COUNT(*) AS plays, COALESCE(SUM(ms_played), 0) / 60000 AS minutes, MAX(played_at) AS last_played "
            "FROM counted WHERE played_at >= ? GROUP BY track_key HAVING plays >= ? AND last_played < ? "
            "ORDER BY plays DESC, SUM(ms_played) DESC, last_played DESC LIMIT ?", (first, min_plays, lately, limit))]


def diversity(start: datetime, end: datetime, db_path: Path = DB_PATH) -> dict:
    """How varied the period's listening was: its plays, different tracks and artists, the plays of its five
    most played artists, and the plays of tracks heard for the first time ever in it."""
    period = _range(start, end)
    with open_db(db_path) as db:
        row = dict(db.execute(
            "SELECT COUNT(*) AS plays, COUNT(DISTINCT track_key) AS tracks "
            "FROM counted WHERE played_at >= ? AND played_at < ?", period).fetchone())
        row["new"] = db.execute(
            "WITH firsts AS (SELECT track_key, MIN(played_at) AS first_played FROM counted GROUP BY track_key) "
            "SELECT COUNT(*) FROM counted l JOIN firsts f USING (track_key) "
            "WHERE l.played_at >= ? AND l.played_at < ? AND f.first_played >= ? AND f.first_played < ?",
            period * 2).fetchone()[0]
    # Artists as the rankings count them, a collaboration for the artists it credits
    row["artists"] = summary(start, end, db_path)["artists"]
    row["top5"] = sum(a["plays"] for a in top_artists(start, end, 5, db_path))
    return row


def artist_days(start: datetime, end: datetime, db_path: Path = DB_PATH) -> list[tuple[str, str, int]]:
    """Plays per local day ('%Y-%m-%d') and artist in the period: (day, artist_key, plays)."""
    with open_db(db_path) as db:
        return [tuple(r) for r in db.execute(
            "SELECT strftime('%Y-%m-%d', played_at, 'localtime') AS day, artist_key, COUNT(*) FROM counted "
            "WHERE played_at >= ? AND played_at < ? GROUP BY day, artist_key ORDER BY day", _range(start, end))]


# Counts worth marking: of all plays, of one artist's plays and of one track's plays
TOTAL_STEPS = (100, 250, 500, 1000, 2500, 5000, 10_000, 25_000, 50_000, 100_000)
ARTIST_STEPS = (10, 25, 50, 100, 250, 500, 1000)
TRACK_STEPS = (10, 25, 50, 100, 250)
# The day an artist was first heard is a milestone once the artist has this many plays
MET_PLAYS = ARTIST_STEPS[0]
_milestones: dict = {}


def milestones(db_path: Path = DB_PATH) -> list[dict]:
    """Every milestone so far, newest first: the 100th play, an artist's 25th play, a track's 10th play, the day
    an artist who now has MET_PLAYS plays was first heard, and the start of recording. Each has kind ("total",
    "artist", "track", "met", "start"), at (UTC text), count, and for artists and tracks name, artist, key."""
    with open_db(db_path) as db:
        signature = (str(db_path), *db.execute("SELECT COUNT(*), MAX(id) FROM counted").fetchone())
        cached = _milestones.get(str(db_path))
        # Worked out again only when plays were added or changed
        if cached and cached[0] == signature:
            return cached[1]
        rows = db.execute("SELECT played_at, artist_key, artist, track_key, name FROM counted ORDER BY played_at").fetchall()
    found: list[dict] = []
    if rows:
        found.append({"kind": "start", "at": rows[0]["played_at"], "count": 0})
    artist_plays: dict[str, int] = {}
    track_plays: dict[str, int] = {}
    first_heard: dict[str, dict] = {}
    for index, row in enumerate(rows, start=1):
        if index in TOTAL_STEPS:
            found.append({"kind": "total", "at": row["played_at"], "count": index})
        artist = artist_plays[row["artist_key"]] = artist_plays.get(row["artist_key"], 0) + 1
        if artist == 1:
            first_heard[row["artist_key"]] = row
        if artist in ARTIST_STEPS:
            found.append({"kind": "artist", "at": row["played_at"], "count": artist, "name": row["artist"],
                          "key": row["artist_key"]})
        track = track_plays[row["track_key"]] = track_plays.get(row["track_key"], 0) + 1
        if track in TRACK_STEPS:
            found.append({"kind": "track", "at": row["played_at"], "count": track, "name": row["name"],
                          "artist": row["artist"], "key": row["track_key"]})
    for artist_key, row in first_heard.items():
        if artist_plays[artist_key] >= MET_PLAYS:
            found.append({"kind": "met", "at": row["played_at"], "count": artist_plays[artist_key],
                          "name": row["artist"], "key": artist_key})
    found.sort(key=lambda milestone: milestone["at"], reverse=True)
    _milestones[str(db_path)] = (signature, found)
    return found


def next_total_step(db_path: Path = DB_PATH) -> tuple[int, int] | None:
    """The next count of all plays worth marking and how many plays are left to it."""
    plays = summary(datetime(2000, 1, 1).astimezone(), datetime.now().astimezone() + timedelta(days=1),
                    db_path)["plays"]
    step = next((step for step in TOTAL_STEPS if step > plays), None)
    return (step, step - plays) if step else None


def plays_without_length(db_path: Path = DB_PATH) -> list[dict]:
    """Tracks with plays stored without a listening time (by an earlier version), with the longest
    time recorded for the same track, if any."""
    with open_db(db_path) as db:
        return [dict(r) for r in db.execute(
            "SELECT track_key AS key, MAX(artist) AS artist, MAX(name) AS name, "
            "(SELECT MAX(ms_played) FROM listens o WHERE o.track_key = l.track_key) AS known_ms "
            "FROM listens l WHERE ms_played IS NULL GROUP BY track_key")]


def set_missing_length(track_key: str, ms: int, db_path: Path = DB_PATH) -> None:
    """Give the plays of a track stored without a listening time the track's length (0: unknown)."""
    with open_db(db_path) as db:
        db.execute("UPDATE listens SET ms_played = ?, synced = 0 WHERE track_key = ? AND ms_played IS NULL",
                   (ms, track_key))


def heard_before(moment: datetime, column: str, db_path: Path = DB_PATH) -> set[str]:
    """Tracks or artists ("track_key" / "artist_key") with a play before the moment."""
    _check_column(column)
    with open_db(db_path) as db:
        return {row[0] for row in db.execute(f"SELECT DISTINCT {column} FROM counted WHERE played_at < ?",
                                             (to_utc(moment),))}


def ranks(start: datetime, end: datetime, column: str, db_path: Path = DB_PATH) -> dict[str, int]:
    """Rank (1 = most played) of every track or artist played in the period, ordered like top_tracks/top_artists.

    column: "track_key" or "artist_key".
    """
    _check_column(column)
    with open_db(db_path) as db:
        rows = db.execute(
            f"SELECT {column} FROM counted WHERE played_at >= ? AND played_at < ? "
            f"GROUP BY {column} ORDER BY COUNT(*) DESC, SUM(ms_played) DESC, MAX(played_at) DESC", _range(start, end))
        return {row[0]: index for index, row in enumerate(rows, start=1)}


def timeline(start: datetime, end: datetime, bucket: str, column: str | None = None, key: str | None = None,
             db_path: Path = DB_PATH) -> dict[str, int]:
    """Plays per local day ('%Y-%m-%d') or month ('%Y-%m'), optionally of one track, artist or album."""
    pattern = "%Y-%m-%d" if bucket == "day" else "%Y-%m"
    where, params = _filter(column, key, db_path) if column else ("1", ())
    with open_db(db_path) as db:
        return {r[0]: r[1] for r in db.execute(
            "SELECT strftime(?, played_at, 'localtime') AS bucket, COUNT(*) FROM counted "
            f"WHERE played_at >= ? AND played_at < ? AND {where} GROUP BY bucket",
            (pattern, *_range(start, end), *params))}


def _check_column(column: str) -> None:
    if column not in ("track_key", "artist_key"):
        raise ValueError(column)


# The "column" of an album for detail() and timeline(); its key comes from album_key()
ALBUM = "album"
_ALBUM_SEPARATOR = "\x1f"


def album_key(artist_key: str, album_lower: str) -> str:
    """The key of an album: its artist and its name as SQLite's LOWER() writes it (see top_albums)."""
    return f"{artist_key}{_ALBUM_SEPARATOR}{album_lower}"


def _filter(column: str, key: str, db_path: Path = DB_PATH) -> tuple[str, tuple]:
    """The WHERE condition picking the plays of one track, artist or album."""
    if column == ALBUM:
        artist_key, album = key.split(_ALBUM_SEPARATOR, 1)
        return "album_artist_key = ? AND LOWER(album) = ?", (artist_key, album)
    _check_column(column)
    if column == "artist_key":
        return _artist_where(key, db_path)
    return f"{column} = ?", (key,)


def detail(column: str, key: str, db_path: Path = DB_PATH) -> dict | None:
    """All time totals of one track (column "track_key"), artist ("artist_key") or album (ALBUM)."""
    where, params = _filter(column, key, db_path)
    # An album's artist is its first one (album_artists)
    artist = "album_artist" if column == ALBUM else "artist"
    with open_db(db_path) as db:
        row = db.execute(
            f"SELECT MAX(name) AS name, MAX({artist}) AS artist, MAX(album) AS album, MAX({artist}_key) AS artist_key, "
            "LOWER(MAX(album)) AS album_lower, MAX(album_artist) AS album_artist, "
            "MAX(album_artist_key) AS album_artist_key, "
            "COUNT(*) AS plays, COALESCE(SUM(ms_played), 0) / 60000 AS minutes, COUNT(DISTINCT track_key) AS tracks, "
            "MIN(played_at) AS first_played, MAX(played_at) AS last_played "
            f"FROM counted WHERE {where}", params).fetchone()
    return dict(row) if row and row["plays"] else None


def versions(track_key: str, db_path: Path = DB_PATH) -> list[dict]:
    """The names one song was played under (plain_track counts them as one), the most played first, each with the
    album it was played on most and its plays. Empty for a song heard under one name only."""
    with open_db(db_path) as db:
        rows = db.execute("SELECT full_name AS name, COUNT(*) AS plays FROM counted WHERE track_key = ? "
                          "GROUP BY full_name ORDER BY plays DESC, full_name", (track_key,)).fetchall()
        if len(rows) < 2:
            return []
        found = []
        for row in rows:
            album = db.execute("SELECT full_album FROM counted WHERE track_key = ? AND full_name = ? "
                               "GROUP BY full_album ORDER BY COUNT(*) DESC LIMIT 1", (track_key, row["name"])).fetchone()
            found.append({"name": row["name"], "album": (album[0] if album else None) or "", "plays": row["plays"]})
    return found


def version_note(name: str) -> str:
    """What a version's name adds to the song's: "Remastered 2026" of "Lacrymosa - Remastered 2026", empty for the
    plain name."""
    plain = plain_track(name) or name
    return name[len(plain):].strip(" -()[]") if name.startswith(plain) else name


def artist_titles(artist_key: str, db_path: Path = DB_PATH) -> set[str]:
    """The album and track names heard from one artist."""
    with open_db(db_path) as db:
        where, params = _artist_where(artist_key, db_path)
        rows = db.execute(f"SELECT DISTINCT album, name FROM counted WHERE {where}", params).fetchall()
    return {title for row in rows for title in row if title}


def hours(start: datetime, end: datetime, column: str | None = None, key: str | None = None,
          db_path: Path = DB_PATH) -> list[int]:
    """Plays per local hour of the day, 0-23, optionally of one track, artist or album."""
    where, params = _filter(column, key, db_path) if column else ("1", ())
    counts_by_hour = [0] * 24
    with open_db(db_path) as db:
        for hour, count in db.execute(
                "SELECT CAST(strftime('%H', played_at, 'localtime') AS INTEGER), COUNT(*) FROM counted "
                f"WHERE played_at >= ? AND played_at < ? AND {where} GROUP BY 1", (*_range(start, end), *params)):
            counts_by_hour[hour] = count
    return counts_by_hour


# The days in a row at which a streak earns its next title, as the phone's streakLevels
STREAK_LEVELS = [3, 7, 14, 21, 30, 50, 100, 365]


def streak_level(days: int) -> int:
    """The level a run of days has reached, 0 before the first."""
    return sum(1 for step in STREAK_LEVELS if days >= step)


def streak_place(days: int) -> float:
    """Where a run of days stands on the ladder of levels, counted in stops, as the phone's streakPlace."""
    level = streak_level(days)
    if level == 0:
        return 0.0
    if level == len(STREAK_LEVELS):
        return len(STREAK_LEVELS) - 1.0
    start = STREAK_LEVELS[level - 1]
    return level - 1 + (days - start) / (STREAK_LEVELS[level] - start)


def streak_next_level(days: int) -> int | None:
    """The days at which the next level comes, or None at the highest."""
    return next((step for step in STREAK_LEVELS if step > days), None)


def current_run(days: set[date], today: date) -> tuple[int, bool, date | None]:
    """The run of days going on now (up to today, or up to yesterday while today is not among them yet): its
    length, whether today is in it, and its first day."""
    played = today in days
    day = today if played else today - timedelta(days=1)
    current = 0
    while day in days:
        current += 1
        day -= timedelta(days=1)
    return current, played, (day + timedelta(days=1) if current else None)


def days_with_artists(db_path: Path = DB_PATH) -> list[tuple[date, str]]:
    """Each local day with each artist played on it, for runs of one genre."""
    with open_db(db_path) as db:
        return [(date.fromisoformat(r[0]), r[1]) for r in db.execute(
            "SELECT DISTINCT date(played_at, 'localtime'), artist_key FROM counted") if r[0]]


def streak(today: date | None = None, db_path: Path = DB_PATH) -> dict:
    """Days in a row with at least one play, as the phone's streakOf: current (up to today, or up to yesterday
    while today has no play yet), today (today has a play), longest, before (the longest run that ended before the
    current one began), start (the current run's first day) and recent (the last 14 days, oldest first)."""
    today = today or datetime.now().date()
    with open_db(db_path) as db:
        days = {date.fromisoformat(r[0]) for r in db.execute(
            "SELECT DISTINCT date(played_at, 'localtime') FROM counted") if r[0]}
    current, played, start = current_run(days, today)
    longest = before = run = 0
    last = None
    for day in sorted(days):
        run = run + 1 if last is not None and day == last + timedelta(days=1) else 1
        last = day
        longest = max(longest, run)
        if start is None or day < start:
            before = max(before, run)
    return {"current": current, "today": played, "longest": longest, "before": before, "start": start,
            "recent": [today - timedelta(days=back) in days for back in range(13, -1, -1)]}


def streak_special(streak: dict) -> str | None:
    """"record" the day the current run first beats every earlier one, "level_up" the day it earns its next title,
    else None."""
    if not streak["today"]:
        return None
    current = streak["current"]
    if streak["before"] >= 3 and current == streak["before"] + 1:
        return "record"
    if current in STREAK_LEVELS:
        return "level_up"
    return None
