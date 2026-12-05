# Songlog

![Listening statistics](docs/statistics.png)

Songlog records what you play in Spotify on your own computer and phone and turns it into statistics, discoveries
and monthly summaries. It does not use the Spotify API: on Windows it reads what the Spotify app plays from the
media controls, and on Android from the media notification. Your plays are your own record, kept on your device and
synced between your devices through your account.

## Screenshots

| | |
|---|---|
| ![Artist page](docs/artist.png) | ![Recently played](docs/recent.png) |
| **Artist page:** plays over time, most played tracks and a few words about the artist | **Recently played**, by day, with the song playing now and the mini player along the bottom |
| ![Light theme](docs/statistics-light.png) | |
| **Light theme**, or follow the Windows setting | |

The screenshots are taken by the window itself: `PLAYLIST_TRACKER_SCREENSHOT=file.png npx electron .` in
`desktop/` saves the page a few seconds after it opens and quits (`PLAYLIST_TRACKER_SCREENSHOT_JS` runs in the page
first, e.g. to click a section).

## Features

- **Recording:** a song counts once it has played for 30 seconds, and the time actually listened is stored. The
  computer records the Spotify desktop app, the phone records Spotify on Android, and each play remembers its device.
- **Statistics** per week, month, year, all time or days you pick: your number one track, artist and album, top
  lists with each one's move since the period before (▲ ▼, NEW, ↺ when back after a break) and a full list page
  with a podium, discoveries, genres as a ring and their change over time, listening time, plays by day and by hour
  of day, how varied the period was, your listening streak, the age of the music you play, milestones, what you
  played a year ago and the songs you used to love and stopped playing.
- **Pages of their own** for every track, artist and album: first and last play, plays over time, a track's hours
  and its climb among all your tracks, an album as a record with how often you played each track, a few words
  about an artist (from MusicBrainz and Wikidata), and the songs and artists most alike.
- **Album collages:** a 3×3 collage of the period's most played covers, and with Premium eight more layouts
  (tiered, sized by plays, record shelf, polaroids, film strip, fanned deck, orbit, the number one in front),
  saved or shared as pictures.
- **Search** through every track, artist and album you have played.
- **Discover:** artists and songs you have never played, worked out from your own plays with similarity models
  built from ListenBrainz' open listening data and Deezer's similar artists, with a reason for each, 30-second previews and a choice
  between well-known and lesser-known picks. A report shows which suggestions you went on to play. A note at the
  top sums up your week: the artist you played most, songs heard for the first time, the part of the day you
  listen in, the change from the week before and songs to go back to.
- **Monthly and yearly summaries:** a story of slides on the 1st of each month (and of the year in January) in
  several looks, with seasonal ones for New Year, spring, summer and autumn. A notification says it is ready, the
  bell keeps it until you open it, and every slide can be saved or shared.
- **Mini player:** the song playing now along the bottom of the window, opening its page.
- **Phone app** (Flutter, `mobile/`): the same statistics, pages, Discover and summaries, recording on the phone
  and the plays of every device together.
