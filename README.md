# Songlog

![Listening statistics](docs/statistics.png)

Songlog records what you play on your own computer and phone and turns it into statistics, pages for every track,
artist and album, suggestions from a recommendation model of its own and monthly summaries. It uses no Spotify or
YouTube API: on Windows it reads what the music apps play from the media controls, and on Android from their media
notification. Your plays are your own record, kept on your device and synced between your devices through your
account.

## Screenshots

![Nine of the nineteen statistics layouts](docs/layouts.png)

**Statistics layouts:** the same page in Classic and 19 more looks with Premium, from Pixel, Cassette and Teletext
to Cyberpunk, Woodblock print and Tiles and marbling.

| | |
|---|---|
| ![Track page](docs/track.png) | ![Album page](docs/album.png) |
| **Track page:** plays over time, the hours you play it in and its album | **Album page:** the album as a record, with how much of it you heard |
| ![Artist page](docs/artist.png) | ![Discover](docs/discover.png) |
| **Artist page:** plays per day, a few words about the artist and their tracks | **Discover:** an artist and songs you never played, with why they were picked |
| ![Feed](docs/feed.png) | ![Monthly summary](docs/summary.png) |
| **Feed:** new and coming releases of the artists you play | **Monthly summary:** a story of slides on the 1st of each month |
| ![Share card](docs/share.png) | ![Light theme](docs/statistics-light.png) |
| **Share card:** a period as a picture in seven designs | **Light theme**, or follow the Windows setting |

![The phone app](docs/phone.png)

**The phone app** (Flutter) has the same statistics, pages, layouts, Discover, Feed and summaries, and records the
phone's plays.

The desktop screenshots are taken by the window itself: `PLAYLIST_TRACKER_SCREENSHOT=file.png` saves the page a few
seconds after it opens and quits (`PLAYLIST_TRACKER_SCREENSHOT_JS` runs in the page first, e.g. to click a section,
and `PLAYLIST_TRACKER_DATA_DIR` points it at a copy of the data).

## Features

- **Recording:** a song counts once it has played for 30 seconds, and the time actually listened is stored. Spotify,
  YouTube Music, Apple Music, Deezer, SoundCloud, Amazon Music and Tidal are recorded on both devices, and on the
  computer also music played in a web browser (YouTube Music, Apple Music or YouTube). A video app's play counts
  only when it is the song itself as released: the title is cleaned and checked against MusicBrainz, so covers,
  karaoke, mashups and fan reworks are left out, and a remix or live take counts only when the artist released it.
  Each play remembers its device and its app.
- **One name for everything:** an artist is written one way whichever app spelled it, deluxe, remastered and other
  editions count as the album, a single counts under its album, and a collaboration counts for each known artist.
- **Statistics** per week, month, year, all time or days you pick: your number one track, artist and album, top
  lists with each one's move since the period before (▲ ▼, NEW, ↺ when back after a break) and a full list page
  with a podium, discoveries, genres as a ring and their change over time, listening time, plays by day and by hour
  of day, how varied the period was, your listening streak, the age of the music you play, milestones, what you
  played a year ago, the songs you used to love and stopped playing, and the plays you made lately.
- **Nineteen layouts and four backdrops:** the statistics and the detail pages can be dressed as an eight-bit game,
  a mixtape inlay, a stereo's front panel, concert tickets, a jukebox, a photocopied zine, a departure board,
  teletext, a jazz record, a synthwave sunset, a record shop, a space saga, a fantasy map, a card game, a neon city,
  a wizard school's hall, a manga page, Iznik tiles over ebru marbling or an Edo woodblock print. Classic takes its
  colors from the number one cover.
- **Pages of their own** for every track, artist and album: first and last play, plays over time, a track's hours
  and its climb among all your tracks, an album as a record with how often you played each track, a few words
  about an artist (from MusicBrainz and Wikidata), and the songs and artists most alike.
- **Discover:** artists and songs you have never played, picked by Songlog's own recommendation model (below), with
  a reason for each and a choice between popular, balanced and niche picks. A report shows which
  suggestions you went on to play, and a note at the top sums up your week. A hidden suggestion comes back after 30
  days.
- **Feed:** the albums, EPs and singles of the artists you play, the week's main release, coming ones counting down
  and a calendar of covers, with a notification on the day (Premium).
- **Friends:** a profile with a username, requests both ways, blocking, and switches for what friends may see. The
  tab shows what friends play now, the week's podium, their song and artist of the week, ready-made reactions, and a
  match score with a comparison page for each friend.
- **Monthly and yearly summaries:** a story of slides on the 1st of each month (and of the year in January) in
  several looks, with seasonal ones for New Year, spring, summer and autumn. A notification says it is ready, the
  bell keeps it until you open it, and every slide can be saved or shared.
