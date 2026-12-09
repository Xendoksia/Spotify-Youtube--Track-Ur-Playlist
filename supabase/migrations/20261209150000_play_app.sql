-- The music app a play was played in ("spotify", "ytmusic", "apple" ...), as the apps record more than Spotify now
-- (music/apps.py, MusicApps.kt). Null for the plays recorded before, which were all Spotify's.
alter table public.plays add column if not exists app text;
