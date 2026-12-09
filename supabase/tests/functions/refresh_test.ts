// refresh_tiles (spec 10.4) with a scripted structured provider on a real
// database, as service_role (the function uses the secret key).

import { assert, assertEquals } from "@std/assert";
import {
  allowedNumbers,
  checkText,
  tileInput,
  withUserDays,
  endOfUserDay,
  nextRefreshAt,
  runRefresh,
  type TileText,
} from "../../functions/refresh_tiles/refresh.ts";
import { aiConsentVersion } from "../../functions/_shared/consent.ts";
import { ScriptedProvider } from "../../functions/_shared/llm_provider.ts";
import { dbTest, newUser, pgDb, type Sql } from "./pg_db.ts";

const warsaw = { timezone: "Europe/Warsaw", day_rollover: "04:00:00", day_start: "08:00:00", evening_digest_at: "21:00:00" };

Deno.test("planned refresh times and end of the user's day", () => {
  // 10:00 local (UTC+1) → next is 13:00 local.
  assertEquals(nextRefreshAt(warsaw, new Date("2026-11-30T09:00:00Z")).toISOString(), "2026-11-30T12:00:00.000Z");
  // After 20:45 local → tomorrow 08:00.
  assertEquals(nextRefreshAt(warsaw, new Date("2026-11-30T19:50:00Z")).toISOString(), "2026-12-01T07:00:00.000Z");
  assertEquals(endOfUserDay(warsaw, new Date("2026-11-30T09:00:00Z")).toISOString(), "2026-12-01T03:00:00.000Z");
  // 00:30 local still belongs to Monday: valid until Tuesday 04:00.
  assertEquals(endOfUserDay(warsaw, new Date("2026-11-30T23:30:00Z")).toISOString(), "2026-12-01T03:00:00.000Z");
});

Deno.test("answer check: ids from the input, known numbers only, 120 chars", () => {
  const sent = { open_items: [{ id: "i1", title: "Pranie", estimated_min: 15 }], routines: [{ id: "r1", title: "Zęby" }], open_count: 3 };
  const allowed = allowedNumbers({ tiles: [sent], today: "2026-11-30" });
  assert(allowed.has("15") && allowed.has("3") && !allowed.has("1"), [...allowed].join(","));
  const t = (extra: Partial<TileText>): TileText => ({
    tile_id: "t", status: "Zostały 3 rzeczy.", next_up: null, attention: "calm", suggested_rank: null, ...extra,
  });
  assertEquals(checkText(t({}), sent, allowed)?.status, "Zostały 3 rzeczy.");
  assertEquals(checkText(t({ status: "Zostały 4 rzeczy." }), sent, allowed), null);
  assertEquals(checkText(t({ next_up: { text: "Pranie", item_id: "i9", routine_id: null, duration_min: null } }), sent, allowed), null);
  assertEquals(checkText(t({ next_up: { text: "Pranie, ~15 min", item_id: "i1", routine_id: null, duration_min: 15 } }), sent, allowed)?.next_up?.item_id, "i1");
  assertEquals(checkText(t({ next_up: { text: "Pranie", item_id: null, routine_id: null, duration_min: 40 } }), sent, allowed), null);
  assertEquals(checkText(t({ status: "a".repeat(200) }), sent, allowed)!.status.length, 120);
});

async function setup(sql: Sql) {
  const user = await newUser(sql);
  await sql`update profiles set ai_consent_at = now(), ai_consent_version = ${aiConsentVersion} where id = ${user}`;
  const tiles = Object.fromEntries(
    (await sql`select id, key from tiles where user_id = ${user}`).map((t) => [t.key, t.id as string]),
  );
  const mk = async (key: string, position: number, extra: { user_positioned?: boolean } = {}) => {
    const [t] = await sql`insert into tiles (user_id, key, title, position, user_positioned, blocks)
      values (${user}, ${key}, ${key}, ${position}, ${extra.user_positioned ?? false},
              ${sql.json([{ type: "checklist", source: { kind: "items", scope: "tile" } }])}) returning id`;
    tiles[key] = t.id;
  };
  await mk("a", 1);
  await mk("b", 2, { user_positioned: true });
  await mk("c", 3);
  const [item] = await sql`insert into items (user_id, tile_id, kind, title, due_date, estimated_min)
    values (${user}, ${tiles.a}, 'task', 'Pranie', current_date, 15) returning id`;
  return { user, tiles, item: item.id as string };
}