- **Account and sync:** log in with Google to sync your plays, language and theme between your devices
  (through [Supabase](https://supabase.com)). Everything also works on the computer without an account.
- **Bring in your older listening:** ask Spotify for your extended streaming history and add the ZIP it sends,
  and the plays from before you installed Songlog count too. Plays already recorded are not counted twice.
- **Runs in the background:** closing the window keeps the app in the system tray, where recording can be
  paused, and it can start with Windows.
- English and Turkish, light and dark theme (or follow the system).

### Free and Premium

| | Free | Premium |
|---|---|---|
| Statistics reach | The last 12 months | All time |
| Days you pick | | ✓ |
| Top lists | The first 10 | All 100 |
| Discover | Weekly, 5 artists and 5 songs | Daily, 11 artists and 10 songs, lesser-known picks too |
| Alike songs and artists | 3 | 12 |
| Weekly note | Every Monday | Every day |
| Collage layouts | 3×3 | 8 more |
| Summary sharing | With Songlog's name | Without it, at twice the size, all slides at once |
| Past summaries | Opened once | The last 3 open again |
| History import | | ✓ |

Buying Premium is not available yet.

## Requirements

- Windows for the desktop app (it reads Windows' media controls), Android for the phone app
- The Spotify app on the device you listen on. No Spotify developer account or API key is needed.
- To build from the code: [Python 3.9+](https://www.python.org/downloads/), [Node.js 22.12+](https://nodejs.org)
  and, for the phone, [Flutter](https://flutter.dev)

## Building

The desktop installer:

```
python -m pip install pyinstaller -r requirements.txt
cd desktop
npm install
npm run dist
```

This creates `desktop\release\Songlog Setup 1.0.0.exe`. It is not signed, so Windows asks whether to run it:
**More info → Run anyway**. The installed app keeps its data in `%APPDATA%\Playlist Tracker`.

To run the window from the code instead, with its data in the repository folder:

```
python -m pip install -r requirements.txt
cd desktop
npm install
npm start
```

The phone app needs the Supabase settings in `mobile/config.json`:

```
cd mobile
flutter build apk --release --dart-define-from-file=config.json
```

### Command line

```
python cli.py listening recent          # the last recorded plays
python cli.py listening stats month     # most played this week/month/year/all
```

### Tests

```
python -m unittest
cd mobile && flutter test
```

The Python tests use only the standard library and never touch your databases, `config.json` or any service.

### Configuration

`config.json` beside the data (see `config.example.json`):

| Key | Description |
|---|---|
| `SUPABASE_URL`, `SUPABASE_KEY` | Supabase project and its publishable key, for the account and sync (optional) |
| `LANGUAGE` | Interface language: `en` or `tr` (optional, default: system language) |
| `THEME` | `system`, `light` or `dark` (optional, default `system`) |
| `CLOSE_TO_TRAY` | Keep running in the system tray when the window is closed (optional, default `true`) |

## Limitations

- Only Spotify is recorded, and only while Songlog runs (open or in the tray on the computer, with notification
  access on the phone).
- Listening from before Songlog was installed is unknown unless you bring in your Spotify history, so the numbers
  can differ from Spotify's own Wrapped.

## Data and privacy

The computer keeps the main copy in `%APPDATA%\Playlist Tracker` (in the repository folder when it runs from the
code):

| File | Contents |
|---|---|
| `config.json` | Settings and the account session. **Do not share it.** |
| `listening.db` | Your recorded plays (SQLite) |
| `artwork/` | Cached album covers and artist photos |

They are listed in `.gitignore` and never committed. Besides your own Supabase account, the app asks Deezer's
public search for covers, artist photos, previews and similar artists, and MusicBrainz and Wikidata for artists'
genres and facts. The similarity models ship with the app and work offline. Only artist, track and album names are sent, with no account involved.

## Files

| File | Description |
|---|---|
| `desktop/` | The window: Electron (`electron/`: window, tray icon, starting the Python side) and React (`src/`) |
| `mobile/` | The phone app (Flutter) |
| `playlist_tracker/backend.py` | The Python side the window starts: recording, sync and the API |
| `playlist_tracker/api/` | The window's data and actions, served on `127.0.0.1` behind a token (`server.py`) |
| `playlist_tracker/music/` | Listening history (`listening.py`), recording (`nowplaying.py`), covers (`artwork.py`), artist facts (`artist_info.py`), suggestions and the song model (`recommend.py`, `model.py`), the weekly note (`note.py`), history import, summaries |
| `playlist_tracker/core/` | Settings, English and Turkish texts (`i18n.py`), account, sync and plans |
| `playlist_tracker/background.py` | Single recording copy, the app's icon and starting with Windows |
| `supabase/migrations/` | Tables of the account and sync, applied with `npx supabase db push` |
| `build.py` | Builds the Python side into a program of its own for the installer (PyInstaller) |
| `tests/` | Python tests |
| `cli.py` | Command line |

## License

All rights reserved. See [LICENSE](LICENSE).
