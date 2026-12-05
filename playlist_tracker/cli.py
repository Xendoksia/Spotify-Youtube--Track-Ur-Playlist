"""
Command line, for reading the listening history without the window (see cli.py in the repository's root).

    python cli.py listening recent                       Show the last recorded plays
    python cli.py listening stats [week|month|year|all]  Show the most played tracks and artists
"""

from __future__ import annotations

import sys
from datetime import timedelta

from playlist_tracker.core.errors import TrackerError
from playlist_tracker.core.text import format_date, track_label
from playlist_tracker.music import listening


def run_listening(command: str, args: list[str]) -> None:
    if command == "recent":
        for p in reversed(listening.recent_plays(30)):
            print(f"{format_date(p['played_at'])}  [{p['source']}]  {track_label(p)}")
    elif command == "stats" and (not args or args[0] in listening.PERIODS):
        start, end = listening.period_range(args[0] if args else "week")
        s = listening.summary(start, end)
        print(f"{start:%Y-%m-%d} – {end - timedelta(seconds=1):%Y-%m-%d}: {s['plays']} plays, "
              f"{s['minutes']} minutes, {s['tracks']} tracks, {s['artists']} artists\n")
        print("Top tracks:")
        for i, r in enumerate(listening.top_tracks(start, end), 1):
            print(f"  {i:>2}. {r['plays']:>4}×  {track_label(r)}")
        print("\nTop artists:")
        for i, r in enumerate(listening.top_artists(start, end), 1):
            print(f"  {i:>2}. {r['plays']:>4}×  {r['name']}")
    else:
        print(__doc__)


def main() -> None:
    if len(sys.argv) < 3:
        print(__doc__)
        return
    section, command, args = sys.argv[1].lower(), sys.argv[2].lower(), sys.argv[3:]
    try:
        if section == "listening":
            run_listening(command, args)
        else:
            print(__doc__)
    except TrackerError as error:
        sys.exit(str(error))
