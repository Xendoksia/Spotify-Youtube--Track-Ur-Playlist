"""The account's own data to take away, as the phone's data/account_data.dart: everything the server keeps for the user
in data.json and the plays in plays.csv, both in one ZIP file saved where the person chooses (KVKK's and GDPR's
right to take one's data). The account's deletion is in api/account.py, as it ends the session like a logout."""

import csv
import io
import json
import zipfile
from datetime import datetime, timezone
from pathlib import Path

from playlist_tracker.core import account
from playlist_tracker.core.errors import TrackerError
from playlist_tracker.core.i18n import t

# The tables a user reads their own rows of, each with the column that holds the user (as the phone's exportTables)
TABLES = {
    "plays": "user_id",
    "settings": "user_id",
    "song_years": "user_id",
    "entitlements": "user_id",
    "purchases": "user_id",
    "profiles": "user_id",
    "social_snapshots": "user_id",
    "now_playing": "user_id",
    "blocks": "blocker",
    "consents": "user_id",
    "tracked_playlists": "user_id",
    "playlist_events": "user_id",
}
# What a purchase row holds that is the store's secret, left out of the copy
SECRET = {"token", "raw"}
PAGE = 1000
PLAY_COLUMNS = ("played_at", "artist", "name", "album", "ms_played", "source", "device_name")


def _rows(client, table: str, column: str, user_id: str) -> list[dict]:
    rows: list[dict] = []
    while True:
        batch = client.rest("GET", f"{table}?{column}=eq.{user_id}&select=*&limit={PAGE}&offset={len(rows)}") or []
        rows += batch
        if len(batch) < PAGE:
            return rows


def collect(client, user: dict, now: datetime | None = None) -> dict:
    """Everything the server keeps for the user, as data.json holds it."""
    tables = {table: [{key: value for key, value in row.items() if key not in SECRET}
                      for row in _rows(client, table, column, user["id"])]
              for table, column in TABLES.items()}
    # Friendships and reactions hold two people: the user's side of each
    tables["friendships"] = client.rest(
        "GET", f"friendships?or=(user_a.eq.{user['id']},user_b.eq.{user['id']})"
               "&select=user_a,user_b,requested_by,status,created_at,accepted_at") or []
    tables["reactions"] = client.rest(
        "GET", f"reactions?or=(from_user.eq.{user['id']},to_user.eq.{user['id']})&select=*") or []
    return {
        "app": "Songlog",
        "exported_at": (now or datetime.now(timezone.utc)).isoformat(),
        "account": {key: user.get(key) for key in ("id", "email", "name", "created_at")},
        "tables": tables,
    }


def plays_csv(plays: list[dict]) -> str:
    out = io.StringIO()
    writer = csv.writer(out)
    writer.writerow(PLAY_COLUMNS)
    for play in sorted(plays, key=lambda row: row.get("played_at") or ""):
        writer.writerow([play.get(column) if play.get(column) is not None else "" for column in PLAY_COLUMNS])
    return out.getvalue()


def write_zip(path: Path, data: dict) -> None:
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("data.json", json.dumps(data, ensure_ascii=False, indent=2))
        # With a byte order mark, so Excel reads the Turkish letters right
        archive.writestr("plays.csv", "﻿" + plays_csv(data["tables"]["plays"]))


def file_name(now: datetime | None = None) -> str:
    return f"songlog-{(now or datetime.now()).strftime('%Y-%m-%d')}.zip"


def export(path: str) -> dict:
    """Save the copy to the path the window's save dialog chose: {saved} or {error}."""
    user = account.profile()
    if not user or not path:
        return {"error": t("data.export_failed", error="")}
    try:
        write_zip(Path(path), collect(account.AccountClient(), user))
    except (TrackerError, OSError) as error:
        return {"error": t("data.export_failed", error=str(error))}
    return {"saved": t("data.saved_to", path=path)}
