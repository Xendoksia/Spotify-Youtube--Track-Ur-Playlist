# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

(Desktop app built with Electron + React + TypeScript in `desktop/`, Windows only, with a Python backend. A Flutter phone app in `mobile/` mirrors it.)

## Users
People who listen on Spotify every day and want to see their own listening: the owner first, then anyone who installs the app. They open it on their PC through the day and on their phone, to look at their numbers, find something new to play and open their monthly summary.

## Product Purpose
Songlog records what the user plays in any music app (Spotify, YouTube Music, Apple Music, Deezer, SoundCloud, Amazon Music, Tidal, or a browser) on their own devices and turns it into statistics, pages for every track, artist and album, discovery suggestions and monthly and yearly summaries. Success is the user recognising their own listening at a glance and finding a reason to come back.

## Positioning
Spotify shows a summary once a year. Songlog keeps the whole record, every day, on the user's own devices, without the Spotify API. Recording reads the system's media controls (Windows) and media notification (Android), and older listening can come from the user's own Spotify data export.

## Operating Context
- Recording runs in the background (tray on Windows, a listener on Android). A play counts after 30 seconds.
- Plays sync between devices through the user's Supabase account. The computer also works without one.
- Free and Premium plans (core/plan.py and mobile/lib/data/plan.dart). Every lock opens the offer page with its own line marked.

## Capabilities and Constraints
- No Spotify or YouTube API (decided 2026-12-05). Outside data comes from MusicBrainz, the Cover Art Archive, Wikidata, Wikimedia Commons and ListenBrainz, and offline models built from ListenBrainz data. Deezer only with the DEEZER setting on, which stays off without a written agreement.
- Nobody pays for a feature whose picture is the album covers (2026-12-31): the collages and the cover share cards are free. Covers can be turned off from afar (app_flags, blocked_covers).
- Interface texts are Turkish and English (i18n). App texts never use semicolons and stay short.
- Light and dark themes both follow the system or the user's setting.
- The target machine has an Intel GPU, so window-sized fades and full-page motion must be avoided.
- New charts and cards look the same on the phone and the PC, one layout only scaled.

## Brand Commitments
- Name: Songlog. Font: Segoe UI Variable, with Segoe Fluent Icons for icons.
- Every page keeps the app's shared theme: the tokens in `desktop/src/styles.css` (light and dark), Segoe UI, the cards and heroes the other pages use. A redesign changes a page's structure, never its theme (user, 2026-11-24).

## Evidence on Hand
- Real data lives in `%APPDATA%/Playlist Tracker` (`listening.db`). As of 2026-12-05 the owner's account holds about 1,065 plays of 305 songs by 115 artists, about 60 hours, from the PC and a Honor phone.

## Product Principles
1. Your own record. Every play is the user's, kept on their devices.
2. Recognisable at a glance. The number one and what changed lead, details follow.
3. A reason to come back. Notes, summaries and suggestions give each visit something new.
4. Calm while working. Recording and syncing run in the background without blocking the page.
