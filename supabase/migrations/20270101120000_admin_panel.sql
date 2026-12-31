-- The owner's admin panel (desktop "Yönetim", chosen 2026-12-31): promotion codes that give Premium for a number of
-- months, the members with Premium, and messages to a group of users that land in their bell. Only the accounts in
-- admins may call the admin_ functions; every table is closed to the apps and reached only through functions that
-- check who calls. A code gives Premium as a gift row in entitlements, which a purchase never overwrites while it runs.

create table if not exists public.admins (
    user_id uuid primary key references auth.users on delete cascade
);
alter table public.admins enable row level security;
revoke all on public.admins from anon, authenticated;
insert into public.admins (user_id) values ('26c9c4ba-ab3c-4ce8-bcef-8d3f6536d2e7') on conflict do nothing;

create or replace function public.is_admin() returns boolean language sql stable security definer
    set search_path = '' as $$
    select exists (select 1 from public.admins where user_id = (select auth.uid()))
$$;
revoke execute on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

-- A gift that has ended no longer stops a purchase from counting (before, any gift row kept the purchases out for good)
create or replace function public.apply_purchases(uid uuid) returns void language plpgsql security definer
    set search_path = '' as $$
declare
    best public.purchases;
    since timestamptz;
begin
    if exists (select 1 from public.entitlements where user_id = uid and (source = 'owner'
               or (source = 'gift' and plan = 'premium' and (premium_until is null or premium_until > now())))) then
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
        where user_id = uid and plan = 'premium' and source is distinct from 'gift';
        return;
    end if;
    select case when plan = 'premium' and (premium_until is null or premium_until > now())
                then premium_since end
    into since from public.entitlements where user_id = uid;
    insert into public.entitlements (user_id, plan, premium_until, source, premium_since, period, trial_until)
    values (uid, 'premium', case when best.period = 'lifetime' then null else best.expires_at end,
            case best.store when 'play' then 'google_play' else best.store end,
            coalesce(since, best.started_at), best.period,
            case when best.status = 'trial' then best.trial_until end)
    on conflict (user_id) do update set
        plan = excluded.plan, premium_until = excluded.premium_until, source = excluded.source,
        premium_since = excluded.premium_since, period = excluded.period, trial_until = excluded.trial_until;
end $$;
revoke execute on function public.apply_purchases(uuid) from public, anon, authenticated;
grant execute on function public.apply_purchases(uuid) to service_role;

-- Promotion codes: SONG-XXXX-XXXX from letters and digits that do not mix up (no 0, O, 1, I)
create table if not exists public.promo_codes (
    code text primary key check (code ~ '^SONG-[A-Z2-9]{4}-[A-Z2-9]{4}$'),
    months int not null check (months between 1 and 60),
    max_uses int not null default 1 check (max_uses between 1 and 500),
    uses int not null default 0,
    expires_at timestamptz,
    note text not null default '' check (char_length(note) <= 80),
    closed boolean not null default false,
    created_at timestamptz not null default now()
);
create table if not exists public.promo_redemptions (
    code text not null references public.promo_codes on delete cascade,
    user_id uuid not null references auth.users on delete cascade,
    redeemed_at timestamptz not null default now(),
    premium_until timestamptz not null,
    primary key (code, user_id)
);
-- Every try, so a code cannot be found by guessing: 10 an hour
create table if not exists public.promo_attempts (
    user_id uuid not null references auth.users on delete cascade,
    at timestamptz not null default now()
);
create index if not exists promo_attempts_user_at on public.promo_attempts (user_id, at);
alter table public.promo_codes enable row level security;
alter table public.promo_redemptions enable row level security;
alter table public.promo_attempts enable row level security;
revoke all on public.promo_codes, public.promo_redemptions, public.promo_attempts from anon, authenticated;

