"""
Settings as data for the desktop window: language, theme and running in the background. Saving follows the
same rules, and a changed language or theme is told to the window (and to other devices by syncing).
"""

from __future__ import annotations

from pathlib import Path
from typing import Callable

from playlist_tracker import background
from playlist_tracker.core import i18n, plan, sync
from playlist_tracker.core.config import load_config, save_config
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import apps, history_import, listening, services

THEMES = ("system", "light", "dark")
# The statistics' backdrops in the cover's color (styles.css data-backdrop), the first the default. The free plan
# has a and b (plan.py "backdrops"), and they show only in the Classic layout.
BACKDROPS = ("a", "b", "e", "h")
# The statistics' layouts (canvas "düzen temaları", 2026-12-13), dressing the statistics and the detail pages:
# Classic for all, the others with Premium (plan.py "layouts"). The ones not built yet are offered as coming soon.
LAYOUTS = ("klasik", "pixel", "kaset", "hifi", "bilet", "jukebox", "fanzin", "pano", "tele", "caz", "synth",
           "plak", "uzay", "fantazi", "kart", "siber", "buyu", "manga", "cini", "ukiyo")
READY_LAYOUTS = ("klasik", "pixel", "kaset", "hifi", "bilet", "jukebox", "fanzin", "pano", "tele", "caz", "synth", "plak",
                 "uzay", "fantazi", "kart", "siber", "buyu", "manga", "cini", "ukiyo")
# The help topics: (icon, key); the texts are help.<key>.title, .why and .todo (todo may be empty)
HELP_TOPICS = (("tracks", "listening"), ("history", "import"))


def current_theme(config: dict) -> str:
    return config.get("THEME") if config.get("THEME") in THEMES else "system"


def current_backdrop(config: dict) -> str:
    """The saved backdrop, the first when the plan does not offer it (Premium ran out)."""
    backdrop = config.get("BACKDROP")
    return backdrop if backdrop in BACKDROPS and backdrop in plan.limits()["backdrops"] else BACKDROPS[0]


def current_layout(config: dict) -> str:
    """The saved layout, Classic when it is not built yet or the plan does not offer it. The choice itself is kept,
    so it comes back with Premium."""
    layout = config.get("LAYOUT")
    if layout not in READY_LAYOUTS or (layout != LAYOUTS[0] and not plan.limits()["layouts"]):
        return LAYOUTS[0]
    return layout


def settings() -> dict:
    config = load_config()
    limits = plan.limits()
    return {
        "language": i18n.current(), "languages": [{"id": k, "label": v} for k, v in i18n.LANGUAGES.items()],
        "theme": current_theme(config), "themes": [{"id": k, "label": t(f"theme.{k}")} for k in THEMES],
        "backdrop": current_backdrop(config),
        "backdrops": [{"id": k, "label": t(f"backdrop.{k}"), "locked": k not in limits["backdrops"]} for k in BACKDROPS],
        "layout": current_layout(config),
        "layouts": [{"id": k, "label": t(f"layout.{k}"), "locked": k != LAYOUTS[0] and not limits["layouts"],
                     "ready": k in READY_LAYOUTS} for k in LAYOUTS],
        # The window keeps running in the tray unless this is turned off
        "close_to_tray": config.get("CLOSE_TO_TRAY", True) is not False,
        "autostart": background.autostart_enabled(), "autostart_supported": background.autostart_supported(),
        # The music apps recorded on this computer (music/apps.py), each with its name and whether it is on
        "apps": [{"id": app, "label": t("apps.browser") if app == "browser" else name, "on": app in apps.recorded(config)}
                 for app, name in apps.APPS.items()],
        # Where songs open from Discover and the feed, on this computer (music/services.py)
        "open_in": services.current(config),
        "services": [{"id": k, "label": t(f"service.{k}")} for k in services.SERVICES],
    }