const text = (tile_id: string, extra: Partial<TileText> = {}): TileText => ({
  tile_id, status: "Spokojny dzień.", next_up: null, attention: "calm", suggested_rank: null, ...extra,
});

dbTest("refresh writes checked texts, caps attention, reorders only free tiles", async (sql) => {
  const { user, tiles, item } = await setup(sql);
  // Data changes marked the tiles (trigger): they are due now.
  await sql`update tiles set refresh_after = now() - interval '1 second' where user_id = ${user}`;
  const provider = new ScriptedProvider([], [{
    tiles: [
      text(tiles.today, { status: "Na dziś 1 rzecz.", attention: "urgent" }),
      text(tiles.a, {
        status: "Pranie czeka.", attention: "urgent", suggested_rank: 2,
        next_up: { text: "Pranie, ~15 min", item_id: item, routine_id: null, duration_min: 15 },
      }),
      text(tiles.b, { attention: "nudge", suggested_rank: 1 }),
      text(tiles.c, { attention: "nudge", suggested_rank: 1 }),
      text(tiles.bare_minimum, { status: "Wypij 97 szklanek wody." }), // 97 is in no date or time
      text(crypto.randomUUID()),                                     // not a tile we sent
    ],
  }]);
  const stats = await runRefresh({ admin: pgDb(sql, null), provider, now: () => new Date() });
  assertEquals(stats, { users: 1, tiles: 4, rejected: 2 });

  const req = provider.requests[0] as { tier: string; input: string };
  assertEquals(req.tier, "fast");
  const input = JSON.parse(req.input);
  const a = input.tiles.find((t: { tile_id: string }) => t.tile_id === tiles.a);
  assertEquals([a.open_count, a.open_items[0].title, a.can_rank], [1, "Pranie", true]);

  const rows = Object.fromEntries((await sql`select * from tiles where user_id = ${user}`).map((t) => [t.key, t]));
  assertEquals(rows.today.status_text, "Na dziś 1 rzecz.");
  assertEquals(rows.today.attention, "urgent");
  assertEquals(rows.a.attention, "nudge", "only one urgent");
  assertEquals(rows.b.attention, "nudge");
  assertEquals(rows.c.attention, "calm", "only two nudge, in dashboard order");
  assertEquals(rows.a.next_up.item_id, item);
  assertEquals(rows.bare_minimum.status_text, null, "rejected text leaves the old one");
  // c (rank 1) takes a's slot; b was placed by hand and stays.
  assertEquals([rows.a.position, rows.b.position, rows.c.position], [3, 2, 1]);
  assert(rows.a.status_valid_until > new Date());
  for (const t of Object.values(rows)) assertEquals((t as { refresh_after: unknown }).refresh_after, null);
  const [p] = await sql`select next_refresh_at from profiles where id = ${user}`;
  assert(p.next_refresh_at > new Date());
  const [u] = await sql`select requests from ai_usage where user_id = ${user} and purpose = 'refresh'`;
  assertEquals(u.requests, 1);
});

dbTest("attention cap counts tiles whose answer was rejected (they keep the old one)", async (sql) => {
  const { user, tiles } = await setup(sql);
  // Today was urgent and b nudge from an earlier refresh; their new answers are rejected.
  await sql`update tiles set attention = 'urgent' where id = ${tiles.today}`;
  await sql`update tiles set attention = 'nudge' where id = ${tiles.b}`;
  await sql`update tiles set refresh_after = now() - interval '1 second' where user_id = ${user}`;
  const provider = new ScriptedProvider([], [{
    tiles: [
      text(tiles.today, { status: "Zostało 42 rzeczy.", attention: "urgent" }), // 42 not in data → rejected
      text(tiles.b, { status: "Zostało 43 rzeczy." }),                         // rejected
      text(tiles.a, { attention: "urgent" }),
      text(tiles.c, { attention: "nudge" }),
      text(tiles.bare_minimum, { attention: "nudge" }),
    ],
  }]);
  await runRefresh({ admin: pgDb(sql, null), provider, now: () => new Date() });
  const rows = Object.fromEntries((await sql`select key, attention from tiles where user_id = ${user}`).map((t) => [t.key, t.attention]));
  assertEquals(rows.today, "urgent", "kept, first on the dashboard");
  assertEquals(rows.a, "nudge", "only one urgent, old ones included");
  assertEquals([rows.b, rows.c, rows.bare_minimum], ["nudge", "calm", "calm"], "only two nudge, old ones included");
});

