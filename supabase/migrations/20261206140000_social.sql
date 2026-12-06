-- Friends: profiles with a username, friend requests, blocks, the summaries friends may read, what someone is playing
-- now and reactions to it. Friends never read each other's plays: each app uploads a summary (social_snapshots) and
-- the owner's profile switches decide which of them friends see. Requests, answers and blocks go through the
-- functions below, never straight into the tables, so the friend limit and blocks always hold.

-- One row per user who turned friends on. username is how others find them: lower case letters, digits, dots and
-- underscores, 3 to 20, starting and ending with a letter or digit. The share_ switches are what friends may see.
create table if not exists public.profiles (
    user_id uuid primary key default auth.uid() references auth.users on delete cascade,
    username text not null unique
        check (username ~ '^[a-z0-9][a-z0-9._]{1,18}[a-z0-9]$'
               and username not in ('songlog', 'admin', 'support', 'help', 'official', 'premium')),
    display_name text not null check (char_length(btrim(display_name)) between 1 and 30),
    discoverable boolean not null default true,
    share_now boolean not null default true,
    share_recent boolean not null default true,
    share_stats boolean not null default true,
    share_board boolean not null default true,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before insert or update on public.profiles
    for each row execute function public.touch_updated_at();

-- One row per pair, the smaller id first. pending until the one who did not ask accepts it
create table if not exists public.friendships (
    user_a uuid not null references auth.users on delete cascade,
    user_b uuid not null references auth.users on delete cascade,
    requested_by uuid not null references auth.users on delete cascade,
    status text not null default 'pending' check (status in ('pending', 'accepted')),
    created_at timestamptz not null default now(),
    accepted_at timestamptz,
    primary key (user_a, user_b),
    check (user_a < user_b),
    check (requested_by in (user_a, user_b))
);
create index if not exists friendships_b on public.friendships (user_b);

-- blocker never sees blocked in a search, and blocked can neither find nor ask blocker
create table if not exists public.blocks (
    blocker uuid not null default auth.uid() references auth.users on delete cascade,
    blocked uuid not null references auth.users on delete cascade,
    created_at timestamptz not null default now(),
    primary key (blocker, blocked)
);

-- The summary a user's app uploads, one row per period. period is week, month, year, all, quarter (the last 90 days,
-- for the match score) or recent (the last plays). period_key names which one: "2026-W49", "2026-12", "2026", "all",
-- "now". data holds totals and lists: {"ms","plays","track_count","artist_count","artists":[{"k","n","p","ms"}],
-- "tracks":[{"k","n","a","p"}]}, for recent {"plays":[{"n","a","al","at"}]}
create table if not exists public.social_snapshots (
    user_id uuid not null default auth.uid() references auth.users on delete cascade,
    period text not null check (period in ('week', 'month', 'year', 'all', 'quarter', 'recent')),
    period_key text not null check (char_length(period_key) between 1 and 16),
    data jsonb not null check (octet_length(data::text) < 200000),
    updated_at timestamptz not null default now(),
    primary key (user_id, period, period_key)
);

drop trigger if exists social_snapshots_touch on public.social_snapshots;
create trigger social_snapshots_touch before insert or update on public.social_snapshots
    for each row execute function public.touch_updated_at();