- **Share card:** a period's time, plays, top songs and artists as a 1080 × 1920 picture in seven designs (list,
  receipt, covers, festival poster, cassette, polaroids and the week's moments), saved or copied. The designs whose
  picture is the covers are free, as are the list and moments.
- **Album collages:** a 3×3 collage of the period's most played covers and eight more layouts, on every plan, as
  nobody should pay for a picture made of album covers.
- **Search** through every track, artist and album you have played.
- **Mini player:** the song playing now along the bottom of the window, with its app, opening its page.
- **Your record, your call:** delete a play, or leave an artist or a song out of the statistics. A note every Monday
  tells how the week went.
- **Account and sync:** log in with Google or with a code sent by e-mail to sync plays, language and theme between
  your devices (through [Supabase](https://supabase.com)). The terms and consent are asked before an account is
  made, and the account page downloads a copy of your data or deletes the account. Everything also works on the
  computer without an account.
- **Bring in your older listening:** ask Spotify for your extended streaming history and add the ZIP it sends,
  and the plays from before you installed Songlog count too. Plays already recorded are not counted twice.
- **Runs in the background:** closing the window keeps the app in the system tray, where recording can be paused,
  and it can start with Windows.
- English and Turkish, light and dark theme (or follow the system).

## Discover: the recommendation model

Discover's suggestions come from a model trained for Songlog in a separate project
([music-recommendation-system](https://github.com/Xendoksia/music-recommendation-system)) on
[ListenBrainz](https://listenbrainz.org)' open listening data. It ships with the app in `models/` and runs offline
on both devices.

- **Data:** only the needed parts of the 246 GB ListenBrainz dump are streamed on Kaggle: each user's all-time
  artist and song counts and about 15 days of ordered listens. The artist model trains on 85,183 users × 276,112
  artists (37.2 million pairs), the song model on 88,134 users × 1.09 million songs (45.3 million pairs).
  ListenBrainz covered 97% of the owner's listening, against 64% for Last.fm 360K.
- **Artists:** item-item kNN, an asymmetric cosine over log-weighted listener vectors (β 0.4, shrinkage 100). It
  beat implicit ALS and item2vec on held-out users, and on the owner's own history (each artist hidden in turn) it
  found more than twice as many hidden artists as Deezer's related artists (sign test p = 0.02). A blind A/B test
  picked it too.
- **Songs:** two neighbour tables, kNN and RP3beta (α 0.5, β 0.6). The app scores the user's 30 most played songs'
  50 neighbours each in both tables and fuses the two rankings with reciprocal rank fusion (k = 60).
- **Scoring in the app:** the same rules rank candidates on both devices. The 30 artists or songs played most
  lately are the seeds (each play weighs half as much after a set number of days), each seed adds to its
  neighbours by their place in its list, and each pick lowers what its seeds add to the rest (decay 0.75), so the
  suggestions reach beyond the most played. Nothing already played is suggested, songs are kept to two per artist,
  and the fame setting picks popular, balanced or niche ones. ListenBrainz's similar artists fill in for an artist
  the model does not know.
- **Results on held-out users** (20% of each test user's items hidden, settings picked on separate validation
  users):

| Model | Users | Recall@12 | Hit@12 | NDCG@12 |
|---|---:|---:|---:|---:|
| Artists: popularity | 8,518 | 0.016 | 51.9% | 0.111 |
| **Artists: kNN** | 8,518 | **0.076** | **81.2%** | **0.381** |
| Songs, discovery (new artists only): the old way, the top songs of suggested artists | 4,765 | 0.008 | 14.0% | 0.017 |
| **Songs, discovery: kNN + RP3beta (RRF)** | 4,765 | **0.038** | **38.8%** | **0.080** |
| **Songs, all: kNN + RP3beta (RRF)** | 5,000 | **0.081** | **85.6%** | **0.404** |

For song discovery the model finds three and a half to almost five times as many hidden songs of never played
artists as showing the suggested artists' top songs did (one or three per artist). The file format, matching rules and every measurement are in
[`models/README.md`](models/README.md). A change to the models or the scoring raises `MODEL_VERSION`, and saved
suggestions are worked out again at once.

### Free and Premium

| | Free | Premium |
|---|---|---|
| Statistics reach | The last 12 months | All time |
| Days you pick | | ✓ |
| Top lists | The first 10 | All of them |
| Statistics layouts | Classic | 19 more |
| Backdrops | 2 | 4 |
| Discover | Weekly, 5 artists and 5 songs | Daily, 11 artists and 10 songs, niche picks too |
| Alike songs and artists | 3 | 12 |
| Feed | 10 artists, a month ahead | Every artist, 5 months ahead, a notification on the day |
| Friends | 10, compared by week | Unlimited, compared by any period |
| Share card designs | 4 (list, covers, polaroids, moments) | 7 (adds receipt, festival poster, cassette) |
| Summary sharing | With Songlog's name | Without it, at twice the size, all slides at once |
| Past summaries | Opened once | The last 3 open again |
| History import | | ✓ |

Premium is bought through Google Play on the phone and Paddle on the computer, checked by the server (Supabase edge
functions). Buying is not open yet.

## Requirements

- Windows for the desktop app (it reads Windows' media controls), Android for the phone app
- A music app on the device you listen on. No developer account or API key is needed.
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

For Google Play, `flutter build appbundle --release --dart-define-from-file=config.json` signs the bundle with the
upload key named in `mobile/android/key.properties` (kept out of git).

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

The Python tests use only the standard library and never touch your databases, `config.json` or any service. The
video title rules are kept in three languages (Python, Dart and Kotlin) and all three are tested against the same
cases in `tests/video_titles.json`.

### Configuration

`config.json` beside the data (see `config.example.json`):

| Key | Description |
|---|---|
| `SUPABASE_URL`, `SUPABASE_KEY` | Supabase project and its publishable key, for the account and sync (optional) |
| `LANGUAGE` | Interface language: `en` or `tr` (optional, default: system language) |
| `THEME` | `system`, `light` or `dark` (optional, default `system`) |
| `CLOSE_TO_TRAY` | Keep running in the system tray when the window is closed (optional, default `true`) |

Layout, backdrop, the recorded apps and the rest are chosen in the app's settings.

## Limitations

- Plays are recorded only while Songlog runs (open or in the tray on the computer, with notification access on the
  phone). Some phones stop background apps, and Songlog must be allowed to run there.
- Listening from before Songlog was installed is unknown unless you bring in your Spotify history, so the numbers
  can differ from Spotify's own Wrapped.
- A video app's song that MusicBrainz does not know is not counted.

## Data and privacy

The computer keeps the main copy in `%APPDATA%\Playlist Tracker` (in the repository folder when it runs from the
code):

| File | Contents |
|---|---|
| `config.json` | Settings and the account session. **Do not share it.** |
| `listening.db` | Your recorded plays (SQLite) |
| `artwork/` | Cached album covers, artist photos, suggestions and releases |

They are listed in `.gitignore` and never committed. Besides your own Supabase account, the app asks free catalogs:
MusicBrainz for the check of a video app's song, track lists and years, the Cover Art Archive (found through
Wikidata or MusicBrainz) for covers, Wikimedia Commons (through Wikidata) for artist photos with their
photographer's credit, Wikidata for genres and facts, and ListenBrainz for new releases and similar artists. What
they answer is shared between users in the account database's catalog cache, so each album is asked for once. Only
artist, track and album names are sent, with no account involved. Album covers can be turned off from the database,
all of them or one at a time, without a new version. Deezer's public search is used only with the `DEEZER` setting
on, which is off, as Deezer does not allow earning from its data without a written agreement. With it on, covers,
photos, releases, similar artists and the check come from Deezer, and Discover plays 30-second previews. The
recommendation models ship with the app and work offline. Friends see only what each one's switches allow, kept
apart by the database's row level security.

## Files

| File | Description |
|---|---|
| `desktop/` | The window: Electron (`electron/`: window, tray icon, starting the Python side) and React (`src/`, the layouts in `src/layouts/`) |
| `mobile/` | The phone app (Flutter, with the recorder in Kotlin) |
| `playlist_tracker/backend.py` | The Python side the window starts: recording, sync and the API |
| `playlist_tracker/api/` | The window's data and actions, served on `127.0.0.1` behind a token (`server.py`) |
| `playlist_tracker/music/` | Listening history (`listening.py`), recording (`nowplaying.py`, `apps.py`), covers and catalog checks (`artwork.py`, and `cover_policy.py` for covers turned off from afar), artist facts (`artist_info.py`), suggestions and the song model (`recommend.py`, `model.py`), releases, the weekly note, history import, summaries |
| `playlist_tracker/core/` | Settings, English and Turkish texts (`i18n.py`), account, sync, friends and plans |
| `playlist_tracker/background.py` | Single recording copy, the app's icon and starting with Windows |
| `models/` | The recommendation models (see `models/README.md`) |
| `supabase/` | Tables, row level security, friends and purchase functions (`migrations/`, `functions/`) |
| `site/` | The public pages (privacy notice, terms), built by `build_site.py` |
| `store/` | Google Play listing pictures and notes |
| `build.py` | Builds the Python side into a program of its own for the installer (PyInstaller) |
| `tests/` | Python tests |
| `cli.py` | Command line |

## License

All rights reserved. See [LICENSE](LICENSE).
