"""
Where a song or an artist opens when tapped in Discover, the feed or a page's alike songs: the music app chosen on
this device, asked once after signing in and changed in the settings. Each is only its own search page or app,
opened with the artist and the song's name, without any of the services' APIs. The phone app keeps the same list
(lib/data/open_in.dart).
"""

from __future__ import annotations

from urllib.parse import quote

SERVICES = ("spotify", "ytmusic", "youtube", "apple")
DEFAULT = SERVICES[0]
# The service chosen on this computer; not set until the question after signing in was answered
KEY = "OPEN_IN"


def current(config: dict) -> str:
    return config.get(KEY) if config.get(KEY) in SERVICES else DEFAULT


def query(*words: str) -> str:
    return " ".join(word for word in words if word)


def link(service: str, *words: str) -> str:
    """The service's web search for an artist or song, which also opens its app where one takes such links"""
    text = query(*words)
    if service == "ytmusic":
        return "https://music.youtube.com/search?q=" + quote(text)
    if service == "youtube":
        return "https://www.youtube.com/results?search_query=" + quote(text)
    if service == "apple":
        return "https://music.apple.com/search?term=" + quote(text)
    return "https://open.spotify.com/search/" + quote(text)