dbTest("no consent or away for 7 days: no model call, marks cleared", async (sql) => {
  const { user } = await setup(sql);
  await sql`update profiles set last_seen_at = now() - interval '8 days', next_refresh_at = now() - interval '1 minute'
            where id = ${user}`;
  const provider = new ScriptedProvider([], []);
  const stats = await runRefresh({ admin: pgDb(sql, null), provider, now: () => new Date() });
  assertEquals([stats.users, provider.requests.length], [1, 0]);
  const [p] = await sql`select next_refresh_at from profiles where id = ${user}`;
  assert(p.next_refresh_at > new Date());
  // Nothing left to do on the next run.
  assertEquals((await runRefresh({ admin: pgDb(sql, null), provider, now: () => new Date() })).users, 0);
});

dbTest("model failure: retry in 15 minutes, not every minute", async (sql) => {
  const { user } = await setup(sql);
  await sql`update tiles set refresh_after = now() - interval '1 second' where user_id = ${user} and key = 'a'`;
  const stats = await runRefresh({ admin: pgDb(sql, null), provider: new ScriptedProvider([], []), now: () => new Date() });
  assertEquals(stats.tiles, 0);
  const [t] = await sql`select refresh_after from tiles where user_id = ${user} and key = 'a'`;
  assert(t.refresh_after > new Date(Date.now() + 14 * 60_000));
});

Deno.test("metric tiles send the last value and the forecast as data (10.5)", () => {
  const metric = { id: "m1", key: "squat_kg", label: "Przysiad", unit: "kg", show_forecast: true };
  const entries = withUserDays(
    Array.from({ length: 7 }, (_, i) => ({
      metric_id: "m1", value: String(65 + 2.5 * i), recorded_at: new Date(Date.UTC(2026, 9, 12 + 7 * i, 18)).toISOString(),
    })),
    warsaw,
  );
  const tile = {
    id: "t1", key: "gym", title: "Siłownia", pinned: "none",
    blocks: [{ type: "status" }, { type: "chart", variant: "line", source: { kind: "metric", key: "squat_kg", agg: "max", bucket: "week" } }],
  };
  const input = tileInput(tile, { items: [], routines: [], logs: [], events: [], metrics: [metric], metricEntries: entries }, "2026-11-30");
  assertEquals(input.metrics, [{
    key: "squat_kg", label: "Przysiad", unit: "kg",
    last: { value: 80, date: "2026-11-23" },
    first_in_8_weeks: { value: 65, date: "2026-10-12" },
    entries_last_7_days: 0,
    forecast: { value: 90, month: "2026-12" },
  }]);
  // The forecast numbers may be quoted by the model.
  const allowed = allowedNumbers({ tiles: [input] });
  assert(allowed.has("90") && allowed.has("80"));
  // Without show_forecast: no forecast.
  const plain = tileInput(tile, {
    items: [], routines: [], logs: [], events: [], metrics: [{ ...metric, show_forecast: false }], metricEntries: entries,
  }, "2026-11-30");
  assertEquals((plain.metrics as { forecast?: unknown }[])[0].forecast, undefined);
});

dbTest("pantry tile: running-out names as data and a nudge from code", async (sql) => {
  const user = await newUser(sql);
  await sql`update profiles set ai_consent_at = now(), ai_consent_version = ${aiConsentVersion} where id = ${user}`;
  const [tile] = await sql`insert into tiles (user_id, key, title, position, blocks, refresh_after)
    values (${user}, 'pantry', 'Lodówka', 5,
            ${sql.json([{ type: "status" }, { type: "chips", source: { kind: "pantry", filter: "running_out" } }])},
            now() - interval '1 second') returning id`;
  await sql`insert into pantry_items (user_id, name, category, estimated_gone_at) values
    (${user}, 'mleko', 'dairy', now() - interval '1 hour'),
    (${user}, 'kasza', 'dry', now() + interval '30 days')`;
  await sql`insert into pantry_items (user_id, name, category, status, estimated_gone_at)
    values (${user}, 'jajka', 'dairy', 'gone', now() - interval '2 days')`;
  const provider = new ScriptedProvider([], [{
    tiles: [{ tile_id: tile.id, status: "Mleko pewnie się kończy.", next_up: null, attention: "calm", suggested_rank: null }],
  }]);
  await runRefresh({ admin: pgDb(sql, null), provider, now: () => new Date() });
  const input = JSON.parse((provider.requests[0] as { input: string }).input);
  const sent = input.tiles.find((t: { tile_id: string }) => t.tile_id === tile.id);
  assertEquals(sent.pantry, { probably_running_out: ["mleko"], in_stock_count: 2 });
  const [row] = await sql`select attention, status_text from tiles where id = ${tile.id}`;
  assertEquals([row.attention, row.status_text], ["nudge", "Mleko pewnie się kończy."]);
});

