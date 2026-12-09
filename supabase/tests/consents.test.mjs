// cd supabase/tests && npm test
// The consents table as each user reaches it: a user adds and reads only their own rows, cannot rewrite or remove
// one, and the rows go with the account.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";

const MIGRATIONS = new URL("../migrations/", import.meta.url);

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
`;

const ALI = "00000000-0000-4000-8000-000000000001";
const BEA = "00000000-0000-4000-8000-000000000002";

let db;

async function as(user, sql, params = []) {
  await db.exec("reset role");
  await db.query("select set_config('request.jwt.claim.sub', $1, false)", [user]);
  await db.exec("set role authenticated");
  try {
    return (await db.query(sql, params)).rows;
  } finally {
    await db.exec("reset role");
  }
}

const agree = (user, document, extra = {}) =>
  as(
    user,
    `insert into public.consents (document, version, language, platform, agreed_at)
     values ($1, $2, $3, $4, $5)`,
    [document, extra.version ?? "2026-12-09", extra.language ?? "tr", extra.platform ?? "android",
     extra.at ?? new Date().toISOString()],
  );

before(async () => {
  db = new PGlite();
  await db.exec(SUPABASE);
  await db.exec(readFileSync(new URL("20261209120000_consents.sql", MIGRATIONS), "utf8"));
  await db.query("insert into auth.users (id) values ($1), ($2)", [ALI, BEA]);
});

test("a user records each text and reads only their own rows", async () => {
  await agree(ALI, "terms");
  await agree(ALI, "transfer");
  await agree(ALI, "privacy", { platform: "windows", language: "en" });
  await agree(BEA, "terms");
  const own = await as(ALI, "select document, user_id from public.consents order by id");
  assert.deepEqual(own.map((row) => row.document), ["terms", "transfer", "privacy"]);
  assert.ok(own.every((row) => row.user_id === ALI));
});

test("a row is added for the signed in user only", async () => {
  await assert.rejects(
    as(ALI, `insert into public.consents (user_id, document, version, language, platform, agreed_at)
             values ($1, 'terms', '2026-12-09', 'tr', 'android', now())`, [BEA]),
  );
});

test("a record cannot be rewritten or removed", async () => {
  const changed = await as(ALI, "update public.consents set version = 'x' returning id").catch(() => []);
  assert.equal(changed.length, 0);
  const removed = await as(ALI, "delete from public.consents returning id").catch(() => []);
  assert.equal(removed.length, 0);
  const left = await as(ALI, "select count(*)::int as n from public.consents");
  assert.equal(left[0].n, 3);
});

test("unknown texts, platforms and future dates are refused", async () => {
  await assert.rejects(agree(ALI, "cookies"));
  await assert.rejects(agree(ALI, "terms", { platform: "ios" }));
  await assert.rejects(agree(ALI, "terms", { at: new Date(Date.now() + 3600e3).toISOString() }));
});

test("the rows go with the account", async () => {
  await db.query("delete from auth.users where id = $1", [BEA]);
  const rows = await db.query("select count(*)::int as n from public.consents where user_id = $1", [BEA]);
  assert.equal(rows.rows[0].n, 0);
});
