"""
Friends (supabase/migrations/20261206140000_social.sql): the user's profile there, with the username friends find
them by, the name they see and the switches of what they may see. The profile as last read is kept in config.json,
so the Friends section opens at once and offline. The phone's data/social.dart does the same.
"""

from __future__ import annotations

import re

from playlist_tracker.core.account import AccountClient, AccountError
from playlist_tracker.core.config import load_config, save_config

PROFILE_KEY = "SOCIAL_PROFILE"

# As the profiles table's check: lower case letters, digits, dots and underscores, 3 to 20, starting and ending with
# a letter or digit, and none of the reserved names
USERNAME = re.compile(r"[a-z0-9][a-z0-9._]{1,18}[a-z0-9]")
RESERVED = {"songlog", "admin", "support", "help", "official", "premium"}
NAME_LENGTH = 30

# What friends may see, all on for a new profile ("arkadaşlara açık", chosen 2026-12-06)
SWITCHES = ("share_now", "share_recent", "share_stats", "share_board", "discoverable")
COLUMNS = "username,display_name," + ",".join(SWITCHES)

# Turkish letters a username suggestion spells the Latin way
_LATIN = str.maketrans("çğıöşüâîû", "cgiosuaiu")


class UsernameTaken(AccountError):
    pass


def clean_username(text: str) -> str:
    """What was typed, as it is saved: no spaces or @ in front, lower case."""
    return (text or "").strip().lstrip("@").strip().lower()


def username_problem(name: str) -> str | None:
    """Why a cleaned username cannot be used ("short", "long", "chars", "edge", "reserved"), None when it can."""
    if len(name) < 3:
        return "short"
    if len(name) > 20:
        return "long"
    if not re.fullmatch(r"[a-z0-9._]+", name):
        return "chars"
    if not USERNAME.fullmatch(name):
        return "edge"
    if name in RESERVED:
        return "reserved"
    return None


def suggest_username(name: str) -> str:
    """A username to start from, made of the account's first name: "Deniz Kaya" gives "deniz"."""
    first = (name or "").strip().split(" ")[0].lower().replace("İ", "i").translate(_LATIN)
    found = re.sub(r"[^a-z0-9._]", "", first).strip("._")[:20]
    return found if len(found) >= 3 else ""


def cached() -> dict | None:
    """The profile as last read, None when there is none or it was never read."""
    return load_config().get(PROFILE_KEY)


def _keep(row: dict | None) -> dict | None:
    config = load_config()
    if row:
        config[PROFILE_KEY] = {key: row.get(key) for key in COLUMNS.split(",")}
    else:
        config.pop(PROFILE_KEY, None)
    save_config(config)
    return config.get(PROFILE_KEY)


def read(client: AccountClient, user_id: str) -> dict | None:
    """The user's profile from the database, kept for next time; None when they have not made one."""
    rows = client.rest("GET", f"profiles?user_id=eq.{user_id}&select={COLUMNS}") or []
    return _keep(rows[0] if rows else None)


def free(client: AccountClient, name: str) -> bool:
    """Whether nobody else has the username (public.username_free)."""
    return bool(client.rest("POST", "rpc/username_free", {"name": name}))


def save(client: AccountClient, user_id: str, profile: dict) -> dict:
    """Make or change the profile; raises UsernameTaken when another user got the name first."""
    row = {"user_id": user_id, "username": profile["username"], "display_name": profile["display_name"].strip(),
           **{key: bool(profile.get(key, True)) for key in SWITCHES}}
    try:
        saved = client.rest("POST", f"profiles?on_conflict=user_id&select={COLUMNS}", row,
                            prefer="resolution=merge-duplicates,return=representation")
    except AccountError as error:
        if error.status == 409:
            raise UsernameTaken(str(error), error.status)
        raise
    return _keep(saved[0] if saved else row)
