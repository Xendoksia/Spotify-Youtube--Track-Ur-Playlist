// cd supabase/tests && npm test
// Deleting one's own account: every row of the user goes with the auth user, a purchase is archived without
// anything that ties it to the person, other users keep theirs, and nobody deletes another account.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";

const MIGRATIONS = new URL("../migrations/", import.meta.url);
const APPLY = [
  "20261105120000_sync_tables.sql",
  "20261105130000_advisor_fixes.sql",
  "20261107120000_events_settings.sql",
  "20261130120000_song_years.sql",
  "20261203120000_entitlements.sql",
  "20261206120000_purchases.sql",
  "20261206130000_purchase_source.sql",
  "20261206140000_social.sql",
  "20261207120000_friends_overview.sql",
  "20261209120000_consents.sql",
  "20261209130000_delete_account.sql",
];

const SUPABASE = `
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema auth;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$
    select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth to anon, authenticated, service_role;
grant execute on function auth.uid() to anon, authenticated, service_role;
grant usage on schema public to anon, authenticated, service_role;
create publication supabase_realtime;
`;

const ALI = "00000000-0000-4000-8000-000000000001";
const BEA = "00000000-0000-4000-8000-000000000002";

let db;

async function as(user, sql, params = []) {
  await db.exec("reset role");
  await db.query("select set_config('request.jwt.claim.sub', $1, false)", [user ?? ""]);
  await db.exec(user ? "set role authenticated" : "set role anon");
  try {
    return (await db.query(sql, params)).rows;
  } finally {
    await db.exec("reset role");
  }
}

const count = async (table, column, user) =>
  (await db.query(`select count(*)::int as n from public.${table} where ${column} = $1`, [user])).rows[0].n;

before(async () => {
  db = new PGlite();
  await db.exec(SUPABASE);
  for (const name of APPLY) await db.exec(readFileSync(new URL(name, MIGRATIONS), "utf8"));
  await db.query("insert into auth.users (id) values ($1), ($2)", [ALI, BEA]);
  for (const user of [ALI, BEA]) {
    await as(user, `insert into public.plays (uid, device_id, played_at, source, artist, name)
                    values ('p1', 'phone', '2026-12-09T10:00:00', 'phone', 'Linkin Park', 'Numb')`);
    await as(user, `insert into public.consents (document, version, language, platform, agreed_at)
                    values ('terms', '2026-12-09', 'tr', 'android', now())`);
    await as(user, `insert into public.profiles (username, display_name) values ($1, $1)`,
             [user === ALI ? "ali" : "bea"]);
  }
  await db.query(`insert into public.purchases (store, token, user_id, product, period, status, order_id)
                  values ('play', 'secret-token', $1, 'premium_yearly', 'yearly', 'active', 'GPA.1')`, [ALI]);
});

test("a visitor who is not signed in cannot delete anything", async () => {
  await assert.rejects(as(null, "select public.delete_account()"));
});

test("deleting one's account removes every row of it and keeps the other user's", async () => {
  await as(ALI, "select public.delete_account()");
  assert.equal((await db.query("select count(*)::int as n from auth.users where id = $1", [ALI])).rows[0].n, 0);
  for (const [table, column] of [["plays", "user_id"], ["consents", "user_id"], ["profiles", "user_id"],
                                 ["purchases", "user_id"]]) {
    assert.equal(await count(table, column, ALI), 0, table);
  }
  assert.equal(await count("plays", "user_id", BEA), 1);
  assert.equal(await count("profiles", "user_id", BEA), 1);
});

test("the purchase is archived for the tax law without the person or the store's token", async () => {
  const rows = (await db.query("select * from public.purchase_archive")).rows;
  assert.equal(rows.length, 1);
  assert.equal(rows[0].order_id, "GPA.1");
  assert.ok(!("user_id" in rows[0]) && !("token" in rows[0]));
});

test("users cannot read the archive", async () => {
  await assert.rejects(as(BEA, "select * from public.purchase_archive"));
});
