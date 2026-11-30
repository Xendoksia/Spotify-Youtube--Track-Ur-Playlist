-- The year each played song first came out, found by the desktop app (music/years.py) and read by the phone, so
-- both show the same "music age". song_key is the main artist and the title without version notes, as
-- years.song_key builds it; year is null when none was found. The desktop app sends a row again when its year
-- changes (MusicBrainz confirming a Deezer year).
create table if not exists public.song_years (
    user_id uuid not null default auth.uid() references auth.users on delete cascade,
    song_key text not null,
    year integer,
    updated_at timestamptz not null default now(),
    primary key (user_id, song_key)
);
create index if not exists song_years_updated on public.song_years (user_id, updated_at);

drop trigger if exists song_years_touch on public.song_years;
create trigger song_years_touch before insert or update on public.song_years
    for each row execute function public.touch_updated_at();

alter table public.song_years enable row level security;
drop policy if exists "own song years" on public.song_years;
create policy "own song years" on public.song_years for all to authenticated
    using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
grant select, insert, update on public.song_years to authenticated;
