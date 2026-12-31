"""
The owner's admin panel (the desktop's hidden "Admin" section, canvas Kv7EwxyPENcZ4YCpFKvXJn) and what every account
gets from it: promotion codes made and closed there and typed on the offer page, the members with Premium, and
messages sent to a group that land in the bell. Everything goes through the functions of
supabase/migrations/20270101120000_admin_panel.sql, which check that the caller is in public.admins: the window only
shows the section when is_admin says so, and holds no power of its own.
"""

from __future__ import annotations

import re
from datetime import datetime, timedelta, timezone
from pathlib import Path

from playlist_tracker.core import account, sync
from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.core.i18n import t
from playlist_tracker.music.text import month_name

# The messages already told in a notification on this computer, by id
TOLD_KEY = "MESSAGES_TOLD"
REASONS = ("limit", "unknown", "closed", "expired", "used_up", "used", "premium")
AUDIENCES = ("all", "premium", "promo", "note", "selected", "me")

_admin: dict = {"user": None, "admin": False}


def _client() -> account.AccountClient | None:
    if not account.configured() or not account.profile():
        return None
    return account.AccountClient()


def _rpc(name: str, payload: dict | None = None):
    client = _client()
    if client is None:
        raise account.AccountError(t("account.logged_out"))
    return client.rest("POST", f"rpc/{name}", payload or {})


def day(iso: str | None) -> str:
    """"2 January 2027" for a moment, empty for none."""
    if not iso:
        return ""
    try:
        moment = datetime.fromisoformat(str(iso).replace("Z", "+00:00")).astimezone()
    except ValueError:
        return str(iso)
    return f"{moment.day} {month_name(moment.month)} {moment.year}"


def moment_text(iso: str | None) -> str:
    """"2 January 2027 14:00" for a moment, empty for none."""
    if not iso:
        return ""
    try:
        moment = datetime.fromisoformat(str(iso).replace("Z", "+00:00")).astimezone()
    except ValueError:
        return str(iso)
    return f"{moment.day} {month_name(moment.month)} {moment.year} {moment:%H:%M}"


# How long a message may be kept before it leaves the bells by itself: the 90 days every message has at most
EXPIRES_LIMIT = {"hours": 90 * 24, "days": 90}


def expiry(value, unit) -> datetime | None | bool:
    """The end of a message picked as a number of hours or days, None when none was picked, False when it is not
    one that may be picked."""
    if value in (None, ""):
        return None
    try:
        count = int(value)
    except (TypeError, ValueError):
        return False
    if unit not in EXPIRES_LIMIT or not 1 <= count <= EXPIRES_LIMIT[unit]:
        return False
    return datetime.now(timezone.utc) + (timedelta(hours=count) if unit == "hours" else timedelta(days=count))


def code_of(typed: str) -> str:
    """"song 7kxq m4tp", "SONG-7KXQ-M4TP" and "7KXQM4TP" are the same code, as redeem_promo reads it."""
    letters = re.sub(r"[^A-Z0-9]", "", (typed or "").upper())
    if letters.startswith("SONG"):
        letters = letters[4:]
    if len(letters) != 8:
        return (typed or "").strip()
    return f"SONG-{letters[:4]}-{letters[4:]}"


def state() -> dict:
    """{admin}: whether the account logged in may open the panel, asked once per account while the app runs."""
    user = (account.profile() or {}).get("id")
    if not user:
        return {"admin": False}
    if _admin["user"] != user:
        try:
            _admin.update(user=user, admin=_rpc("is_admin") is True)
        except account.AccountError:
            return {"admin": False}
    return {"admin": _admin["admin"]}


def _guard(work):
    try:
        return work()
    except account.AccountError as error:
        return {"error": t("admin.failed", message=str(error))}


def code_status(row: dict, now: datetime) -> str:
    """closed, expired, used (every use taken), open (some taken, more left) or waiting (none taken yet)."""
    if row.get("closed"):
        return "closed"
    expires = row.get("expires_at")
    if expires and datetime.fromisoformat(str(expires).replace("Z", "+00:00")) < now:
        return "expired"
    if row.get("uses", 0) >= row.get("max_uses", 1):
        return "used"
    return "open" if row.get("uses") else "waiting"


def codes() -> dict:
    def work():
        now = datetime.now(timezone.utc)
        rows = _rpc("admin_codes") or []
        return {"codes": [{
            **row,
            "status": code_status(row, now),
            "expires_text": day(row.get("expires_at")),
            "redeemed": [{**used, "at_text": day(used.get("at")), "until_text": day(used.get("until"))}
                         for used in row.get("redeemed") or []],
        } for row in rows]}
    return _guard(work)


def create(body: dict) -> dict:
    """Make the codes: {count, months, max_uses, expires (YYYY-MM-DD or empty), note}; {codes} or {error}."""
    try:
        count, months, uses = int(body.get("count", 1)), int(body.get("months", 12)), int(body.get("max_uses", 1))
    except (TypeError, ValueError):
        return {"error": t("admin.codes.bad")}
    if not (1 <= count <= 200 and 1 <= months <= 60 and 1 <= uses <= 500):
        return {"error": t("admin.codes.bad")}
    expires = None
    if body.get("expires"):
        try:
            # The end of the day chosen, here
            local = datetime.fromisoformat(str(body["expires"])) + timedelta(days=1) - timedelta(seconds=1)
            expires = local.astimezone().isoformat()
        except ValueError:
            return {"error": t("admin.codes.bad")}
    note = str(body.get("note") or "").strip()[:80]
    return _guard(lambda: {"codes": list(_rpc("admin_create_codes", {
        "p_count": count, "p_months": months, "p_max_uses": uses, "p_expires": expires, "p_note": note}) or [])})


