-- Playlist tracking was removed from both apps (2026-12-05), so the app uses no Spotify or YouTube API. Its tables
-- go with their triggers, policies and indexes. The shared trigger functions touch_updated_at() and
-- keep_latest_change() stay, as plays and settings still use them.
drop table if exists public.playlist_status;
drop table if exists public.playlist_events;
drop table if exists public.tracked_playlists;
