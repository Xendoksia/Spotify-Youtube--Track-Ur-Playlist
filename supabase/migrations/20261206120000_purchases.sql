-- What the stores sold: one row per subscription or one-time purchase, as Google Play or Paddle last told of it.
-- Only the payment functions (supabase/functions, service role) write here; a user reads their own rows. The
-- entitlements row is worked out from these by apply_purchases, so a renewal, a cancellation or a refund in either
-- store reaches both apps the same way.
-- store: play or paddle. token: the store's own id for it (Play's purchase token, Paddle's subscription id or, for a
-- one-time purchase, its transaction id). period: monthly, yearly or lifetime. status: trial, active, grace (a failed
-- renewal the store still retries, Premium stays), canceled (still paid until expires_at), expired, refunded or
-- pending (not yet paid, no Premium).
create table if not exists public.purchases (
    store text not null check (store in ('play', 'paddle')),
    token text not null,
    user_id uuid not null references auth.users on delete cascade,
    product text not null,
    period text not null check (period in ('monthly', 'yearly', 'lifetime')),
    status text not null check (status in ('trial', 'active', 'grace', 'canceled', 'expired', 'refunded', 'pending')),
    started_at timestamptz not null default now(),
    expires_at timestamptz,
    trial_until timestamptz,
    order_id text,
    raw jsonb,
    updated_at timestamptz not null default now(),
    primary key (store, token)
);
create index if not exists purchases_user on public.purchases (user_id);

drop trigger if exists purchases_touch on public.purchases;
create trigger purchases_touch before insert or update on public.purchases
    for each row execute function public.touch_updated_at();

alter table public.purchases enable row level security;
drop policy if exists "read own purchases" on public.purchases;
create policy "read own purchases" on public.purchases for select to authenticated
    using ((select auth.uid()) = user_id);
revoke insert, update, delete on public.purchases from authenticated, anon;
grant select on public.purchases to authenticated;

-- The user's entitlements row from their purchases: Premium while one is lifetime or not yet past its expires_at in a
-- paying state, the lifetime one first, else the one reaching furthest. premium_since stays across renewals and a
-- switch between stores, and a row the owner set by hand (source owner or gift) is never touched
create or replace function public.apply_purchases(uid uuid) returns void language plpgsql security definer
    set search_path = '' as $$
declare
    best public.purchases;
    since timestamptz;
begin
    if exists (select 1 from public.entitlements where user_id = uid and source in ('owner', 'gift')) then
        return;
    end if;
    select * into best from public.purchases
    where user_id = uid
      and status in ('trial', 'active', 'grace', 'canceled')
      and (period = 'lifetime' or expires_at > now())
    order by (period = 'lifetime') desc, expires_at desc nulls first
    limit 1;
    if best.token is null then
        update public.entitlements set plan = 'free', premium_until = null, period = null, trial_until = null
        where user_id = uid and plan = 'premium';
        return;
    end if;
    select case when plan = 'premium' and (premium_until is null or premium_until > now())
                then premium_since end
    into since from public.entitlements where user_id = uid;
    insert into public.entitlements (user_id, plan, premium_until, source, premium_since, period, trial_until)
    values (uid, 'premium', case when best.period = 'lifetime' then null else best.expires_at end, best.store,
            coalesce(since, best.started_at), best.period,
            case when best.status = 'trial' then best.trial_until end)
    on conflict (user_id) do update set
        plan = excluded.plan, premium_until = excluded.premium_until, source = excluded.source,
        premium_since = excluded.premium_since, period = excluded.period, trial_until = excluded.trial_until;
end $$;
revoke execute on function public.apply_purchases(uuid) from public, anon, authenticated;
grant execute on function public.apply_purchases(uuid) to service_role;

-- Whether the user has had the yearly plan's free trial in either store: the trial is once per account
create or replace function public.had_trial() returns boolean language sql stable set search_path = '' as $$
    select exists (select 1 from public.purchases where user_id = (select auth.uid()) and trial_until is not null)
$$;
revoke execute on function public.had_trial() from anon;
grant execute on function public.had_trial() to authenticated;
