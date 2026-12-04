-- What the profile page shows of a membership: when Premium began, what kind it is and when its free trial ends.
-- premium_since: the day Premium began (kept across renewals), period: monthly, yearly or lifetime (null for one
-- given by the owner), trial_until: the end of the card trial of a yearly plan, null without one. Users still only
-- read their own row (the policy of 20261203120000_entitlements.sql), the store's webhook will write these.
alter table public.entitlements add column if not exists premium_since timestamptz;
alter table public.entitlements add column if not exists period text;
alter table public.entitlements add column if not exists trial_until timestamptz;

alter table public.entitlements drop constraint if exists entitlements_period_check;
alter table public.entitlements add constraint entitlements_period_check
    check (period is null or period in ('monthly', 'yearly', 'lifetime'));

-- A premium row from before this had its start only in updated_at
update public.entitlements set premium_since = updated_at where plan = 'premium' and premium_since is null;
