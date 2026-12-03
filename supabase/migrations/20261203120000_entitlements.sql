-- What each user may use: the free plan or premium. One row per user, none for a free user. Users read only their
-- own row and can never write it, so nobody grants themselves premium: rows are set by the project's owner (SQL,
-- later a payment webhook with the service role). premium_until null means premium with no end; source says where it
-- came from ("owner", "gift", later the store's name).
create table if not exists public.entitlements (
    user_id uuid primary key references auth.users on delete cascade,
    plan text not null default 'free' check (plan in ('free', 'premium')),
    premium_until timestamptz,
    source text,
    updated_at timestamptz not null default now()
);

drop trigger if exists entitlements_touch on public.entitlements;
create trigger entitlements_touch before insert or update on public.entitlements
    for each row execute function public.touch_updated_at();

alter table public.entitlements enable row level security;
drop policy if exists "read own entitlement" on public.entitlements;
create policy "read own entitlement" on public.entitlements for select to authenticated
    using ((select auth.uid()) = user_id);
revoke insert, update, delete on public.entitlements from authenticated, anon;
grant select on public.entitlements to authenticated;

-- The signed-in user's plan now: premium while its premium_until has not passed, else free. Runs as the caller, so
-- it sees only their own row
create or replace function public.current_plan() returns text language sql stable set search_path = '' as $$
    select coalesce((
        select 'premium' from public.entitlements
        where user_id = (select auth.uid()) and plan = 'premium'
          and (premium_until is null or premium_until > now())
    ), 'free')
$$;
revoke execute on function public.current_plan() from anon;
grant execute on function public.current_plan() to authenticated;
