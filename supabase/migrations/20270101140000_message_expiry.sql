-- A message's own end, picked when it is sent in the admin panel (a number of hours or days): after it the message
-- leaves every bell, read or not. Without one it stays its 90 days as before. The rest as in
-- 20270101120000_admin_panel.sql and 20270101130000_admin_readers.sql
alter table public.announcements add column if not exists expires_at timestamptz;

drop function if exists public.admin_send(text, text, text, text, uuid[]);
create or replace function public.admin_send(p_title text, p_body text, p_audience text, p_note text,
                                             p_users uuid[], p_expires timestamptz default null) returns int
    language plpgsql security definer set search_path = '' as $$
declare
    who uuid[];
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    if p_expires is not null and p_expires <= now() then
        raise exception 'the end must be later than now';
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
    insert into public.announcements (title, body, audience, recipients, expires_at)
    values (btrim(p_title), btrim(p_body),
            case when p_audience = 'note' then 'note:' || coalesce(p_note, '') else p_audience end, who, p_expires);
    return cardinality(who);
end $$;
revoke execute on function public.admin_send(text, text, text, text, uuid[], timestamptz) from public, anon;
grant execute on function public.admin_send(text, text, text, text, uuid[], timestamptz) to authenticated;

create or replace function public.admin_announcements() returns jsonb language plpgsql stable security definer
    set search_path = '' as $$
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    return coalesce((select jsonb_agg(row_to_json(a) order by a.created_at desc) from (
        select n.id, n.title, n.body, n.audience, n.created_at, n.withdrawn_at, n.expires_at,
               cardinality(n.recipients) as sent,
               (select count(*) from public.announcement_reads r where r.announcement_id = n.id) as read,
               n.recipients,
               coalesce((select jsonb_agg(r.user_id order by r.read_at) from public.announcement_reads r
                         where r.announcement_id = n.id), '[]'::jsonb) as readers
        from public.announcements n) a), '[]'::jsonb);
end $$;

create or replace function public.my_announcements() returns jsonb language sql stable security definer
    set search_path = '' as $$
    select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'title', n.title, 'body', n.body, 'at', n.created_at,
                                                 'read', r.user_id is not null) order by n.created_at desc), '[]'::jsonb)
    from public.announcements n
    left join public.announcement_reads r on r.announcement_id = n.id and r.user_id = (select auth.uid())
    where (select auth.uid()) = any (n.recipients) and n.created_at > now() - interval '90 days'
      and (n.expires_at is null or n.expires_at > now())
      and (n.withdrawn_at is null or r.user_id is not null)
$$;
