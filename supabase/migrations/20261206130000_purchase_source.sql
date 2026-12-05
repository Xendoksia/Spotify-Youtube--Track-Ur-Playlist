-- The entitlements row names the store as both apps' membership pages do (google_play, paddle), not by the
-- purchases table's short play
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
