"""
The music apps plays are recorded from on this computer, as the phone's MusicApps.kt: each app's id, as a play keeps
it ("spotify", "ytmusic" ...), how Windows names its media session (its app id), and the names of a video app's
songs made plain. The user turns apps off in the settings (RECORD_APPS, the ids of those on). Web browsers are off
unless turned on: Windows does not say which page plays, so YouTube Music cannot be told from any other video.
"""

import re

from playlist_tracker.core.config import load_config

APPS = {
    "spotify": "Spotify",
    "ytmusic": "YouTube Music",
    "apple": "Apple Music",
    "deezer": "Deezer",
    "soundcloud": "SoundCloud",
    "amazon": "Amazon Music",
    "tidal": "Tidal",
    "browser": "Web browser",
}
RECORD_KEY = "RECORD_APPS"
OFF_UNLESS_ASKED = {"browser"}

# Parts of the Windows app id (lower case) by the app they belong to; checked in this order
WINDOWS_IDS = (
    ("spotify", "spotify"),
    ("applemusic", "apple"),
    ("deezer", "deezer"),
    ("tidal", "tidal"),
    ("amazonmusic", "amazon"),
    ("youtube-music", "ytmusic"),
    ("youtubemusic", "ytmusic"),
    ("soundcloud", "soundcloud"),
    ("chrome", "browser"),
    ("msedge", "browser"),
    ("firefox", "browser"),
    ("308046b0af4a39cb", "browser"),  # Firefox's app id
    ("opera", "browser"),
    ("brave", "browser"),
)

_TOPIC = re.compile(r"\s+-\s+Topic$", re.IGNORECASE)
_NOTE = re.compile(r"\s*[(\[](official\s+(music\s+)?(video|audio|visualizer|lyric\s+video)|lyrics?(\s+video)?|"
                   r"audio|video|visualizer|hd|4k)[)\]]\s*$", re.IGNORECASE)


def app_of(app_id: str | None) -> str | None:
    """The app a Windows media session belongs to, None for one that is not a music app."""
    text = (app_id or "").lower()
    return next((app for part, app in WINDOWS_IDS if part in text), None)


def recorded(config: dict | None = None) -> set[str]:
    """The ids of the apps recorded: every app but the browsers, unless the user chose."""
    saved = (load_config() if config is None else config).get(RECORD_KEY)
    if not isinstance(saved, list):
        return set(APPS) - OFF_UNLESS_ASKED
    return {app for app in saved if app in APPS}


def clean(app: str | None, artist: str, title: str) -> tuple[str, str]:
    """The artist and title as plays keep them: "Artist - Topic" channels and "(Official Video)" notes of video apps
    left out. Spotify's names stay as they are, so its plays keep their keys."""
    if not app or app == "spotify":
        return artist, title
    while True:
        shorter = _NOTE.sub("", title)
        if shorter == title:
            break
        title = shorter
    return _TOPIC.sub("", artist).strip(), title.strip()
