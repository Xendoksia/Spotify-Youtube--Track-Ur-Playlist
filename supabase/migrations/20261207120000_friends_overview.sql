-- The Friends tab in one call: each friend with the match score of the last 90 days, what they play now and what
-- they played last, each only as far as the friend's switches allow. Apps tell "now" from updated_at (live for 10
-- minutes).
create or replace function public.friends_overview()
    returns table (user_id uuid, username text, display_name text, since timestamptz, score integer, shared integer,
                   top_shared jsonb, now_name text, now_artist text, now_album text, now_at timestamptz,
                   last_name text, last_artist text, last_album text, last_at text)
    language sql stable security definer set search_path = '' as $$
    with me as (select (select auth.uid()) as id),
    friends as (
        select case when f.user_a = me.id then f.user_b else f.user_a end as id, f.accepted_at
        from public.friendships f cross join me
        where me.id in (f.user_a, f.user_b) and f.status = 'accepted'
    )
    select p.user_id, p.username, p.display_name, fr.accepted_at,
           (c.found->>'score')::integer, (c.found->>'shared')::integer, c.found->'top_shared',
           np.name, np.artist, np.album, np.updated_at,
           r.data->'plays'->0->>'n', r.data->'plays'->0->>'a', r.data->'plays'->0->>'al', r.data->'plays'->0->>'at'
    from friends fr
    join public.profiles p on p.user_id = fr.id
    cross join lateral (select public.compare_with(fr.id) as found) c
    left join public.now_playing np on np.user_id = fr.id and p.share_now
    left join public.social_snapshots r
        on r.user_id = fr.id and r.period = 'recent' and r.period_key = 'now' and p.share_recent
    order by 5 desc nulls last, p.display_name
$$;
revoke execute on function public.friends_overview() from public, anon;
grant execute on function public.friends_overview() to authenticated;

-- The compare page with a friend for one period (week, month, year or all with its key): the score and how many
-- artists they share or only one has, both totals side by side, the shared artists both play most with each one's
-- plays, the shared songs and a few artists only one of them plays. The friend's part only when they share their
-- stats, null when they are not friends or either has no summary for it
create or replace function public.compare_detail(other uuid, which text, pkey text) returns jsonb language plpgsql
    stable security definer set search_path = '' as $$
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
        a2 as (select x->>'k' as k, x->>'n' as n, (x->>'p')::float8 as p
               from jsonb_array_elements(coalesce(theirs->'artists', '[]')) x),
        t1 as (select x->>'k' as k, x->>'n' as n, x->>'a' as a, (x->>'p')::float8 as p
               from jsonb_array_elements(coalesce(mine->'tracks', '[]')) x),
        t2 as (select x->>'k' as k, (x->>'p')::float8 as p from jsonb_array_elements(coalesce(theirs->'tracks', '[]')) x),
        both_artists as (
            select a1.n, a1.p as my_plays, a2.p as their_plays,
                   least(a1.p / (select max(p) from a1), a2.p / (select max(p) from a2)) as weight
            from a1 join a2 using (k)
        ),
        both_tracks as (select t1.n, t1.a, t1.p as my_plays, t2.p as their_plays from t1 join t2 using (k))
        select jsonb_build_object(
            'score', public.match_score(mine, theirs),
            'shared', (select count(*) from both_artists),
            'only_me', (select count(*) from a1 where k not in (select k from a2)),
            'only_them', (select count(*) from a2 where k not in (select k from a1)),
            'me', jsonb_build_object('ms', mine->'ms', 'plays', mine->'plays', 'artists', mine->'artist_count'),
            'them', case when shows then jsonb_build_object('ms', theirs->'ms', 'plays', theirs->'plays',
                                                            'artists', theirs->'artist_count') end,
            'artists', case when shows then coalesce((
                select jsonb_agg(jsonb_build_object('n', n, 'me', my_plays, 'them', their_plays) order by weight desc, n)
                from (select * from both_artists order by weight desc, n limit 5) top
            ), '[]') end,
            'tracks', case when shows then coalesce((
                select jsonb_agg(jsonb_build_object('n', n, 'a', a, 'me', my_plays, 'them', their_plays)
                                 order by my_plays + their_plays desc, n)
                from (select * from both_tracks order by my_plays + their_plays desc, n limit 3) top
            ), '[]') end,
            'only_me_names', case when shows then coalesce((
                select jsonb_agg(n order by p desc, n)
                from (select n, p from a1 where k not in (select k from a2) order by p desc, n limit 3) top
            ), '[]') end,
            'only_them_names', case when shows then coalesce((
                select jsonb_agg(n order by p desc, n)
                from (select n, p from a2 where k not in (select k from a1) order by p desc, n limit 3) top
            ), '[]') end
        )
    );
end $$;
revoke execute on function public.compare_detail(uuid, text, text) from public, anon;
grant execute on function public.compare_detail(uuid, text, text) to authenticated;
