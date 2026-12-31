-- Covers turned off from afar, without a new version of the apps (2026-12-31). app_flags' covers_enabled turns every
-- album cover, release cover and video thumbnail off in both apps; blocked_covers names single ones by the key the
-- shared cache uses: "cover:<artist>|<album>", "cover:<artist>||<song>" for a song without an album (the names folded
-- as the apps fold them, lower case with single spaces), or "release:<id>" for a new release. Artist photos stay out
-- of it. Deleting a catalog_cache row is not enough, as any logged in user may write it again, so the list is apart.
-- Anyone reads both, logged out too, with the public key; no one writes them from the apps, only the project's owner
-- from the dashboard.
create table if not exists public.app_flags (
    key text primary key,
    enabled boolean not null
);
insert into public.app_flags (key, enabled) values ('covers_enabled', true)
on conflict (key) do nothing;

create table if not exists public.blocked_covers (
    key text primary key check (char_length(key) between 8 and 500),
    added_at timestamptz not null default now()
);

alter table public.app_flags enable row level security;
alter table public.blocked_covers enable row level security;
drop policy if exists "anyone reads the flags" on public.app_flags;
create policy "anyone reads the flags" on public.app_flags
    for select to anon, authenticated using (true);
drop policy if exists "anyone reads the blocked covers" on public.blocked_covers;
create policy "anyone reads the blocked covers" on public.blocked_covers
    for select to anon, authenticated using (true);

revoke all on public.app_flags, public.blocked_covers from anon, authenticated;
grant select on public.app_flags, public.blocked_covers to anon, authenticated;
