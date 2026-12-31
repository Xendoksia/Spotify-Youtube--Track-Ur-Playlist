"""
What each plan may use, in one table every feature reads (decided 2026-12-03, ROADMAP "PREMIUM KARARLARI"). The
phone's data/plan.dart holds the same table. None means no limit. Everything not named here is open to all.
"""

from __future__ import annotations

import os

from playlist_tracker.core import account
from playlist_tracker.core.i18n import t

FREE = "free"
PREMIUM = "premium"

LIMITS: dict[str, dict] = {
    FREE: {
        "discover_days": 7,  # Discover worked out again once a week
        "discover_artists": 5,
        "discover_songs": 5,
        "fame": ["known", "balanced"],  # the fame settings offered (recommend.FAME_BANDS)
        "alike": 3,  # alike songs and artists on a song's or artist's page
        "collage_layouts": True,  # the album collages page and its layouts, open to all as its pictures are the covers
        "top_rows": 10,  # rows of a top list
        "history_days": 365,  # how far back the statistics reach
        "custom_range": False,
        "import_history": False,
        "release_artists": 10,  # artists whose new releases show (music/releases.py)
        "release_ahead_days": 30,  # how far ahead the coming releases show
        "release_alerts": False,  # a notification on a release day
        "share_designs": ["list", "grid", "polaroid", "moments"],  # a period's share card (api/share.py), the cover ones open to all
        "wrapped_mark": True,  # Songlog's name under a shared summary slide
        "wrapped_scale": 1,  # a shared slide's size: 1080 x 1920 times this
        "wrapped_all": False,  # every slide of a summary saved at once
        "wrapped_again": 0,  # past summaries that open again
        "ads": True,
        "ai_days": 7,
        "friends": 10,  # friends, with the requests sent (supabase friend_limit())
        "friend_periods": ["week"],  # the periods a friend is compared on
        "friend_discover": False,  # a friend's songs never played here, on their page
        "layouts": False,  # the statistics' layouts other than Classic (api/settings.py LAYOUTS)
        "backdrops": ["a", "b"],  # the Classic layout's backgrounds (api/settings.py BACKDROPS)
    },
    PREMIUM: {
        "discover_days": 1,
        "discover_artists": 11,
        "discover_songs": 10,
        "fame": ["known", "balanced", "lesser"],
        "alike": 12,
        "collage_layouts": True,
        "top_rows": None,
        "history_days": None,
        "custom_range": True,
        "import_history": True,
        "release_artists": None,
        "release_ahead_days": 150,
        "release_alerts": True,
        "share_designs": ["list", "receipt", "grid", "poster", "cassette", "polaroid", "moments"],
        "wrapped_mark": False,
        "wrapped_scale": 2,
        "wrapped_all": True,
        "wrapped_again": 3,
        "ads": False,
        "ai_days": 1,
        "friends": None,
        "friend_periods": ["week", "month", "year", "all"],
        "friend_discover": True,
        "layouts": True,
        "backdrops": ["a", "b", "e", "h"],
    },
}

# What Premium adds, as the account page lists it
BENEFITS = ("history", "discover", "lesser", "lists", "range", "import", "releases", "share", "wrapped", "alike", "friends",
            "layouts", "ads")


# For checking how the free plan looks on an account with Premium: PLAYLIST_TRACKER_PLAN=free
FORCED_ENV = "PLAYLIST_TRACKER_PLAN"


def current() -> str:
    """The plan in use: the account's, free without one. An app without an account service set up (built for one
    person) has everything."""
    forced = os.environ.get(FORCED_ENV)
    if forced in LIMITS:
        return forced
    if not account.configured():
        return PREMIUM
    return account.plan()


def limits(plan: str | None = None) -> dict:
    return LIMITS[plan or current()]


def info() -> dict:
    """The plan for the window: {plan, premium, limits}."""
    plan = current()
    return {"plan": plan, "premium": plan == PREMIUM, "limits": LIMITS[plan]}


def card() -> dict:
    """The Premium card of the account page: the plan, what Premium adds, and the way to it."""
    premium = current() == PREMIUM
    return {
        "title": t("premium.title"), "premium": premium,
        "state": t("premium.state.premium" if premium else "premium.state.free"),
        "benefits": [t(f"premium.benefit.{name}") for name in BENEFITS],
        "upgrade": t("premium.upgrade"), "soon": t("premium.soon"),
    }
