"""
A period's share card (chosen 2026-12-05): a 1080 x 1920 picture of the period's listening in one of the designs,
the list one on the free plan and every one with Premium (plan share_designs). The window draws it (components/
ShareCard.tsx) from what this gives: the period's name, its time, plays, songs and artists, its top songs with their
covers and its top artists with their photos, and the account's first name for the festival poster.
"""

from __future__ import annotations

from playlist_tracker.api.overview import artist_url, bounds, cover_url, title
from playlist_tracker.core import account, plan
from playlist_tracker.core import i18n
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening

DESIGNS = ("list", "receipt", "grid", "poster", "cassette", "polaroid")
TOP_SONGS = 5
TOP_ARTISTS = 9


def upper(text: str) -> str:
    """Capitals as the language writes them: Deniz is DENİZ in Turkish."""
    if i18n.current() == "tr":
        text = text.replace("i", "İ").replace("ı", "I")
    return text.upper()


def card(period: str, offset: int) -> dict:
    offset, start, end = bounds(period, offset)
    found = listening.summary(start, end)
    minutes = found["minutes"]
    kind = "range" if listening.picked_range(period) else period
    user = account.profile() or {}
    name = (user.get("name") or "").split()
    limits = plan.limits()
    return {
        "designs": [{"id": d, "name": t(f"share.design.{d}"), "locked": d not in limits["share_designs"]}
                    for d in DESIGNS],
        "mark": limits["wrapped_mark"],
        "caption": t(f"share.caption.{kind}"),
        "period": title(period, start, end),
        "time": t("stats.hours_minutes", hours=number(minutes // 60), minutes=number(minutes % 60)),
        "hours": number(minutes // 60),
        "plays": number(found["plays"]),
        "tracks": number(found["tracks"]),
        "artists": number(found["artists"]),
        "more_artists": max(0, found["artists"] - TOP_ARTISTS),
        "fest": t("share.fest", name=upper(name[0])) if name else t("share.fest_plain"),
        "songs": [{"title": r["name"], "artist": r["artist"], "plays": r["plays"],
                   "image": cover_url(r["artist"], r.get("album"), r["name"])}
                  for r in listening.top_tracks(start, end, TOP_SONGS)],
        "top_artists": [{"name": r["name"], "plays": r["plays"], "image": artist_url(r["name"])}
                        for r in listening.top_artists(start, end, TOP_ARTISTS)],
    }
