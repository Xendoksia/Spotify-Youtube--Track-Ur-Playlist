"""
The account as data and actions for the desktop window, as the earlier window's account page and
login screen: the profile, how syncing goes, this computer's plays, and logging in, out,
reading the account again and syncing now. Each action runs on a thread of its own and ends with an "account"
event: state "done" (message) or "error" (message).
"""

from __future__ import annotations

import re
import threading
from datetime import datetime, timedelta
from typing import Callable

from playlist_tracker.api import profile as profile_page
from playlist_tracker.core import account, legal, plan, sync
from playlist_tracker.core.config import load_config
from playlist_tracker.core.errors import TrackerError
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import artwork, listening
from playlist_tracker.music.text import month_name

AVATAR_PATH = artwork.ART_DIR / "account" / "avatar.jpg"

# An address worth sending a code to; Supabase checks the rest
EMAIL = re.compile(r"[^@\s]+@[^@\s]+\.[^@\s]+")


def day(iso: str | None) -> str:
    """The day an account was made, as "5 November 2026"."""
    if not iso:
        return ""
    try:
        moment = datetime.fromisoformat(iso.replace("Z", "+00:00")).astimezone()
    except ValueError:
        return iso
    return f"{moment.day} {month_name(moment.month)} {moment.year}"


def moment_text(iso: str) -> str:
    """"18:42" today, "20 November 18:42" on another day."""
    moment = datetime.fromisoformat(iso).astimezone()
    if moment.date() == datetime.now().date():
        return f"{moment:%H:%M}"
    return f"{moment.day} {month_name(moment.month)} {moment:%H:%M}"


def check_state(result: dict | None) -> dict:
    """The last comparison of the plays here with the cloud's, as lines for the account page."""
    if not result:
        return {"lines": [t("account.check_never")], "same": False, "at": ""}
    lines = [t("account.check_counts", cloud=number(result["cloud"]), here=number(result["here"]))]
    if result["sent"]:
        lines.append(t("account.check_sent", count=number(result["sent"])))
    if result["fetched"]:
        lines.append(t("account.check_fetched", count=number(result["fetched"])))
    if result["twice"]:
        lines.append(t("account.check_twice", count=number(result["twice"])))
    same = not result["sent"] and not result["fetched"]
    return {"lines": lines, "same": same, "same_text": t("account.check_same") if same else "",
            "at": t("account.check_at", time=moment_text(result["at"]))}


def sync_state() -> dict:
    """The outcome of the last sync and what waits on this computer."""
    last = sync.last
    if last.get("error"):
        state, text, when, counts = "failed", t("account.sync_state.failed"), "", last["error"]
    elif last.get("at"):
        state, text = "done", t("account.sync_state.done")
        when = t("account.sync_at", time=f"{last['at']:%H:%M}")
        counts = t("account.sync_counts", sent=number(last["sent"]), received=number(last["received"]))
    else:
        state, text, when, counts = "waiting", t("account.sync_state.waiting"), t("account.sync_every"), ""
    total, waiting = sum(listening.counts().values()), listening.unsynced_count()
    config = load_config()
    last_ok = config.get("SYNC_LAST_OK")
    stale = bool(last_ok) and datetime.now().astimezone() - datetime.fromisoformat(last_ok) > timedelta(days=1)
    return {
        "check": check_state(config.get("SYNC_CHECK")),
        "last_ok": t("account.last_ok", time=moment_text(last_ok)) if last_ok else "",
        "stale": t("account.stale") if stale else "",
        "state": state, "text": text, "when": when, "counts": counts,
        "device": sync.device()[1], "plays": t("account.device_plays", count=number(total)),
        "waiting": t("account.device_waiting", count=number(waiting)) if waiting else t("account.device_all_sent"),
        "all_sent": not waiting,
    }


