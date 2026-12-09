-- What each user agreed to and when: the terms of use, the consent to keep their data on servers abroad (KVKK m. 9)
-- and the privacy notice shown to them, each by the version of its text in legal/*.json. A row is only ever added,
-- never changed, so it stands as the record of the agreement; a new version of a text asks again and adds a row.
create table if not exists public.consents (
    id bigint generated always as identity primary key,
    user_id uuid not null default auth.uid() references auth.users on delete cascade,
    document text not null check (document in ('terms', 'transfer', 'privacy')),
    version text not null check (char_length(version) between 1 and 20),
    language text not null check (language in ('en', 'tr')),
    platform text not null check (platform in ('android', 'windows')),
    -- When the boxes were ticked on the device, which can be before the login that sends the row
    agreed_at timestamptz not null,
    created_at timestamptz not null default now()
);

create index if not exists consents_user on public.consents (user_id, document, version);

alter table public.consents enable row level security;

drop policy if exists "read own consents" on public.consents;
create policy "read own consents" on public.consents for select to authenticated
    using (user_id = (select auth.uid()));

drop policy if exists "add own consents" on public.consents;
create policy "add own consents" on public.consents for insert to authenticated
    with check (user_id = (select auth.uid()) and agreed_at <= now() + interval '5 minutes');

-- No update or delete policy: a record of consent is not rewritten. It goes with the account (on delete cascade).
grant select, insert on public.consents to authenticated;
