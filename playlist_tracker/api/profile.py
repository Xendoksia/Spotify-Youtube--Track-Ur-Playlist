"""
The profile page's parts beside the account itself (api/account.py page): what was listened to since the start,
the most played artists, the plays of each device and the membership's dates (core/account.py membership, read from
public.entitlements on each sync). The phone's account screen shows the same.
"""

from __future__ import annotations

from datetime import datetime, timedelta

from playlist_tracker.api.settings import THEMES
from playlist_tracker.core import account, i18n, plan, sync
from playlist_tracker.core.config import load_config
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening
from playlist_tracker.music.text import month_name

TOP_ARTISTS = 3

# Where a paid membership is bought, as the store's webhook writes it in "source"
STORES = {"google_play": "Google Play", "paddle": "Paddle", "lemon_squeezy": "Lemon Squeezy", "stripe": "Stripe"}


def _moment(iso: str | None) -> datetime | None:
    if not iso:
        return None
    try:
        return datetime.fromisoformat(iso.replace("Z", "+00:00").replace(" ", "T")).astimezone()
    except ValueError:
        return None


def _day(moment: datetime) -> str:
    return f"{moment.day} {month_name(moment.month)} {moment.year}"


def stats() -> dict:
    """The plays, songs, artists and hours since the first play and the most played artists."""
    start, end = datetime(2000, 1, 1).astimezone(), datetime.now().astimezone() + timedelta(days=1)
    found = listening.summary(start, end)
    return {
        "numbers": [{"value": number(found["plays"]), "label": t("profile.stat.plays")},
                    {"value": number(found["tracks"]), "label": t("profile.stat.tracks")},
                    {"value": number(found["artists"]), "label": t("profile.stat.artists")},
                    {"value": number(found["minutes"] // 60), "label": t("profile.stat.hours")}],
        "top_artists": [{"key": row["key"], "name": row["name"]} for row in listening.top_artists(start, end, TOP_ARTISTS)],
    }


def devices() -> list[dict]:
    """Each device with its plays, most first: this computer's state of syncing, another's last play."""
    names = sync.device_names()
    # A phone with the same name is the same phone: the app installed again (or renamed) makes a new device id
    merged: dict = {}
    for row in listening.device_plays():
        same = ("phone", names[row["device"]]) if row["phone"] and names.get(row["device"]) else row["device"]
        before = merged.get(same)
        if before is None:
            merged[same] = {**row, "ids": [row["device"]]}
            continue
        before["ids"].append(row["device"])
        if (row["last"] or "") > (before["last"] or ""):
            before["device"], before["last"] = row["device"], row["last"]
        before["plays"] += row["plays"]
    rows = sorted(merged.values(), key=lambda row: row["plays"], reverse=True)
    now = datetime.now().astimezone()
    per_day = listening.device_days(HEALTH_DAYS, now)
    total = sum(row["plays"] for row in rows) or 1
    last_ok = _moment(load_config().get("SYNC_LAST_OK"))
    found = []
    for row in rows:
        here = row["device"] is None
        if here:
            name = t("profile.device.this")
            detail = t("profile.device.synced", time=_ago(last_ok)) if last_ok else t("account.sync_state.waiting")
        else:
            name = names.get(row["device"]) or t("profile.device.phone" if row["phone"] else "profile.device.computer")
            last = listening.from_utc(row["last"]).astimezone() if row["last"] else None
            detail = t("profile.device.last", time=_ago(last)) if last else ""
        days: dict[str, int] = {}
        for device in row["ids"]:
            for day, count in per_day.get(device, {}).items():
                days[day] = days.get(day, 0) + count
        last_play = listening.from_utc(row["last"]).astimezone() if row["last"] else None
        found.append({"name": name, "detail": detail, "phone": row["phone"], "here": here,
                      "plays": t("profile.device.plays", count=number(row["plays"])),
                      "share": row["plays"] / total, **health(days, last_play, now, row["phone"])})
    return found


# Recording health: a device that sent plays on at least HEALTH_ACTIVE of the last HEALTH_DAYS days and none for
# HEALTH_QUIET_HOURS is said to have gone quiet, as the phone's recordingHealth
HEALTH_DAYS = 28
HEALTH_ACTIVE = 20
HEALTH_QUIET_HOURS = 48
HEALTH_SHOWN_DAYS = 7


def health(days: dict[str, int], last: datetime | None, now: datetime, phone: bool) -> dict:
    """A device's plays on each of the last seven days, oldest first, and whether it went quiet, with what to look at."""
    today = now.date()
    week = [days.get((today - timedelta(days=back)).isoformat(), 0) for back in range(HEALTH_SHOWN_DAYS - 1, -1, -1)]
    quiet = (sum(1 for count in days.values() if count) >= HEALTH_ACTIVE and last is not None
             and now - last >= timedelta(hours=HEALTH_QUIET_HOURS))
    return {"week": week, "week_label": t("profile.health.week"),
            "quiet": t("profile.health.quiet") + " " + t("profile.health.phone" if phone else "profile.health.computer")
            if quiet else ""}


def _ago(moment: datetime) -> str:
    """"2 minutes ago", "today 18:42", "3 December"."""
    now = datetime.now().astimezone()
    minutes = int((now - moment).total_seconds() // 60)
    if minutes < 1:
        return t("profile.ago.now")
    if minutes < 60:
        return t("profile.ago.minutes", count=minutes)
    if moment.date() == now.date():
        return t("profile.ago.today", time=f"{moment:%H:%M}")
    return f"{moment.day} {month_name(moment.month)}"


def membership() -> dict | None:
    """The Premium membership: its kind, the days left as a ring, its stops from the start to the renewal or the end,
    and who is paid. None on the free plan."""
    if plan.current() != plan.PREMIUM:
        return None
    row = account.membership() or {}
    now = datetime.now().astimezone()
    since, until, trial = (_moment(row.get("premium_since")), _moment(row.get("premium_until")),
                           _moment(row.get("trial_until")))
    period = row.get("period") if row.get("period") in ("monthly", "yearly", "lifetime") else None
    renews = period in ("monthly", "yearly")
    stops = []
    if since:
        stops.append({"label": t("profile.stop.since"), "date": _day(since), "done": True})
    if trial:
        stops.append({"label": t("profile.stop.trial"), "date": _day(trial), "done": trial <= now})
    if until and period != "lifetime":
        stops.append({"label": t("profile.stop.renew" if renews else "profile.stop.until"), "date": _day(until),
                      "done": False})
    else:
        stops.append({"label": t("profile.stop.until"), "date": t("profile.forever"), "done": False})
    left = max(0, (until.date() - now.date()).days) if until and period != "lifetime" else None
    share = 1.0
    if left is not None and since and until > since:
        share = max(0.0, min(1.0, (until - now) / (until - since)))
    store = STORES.get(row.get("source") or "")
    return {
        "title": t("profile.membership"),
        "kind": t(f"profile.period.{period}") if period else t("profile.period.premium"),
        "left": number(left) if left is not None else "∞",
        "left_label": t("profile.days_left") if left is not None else t("profile.forever_short"),
        "share": share,
        "note": t("profile.paid_with", store=store) if store else t("profile.given"),
        "stops": stops,
    }


def appearance() -> str:
    """"Türkçe, dark" for the appearance row."""
    theme = load_config().get("THEME")
    theme = theme if theme in THEMES else "system"
    return t("profile.appearance_value", language=i18n.LANGUAGES[i18n.current()], theme=t(f"theme.{theme}").lower())


def page(user: dict) -> dict:
    created = _moment(user.get("created_at"))
    return {
        "since": t("profile.since", date=_day(created)) if created else "",
        "stats": stats(),
        "devices": devices(),
        "membership": membership(),
        "appearance": appearance(),
    }