class Account:
    def __init__(self, emit: Callable[..., None]):
        self.emit = emit
        self.busy = False
        self._lock = threading.Lock()

    def page(self) -> dict:
        user = account.profile()
        result = {"configured": account.configured(), "needs_login": account.needs_login(),
                  "remembered": account.remembered(), "busy": self.busy, "profile": None}
        if user:
            name = user.get("name") or user.get("email") or "?"
            result["profile"] = {
                "id": user.get("id") or "", "name": name, "first_name": name.split()[0],
                "email": user.get("email") if user.get("name") else "",
                "detail": t("account.since", provider=(user.get("provider") or "").capitalize(),
                            date=day(user.get("created_at"))),
                "avatar": "/api/avatar" if AVATAR_PATH.exists() else None,
                "details": [{"label": t("account.provider"), "value": (user.get("provider") or "").capitalize() or "—"},
                            {"label": t("account.created"), "value": day(user.get("created_at")) or "—"},
                            {"label": t("account.user_id"), "value": (user.get("id") or "")[:8] or "—"},
                            {"label": t("account.plan"), "value": t(f"account.plan.{account.plan()}")}],
                "premium": plan.current() == plan.PREMIUM,
            }
            result["sync"] = sync_state()
            result["plan"] = plan.card()
            result["page"] = profile_page.page(user)
        return result

    def skip(self) -> dict:
        """Going on without an account: not asked again while the app runs."""
        account.decided = True
        return self.page()

    def _run(self, task: Callable[[], object], on_success: Callable[[object], str], status: str) -> dict:
        with self._lock:
            if self.busy:
                return {"started": False}
            self.busy = True
        self.emit("account", state="busy", message=status)

        def worker():
            try:
                message = on_success(task())
                state = "done"
            except TrackerError as error:
                state, message = "error", str(error)
            except Exception as error:  # e.g. offline in an unexpected way
                state, message = "error", t("error.unexpected", error=repr(error))
            finally:
                self.busy = False
            self.emit("account", state=state, message=message)

        threading.Thread(target=worker, name="account", daemon=True).start()
        return {"started": True}

    def _logged_in(self, user: dict) -> str:
        account.decided = True
        # The boxes ticked before the login go to the server now, with the account the login made
        try:
            legal.check(account.AccountClient(), user["id"])
        except Exception:  # offline: sent with the window's next look (api/legal.py state)
            pass
        self.download_avatar(user)
        if sync.syncer:
            sync.syncer.wake()
        return t("account.welcome", name=user.get("name") or user.get("email"))

    def login(self, remember: bool | None = None) -> dict:
        # An account is made on its first login, so the terms and the consent come before it
        if not legal.agreed_before_login():
            return {"started": False, "error": t("consent.needed")}
        if remember is not None:
            account.set_remembered(remember)
        return self._run(lambda: account.AccountClient().login(), self._logged_in, t("account.waiting"))

    def send_code(self, email: str, remember: bool | None = None) -> dict:
        """E-mails a login code: {sent} or {error}. Asked at once, as the window waits for it to show the code's box."""
        email = (email or "").strip()
        if not EMAIL.fullmatch(email):
            return {"error": t("login.bad_email")}
        if not legal.agreed_before_login():
            return {"error": t("consent.needed")}
        if remember is not None:
            account.set_remembered(remember)
        try:
            account.AccountClient().send_code(email)
        except TrackerError as error:
            if error.status == 429:
                return {"error": t("login.too_soon")}
            return {"error": t("login.send_failed", error=str(error))}
        return {"sent": True}

    def verify_code(self, email: str, code: str) -> dict:
        code = "".join(ch for ch in (code or "") if ch.isdigit())
        return self._run(lambda: account.AccountClient().verify_code((email or "").strip(), code), self._logged_in,
                         t("login.checking"))

    def refresh(self) -> dict:
        return self._run(lambda: account.AccountClient().refresh(), self._logged_in, t("account.refreshing"))

    def logout(self) -> dict:
        def done(_):
            AVATAR_PATH.unlink(missing_ok=True)
            account.decided = False
            return ""
        return self._run(lambda: account.AccountClient().logout(), done, t("account.logging_out"))

    def delete_account(self) -> dict:
        """Delete the account and all its data on the server (public.delete_account), then end the session here as a
        logout does. The plays recorded on this computer stay in its own database."""
        def delete():
            client = account.AccountClient()
            client.rest("POST", "rpc/delete_account", {})
            with account._session_lock:
                client._forget()

        def done(_):
            AVATAR_PATH.unlink(missing_ok=True)
            account.decided = False
            return ""
        return self._run(delete, done, t("data.deleting"))

    def check_now(self) -> dict:
        """Compare the plays here with the cloud's now and mend what differs."""
        def compare():
            user = account.profile()
            if not user:
                raise account.AccountError("")
            return sync.check(account.AccountClient(), user["id"])
        return self._run(compare, lambda result: "", t("account.checking"))

    def sync_now(self) -> dict:
        if not sync.syncer:
            return {"started": False}
        # The syncer tells the window what came with the usual "synced" event
        return self._run(sync.syncer.run_once, lambda result: "", t("account.syncing"))

    def download_avatar(self, user: dict) -> None:
        url = user.get("avatar")
        if not url:
            return

        def worker():
            try:
                saved = artwork.save_image(artwork._get(url, as_json=False), AVATAR_PATH)
            except OSError:
                return
            if saved:
                self.emit("account", state="avatar", message="")

        threading.Thread(target=worker, name="avatar", daemon=True).start()
