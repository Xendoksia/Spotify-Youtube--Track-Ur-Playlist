"""
The music apps plays are recorded from on this computer, as the phone's MusicApps.kt: each app's id, as a play keeps
it ("spotify", "ytmusic" ...), how Windows names its media session (its app id), and the names of a video app's
songs made plain. The user turns apps off in the settings (RECORD_APPS, the ids of those on). Web browsers are off
unless turned on: Windows does not say which page plays, so YouTube Music cannot be told from any other video.
"""

import re
import unicodedata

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
# The sites told from a browser window's title, which names the open tab: "Points of Authority | YouTube Music",
# "Apple Music - Web Player", "Top Music Charts - Apple Music", "Numb (Official Video) - YouTube". A browser adds its
# own name after it ("- Opera"), so a site's name ends the title or comes before " - ". A play from a site keeps the
# app id it counts as, so it counts with that app's plays, plain YouTube with YouTube Music's. Checked in this order,
# each with whether its name alone tells it: Apple Music names the page open rather than the song, while plain
# YouTube must name the song, as it may be open on another video while the song plays in a tab behind it. Spotify's
# web player names its tab only "Song • Artist" while it plays ("Spotify – Web Player" when it does not), so it is
# told by that dot beside the song's name, last as other pages may write a dot too
_SITE_END = r"(?=\s+[-–—]\s+|$)"
SITES = (
    ("ytmusic", re.compile(r"(^|\s[-–—|]\s)YouTube Music" + _SITE_END), True),
    ("apple", re.compile(r"(^|\s[-–—|]\s|\son\s)Apple Music" + _SITE_END), True),
    ("soundcloud", re.compile(r"(^|\s[-–—|]\s|\son\s)SoundCloud" + _SITE_END), True),
    ("deezer", re.compile(r"(^|\s[-–—|]\s)Deezer" + _SITE_END), True),
    ("ytmusic", re.compile(r"(^|\s[-–—|]\s)YouTube" + _SITE_END), False),
    ("spotify", re.compile(r"(^|\s[-–—|]\s)Spotify" + _SITE_END), False),
    ("spotify", re.compile(r"\S\s•\s\S"), False),
)
# Marks some sites put in their titles to set the writing direction
_MARKS = re.compile("[‎‏‪-‮⁦-⁩]")

# Set once the user answered, after signing in, whether a browser is recorded (asked once on this computer)
BROWSER_ASKED_KEY = "BROWSER_ASKED"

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

# Words that make a video another take on the song it names rather than the song: a remix, a sped up or slowed
# upload, a live, acoustic, epic or piano take, a cover, a karaoke or reaction video, a loop of hours, a full album,
# a #shorts clip, in English, Turkish, Spanish and Portuguese, and any "... Version" or "... Mix" but the album, radio
# or original one ("Female Version", "Taylor's Version", "Club Mix"). Such a video counts only when Deezer has that
# take under the same artist, who has the song itself too (artwork.in_catalog). "Edit" is left out on purpose: a TV
# or radio edit is the song. The phone's MusicApps.kt and data/catalog.dart hold the same words
_VERSION_WORDS = (
    r"remix|rmx|bootleg|flip|rework|vip|remake|reprise|nightcore|daycore|sped[\s-]?up|speed[\s-]?up|"
    r"h[ıiİI]zland[ıiİI]r[ıiİI]lm[ıiİI][şŞsS]|slowed|yava[şŞsS]lat[ıiİI]lm[ıiİI][şŞsS]|reverb(?:ed)?|8d|"
    r"bass[\s-]?boost(?:ed)?|instrumental|enstr[üÜuU]mantal|a[\s-]?cappella|acapp?ella|vocals?[\s-]only|"
    r"backing[\s-]track|karaoke|live|canl[ıiİI]|en[\s-]vivo|ao[\s-]vivo|acoustic|akustik|ac[úÚuU]stic[oa]|"
    r"unplugged|sessions?|rehearsal|soundcheck|demo|outtake|extended|epic|orchestral|symphonic|piano|"
    r"music[\s-]?box|8[\s-]?bit|lo[\s-]?fi|phonk|hardstyle|jersey[\s-]club|audio[\s-]edit|teaser|trailer|snippet|"
    r"loop(?:ed)?|full[\s-]album|[aá]lbum[\s-]completo|concert|cover|reaction|reacts|reacting|tutorial|parody|"
    r"shorts|\d+[\s-]?(?:hours?|hrs?|saat)"
)
_VERSION_KIND = (r"(?!(?:album|single|radio|original|explicit|clean|official|full|tv|short|main|lp|ep|mono|stereo|"
                 r"remaster(?:ed)?|new|\d+)(?!\w))\w+(?:['’]s)?")
VERSION = re.compile(rf"(?<!\w)(?:({_VERSION_WORDS})|({_VERSION_KIND})\s+(version|ver\.?|versi[oóÓ]n|versiyon(?:u)?"
                     r"|mix))(?!\w)", re.IGNORECASE)