-- A code typed by a user: {ok, until} or {ok: false, reason} with reason one of limit, unknown, closed, expired,
-- used_up, used, premium (Premium from the owner or a running purchase, which a gift would only hide)
create or replace function public.redeem_promo(p_code text) returns jsonb language plpgsql security definer
    set search_path = '' as $$
declare
    uid uuid := auth.uid();
    wanted text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
    promo public.promo_codes;
    mine public.entitlements;
    base timestamptz;
    until timestamptz;
begin
    if uid is null then
        return jsonb_build_object('ok', false, 'reason', 'unknown');
    end if;
    if (select count(*) from public.promo_attempts where user_id = uid and at > now() - interval '1 hour') >= 10 then
        return jsonb_build_object('ok', false, 'reason', 'limit');
    end if;
    insert into public.promo_attempts (user_id) values (uid);
    delete from public.promo_attempts where at < now() - interval '1 day';
    if wanted like 'SONG%' then
        wanted := substr(wanted, 5);
    end if;
    if char_length(wanted) <> 8 then
        return jsonb_build_object('ok', false, 'reason', 'unknown');
    end if;
    wanted := 'SONG-' || substr(wanted, 1, 4) || '-' || substr(wanted, 5, 4);
    select * into promo from public.promo_codes where code = wanted for update;
    if promo.code is null then
        return jsonb_build_object('ok', false, 'reason', 'unknown');
    end if;
    if exists (select 1 from public.promo_redemptions where code = wanted and user_id = uid) then
        return jsonb_build_object('ok', false, 'reason', 'used');
    end if;
    if promo.closed then
        return jsonb_build_object('ok', false, 'reason', 'closed');
    end if;
    if promo.expires_at is not null and promo.expires_at < now() then
        return jsonb_build_object('ok', false, 'reason', 'expired');
    end if;
    if promo.uses >= promo.max_uses then
        return jsonb_build_object('ok', false, 'reason', 'used_up');
    end if;
    select * into mine from public.entitlements where user_id = uid;
    if mine.user_id is not null and mine.plan = 'premium'
       and (mine.premium_until is null or mine.premium_until > now()) and mine.source is distinct from 'gift' then
        return jsonb_build_object('ok', false, 'reason', 'premium');
    end if;
    -- A running gift is lengthened, else the months start today
    base := case when mine.source = 'gift' and mine.plan = 'premium' and mine.premium_until > now()
                 then mine.premium_until else now() end;
    until := base + make_interval(months => promo.months);
    insert into public.entitlements (user_id, plan, premium_until, source, premium_since, period, trial_until)
    values (uid, 'premium', until, 'gift', now(), null, null)
    on conflict (user_id) do update set plan = 'premium', premium_until = until, source = 'gift',
        premium_since = case when public.entitlements.plan = 'premium' and public.entitlements.premium_until > now()
                             then public.entitlements.premium_since else now() end,
        period = null, trial_until = null;
    insert into public.promo_redemptions (code, user_id, premium_until) values (wanted, uid, until);
    update public.promo_codes set uses = uses + 1 where code = wanted;
    return jsonb_build_object('ok', true, 'until', until);
end $$;
revoke execute on function public.redeem_promo(text) from public, anon;
grant execute on function public.redeem_promo(text) to authenticated;

create or replace function public.admin_create_codes(p_count int, p_months int, p_max_uses int,
                                                     p_expires timestamptz, p_note text) returns setof text
    language plpgsql security definer set search_path = '' as $$
declare
    letters constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    made int := 0;
    bytes bytea;
    word text;
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    if p_count not between 1 and 200 then
        raise exception 'count must be 1 to 200';
    end if;
    while made < p_count loop
        bytes := extensions.gen_random_bytes(8);
        word := '';
        for i in 0..7 loop
            word := word || substr(letters, (get_byte(bytes, i) % 32) + 1, 1);
        end loop;
        word := 'SONG-' || substr(word, 1, 4) || '-' || substr(word, 5, 4);
        insert into public.promo_codes (code, months, max_uses, expires_at, note)
        values (word, p_months, coalesce(p_max_uses, 1), p_expires, coalesce(btrim(p_note), ''))
        on conflict (code) do nothing;
        if found then
            made := made + 1;
            return next word;
        end if;
    end loop;
