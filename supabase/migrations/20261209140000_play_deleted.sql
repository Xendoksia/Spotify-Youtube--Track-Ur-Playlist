-- A play the user deleted on one device stays as a row marked deleted, so the other devices see the change with the
-- rows changed since their last fetch (updated_at) and drop it too, and a device sending the play again (a longer
-- listening time) does not bring it back: an upsert that leaves deleted_at out keeps it. Apps count only the rows
-- where deleted_at is null.
alter table public.plays add column if not exists deleted_at timestamptz;
