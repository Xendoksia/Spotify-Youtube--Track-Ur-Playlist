-- The admin panel's sent messages with who each went to and who read it, for a member's own messages and for the
-- readers of a message (pages/Admin.tsx); the rest as in 20270101120000_admin_panel.sql
create or replace function public.admin_announcements() returns jsonb language plpgsql stable security definer
    set search_path = '' as $$
begin
    if not public.is_admin() then
        raise exception 'not an admin' using errcode = '42501';
    end if;
    return coalesce((select jsonb_agg(row_to_json(a) order by a.created_at desc) from (
        select n.id, n.title, n.body, n.audience, n.created_at, n.withdrawn_at, cardinality(n.recipients) as sent,
               (select count(*) from public.announcement_reads r where r.announcement_id = n.id) as read,
               n.recipients,
               coalesce((select jsonb_agg(r.user_id order by r.read_at) from public.announcement_reads r
                         where r.announcement_id = n.id), '[]'::jsonb) as readers
        from public.announcements n) a), '[]'::jsonb);
end $$;