def close(code: str) -> dict:
    return _guard(lambda: (_rpc("admin_close_code", {"p_code": code}), {"ok": True})[1])


def save_codes(path: str, made: list[str]) -> dict:
    """The codes made, one per line, in a text file chosen in the save dialog."""
    try:
        Path(path).write_text("\n".join(made) + "\n", encoding="utf-8")
    except OSError as error:
        return {"error": str(error)}
    return {"ok": True}


def members() -> dict:
    def work():
        rows = _rpc("admin_members") or []
        return {"members": [{
            **row,
            "since_text": day(row.get("premium_since")),
            "until_text": day(row.get("premium_until")) if row.get("premium_until") else "",
            "seen_text": day(row.get("last_sign_in_at")),
            "joined_text": day(row.get("created_at")),
        } for row in rows]}
    return _guard(work)


def gift(user: str, months: int) -> dict:
    """Lengthen a gift by months, or end it now with 0."""
    return _guard(lambda: (_rpc("admin_set_gift", {"p_user": user, "p_months": int(months)}), {"ok": True})[1])


def send(body: dict) -> dict:
    """{title, body, audience, note, users, expires_value, expires_unit}: {sent} the number it went to, or {error}.
    The message leaves every bell after the hours or days picked, or after its 90 days."""
    title, text = str(body.get("title") or "").strip(), str(body.get("body") or "").strip()
    audience = body.get("audience")
    if not title or not text or len(title) > 80 or len(text) > 600 or audience not in AUDIENCES:
        return {"error": t("admin.messages.bad")}
    users = [str(user) for user in body.get("users") or []]
    if audience == "selected" and not users:
        return {"error": t("admin.messages.nobody")}
    ends = expiry(body.get("expires_value"), body.get("expires_unit"))
    if ends is False:
        return {"error": t("admin.messages.bad_expires")}
    payload = {"p_title": title, "p_body": text, "p_audience": audience, "p_note": str(body.get("note") or ""),
               "p_users": users}
    # Only named when picked, so a message without one is sent as before 20270101140000_message_expiry.sql
    if ends:
        payload["p_expires"] = ends.isoformat()
    return _guard(lambda: {"sent": _rpc("admin_send", payload)})


def sent() -> dict:
    def work():
        rows = _rpc("admin_announcements") or []
        now = datetime.now(timezone.utc)
        return {"messages": [{
            **row,
            "at_text": day(row.get("created_at")),
            "expires_text": moment_text(row.get("expires_at")),
            "expired": bool(row.get("expires_at"))
            and datetime.fromisoformat(str(row["expires_at"]).replace("Z", "+00:00")) <= now,
        } for row in rows]}
    return _guard(work)


def withdraw(message: int) -> dict:
    return _guard(lambda: (_rpc("admin_withdraw", {"p_id": int(message)}), {"ok": True})[1])


def redeem(typed: str) -> dict:
    """A code typed on the offer page: {ok, message, changed} with changed whether the plan is Premium now."""
    if not _client():
        return {"ok": False, "message": t("promo.login")}
    try:
        answer = _rpc("redeem_promo", {"p_code": code_of(typed)})
    except account.AccountError:
        return {"ok": False, "message": t("promo.failed")}
    if not isinstance(answer, dict) or answer.get("ok") is not True:
        reason = answer.get("reason") if isinstance(answer, dict) else None
        return {"ok": False, "message": t(f"promo.{reason if reason in REASONS else 'unknown'}")}
    changed = False
    try:
        client = account.AccountClient()
        changed = sync.pull_plan(client)
        sync.pull_membership(client)
    except account.AccountError:
        pass  # read again with the next refresh
    return {"ok": True, "changed": changed, "message": t("promo.done", date=day(answer.get("until")))}


def messages() -> list[dict]:
    """The account's messages of the last 90 days for the bell, newest first; none logged out or offline."""
    if not _client():
        return []
    try:
        rows = _rpc("my_announcements") or []
    except account.AccountError:
        return []
    return [{**row, "at_text": day(row.get("at"))} for row in rows]


def read(message: int) -> dict:
    return _guard(lambda: (_rpc("read_announcement", {"p_id": int(message)}), {"ok": True})[1])


def untold(items: list[dict], told: set[str]) -> list[dict]:
    """The messages not opened and not told in a notification yet."""
    return [item for item in items if not item.get("read") and str(item.get("id")) not in told]


def notices() -> list[dict]:
    """The new messages to tell in a notification now, each once on this computer."""
    items = messages()
    if not items:
        return []
    config = load_config()
    told = {str(id_) for id_ in config.get(TOLD_KEY) or []}
    fresh = untold(items, told)
    if fresh:
        # Only the ids still in the bell are kept
        still = {str(item["id"]) for item in items}
        config[TOLD_KEY] = sorted((told | {str(item["id"]) for item in fresh}) & still)
        save_config(config)
    return fresh
