"""
The moments of a period in words (music/moments.py), for last week's card on top of the statistics on Mondays, its
row in the bell and the moments share card (api/share.py).
"""

from __future__ import annotations

from datetime import datetime

from playlist_tracker.api.overview import bounds, title
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import listening, moments as found_moments
from playlist_tracker.music.text import month_name, plays_text


def items(start: datetime, end: datetime) -> list[dict]:
    """Each moment as its kind, a small label, a title and a line under it."""
    shown = []
    for moment in found_moments.moments(start, end):
        if moment["kind"] == "milestone":
            at = listening.from_utc(moment["at"]).astimezone()
            shown.append({"kind": "milestone", "label": t("moments.milestone"),
                          "title": t(f"moments.milestone.{moment['type']}", count=number(moment["count"]),
                                     artist=moment["artist"] or moment["name"], track=moment["name"]),
                          "detail": t("moments.milestone.when", date=f"{at.day} {month_name(at.month)}"),
                          "badge": number(moment["count"])})
        elif moment["kind"] == "discovery":
            shown.append({"kind": "discovery", "label": t("moments.discovery"), "title": moment["name"],
                          "detail": t("moments.discovery.text", count=number(moment["plays"])), "badge": ""})
        else:
            shown.append({"kind": "device", "label": t("moments.device"),
                          "title": t(f"moments.device.{moment['where']}"),
                          "detail": t("moments.device.text", share=t("stats.percent", value=moment["share"]),
                                      plays=plays_text(moment["plays"])), "badge": ""})
    return shown


def last_week() -> dict:
    """Last week's moments, for the card on Mondays and the bell: none when nothing stood out."""
    _, start, end = bounds("week", 1)
    return {"title": t("moments.title"), "period": title("week", start, end), "items": items(start, end)}
