"""
A period's share card (chosen 2026-12-05): a 1080 x 1920 picture of the period's listening in one of the designs,
the list, moments and the two cover ones (grid, polaroid) on the free plan and every one with Premium (plan
share_designs), as nobody pays for a design whose picture is the covers. The window draws it (components/
ShareCard.tsx) from what this gives: the period's name, its time, plays, songs and artists, its top songs with their
covers and its top artists with their photos. The festival poster is SONGLOG FEST for everyone.
"""

from __future__ import annotations

from playlist_tracker.api import credits
from playlist_tracker.api.moments import items as moment_items
from playlist_tracker.api.overview import artist_url, bounds, cover_url, title
from playlist_tracker.core import plan
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening

DESIGNS = ("list", "receipt", "grid", "poster", "cassette", "polaroid", "moments")
TOP_SONGS = 5
TOP_ARTISTS = 9
# The artists with their photos on the list design, whose credit goes under it (api/credits.py)
LIST_ARTISTS = 5


def card(period: str, offset: int) -> dict:
    offset, start, end = bounds(period, offset)
    found = listening.summary(start, end)
    minutes = found["minutes"]
    kind = "range" if listening.picked_range(period) else period
    limits = plan.limits()
    artists = listening.top_artists(start, end, TOP_ARTISTS)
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
        "fest": t("share.fest"),
        "songs": [{"title": r["name"], "artist": r["artist"], "plays": r["plays"],
                   "image": cover_url(r["artist"], r.get("album"), r["name"])}
                  for r in listening.top_tracks(start, end, TOP_SONGS)],
        "top_artists": [{"name": r["name"], "plays": r["plays"], "image": artist_url(r["name"])} for r in artists],
        "credit": credits.line(r["name"] for r in artists[:LIST_ARTISTS]),
        # The moments design (api/moments.py)
        "moments_title": t("share.design.moments"),
        "moments": moment_items(start, end),
        "moments_empty": t("moments.empty"),
    }
