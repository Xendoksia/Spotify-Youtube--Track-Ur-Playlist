"""The legal texts and the consent for the window (core/legal.py): a text to read, the boxes ticked before a login,
what the signed in account still has to agree to and agreeing to it."""

from playlist_tracker.core import account, legal
from playlist_tracker.core.errors import TrackerError
from playlist_tracker.core.i18n import current as current_language, t


def text(document: str) -> dict:
    try:
        return legal.text(document, current_language())
    except KeyError:
        return {"error": "unknown"}


def remember(agreed) -> dict:
    legal.remember(bool(agreed), current_language())
    return {"agreed": legal.agreed_before_login()}


def state() -> dict:
    """{missing, before} for the signed in account, nothing missing while logged out."""
    user = account.profile()
    if not user:
        return {"missing": [], "before": False}
    return legal.check(account.AccountClient(), user["id"])


def accept() -> dict:
    user = account.profile()
    if not user:
        return {"error": t("consent.failed", error="")}
    try:
        legal.send(account.AccountClient(), user["id"], current_language())
    except TrackerError as error:
        return {"error": t("consent.failed", error=str(error))}
    return {"missing": []}
