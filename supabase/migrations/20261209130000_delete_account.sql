-- Deleting one's own account from either app, as Google Play asks of an app where accounts are made: the auth user
-- goes, and every table that holds the user's data goes with it (each references auth.users on delete cascade:
-- plays, settings, song years, entitlements, purchases, profile, friendships, blocks, summaries, now playing,
-- reactions, consents). What the tax law asks to keep of a purchase is copied first to an archive with nothing that
-- ties it to the person.
create table if not exists public.purchase_archive (
    id bigint generated always as identity primary key,
    store text not null,
    product text not null,
    period text not null,
    status text not null,
    started_at timestamptz,
    expires_at timestamptz,
    order_id text,
    archived_at timestamptz not null default now()
);

-- Only the service reads it: no policy and no grant for the app's users
alter table public.purchase_archive enable row level security;
revoke all on public.purchase_archive from anon, authenticated;

create or replace function public.delete_account() returns void language plpgsql security definer
    set search_path = '' as $$
declare
    me uuid := (select auth.uid());
begin
    if me is null then
        raise exception 'not signed in';
    end if;
    insert into public.purchase_archive (store, product, period, status, started_at, expires_at, order_id)
        select store, product, period, status, started_at, expires_at, order_id
        from public.purchases where user_id = me;
    delete from auth.users where id = me;
end;
$$;

revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
