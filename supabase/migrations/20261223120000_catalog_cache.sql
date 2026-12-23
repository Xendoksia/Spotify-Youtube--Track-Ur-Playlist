-- What the free music catalogs answered (MusicBrainz, the Cover Art Archive), shared by every user so each album's
-- cover, track list and year and each song's recordings are asked for once for everyone rather than once on every
-- device: the apps read here first and write what they found. Only catalog facts, whose data is CC0, and picture
-- addresses; nothing about who asked. The key names the kind and the artist and title it is about (as the apps fold
-- them, lower case with single spaces): "cover:<artist>|<album>" (or "cover:<artist>||<song>"), "tracklist:<artist>|
-- <album as played>", "year:<artist>|<song>", "recordings:<artist>|<song>". value is null when nothing was found, which
-- the apps ask about again after a week. Anyone may read, a logged in user may write, and each kind's value must keep
-- its shape, so no one can put another site's picture or something other than the catalog's answer there.
create or replace function public.catalog_value_ok(key text, value jsonb) returns boolean
language sql immutable set search_path = '' as $$
    select case
        when value is null or jsonb_typeof(value) = 'null' then true
        when key like 'cover:%' then jsonb_typeof(value) = 'string'
            and (value #>> '{}') ~ '^https?://([a-z0-9-]+\.)*(coverartarchive|archive)\.org/'
            and char_length(value #>> '{}') < 500
        when key like 'year:%' then jsonb_typeof(value) = 'number'
            and (value #>> '{}')::numeric between 1900 and 2100
        when key like 'tracklist:%' then jsonb_typeof(value) = 'array'
            and jsonb_array_length(value) <= 400 and pg_column_size(value) < 100000
        when key like 'recordings:%' then jsonb_typeof(value) = 'array'
            and jsonb_array_length(value) <= 25 and pg_column_size(value) < 100000
        else false
    end
$$;

create table if not exists public.catalog_cache (
    key text primary key check (char_length(key) between 8 and 500),
    value jsonb check (public.catalog_value_ok(key, value)),
    found_at timestamptz not null default now()
);

create or replace function public.catalog_cache_touch() returns trigger
language plpgsql set search_path = '' as $$
begin
    new.found_at := now();
    return new;
end $$;

drop trigger if exists catalog_cache_touch on public.catalog_cache;
create trigger catalog_cache_touch before insert or update on public.catalog_cache
    for each row execute function public.catalog_cache_touch();

alter table public.catalog_cache enable row level security;
drop policy if exists "anyone reads the catalog cache" on public.catalog_cache;
create policy "anyone reads the catalog cache" on public.catalog_cache for select to anon, authenticated using (true);
drop policy if exists "users add to the catalog cache" on public.catalog_cache;
create policy "users add to the catalog cache" on public.catalog_cache for insert to authenticated with check (true);
drop policy if exists "users renew the catalog cache" on public.catalog_cache;
create policy "users renew the catalog cache" on public.catalog_cache for update to authenticated
    using (true) with check (true);
grant select on public.catalog_cache to anon, authenticated;
grant insert, update on public.catalog_cache to authenticated;
