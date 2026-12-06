"""
The Friends section for the desktop window (pages/Friends.tsx): the setup the first time, with a username, the name
friends see and what they may see, and the same form again from the section and the account page.
"""

from __future__ import annotations

from playlist_tracker.core import account, social
from playlist_tracker.core.errors import TrackerError
from playlist_tracker.core.i18n import t


def _switches() -> list[dict]:
    return [{"key": key, "title": t(f"social.{key}"), "detail": t(f"social.{key}.detail")} for key in social.SWITCHES]


def page() -> dict:
    """The profile read again (the one kept here when offline), and a name to start from when there is none."""
    user = account.profile()
    if not user:
        return {"logged_in": False}
    found, offline = social.cached(), False
    try:
        found = social.read(account.AccountClient(), user["id"])
    except TrackerError:
        offline = True
    name = (user.get("name") or "").strip()
    return {
        "logged_in": True,
        "offline": offline and found is None,
        "profile": found,
        "switches": _switches(),
        "start": {"display_name": name.split(" ")[0][:social.NAME_LENGTH] if name else "",
                  "username": social.suggest_username(name or (user.get("email") or "").split("@")[0])},
    }


def check(name: str) -> dict:
    """Whether a username can be used, as the user types it: {name, free, problem}."""
    name = social.clean_username(name)
    problem = social.username_problem(name)
    if problem:
        return {"name": name, "free": False, "problem": t(f"social.username.{problem}")}
    try:
        taken = not social.free(account.AccountClient(), name)
    except TrackerError:
        return {"name": name, "free": None, "problem": ""}
    return {"name": name, "free": not taken, "problem": t("social.username.taken") if taken else ""}


def save(body: dict) -> dict:
    """Make or change the profile: {profile} or {error}."""
    user = account.profile()
    if not user:
        return {"error": t("social.login_needed")}
    name = social.clean_username(body.get("username", ""))
    problem = social.username_problem(name)
    if problem:
        return {"error": t(f"social.username.{problem}")}
    shown = (body.get("display_name") or "").strip()
    if not shown or len(shown) > social.NAME_LENGTH:
        return {"error": t("social.display_name.bad")}
    try:
        saved = social.save(account.AccountClient(), user["id"],
                            {"username": name, "display_name": shown,
                             **{key: bool(body.get(key, True)) for key in social.SWITCHES}})
    except social.UsernameTaken:
        return {"error": t("social.username.taken")}
    except TrackerError as error:
        return {"error": t("social.save_failed", error=str(error))}
    return {"profile": saved}