def save(body: dict, emit: Callable[..., None]) -> dict:
    """Save what the window sends."""
    config = load_config()
    updated = dict(config)
    language = body.get("language") if body.get("language") in i18n.LANGUAGES else i18n.current()
    theme = body.get("theme") if body.get("theme") in THEMES else current_theme(config)
    appearance_changed = language != i18n.current() or theme != current_theme(config)
    updated["LANGUAGE"], updated["THEME"] = language, theme
    if appearance_changed:
        sync.settings_changed(updated)
    backdrop = body.get("backdrop")
    updated["BACKDROP"] = backdrop if backdrop in BACKDROPS and backdrop in plan.limits()["backdrops"]         else current_backdrop(config)
    # A layout is the same on every device, so a new one goes with the next sync
    layout = body.get("layout")
    if layout in READY_LAYOUTS and (layout == LAYOUTS[0] or plan.limits()["layouts"]) and layout != current_layout(config):
        updated["LAYOUT"] = layout
        sync.settings_changed(updated)
        if sync.syncer:
            sync.syncer.wake()
    if body.get("open_in") in services.SERVICES:
        updated[services.KEY] = body["open_in"]
    updated["CLOSE_TO_TRAY"] = bool(body.get("close_to_tray", True))
    if isinstance(body.get("apps"), list):
        updated[apps.RECORD_KEY] = [item["id"] for item in body["apps"]
                                    if isinstance(item, dict) and item.get("on") and item.get("id") in apps.APPS]
    save_config(updated)
    message = t("status.saved")
    if bool(body.get("autostart")) != background.autostart_enabled():
        try:
            background.set_autostart(bool(body.get("autostart")))
        except OSError as error:
            message = t("settings.autostart_failed", error=error)
    if appearance_changed:
        i18n.set_language(language)
        if sync.syncer:
            sync.syncer.wake()
        emit("appearance")
    # The tray's choice may have changed
    emit("settings")
    return {"ok": True, "message": message, "appearance_changed": appearance_changed}


def browser_question() -> dict:
    """Whether to ask once, after signing in, if songs played in a web browser are recorded: not asked yet and the
    browser not turned on in the settings already."""
    config = load_config()
    return {"ask": not config.get(apps.BROWSER_ASKED_KEY) and "browser" not in apps.recorded(config)}


def answer_browser(body: dict, emit: Callable[..., None]) -> dict:
    """Turn the browser on or off as answered, and do not ask again."""
    config = load_config()
    on = apps.recorded(config) - {"browser"} | ({"browser"} if body.get("on") else set())
    config[apps.RECORD_KEY] = [app for app in apps.APPS if app in on]
    config[apps.BROWSER_ASKED_KEY] = True
    save_config(config)
    emit("settings")
    return {"ok": True}


def open_in_question() -> dict:
    """Whether to ask once, after signing in, which music app songs open in: not chosen yet on this computer"""
    config = load_config()
    return {"ask": config.get(services.KEY) not in services.SERVICES,
            "services": [{"id": k, "label": t(f"service.{k}")} for k in services.SERVICES],
            # A service other than Spotify opens in the browser, whose plays count only while it is recorded
            "browser": "browser" in apps.recorded(config)}


def answer_open_in(body: dict, emit: Callable[..., None]) -> dict:
    """Keep the music app chosen, and do not ask again"""
    config = load_config()
    config[services.KEY] = body.get("open_in") if body.get("open_in") in services.SERVICES else services.DEFAULT
    save_config(config)
    emit("settings")
    return {"ok": True, "open_in": config[services.KEY]}


def import_history(paths: list[str], emit: Callable[..., None]) -> dict:
    """Bring in Spotify's history files chosen in the window (Premium); {ok, message, detail}."""
    if not plan.limits()["import_history"]:
        return {"ok": False, "locked": True}
    result = history_import.import_history([Path(path) for path in paths])
    if not result["found"]:
        return {"ok": False, "message": t("settings.import_empty")}
    if not result["added"]:
        return {"ok": True, "message": t("settings.import_none")}
    emit("plays")
    if sync.syncer:
        sync.syncer.wake()
    return {"ok": True, "message": t("settings.import_done", count=number(result["added"]),
                                     first=_month(result["first"]), last=_month(result["last"])),
            "detail": t("settings.import_known", count=number(result["known"])) if result["known"] else ""}


def _month(iso: str) -> str:
    """"March 2019" for a play's time."""
    moment = listening.from_utc(iso).astimezone()
    return f"{t('stats.months').split(',')[moment.month - 1]} {moment.year}"


def help_page() -> dict:
    return {"title": t("help.title"), "lead": t("help.lead"), "topics": [
        {"icon": icon, "title": t(f"help.{key}.title"), "why": t(f"help.{key}.why"), "todo": t(f"help.{key}.todo")}
        for icon, key in HELP_TOPICS]}