_FOLD = str.maketrans({"ı": "i", "ş": "s", "ü": "u", "ç": "c", "ğ": "g", "ö": "o", "á": "a", "ú": "u", "ó": "o",
                       "̇": None})
_VERSION_SPELLINGS = {
    "speedup": "spedup", "hizlandirilmis": "spedup", "yavaslatilmis": "slowed", "reverbed": "reverb",
    "bassboosted": "bassboost", "enstrumantal": "instrumental", "acappella": "acapella", "vocalonly": "acapella",
    "vocalsonly": "acapella", "canli": "live", "envivo": "live", "aovivo": "live", "akustik": "acoustic",
    "acustico": "acoustic", "acustica": "acoustic", "sessions": "session", "looped": "loop",
    "albumcompleto": "fullalbum", "reacts": "reaction", "reacting": "reaction",
}


def _version_word(text: str) -> str:
    plain = re.sub(r"[\W_]", "", text.lower().translate(_FOLD))
    return "hours" if re.fullmatch(r"\d+(hours?|hrs?|saat)", plain) else _VERSION_SPELLINGS.get(plain, plain)


def versions(text: str) -> set[str]:
    """The takes a title names, the same however they are spelled: "Sped Up" and "speed-up" are "spedup", "Canlı" and
    "En Vivo" are "live", "Female Version" is "femaleversion"."""
    found = set()
    for match in VERSION.finditer(text or ""):
        word, kind, suffix = match.groups()
        found.add(_version_word(word) if word else
                  _version_word(kind) + ("mix" if suffix.lower() == "mix" else "version"))
    return found


def _kept(text: str) -> str:
    """The take words of a note cleaned away, as written: "Remix" of "(Official Remix Video)"."""
    return " ".join(match.group(0) for match in VERSION.finditer(text))


# Words that mark a video's note rather than the song: "(Official Video)", "[Lyrics]", "(Mashup)", "【MV】",
# "(Şarkı Sözleri)", "(Tradução)", "(HD)". A note naming another version (Remix, Live, Acoustic, Remastered) is kept,
# as it is another song in the statistics, and a note mixing both keeps its take: "(Official Remix Video)" is "(Remix)"
_NOISE = (r"official|video|audio|lyrics?|visuali[sz]er|mash-?up|hd|hq|4k|8k|1080p|720p|m\s*/?\s*v|clip|klip|"
          r"sözleri|sözler|letra|legendad[oa]|altyaz\w*|subtitles?|subtitulad[oa]s?|subs?|cc|tradu\w*|paroles|"
          r"[çc]eviri|歌詞|가사|full\s+song|music")
_TOPIC = re.compile(r"\s+-\s+Topic$", re.IGNORECASE)
_VEVO = re.compile(r"(?<=\w)VEVO$|\s+(official|vevo)$", re.IGNORECASE)
_BRACKETS = re.compile(r"\s*[(\[【「『（［](?P<inside>[^()\[\]【】「」『』（）［］]*)[)\]】」』）］]", re.IGNORECASE)
_NOISY = re.compile(rf"\b({_NOISE})\b", re.IGNORECASE)
# Such words after a dash, " - Official Video" or " -MUSiC CLiP-", or ending the title, " Lyrics", "」Official MV"
_DASH_TAIL = re.compile(rf"\s+[-–—~]\s*((?:{_NOISE})(?:\s+(?:{_NOISE}))*)\s*[-–—~]?\s*$", re.IGNORECASE)
_WORD_TAIL = re.compile(r"(?:\s+|(?<=[」』】）)\]]))(?:with\s+)?(lyrics?(?:\s+video)?|mash-?up|"
                        r"official\s+(?:music\s+)?(?:video|audio|m\s*/?\s*v)|music\s+video|m\s*/?\s*v)\s*$",
                        re.IGNORECASE)
# A title quoted after its artist, as Korean and Japanese channels write it: "'How You Like That' M/V",
# "YOASOBI「夜に駆ける」"
_QUOTED = re.compile(r"^[\"'“‘](.+)[\"'”’]$")
_ARTIST_QUOTED = re.compile(r"^(.+?)\s*[「『](.+)[」』]$")
_PIPE = re.compile(r"\s*[|｜]\s*.*$")
# Hashtags such as "#LinkinPark" say nothing of the song, but "#shorts" marks a clip of it
_HASHTAG = re.compile(r"(?<!\S)#\w+")
_SHORTS = re.compile(r"(?<!\S)#shorts?(?!\w)", re.IGNORECASE)
# Emoji and other marks standing alone between words: "Numb 🔥 (Lyrics)"
_MARK_KINDS = {"So", "Sk", "Cf", "Mn", "Me", "Cs"}
# Not a song but songs stitched together: never recorded
# also two songs or bands joined with "x" or "vs" ("Starset x Breaking Benjamin - Monster"), which in a video app
# is a mashup far more often than a real duet
_STITCHED = re.compile(r"\b(mash[\s-]?ups?|medley|megamix|vs\.?)(?!\w)|\s[x×]\s", re.IGNORECASE)