Deno.test("ideas due to come back are marked for next_up", () => {
  const tile = { id: "t", key: "ideas", title: "Pomysły", pinned: "none", blocks: [{ type: "checklist", source: { kind: "items", scope: "tile" } }] };
  const items = [
    { id: "i1", tile_id: "t", kind: "idea", title: "Apka", resurface_at: "2026-11-29T10:00:00Z", done_at: null },
    { id: "i2", tile_id: "t", kind: "idea", title: "Książka", resurface_at: "2026-12-10T10:00:00Z", done_at: null },
    { id: "i3", tile_id: "t", kind: "idea", title: "Stara", resurface_at: null, done_at: null },
  ];
  const input = tileInput(tile, { items, routines: [], logs: [], events: [] }, "2026-11-30");
  assertEquals((input.open_items as { id: string; resurface?: boolean }[]).map((i) => [i.id, i.resurface ?? false]), [
    ["i1", true], ["i2", false], ["i3", false],
  ]);
});

dbTest("batches of 20 users per run (spec 8.2 limits); the rest next run", async (sql) => {
  const users: string[] = [];
  for (let i = 0; i < 25; i++) {
    const user = await newUser(sql);
    await sql`update profiles set ai_consent_at = now(), ai_consent_version = ${aiConsentVersion},
                next_refresh_at = now() - interval '1 minute' where id = ${user}`;
    users.push(user);
  }
  const answer = { tiles: [] };
  const provider = new ScriptedProvider([], Array(30).fill(answer));
  const first = await runRefresh({ admin: pgDb(sql, null), provider, now: () => new Date() });
  assertEquals(first.users, 20);
  assertEquals(provider.requests.length, 20, "model called for at most 20 users");
  const waiting = await sql`select id from profiles where id = any(${users}) and next_refresh_at <= now()`;
  assertEquals(waiting.length, 5);
  const second = await runRefresh({ admin: pgDb(sql, null), provider, now: () => new Date() });
  assertEquals([second.users, provider.requests.length], [5, 25]);
  assertEquals((await runRefresh({ admin: pgDb(sql, null), provider, now: () => new Date() })).users, 0);
});

Deno.test("planned refresh times in any zone: DST change days, 45-minute offsets (spec 8.2 pkt 9)", () => {
  const next = (timezone: string, now: string) =>
    nextRefreshAt({ ...warsaw, timezone }, new Date(now)).toISOString();
  // Warsaw 01:30 CET on the spring day → 08:00 CEST; 01:00 CEST on the autumn day → 08:00 CET.
  assertEquals(next("Europe/Warsaw", "2027-03-28T00:30:00Z"), "2027-03-28T06:00:00.000Z");
  assertEquals(next("Europe/Warsaw", "2027-10-30T23:00:00Z"), "2027-10-31T07:00:00.000Z");
  // Kathmandu 05:45 → 08:00 local; Chatham 13:45 → 20:45 local (15 min before the digest).
  assertEquals(next("Asia/Kathmandu", "2026-12-10T00:00:00Z"), "2026-12-10T02:15:00.000Z");
  assertEquals(next("Pacific/Chatham", "2026-12-10T00:00:00Z"), "2026-12-10T07:00:00.000Z");
  // Adelaide 21:00 local (after the last slot) → tomorrow 08:00 local.
  assertEquals(next("Australia/Adelaide", "2026-12-10T10:30:00Z"), "2026-12-10T21:30:00.000Z");
});
