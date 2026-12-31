"""
The credit Wikimedia Commons photos' licences ask for (chosen 2026-12-31): the photo credits page at the bottom of How
it works, listing each artist photo the app shows with its photographer, licence and source, grouped by licence, and
one line under a saved share card or summary slide naming the photos on it. The line groups the photographers by
licence so it stays short: "Photos: A, B (CC BY-SA 4.0), C (CC BY 2.0) · Wikimedia Commons". Only Commons photos
have a credit (music/artwork.py photo_credit). The phone does the same (data/photo_credits.dart).
"""

from __future__ import annotations

from urllib.parse import parse_qs, urlparse

from playlist_tracker.api.overview import artist_url
from playlist_tracker.core.i18n import number, t
from playlist_tracker.music import artwork, listening, recommend

PHOTO_ROUTE = "/api/artist-photo"


def grouped(found: list[dict]) -> list[tuple[str, list[str]]]:
    """The photographers by licence, each licence where it first comes, a photographer named once in each."""
    groups: dict[str, list[str]] = {}
    for credit in found:
        authors = groups.setdefault(credit.get("license") or "", [])
        author = credit.get("author") or t("credits.unknown")
        if author not in authors:
            authors.append(author)
    return list(groups.items())


def line(names) -> str:
    """The credit line for the artist photos of these names, "" when none of them has one."""
    found = [credit for name in dict.fromkeys(names) if (credit := artwork.photo_credit(name))]
    if not found:
        return ""
    parts = [f"{', '.join(authors)} ({licence})" if licence else ", ".join(authors)
             for licence, authors in grouped(found)]
    return t("credits.line_one" if len(found) == 1 else "credits.line", credits=", ".join(parts))


def names_in(value) -> list[str]:
    """The artists whose photos a slide shows: every artist photo address in it, in order."""
    found: list[str] = []

    def walk(item):
        if isinstance(item, str):
            if item.startswith(PHOTO_ROUTE + "?"):
                name = parse_qs(urlparse(item).query).get("name", [""])[0]
                if name and name not in found:
                    found.append(name)
        elif isinstance(item, dict):
            for inner in item.values():
                walk(inner)
        elif isinstance(item, list):
            for inner in item:
                walk(inner)

    walk(value)
    return found


def _artists() -> list[str]:
    """The artists whose photos the app shows: the ones played, then the ones Discover suggests."""
    names = [artist["name"] for artist in listening.credited_artists()]
    saved = recommend._read_discover() or {}
    names += [artist["name"] for artist in saved.get("artists", [])]
    return list(dict.fromkeys(names))


def page() -> dict:
    """The photo credits page: the photos with a credit, by licence, the licence with most photos first."""
    groups: dict[str, list[dict]] = {}
    # Read once rather than for each artist
    kept = artwork.all_photo_credits()
    for name in _artists():
        credit = kept.get(artwork.artist_path(name).name)
        if credit:
            groups.setdefault(credit.get("license") or t("credits.no_license"), []).append({
                "artist": name, "author": t("credits.by", author=credit.get("author") or t("credits.unknown")),
                "source": credit.get("source") or "", "image": artist_url(name)})
    ordered = sorted(groups.items(), key=lambda group: (-len(group[1]), group[0]))
    return {
        "title": t("credits.title"), "summary": t("credits.summary"), "empty": t("credits.empty"),
        "source": t("credits.source"),
        "groups": [{"license": licence, "count": t("credits.count_one" if len(rows) == 1 else "credits.count",
                                                     count=number(len(rows))),
                    "rows": sorted(rows, key=lambda row: listening.key(row["artist"]))}
                   for licence, rows in ordered],
    }
