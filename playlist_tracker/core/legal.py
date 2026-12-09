"""
The terms of use, the privacy notice and the consent to keep data on servers abroad (the repository's legal/*.json,
bundled with the backend), and what the user agreed to, as the phone's data/legal.dart: the boxes ticked on the login
screen are kept in the config until the login, then sent to public.consents with the version of each text. An
account whose rows are missing or older than the texts is asked again by the window.
"""

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

from playlist_tracker.core.config import load_config, save_config

LEGAL_DIR = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parents[2])) / "legal"

# The two agreed to with a box and the notice that is only shown, as KVKK asks it not to be agreed to
DOCUMENTS = ("terms", "transfer", "privacy")

# What was ticked before the login, sent once logged in
PENDING_KEY = "CONSENT_PENDING"
# The account and versions the server already has, so a known account opens without asking the server
DONE_KEY = "CONSENT_DONE"

_texts: dict[str, dict] = {}


def read(document: str) -> dict:
    if document not in DOCUMENTS:
        raise KeyError(document)
    if document not in _texts:
        _texts[document] = json.loads((LEGAL_DIR / f"{document}.json").read_text(encoding="utf-8"))
    return _texts[document]


def text(document: str, language: str) -> dict:
    """One text in a language, English when the language is not in it: {version, title, updated, sections}."""
    data = read(document)
    shown = data.get(language) or data["en"]
    return {"version": data["version"], **shown}


def versions() -> dict[str, str]:
    return {document: read(document)["version"] for document in DOCUMENTS}


def missing(current: dict[str, str], rows: list[dict]) -> list[str]:
    """The texts whose current version the user has not agreed to, out of the rows the server has for them."""
    return [document for document in DOCUMENTS
            if not any(row.get("document") == document and row.get("version") == current[document] for row in rows)]


def remember(agreed: bool, language: str, now: datetime | None = None) -> None:
    """Keep the boxes ticked on the login screen, or forget them when one is unticked."""
    config = load_config()
    if agreed:
        config[PENDING_KEY] = {"versions": versions(), "language": language,
                               "at": (now or datetime.now(timezone.utc)).isoformat()}
    else:
        config.pop(PENDING_KEY, None)
    save_config(config)


def agreed_before_login() -> bool:
    """Whether the boxes for the current texts are ticked, which a login asks for."""
    pending = load_config().get(PENDING_KEY)
    return bool(pending) and pending.get("versions") == versions()


def _done_key(user_id: str, current: dict[str, str]) -> str:
    return " ".join([user_id, *(current[document] for document in DOCUMENTS)])


def send(client, user_id: str, language: str, at: str | None = None) -> None:
    """Record that the user agreed to the current version of every text, now or when the boxes were ticked."""
    current = versions()
    agreed_at = at or datetime.now(timezone.utc).isoformat()
    client.rest("POST", "consents", [
        {"user_id": user_id, "document": document, "version": current[document],
         "language": "tr" if language == "tr" else "en", "platform": "windows", "agreed_at": agreed_at}
        for document in DOCUMENTS
    ], "return=minimal")
    config = load_config()
    config[DONE_KEY] = _done_key(user_id, current)
    save_config(config)


def check(client, user_id: str) -> dict:
    """What the signed in user still has to agree to: {missing, before}. Nothing when this computer already knows,
    else what the server lacks after sending the boxes ticked before the login. A failed request lets the user in,
    to be asked again later."""
    current = versions()
    if load_config().get(DONE_KEY) == _done_key(user_id, current):
        return {"missing": [], "before": False}
    try:
        pending = load_config().get(PENDING_KEY)
        if pending:
            if pending.get("versions") == current:
                send(client, user_id, pending.get("language", "en"), pending.get("at"))
            config = load_config()
            config.pop(PENDING_KEY, None)
            save_config(config)
        rows = client.rest("GET", f"consents?user_id=eq.{user_id}&select=document,version") or []
    except Exception:  # offline: asked again on the next start
        return {"missing": [], "before": False}
    left = missing(current, rows)
    if not left:
        config = load_config()
        config[DONE_KEY] = _done_key(user_id, current)
        save_config(config)
    return {"missing": left, "before": bool(rows)}