def skipped(app: str | None, title: str) -> bool:
    """Whether a video app plays a mashup, medley or megamix, which is not one song and is not recorded. Spotify's
    tracks are real releases and always count."""
    return bool(app) and app != "spotify" and bool(_STITCHED.search(title or ""))


def app_of(app_id: str | None) -> str | None:
    """The app a Windows media session belongs to, None for one that is not a music app."""
    text = (app_id or "").lower()
    return next((app for part, app in WINDOWS_IDS if part in text), None)


def site_of(title: str, window_titles: list[str]) -> str | None:
    """The site a browser plays a song from, told by its windows' titles (each names its open tab): the window that
    names the song comes first, else a music site open in any of them when they all name the same one. None when
    the tab playing is not open in front, as Windows does not say which page plays."""
    song = " ".join((title or "").split()).casefold()
    named, alone = set(), set()
    for text in window_titles:
        text = " ".join(_MARKS.sub("", text).split())
        site = next(((app, by_name) for app, pattern, by_name in SITES if pattern.search(text)), None)
        if site and song and song in text.casefold():
            named.add(site[0])
        elif site and site[1]:
            alone.add(site[0])
    if named or len(alone) != 1:
        return named.pop() if len(named) == 1 else None
    return alone.pop()


def recorded(config: dict | None = None) -> set[str]:
    """The ids of the apps recorded: every app but the browsers, unless the user chose."""
    saved = (load_config() if config is None else config).get(RECORD_KEY)
    if not isinstance(saved, list):
        return set(APPS) - OFF_UNLESS_ASKED
    return {app for app in saved if app in APPS}


def _note(match: re.Match) -> str:
    """A bracketed note as it stays: gone when it is the video's ("(Official Video)"), only its take when it mixes both
    ("(Official Remix Video)" is "(Remix)"), whole when it is the song's ("(feat. Eminem)", "(Live at Wembley)")."""
    if not _NOISY.search(match.group("inside")):
        return match.group(0)
    take = _kept(match.group("inside"))
    return f" ({take})" if take else ""


def clean(app: str | None, artist: str, title: str) -> tuple[str, str]:
    """The artist and title as plays keep them. A video app plays any video as a song, so its names lose what only
    the video carries: the "Artist - Topic", "ArtistVEVO" and "Artist Official" channels, everything after a "|",
    hashtags, emoji, the artist written again at the start ("Linkin Park - Numb", "Thousand Foot Krutch: Fly On The
    Wall") or end, notes in brackets such as "(Official Video)", "[Lyrics]", "(Mashup)" or "(Şarkı Sözleri)", and such
    words after a dash or at the end. A take named in what goes stays in brackets, so the catalog check sees it:
    "Numb | Slowed + Reverb" is "Numb (Slowed Reverb)", "Numb #shorts" is "Numb (Shorts)". Spotify's names stay as
    they are, so its plays keep their keys. The phone's MusicApps.kt cleans by the same rules."""
    if not app or app == "spotify":
        return artist, title
    artist = _VEVO.sub("", _TOPIC.sub("", artist.strip())).strip() or artist.strip()
    pipe = _PIPE.search(title)
    takes = [_kept(pipe.group(0))] if pipe else []
    if _SHORTS.search(title):
        takes.append("Shorts")
    name = _PIPE.sub("", title).strip() or title.strip()
    name = _HASHTAG.sub("", name).strip() or name
    for separator in (" - ", " – ", " — ", ": "):
        head, found, rest = name.partition(separator)
        # Compared without spaces, so "LinkinParkVEVO" finds "Linkin Park - Numb", whose artist is the better one
        if found and rest and "".join(head.split()).casefold() == "".join(artist.split()).casefold():
            artist, name = head.strip(), rest.strip()
            break
    for separator in (" - ", " – ", " — "):
        rest, found, tail = name.rpartition(separator)
        # The artist written at the end instead, as YouTube's "Numb (Official Music Video) – Linkin Park"
        if found and rest and "".join(tail.split()).casefold() == "".join(artist.split()).casefold():
            name = rest.strip()
            break
    while True:
        shorter = _WORD_TAIL.sub("", _DASH_TAIL.sub("", _BRACKETS.sub(_note, name))).strip()
        if shorter == name or not shorter:
            break
        name = shorter
    quoted = _ARTIST_QUOTED.match(name)
    if quoted and "".join(quoted.group(1).split()).casefold() == "".join(artist.split()).casefold():
        name = quoted.group(2).strip()
    name = (_QUOTED.match(name) or [name, name])[1].strip() or name
    words = [word for word in name.split() if not all(unicodedata.category(c) in _MARK_KINDS for c in word)]
    take = " ".join(take for take in takes if take)
    name = " ".join(words + ([f"({take})"] if take else []))
    return artist, name or title.strip()
