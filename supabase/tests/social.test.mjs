// cd supabase/tests && npm install && npm test
// Runs the migrations in PGlite (Postgres in WebAssembly) with stand-ins for Supabase's auth schema and roles, then
// checks the friends tables and functions as each user would reach them.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { before, test } from "node:test";
import { PGlite } from "@electric-sql/pglite";

const MIGRATIONS = new URL("../migrations/", import.meta.url);
const APPLY = [
  "20261105120000_sync_tables.sql",
  "20261105130000_advisor_fixes.sql",
  "20261203120000_entitlements.sql",
  "20261206140000_social.sql",
  "20261207120000_friends_overview.sql",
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

const id = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
const U = { ali: id(1), bea: id(2), can: id(3), dua: id(4), eda: id(5) };

let db;

// Runs sql as a signed in user, with row level security as Supabase applies it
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

async function admin(sql, params = []) {
  await db.exec("reset role");
  return (await db.query(sql, params)).rows;
}

const rpc = async (user, fn, ...args) => {
  const marks = args.map((_, i) => `$${i + 1}`).join(", ");
  const rows = await as(user, `select public.${fn}(${marks}) as r`, args);
  return rows[0].r;
};

const profile = (user, username, extra = {}) =>
  as(
    user,
    `insert into public.profiles (username, display_name, discoverable, share_now, share_recent, share_stats, share_board)
     values ($1, $2, $3, $4, $5, $6, $7)`,
    [
      username,
      extra.name ?? username,
      extra.discoverable ?? true,
      extra.now ?? true,
      extra.recent ?? true,
      extra.stats ?? true,
      extra.board ?? true,
    ],
  );

const summary = (artists, tracks = [], extra = {}) => ({
  ms: extra.ms ?? 0,
  plays: extra.plays ?? 0,
  artists: artists.map(([n, p]) => ({ k: n.toLowerCase(), n, p })),
  tracks: tracks.map(([n, a, p]) => ({ k: `${a.toLowerCase()}|${n.toLowerCase()}`, n, a, p })),
});

const upload = (user, period, key, data) =>
  as(
    user,
    `insert into public.social_snapshots (period, period_key, data) values ($1, $2, $3)
     on conflict (user_id, period, period_key) do update set data = excluded.data`,
    [period, key, JSON.stringify(data)],
  );

before(async () => {
  db = new PGlite();
  await db.exec(SUPABASE);
  for (const name of APPLY) await db.exec(readFileSync(new URL(name, MIGRATIONS), "utf8"));
  for (const user of Object.values(U)) await admin("insert into auth.users values ($1)", [user]);
});

test("usernames follow the rules and are unique", async () => {
  await profile(U.ali, "ali");
  for (const bad of ["al", "Ali_X", ".ali", "ali.", "ali bey", "songlog", "a".repeat(21)]) {
    await assert.rejects(profile(U.bea, bad), `${bad} should be refused`);
  }
  await assert.rejects(profile(U.bea, "ali"), "a taken name should be refused");
  assert.equal(await rpc(U.bea, "username_free", "ali"), false);
  assert.equal(await rpc(U.bea, "username_free", "Bea"), true);
  assert.equal(await rpc(U.ali, "username_free", "ali"), true, "your own name is free for you");
  await profile(U.bea, "bea");
  await profile(U.can, "can_s");
  await profile(U.dua, "dua", { discoverable: false });
  await assert.rejects(
    as(U.ali, "insert into public.profiles (user_id, username, display_name) values ($1, 'eda', 'x')", [U.eda]),
    "nobody makes a profile for someone else",
  );
});

test("search finds findable users by the start of their name", async () => {
  const names = async (user, q) => (await as(user, "select * from public.search_profiles($1)", [q])).map((r) => r.username);
  assert.deepEqual(await names(U.ali, "@be"), ["bea"]);
  assert.deepEqual(await names(U.ali, "a"), [], "needs two letters");
  assert.deepEqual(await names(U.ali, "al"), [], "never yourself");
  assert.deepEqual(await names(U.ali, "du"), [], "not findable");
  assert.deepEqual(await names(U.ali, "ca%"), [], "a % is a letter, not a wildcard");
  assert.equal(await rpc(U.ali, "send_friend_request", "dua"), "not_found");
  assert.equal(await rpc(U.eda, "send_friend_request", "bea"), "no_profile");
});

test("a request waits for an answer and only the functions change friendships", async () => {
  assert.equal(await rpc(U.ali, "send_friend_request", "Bea"), "sent");
  assert.equal(await rpc(U.ali, "send_friend_request", "bea"), "already_sent");
  assert.equal(await rpc(U.ali, "send_friend_request", "ali"), "self");
  const [row] = await as(U.ali, "select * from public.search_profiles('bea')");
  assert.equal(row.state, "sent");
  const list = await as(U.bea, "select username, state from public.social_list()");
  assert.deepEqual(list, [{ username: "ali", state: "received" }]);
  await assert.rejects(as(U.bea, "update public.friendships set status = 'accepted'"));
  await assert.rejects(
    as(U.can, "insert into public.friendships (user_a, user_b, requested_by) values ($1, $2, $1)", [U.ali, U.can]),
  );
  assert.equal((await as(U.can, "select * from public.friendships")).length, 0, "others never see the pair");
  assert.equal(await rpc(U.ali, "answer_friend_request", U.bea, true), "not_found", "the asker cannot accept");
  assert.equal(await rpc(U.bea, "answer_friend_request", U.ali, true), "accepted");
  assert.equal(await rpc(U.ali, "send_friend_request", "bea"), "friend");
  assert.equal(await rpc(U.bea, "are_friends", U.ali, U.bea), true);
});

test("asking someone who already asked you accepts theirs", async () => {
  assert.equal(await rpc(U.can, "send_friend_request", "ali"), "sent");
  assert.equal(await rpc(U.ali, "send_friend_request", "can_s"), "accepted");
  const states = await as(U.ali, "select username, state from public.social_list() order by username");
  assert.deepEqual(states, [
    { username: "bea", state: "friend" },
    { username: "can_s", state: "friend" },
  ]);
});

test("friends read profiles and summaries their owner shares, nobody else does", async () => {
  await upload(U.bea, "quarter", "now", summary([["Evanescence", 30]]));
  await upload(U.bea, "recent", "now", { plays: [{ n: "Lacrymosa", a: "Evanescence" }] });
  await as(U.bea, "insert into public.now_playing (name, artist) values ('Lacrymosa', 'Evanescence')");
  const seen = async (user, table) => (await as(user, `select * from public.${table} where user_id = $1`, [U.bea])).length;
  assert.equal(await seen(U.ali, "profiles"), 1);
  assert.equal(await seen(U.ali, "social_snapshots"), 2);
  assert.equal(await seen(U.ali, "now_playing"), 1);
  assert.equal(await seen(U.dua, "profiles"), 0);
  assert.equal(await seen(U.dua, "social_snapshots"), 0);
  assert.equal(await seen(U.dua, "now_playing"), 0);
  await as(U.bea, "update public.profiles set share_stats = false, share_now = false");
  const periods = await as(U.ali, "select period from public.social_snapshots where user_id = $1", [U.bea]);
  assert.deepEqual(periods.map((r) => r.period), ["recent"], "stats off hides all but recent plays");
  assert.equal(await seen(U.ali, "now_playing"), 0);
  await as(U.bea, "update public.profiles set share_recent = false");
  assert.equal(await seen(U.ali, "social_snapshots"), 0);
  await as(U.bea, "update public.profiles set share_stats = true, share_now = true, share_recent = true");
  await assert.rejects(
    as(U.ali, "update public.social_snapshots set data = '{}' where user_id = $1 returning 1", [U.bea]).then((r) => {
      if (r.length === 0) throw new Error("not changed");
    }),
    "nobody changes a friend's summary",
  );
});

test("the match score is a cosine of play counts, square root lifted", async () => {
  const score = async (a, b) =>
    (await admin("select public.match_score($1, $2) as s", [JSON.stringify(a), JSON.stringify(b)]))[0].s;
  const same = summary([["A", 5], ["B", 3]], [["x", "A", 2]]);
  assert.equal(await score(same, same), 100);
  assert.equal(await score(summary([["A", 5]]), summary([["B", 5]])), 0);
  assert.equal(await score(summary([]), same), null);
  // artists cos 0.6 (3*1 / (sqrt(9+16)*1)), no songs so artists alone: sqrt(0.6) = 0.7746
  assert.equal(await score(summary([["A", 3], ["B", 4]]), summary([["A", 1]])), 77);
  // the same artists cos 0.6, songs cos 0: sqrt(0.65 * 0.6) = 0.6245
  const songs = (t) => ({ ...summary([["A", 3], ["B", 4]]), tracks: [{ k: t, p: 1 }] });
  assert.equal(await score(songs("x"), { ...summary([["A", 1]]), tracks: [{ k: "y", p: 1 }] }), 62);
});

test("compare and the score line need a friendship", async () => {
  await upload(U.ali, "quarter", "now", summary([["Evanescence", 20], ["Linkin Park", 30], ["Slipknot", 5]]));
  await upload(U.bea, "quarter", "now", summary([["Evanescence", 30], ["Linkin Park", 10], ["Nightwish", 4]]));
  const result = await rpc(U.ali, "compare_with", U.bea);
  assert.equal(result.shared, 2);
  assert.equal(result.only_me, 1);
  assert.equal(result.only_them, 1);
  assert.deepEqual(result.top_shared, ["Evanescence", "Linkin Park"]);
  assert.ok(result.score > 50 && result.score < 100, `score ${result.score}`);
  await as(U.bea, "update public.profiles set share_stats = false");
  assert.equal((await rpc(U.ali, "compare_with", U.bea)).top_shared, null);
  await as(U.bea, "update public.profiles set share_stats = true");
  assert.equal(await rpc(U.dua, "compare_with", U.bea), null);
  await upload(U.ali, "week", "2026-W49", summary([["Evanescence", 3]]));
  await upload(U.bea, "week", "2026-W49", summary([["Evanescence", 5]]));
  const line = await as(U.ali, "select * from public.match_history($1, $2)", [U.bea, ["2026-W48", "2026-W49"]]);
  assert.deepEqual(line, [
    { week: "2026-W48", score: null },
    { week: "2026-W49", score: 100 },
  ]);
  const stranger = await as(U.dua, "select * from public.match_history($1, $2)", [U.bea, ["2026-W49"]]);
  assert.equal(stranger[0].score, null);
});

test("the friends overview gives each friend's score, now playing and last play as they share them", async () => {
  await upload(U.can, "quarter", "now", summary([["Linkin Park", 10], ["STARSET", 4]]));
  await upload(U.can, "recent", "now", { plays: [{ n: "Numb", a: "Linkin Park", al: "Meteora", at: "2026-12-06T10:00:00Z" }] });
  await as(U.can, "insert into public.now_playing (name, artist, album) values ('Faint', 'Linkin Park', 'Meteora')");
  const rows = await as(U.ali, "select * from public.friends_overview()");
  assert.deepEqual(rows.map((r) => r.username), ["bea", "can_s"], "best match first");
  const can = rows.find((r) => r.username === "can_s");
  assert.equal(can.now_name, "Faint");
  assert.equal(can.last_name, "Numb");
  assert.equal(can.last_at, "2026-12-06T10:00:00Z");
  assert.ok(can.score > 0);
  assert.deepEqual(can.top_shared, ["Linkin Park"]);
  await as(U.can, "update public.profiles set share_now = false, share_recent = false");
  const hidden = (await as(U.ali, "select * from public.friends_overview()")).find((r) => r.username === "can_s");
  assert.equal(hidden.now_name, null);
  assert.equal(hidden.last_name, null);
  await as(U.can, "update public.profiles set share_now = true, share_recent = true");
  assert.equal((await as(U.dua, "select * from public.friends_overview()")).length, 0, "no friends, no rows");
});

test("the compare page lists shared and own artists and songs side by side", async () => {
  await upload(U.ali, "month", "2026-12", summary(
    [["Evanescence", 20], ["Linkin Park", 30], ["Slipknot", 5], ["Metallica", 2]],
    [["Numb", "Linkin Park", 9], ["Lacrymosa", "Evanescence", 7], ["Snuff", "Slipknot", 5]],
    { ms: 600000, plays: 57 }));
  await upload(U.bea, "month", "2026-12", summary(
    [["Evanescence", 30], ["Linkin Park", 10], ["Nightwish", 4]],
    [["Lacrymosa", "Evanescence", 12], ["Numb", "Linkin Park", 2]],
    { ms: 400000, plays: 44 }));
  const found = await rpc(U.ali, "compare_detail", U.bea, "month", "2026-12");
  assert.deepEqual([found.shared, found.only_me, found.only_them], [2, 2, 1]);
  assert.deepEqual(found.me, { ms: 600000, plays: 57, artists: null });
  assert.equal(found.them.plays, 44);
  assert.deepEqual(found.artists, [{ n: "Evanescence", me: 20, them: 30 }, { n: "Linkin Park", me: 30, them: 10 }]);
  assert.deepEqual(found.tracks.map((t) => t.n), ["Lacrymosa", "Numb"]);
  assert.deepEqual(found.only_me_names, ["Slipknot", "Metallica"]);
  assert.deepEqual(found.only_them_names, ["Nightwish"]);
  await as(U.bea, "update public.profiles set share_stats = false");
  const hidden = await rpc(U.ali, "compare_detail", U.bea, "month", "2026-12");
  assert.equal(hidden.them, null);
  assert.equal(hidden.artists, null);
  assert.ok(hidden.score > 0, "the score still shows");
  await as(U.bea, "update public.profiles set share_stats = true");
  assert.equal(await rpc(U.ali, "compare_detail", U.bea, "year", "2026"), null, "no summary for it");
  assert.equal(await rpc(U.dua, "compare_detail", U.bea, "month", "2026-12"), null, "not friends");
});

test("the week board and the friends' top of the week", async () => {
  await upload(U.ali, "week", "2026-W49", summary([["Metallica", 4]], [["Sad But True", "Metallica", 4]], { ms: 500, plays: 10 }));
  await upload(U.bea, "week", "2026-W49", summary([["Metallica", 6]], [["Sad But True", "Metallica", 6]], { ms: 900, plays: 20 }));
  await upload(U.can, "week", "2026-W49", summary([["Metallica", 1], ["STARSET", 9]], [["Sad But True", "Metallica", 1]], { ms: 100, plays: 3 }));
  const board = await as(U.ali, "select username, ms, me from public.week_board('2026-W49')");
  assert.deepEqual(
    board.map((r) => ({ ...r, ms: Number(r.ms) })),
    [
      { username: "bea", ms: 900, me: false },
      { username: "ali", ms: 500, me: true },
      { username: "can_s", ms: 100, me: false },
    ],
  );
  await as(U.can, "update public.profiles set share_board = false");
  assert.equal((await as(U.ali, "select * from public.week_board('2026-W49')")).length, 2);
  const top = await rpc(U.ali, "friends_week_top", "2026-W49");
  assert.deepEqual(top.track, { name: "Sad But True", artist: "Metallica", plays: 7, people: 2 });
  assert.deepEqual(top.artist, { name: "Metallica", plays: 7, people: 2 });
});

test("reactions go only to friends, once per kind and song", async () => {
  const react = (from, to, kind) =>
    as(from, "insert into public.reactions (to_user, kind, track_key, name) values ($1, $2, 'evanescence|lacrymosa', 'Lacrymosa')", [to, kind]);
  await react(U.ali, U.bea, "fire");
  await assert.rejects(react(U.ali, U.bea, "fire"), "twice");
  await assert.rejects(react(U.ali, U.bea, "wow"), "unknown kind");
  await assert.rejects(react(U.dua, U.bea, "heart"), "not friends");
  assert.equal((await as(U.bea, "select * from public.reactions")).length, 1);
  assert.equal((await as(U.can, "select * from public.reactions")).length, 0);
});

test("a free account stops at the friend limit, premium does not", async () => {
  const extra = [];
  for (let n = 10; n < 22; n++) {
    const user = id(n);
    extra.push(user);
    await admin("insert into auth.users values ($1)", [user]);
    await profile(user, `fan${n}`);
  }
  // ali has two friends: eight more requests fit, the ninth does not
  for (const [i, user] of extra.slice(0, 8).entries()) {
    assert.equal(await rpc(U.ali, "send_friend_request", `fan${10 + i}`), "sent");
  }
  assert.equal(await rpc(U.ali, "send_friend_request", "fan18"), "limit");
  assert.equal(await rpc(extra[9], "send_friend_request", "ali"), "sent", "others may still ask");
  assert.equal(await rpc(U.ali, "answer_friend_request", extra[9], true), "limit");
  await admin("insert into public.entitlements (user_id, plan) values ($1, 'premium')", [U.ali]);
  assert.equal(await rpc(U.ali, "send_friend_request", "fan18"), "sent");
  assert.equal(await rpc(U.ali, "answer_friend_request", extra[9], true), "accepted");
  await admin("delete from public.entitlements where user_id = $1", [U.ali]);
  for (const user of extra) await rpc(U.ali, "remove_friend", user);
});

test("a block ends the friendship and hides both ways", async () => {
  await rpc(U.bea, "block_user", U.ali);
  assert.equal(await rpc(U.ali, "are_friends", U.ali, U.bea), false);
  assert.equal((await as(U.ali, "select * from public.search_profiles('bea')")).length, 0);
  assert.equal((await as(U.bea, "select * from public.search_profiles('ali')")).length, 0);
  assert.equal(await rpc(U.ali, "send_friend_request", "bea"), "not_found");
  assert.equal(await rpc(U.bea, "send_friend_request", "ali"), "not_found");
  assert.equal((await as(U.ali, "select * from public.reactions where to_user = $1", [U.bea])).length, 0);
  assert.equal((await as(U.ali, "select * from public.social_snapshots where user_id = $1", [U.bea])).length, 0);
  assert.deepEqual((await as(U.bea, "select username from public.blocked_list()")).map((r) => r.username), ["ali"]);
  await assert.rejects(as(U.ali, "delete from public.blocks"), "only the functions write blocks");
  await rpc(U.bea, "unblock_user", U.ali);
  assert.equal(await rpc(U.ali, "send_friend_request", "bea"), "sent");
});

test("unfriending, declining and taking back all remove the pair", async () => {
  assert.equal(await rpc(U.bea, "answer_friend_request", U.ali, false), "declined");
  assert.equal(await rpc(U.ali, "send_friend_request", "bea"), "sent");
  await rpc(U.ali, "remove_friend", U.bea);
  assert.equal((await as(U.bea, "select * from public.social_list()")).length, 0);
  await rpc(U.can, "remove_friend", U.ali);
  assert.equal(await rpc(U.ali, "are_friends", U.ali, U.can), false);
});

test("deleting an account removes everything social", async () => {
  await admin("delete from auth.users where id = $1", [U.can]);
  for (const table of ["profiles", "social_snapshots", "now_playing"]) {
    const rows = await admin(`select * from public.${table} where user_id = $1`, [U.can]);
    assert.equal(rows.length, 0, table);
  }
});

test("only the signed in role reaches the functions", async () => {
  await db.exec("reset role");
  await db.exec("set role anon");
  await assert.rejects(db.query("select public.search_profiles('be')"));
  await assert.rejects(db.query("select * from public.profiles"));
  await db.exec("reset role");
  for (const fn of ["blocked_between(gen_random_uuid(), gen_random_uuid())", "premium_user(gen_random_uuid())"]) {
    await assert.rejects(as(U.ali, `select public.${fn}`), fn);
  }
});