-- What the phone is playing. updated_at says when it last heard it, apps show it as live for 10 minutes
create table if not exists public.now_playing (
    user_id uuid primary key default auth.uid() references auth.users on delete cascade,
    name text,
    artist text,
    album text,
    started_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

drop trigger if exists now_playing_touch on public.now_playing;
create trigger now_playing_touch before insert or update on public.now_playing
    for each row execute function public.touch_updated_at();

-- A friend's ready made reaction to a song they played, once per kind and song
create table if not exists public.reactions (
    id bigint generated always as identity primary key,
    from_user uuid not null default auth.uid() references auth.users on delete cascade,
    to_user uuid not null references auth.users on delete cascade,
    kind text not null check (kind in ('fire', 'heart', 'same')),
    track_key text not null check (char_length(track_key) <= 300),
    name text check (char_length(name) <= 300),
    artist text check (char_length(artist) <= 300),
    created_at timestamptz not null default now(),
    unique (from_user, to_user, kind, track_key)
);
create index if not exists reactions_to on public.reactions (to_user, created_at);

-- Whether a and b are friends. Runs as its owner so the policies below can ask without reading friendships
-- through their own rules
create or replace function public.are_friends(a uuid, b uuid) returns boolean language sql stable security definer
    set search_path = '' as $$
    select exists (
        select 1 from public.friendships
        where user_a = least(a, b) and user_b = greatest(a, b) and status = 'accepted'
    )
$$;
revoke execute on function public.are_friends(uuid, uuid) from public, anon;
grant execute on function public.are_friends(uuid, uuid) to authenticated;

-- Whether a blocked b or b blocked a
create or replace function public.blocked_between(a uuid, b uuid) returns boolean language sql stable
    security definer set search_path = '' as $$
    select exists (
        select 1 from public.blocks
        where (blocker = a and blocked = b) or (blocker = b and blocked = a)
    )
$$;
revoke execute on function public.blocked_between(uuid, uuid) from public, anon, authenticated;

-- Premium now, for any user (current_plan answers only for the caller)
create or replace function public.premium_user(uid uuid) returns boolean language sql stable security definer
    set search_path = '' as $$
    select exists (
        select 1 from public.entitlements
        where user_id = uid and plan = 'premium' and (premium_until is null or premium_until > now())
    )
$$;
revoke execute on function public.premium_user(uuid) from public, anon, authenticated;

-- How many friends a free account may have, accepted ones and requests it sent together
create or replace function public.friend_limit() returns integer language sql immutable set search_path = '' as $$
    select 10
$$;

alter table public.profiles enable row level security;
drop policy if exists "read own or friends' profile" on public.profiles;
create policy "read own or friends' profile" on public.profiles for select to authenticated
    using ((select auth.uid()) = user_id or public.are_friends((select auth.uid()), user_id));
drop policy if exists "write own profile" on public.profiles;
create policy "write own profile" on public.profiles for insert to authenticated
    with check ((select auth.uid()) = user_id);
drop policy if exists "change own profile" on public.profiles;
create policy "change own profile" on public.profiles for update to authenticated
    using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "remove own profile" on public.profiles;
create policy "remove own profile" on public.profiles for delete to authenticated
    using ((select auth.uid()) = user_id);
grant select, insert, update, delete on public.profiles to authenticated;

alter table public.friendships enable row level security;
drop policy if exists "read own friendships" on public.friendships;
create policy "read own friendships" on public.friendships for select to authenticated
    using ((select auth.uid()) in (user_a, user_b));
revoke insert, update, delete on public.friendships from authenticated, anon;
grant select on public.friendships to authenticated;

alter table public.blocks enable row level security;
drop policy if exists "read own blocks" on public.blocks;
create policy "read own blocks" on public.blocks for select to authenticated
    using ((select auth.uid()) = blocker);
revoke insert, update, delete on public.blocks from authenticated, anon;
grant select on public.blocks to authenticated;

alter table public.social_snapshots enable row level security;
drop policy if exists "read own or shared snapshots" on public.social_snapshots;
create policy "read own or shared snapshots" on public.social_snapshots for select to authenticated
    using (
        (select auth.uid()) = user_id
        or (public.are_friends((select auth.uid()), user_id)
            and exists (
                select 1 from public.profiles p
                where p.user_id = social_snapshots.user_id
                  and case when social_snapshots.period = 'recent' then p.share_recent else p.share_stats end
            ))
    );
drop policy if exists "write own snapshots" on public.social_snapshots;
create policy "write own snapshots" on public.social_snapshots for insert to authenticated
    with check ((select auth.uid()) = user_id);
drop policy if exists "change own snapshots" on public.social_snapshots;
create policy "change own snapshots" on public.social_snapshots for update to authenticated
    using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "remove own snapshots" on public.social_snapshots;
create policy "remove own snapshots" on public.social_snapshots for delete to authenticated
    using ((select auth.uid()) = user_id);
grant select, insert, update, delete on public.social_snapshots to authenticated;

alter table public.now_playing enable row level security;
drop policy if exists "read own or shared now playing" on public.now_playing;
create policy "read own or shared now playing" on public.now_playing for select to authenticated
    using (
        (select auth.uid()) = user_id
        or (public.are_friends((select auth.uid()), user_id)
            and exists (select 1 from public.profiles p where p.user_id = now_playing.user_id and p.share_now))
    );
drop policy if exists "write own now playing" on public.now_playing;
create policy "write own now playing" on public.now_playing for insert to authenticated
    with check ((select auth.uid()) = user_id);
drop policy if exists "change own now playing" on public.now_playing;
create policy "change own now playing" on public.now_playing for update to authenticated
    using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "remove own now playing" on public.now_playing;
create policy "remove own now playing" on public.now_playing for delete to authenticated
    using ((select auth.uid()) = user_id);
grant select, insert, update, delete on public.now_playing to authenticated;

alter table public.reactions enable row level security;
drop policy if exists "read own reactions" on public.reactions;
create policy "read own reactions" on public.reactions for select to authenticated
    using ((select auth.uid()) in (from_user, to_user));
drop policy if exists "react to friends" on public.reactions;
create policy "react to friends" on public.reactions for insert to authenticated
    with check ((select auth.uid()) = from_user and public.are_friends(from_user, to_user));
drop policy if exists "take back own reactions" on public.reactions;
create policy "take back own reactions" on public.reactions for delete to authenticated
    using ((select auth.uid()) = from_user);
revoke update on public.reactions from authenticated, anon;
grant select, insert, delete on public.reactions to authenticated;

-- Whether a username is free, as the user types it. false for one that breaks the rules too
create or replace function public.username_free(name text) returns boolean language sql stable security definer
    set search_path = '' as $$
    select lower(name) ~ '^[a-z0-9][a-z0-9._]{1,18}[a-z0-9]$'
       and lower(name) not in ('songlog', 'admin', 'support', 'help', 'official', 'premium')
       and not exists (
           select 1 from public.profiles where username = lower(name) and user_id <> (select auth.uid())
       )
$$;
revoke execute on function public.username_free(text) from public, anon;
grant execute on function public.username_free(text) to authenticated;

-- Up to 10 findable users whose username starts with what was typed (an @ in front is fine), with how each stands
-- to the caller: none, friend, sent (the caller asked) or received (they asked)
create or replace function public.search_profiles(q text)
    returns table (user_id uuid, username text, display_name text, state text)
    language sql stable security definer set search_path = '' as $$
    with me as (select (select auth.uid()) as id),
    needle as (select lower(btrim(ltrim(btrim(q), '@'))) as s)
    select p.user_id, p.username, p.display_name,
           case when f.status = 'accepted' then 'friend'
                when f.requested_by = me.id then 'sent'
                when f.requested_by is not null then 'received'
                else 'none' end
    from public.profiles p
    cross join me cross join needle
    left join public.friendships f
        on f.user_a = least(me.id, p.user_id) and f.user_b = greatest(me.id, p.user_id)
    where char_length(needle.s) >= 2
      and p.username like replace(replace(replace(needle.s, '\', '\\'), '%', '\%'), '_', '\_') || '%'
      and p.user_id <> me.id
      and (p.discoverable or f.status is not null)
      and not public.blocked_between(me.id, p.user_id)
    order by p.username = needle.s desc, char_length(p.username), p.username
    limit 10
$$;
revoke execute on function public.search_profiles(text) from public, anon;
grant execute on function public.search_profiles(text) to authenticated;

-- Everyone the caller is connected to: friends, requests they received and requests they sent, with the profile of
-- each (a requester's name shows before they are friends)
create or replace function public.social_list()
    returns table (user_id uuid, username text, display_name text, state text, since timestamptz)
    language sql stable security definer set search_path = '' as $$
    with me as (select (select auth.uid()) as id)
    select p.user_id, p.username, p.display_name,
           case when f.status = 'accepted' then 'friend'
                when f.requested_by = me.id then 'sent'
                else 'received' end,
           coalesce(f.accepted_at, f.created_at)
    from me
    join public.friendships f on me.id in (f.user_a, f.user_b)
    join public.profiles p on p.user_id = case when f.user_a = me.id then f.user_b else f.user_a end
    order by f.status = 'accepted', coalesce(f.accepted_at, f.created_at) desc
$$;
revoke execute on function public.social_list() from public, anon;
grant execute on function public.social_list() to authenticated;

-- Ask someone by username. Answers sent, accepted (they had already asked, so this accepts theirs), friend (already
-- friends), already_sent, self, limit (a free account at its friend limit), no_profile (the caller has none yet) or
-- not_found (no such findable user, or a block either way, which is never told apart)
create or replace function public.send_friend_request(name text) returns text language plpgsql security definer
    set search_path = '' as $$
declare
    me uuid := (select auth.uid());
    them uuid;
    pair public.friendships;
begin
    if me is null then
        raise exception 'not signed in';
    end if;
    if not exists (select 1 from public.profiles where user_id = me) then
        return 'no_profile';
    end if;
    select user_id into them from public.profiles
    where username = lower(btrim(ltrim(btrim(name), '@'))) and discoverable;
    if them is null or public.blocked_between(me, them) then
        return 'not_found';
    end if;
    if them = me then
        return 'self';
    end if;
    select * into pair from public.friendships where user_a = least(me, them) and user_b = greatest(me, them);
    if pair.status = 'accepted' then
        return 'friend';
    elsif pair.requested_by = me then
        return 'already_sent';
    elsif pair.requested_by = them then
        return public.answer_friend_request(them, true);
    end if;
    if not public.premium_user(me)
       and (select count(*) from public.friendships
            where me in (user_a, user_b) and (status = 'accepted' or requested_by = me)) >= public.friend_limit() then
        return 'limit';
    end if;
    if (select count(*) from public.friendships where requested_by = me and status = 'pending') >= 50 then
        return 'limit';
    end if;
    insert into public.friendships (user_a, user_b, requested_by) values (least(me, them), greatest(me, them), me);
    return 'sent';
end $$;
revoke execute on function public.send_friend_request(text) from public, anon;
grant execute on function public.send_friend_request(text) to authenticated;

-- Accept or turn down a request the caller received. Answers accepted, declined, limit or not_found
create or replace function public.answer_friend_request(other uuid, accept boolean) returns text language plpgsql
    security definer set search_path = '' as $$
declare
    me uuid := (select auth.uid());
begin
    if not exists (
        select 1 from public.friendships
        where user_a = least(me, other) and user_b = greatest(me, other)
          and status = 'pending' and requested_by = other
    ) then
        return 'not_found';
    end if;
    if not accept then
        delete from public.friendships where user_a = least(me, other) and user_b = greatest(me, other);
        return 'declined';
    end if;
    if not public.premium_user(me)
       and (select count(*) from public.friendships
            where me in (user_a, user_b) and (status = 'accepted' or requested_by = me)) >= public.friend_limit() then
        return 'limit';
    end if;
    update public.friendships set status = 'accepted', accepted_at = now()
    where user_a = least(me, other) and user_b = greatest(me, other);
    return 'accepted';
end $$;
revoke execute on function public.answer_friend_request(uuid, boolean) from public, anon;
grant execute on function public.answer_friend_request(uuid, boolean) to authenticated;

-- Unfriend, take back a sent request or turn down a received one: the pair's row goes, whatever state it was in
create or replace function public.remove_friend(other uuid) returns void language sql security definer
    set search_path = '' as $$
    delete from public.friendships
    where user_a = least((select auth.uid()), other) and user_b = greatest((select auth.uid()), other)
$$;
revoke execute on function public.remove_friend(uuid) from public, anon;
grant execute on function public.remove_friend(uuid) to authenticated;

-- Block: the friendship or request goes, and neither finds or asks the other until unblocked. The other's reactions
-- to the caller go too
create or replace function public.block_user(other uuid) returns void language plpgsql security definer
    set search_path = '' as $$
declare
    me uuid := (select auth.uid());
begin
    if me is null or other = me then
        return;
    end if;
    delete from public.friendships where user_a = least(me, other) and user_b = greatest(me, other);
    delete from public.reactions where (from_user = other and to_user = me) or (from_user = me and to_user = other);
    insert into public.blocks (blocker, blocked) values (me, other) on conflict do nothing;
end $$;
revoke execute on function public.block_user(uuid) from public, anon;
grant execute on function public.block_user(uuid) to authenticated;

create or replace function public.unblock_user(other uuid) returns void language sql security definer
    set search_path = '' as $$
    delete from public.blocks where blocker = (select auth.uid()) and blocked = other
$$;
revoke execute on function public.unblock_user(uuid) from public, anon;
grant execute on function public.unblock_user(uuid) to authenticated;

-- Blocked users with their names, for the list where they can be unblocked
create or replace function public.blocked_list()
    returns table (user_id uuid, username text, display_name text, since timestamptz)
    language sql stable security definer set search_path = '' as $$
    select b.blocked, p.username, p.display_name, b.created_at
    from public.blocks b left join public.profiles p on p.user_id = b.blocked
    where b.blocker = (select auth.uid())
    order by b.created_at desc
$$;
revoke execute on function public.blocked_list() from public, anon;
grant execute on function public.blocked_list() to authenticated;

-- The match score of two summaries, 0 to 100, null when either has nothing. Cosine similarity of the play counts of
-- their artists (weight 0.65) and songs (0.35), artists alone when either has no songs, the square root lifting the
-- middle so that a typical shared taste reads in the 50s to 80s
create or replace function public.match_score(mine jsonb, theirs jsonb) returns integer language sql immutable
    set search_path = '' as $$
    with
    a1 as (select x->>'k' as k, (x->>'p')::float8 as p from jsonb_array_elements(coalesce(mine->'artists', '[]')) x),
    a2 as (select x->>'k' as k, (x->>'p')::float8 as p from jsonb_array_elements(coalesce(theirs->'artists', '[]')) x),
    t1 as (select x->>'k' as k, (x->>'p')::float8 as p from jsonb_array_elements(coalesce(mine->'tracks', '[]')) x),
    t2 as (select x->>'k' as k, (x->>'p')::float8 as p from jsonb_array_elements(coalesce(theirs->'tracks', '[]')) x),
    sims as (
        select
            (select sum(a1.p * a2.p) from a1 join a2 using (k))
                / nullif(sqrt((select sum(p * p) from a1)) * sqrt((select sum(p * p) from a2)), 0) as artists,
            coalesce((select sum(t1.p * t2.p) from t1 join t2 using (k)), 0)
                / nullif(sqrt((select sum(p * p) from t1)) * sqrt((select sum(p * p) from t2)), 0) as tracks,
            (select count(*) from a1) > 0 and (select count(*) from a2) > 0 as has_both
    )
    select case when has_both then round(100 * sqrt(least(1, case when tracks is null then coalesce(artists, 0)
                                                                  else 0.65 * coalesce(artists, 0) + 0.35 * tracks end)))::integer end
    from sims
$$;

-- The caller and a friend compared on one period (quarter by default): the score, how many artists they share and
-- how many only one of them has, and the shared artists they both play most (only when the friend shares their
-- stats). null when they are not friends or either has no summary for it
create or replace function public.compare_with(other uuid, which text default 'quarter', pkey text default 'now')
    returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
    me uuid := (select auth.uid());
    mine jsonb;
    theirs jsonb;
    shows boolean;
begin
    if not public.are_friends(me, other) then
        return null;
    end if;
    select data into mine from public.social_snapshots where user_id = me and period = which and period_key = pkey;
    select data into theirs from public.social_snapshots where user_id = other and period = which and period_key = pkey;
    if mine is null or theirs is null then
        return null;
    end if;
    select share_stats into shows from public.profiles where user_id = other;
    return (
        with
        a1 as (select x->>'k' as k, x->>'n' as n, (x->>'p')::float8 as p
               from jsonb_array_elements(coalesce(mine->'artists', '[]')) x),
        a2 as (select x->>'k' as k, (x->>'p')::float8 as p from jsonb_array_elements(coalesce(theirs->'artists', '[]')) x),
        both_play as (
            select a1.n, least(a1.p / (select max(p) from a1), a2.p / (select max(p) from a2)) as weight
            from a1 join a2 using (k)
        )
        select jsonb_build_object(
            'score', public.match_score(mine, theirs),
            'shared', (select count(*) from both_play),
            'only_me', (select count(*) from a1 where k not in (select k from a2)),
            'only_them', (select count(*) from a2 where k not in (select k from a1)),
            'top_shared', case when shows then coalesce((
                select jsonb_agg(n order by weight desc, n)
                from (select n, weight from both_play order by weight desc, n limit 5) top
            ), '[]') end
        )
    );
end $$;
revoke execute on function public.compare_with(uuid, text, text) from public, anon;
grant execute on function public.compare_with(uuid, text, text) to authenticated;

-- The score with a friend for each of the given weeks ("2026-W42", ...), for the line on the compare page. Weeks
-- either of them has no summary for come back with a null score
create or replace function public.match_history(other uuid, weeks text[])
    returns table (week text, score integer) language sql stable security definer set search_path = '' as $$
    select w, case when public.are_friends((select auth.uid()), other) then public.match_score(m.data, t.data) end
    from unnest(weeks) with ordinality as given(w, n)
    left join public.social_snapshots m on m.user_id = (select auth.uid()) and m.period = 'week' and m.period_key = w
    left join public.social_snapshots t on t.user_id = other and t.period = 'week' and t.period_key = w
    order by n
$$;
revoke execute on function public.match_history(uuid, text[]) from public, anon;
grant execute on function public.match_history(uuid, text[]) to authenticated;

-- The week's board: the caller and their friends who share it, by listening time, from each one's week summary
create or replace function public.week_board(week text)
    returns table (user_id uuid, username text, display_name text, ms bigint, plays integer, me boolean)
    language sql stable security definer set search_path = '' as $$
    select p.user_id, p.username, p.display_name,
           coalesce((s.data->>'ms')::bigint, 0), coalesce((s.data->>'plays')::integer, 0),
           p.user_id = (select auth.uid())
    from public.profiles p
    left join public.social_snapshots s on s.user_id = p.user_id and s.period = 'week' and s.period_key = week
    where p.user_id = (select auth.uid())
       or (p.share_board and public.are_friends((select auth.uid()), p.user_id))
    order by 4 desc, p.display_name
$$;
revoke execute on function public.week_board(text) from public, anon;
grant execute on function public.week_board(text) to authenticated;

-- The song and the artist the caller's friends who share their stats played most that week, with the plays and how
-- many of those friends played it
create or replace function public.friends_week_top(week text) returns jsonb language sql stable security definer
    set search_path = '' as $$
    with friends as (
        select s.user_id, s.data from public.social_snapshots s
        join public.profiles p on p.user_id = s.user_id and p.share_stats
        where s.period = 'week' and s.period_key = week
          and public.are_friends((select auth.uid()), s.user_id)
    ),
    tracks as (
        select x->>'k' as k, max(x->>'n') as n, max(x->>'a') as a, sum((x->>'p')::integer) as plays,
               count(distinct user_id) as people
        from friends, jsonb_array_elements(coalesce(data->'tracks', '[]')) x group by 1
    ),
    artists as (
        select x->>'k' as k, max(x->>'n') as n, sum((x->>'p')::integer) as plays, count(distinct user_id) as people
        from friends, jsonb_array_elements(coalesce(data->'artists', '[]')) x group by 1
    )
    select jsonb_build_object(
        'track', (select jsonb_build_object('name', n, 'artist', a, 'plays', plays, 'people', people)
                  from tracks order by people desc, plays desc, n limit 1),
        'artist', (select jsonb_build_object('name', n, 'plays', plays, 'people', people)
                   from artists order by people desc, plays desc, n limit 1)
    )
$$;
revoke execute on function public.friends_week_top(text) from public, anon;
grant execute on function public.friends_week_top(text) to authenticated;

-- Apps hear about new requests, what friends play and reactions as they happen
do $$
begin
    if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
        begin
            alter publication supabase_realtime add table public.friendships;
        exception when duplicate_object then null;
        end;
        begin
            alter publication supabase_realtime add table public.now_playing;
        exception when duplicate_object then null;
        end;
        begin
            alter publication supabase_realtime add table public.reactions;
        exception when duplicate_object then null;
        end;
    end if;
end $$;