end $$;

create or replace function public.admin_codes() returns jsonb language plpgsql stable security definer
    set search_path = '' as $$
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    return coalesce((select jsonb_agg(row_to_json(c) order by c.created_at desc, c.code) from (
        select p.code, p.months, p.max_uses, p.uses, p.expires_at, p.note, p.closed, p.created_at,
               coalesce((select jsonb_agg(jsonb_build_object('user_id', r.user_id, 'email', u.email,
                                                             'at', r.redeemed_at, 'until', r.premium_until)
                                          order by r.redeemed_at)
                         from public.promo_redemptions r join auth.users u on u.id = r.user_id
                         where r.code = p.code), '[]'::jsonb) as redeemed
        from public.promo_codes p) c), '[]'::jsonb);
end $$;

create or replace function public.admin_close_code(p_code text) returns void language plpgsql security definer
    set search_path = '' as $$
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    update public.promo_codes set closed = true where code = p_code;
end $$;

create or replace function public.admin_members() returns jsonb language plpgsql stable security definer
    set search_path = '' as $$
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    return coalesce((select jsonb_agg(row_to_json(m) order by m.premium desc, m.premium_since desc nulls last, m.email)
                     from (
        select u.id as user_id, u.email,
               coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '') as name,
               p.username, u.last_sign_in_at, u.created_at,
               e.source, e.premium_since, e.premium_until, e.period,
               (e.plan = 'premium' and (e.premium_until is null or e.premium_until > now())) is true as premium,
               (select r.code from public.promo_redemptions r where r.user_id = u.id
                order by r.redeemed_at desc limit 1) as code,
               exists (select 1 from public.admins a where a.user_id = u.id) as admin
        from auth.users u
        left join public.entitlements e on e.user_id = u.id
        left join public.profiles p on p.user_id = u.id) m), '[]'::jsonb);
end $$;

-- A gift lengthened by months (from today when it has ended), or ended now (months 0)
create or replace function public.admin_set_gift(p_user uuid, p_months int) returns void language plpgsql
    security definer set search_path = '' as $$
declare
    mine public.entitlements;
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    select * into mine from public.entitlements where user_id = p_user;
    if mine.source in ('owner', 'google_play', 'paddle') then
        raise exception 'this Premium is not a gift';
    end if;
    if p_months = 0 then
        update public.entitlements set premium_until = now() where user_id = p_user and source = 'gift';
        return;
    end if;
    insert into public.entitlements (user_id, plan, premium_until, source, premium_since)
    values (p_user, 'premium', now() + make_interval(months => p_months), 'gift', now())
    on conflict (user_id) do update set plan = 'premium', source = 'gift', period = null, trial_until = null,
        premium_until = case when public.entitlements.premium_until > now() and public.entitlements.plan = 'premium'
                             then public.entitlements.premium_until else now() end + make_interval(months => p_months),
        premium_since = case when public.entitlements.premium_until > now() and public.entitlements.plan = 'premium'
                             then public.entitlements.premium_since else now() end;
end $$;

-- Messages from the owner: who gets each is worked out when it is sent and kept with it
create table if not exists public.announcements (
    id bigint generated always as identity primary key,
    title text not null check (char_length(btrim(title)) between 1 and 80),
    body text not null check (char_length(btrim(body)) between 1 and 600),
    audience text not null,
    recipients uuid[] not null,
    created_at timestamptz not null default now(),
    withdrawn_at timestamptz
);
create table if not exists public.announcement_reads (
    announcement_id bigint not null references public.announcements on delete cascade,
    user_id uuid not null references auth.users on delete cascade,
    read_at timestamptz not null default now(),
    primary key (announcement_id, user_id)
);
alter table public.announcements enable row level security;
alter table public.announcement_reads enable row level security;
revoke all on public.announcements, public.announcement_reads from anon, authenticated;

-- p_audience: all, premium, promo (everyone who used a code), note (who used a code with that note), selected
-- (p_users), me (the sender alone, to see how it looks). The number it went to comes back.
create or replace function public.admin_send(p_title text, p_body text, p_audience text, p_note text,
                                             p_users uuid[]) returns int language plpgsql security definer
    set search_path = '' as $$
declare
    who uuid[];
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    who := case p_audience
        when 'all' then (select array_agg(id) from auth.users)
        when 'premium' then (select array_agg(user_id) from public.entitlements
                             where plan = 'premium' and (premium_until is null or premium_until > now()))
        when 'promo' then (select array_agg(distinct user_id) from public.promo_redemptions)
        when 'note' then (select array_agg(distinct r.user_id) from public.promo_redemptions r
                          join public.promo_codes c on c.code = r.code where c.note = p_note)
        when 'selected' then p_users
        when 'me' then array[(select auth.uid())]
    end;
    if who is null or cardinality(who) = 0 then
        return 0;
    end if;
    insert into public.announcements (title, body, audience, recipients)
    values (btrim(p_title), btrim(p_body),
            case when p_audience = 'note' then 'note:' || coalesce(p_note, '') else p_audience end, who);
    return cardinality(who);
end $$;

create or replace function public.admin_announcements() returns jsonb language plpgsql stable security definer
    set search_path = '' as $$
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    return coalesce((select jsonb_agg(row_to_json(a) order by a.created_at desc) from (
        select n.id, n.title, n.body, n.audience, n.created_at, n.withdrawn_at, cardinality(n.recipients) as sent,
               (select count(*) from public.announcement_reads r where r.announcement_id = n.id) as read
        from public.announcements n) a), '[]'::jsonb);
end $$;

-- Withdrawn: it leaves the bells of those who have not opened it yet
create or replace function public.admin_withdraw(p_id bigint) returns void language plpgsql security definer
    set search_path = '' as $$
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    update public.announcements set withdrawn_at = now() where id = p_id and withdrawn_at is null;
end $$;

-- The caller's messages of the last 90 days, newest first, each saying whether it was read
create or replace function public.my_announcements() returns jsonb language sql stable security definer
    set search_path = '' as $$
    select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'title', n.title, 'body', n.body, 'at', n.created_at,
                                                 'read', r.user_id is not null) order by n.created_at desc), '[]'::jsonb)
    from public.announcements n
    left join public.announcement_reads r on r.announcement_id = n.id and r.user_id = (select auth.uid())
    where (select auth.uid()) = any (n.recipients) and n.created_at > now() - interval '90 days'
      and (n.withdrawn_at is null or r.user_id is not null)
$$;

create or replace function public.read_announcement(p_id bigint) returns void language sql security definer
    set search_path = '' as $$
    insert into public.announcement_reads (announcement_id, user_id)
    select n.id, (select auth.uid()) from public.announcements n
    where n.id = p_id and (select auth.uid()) = any (n.recipients)
    on conflict do nothing
$$;

revoke execute on function public.admin_create_codes(int, int, int, timestamptz, text), public.admin_codes(),
    public.admin_close_code(text), public.admin_members(), public.admin_set_gift(uuid, int),
    public.admin_send(text, text, text, text, uuid[]), public.admin_announcements(), public.admin_withdraw(bigint),
    public.my_announcements(), public.read_announcement(bigint) from public, anon;
grant execute on function public.admin_create_codes(int, int, int, timestamptz, text), public.admin_codes(),
    public.admin_close_code(text), public.admin_members(), public.admin_set_gift(uuid, int),
    public.admin_send(text, text, text, text, uuid[]), public.admin_announcements(), public.admin_withdraw(bigint),
    public.my_announcements(), public.read_announcement(bigint) to authenticated;
