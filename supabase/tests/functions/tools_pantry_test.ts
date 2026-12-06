// update_pantry and shelf-life estimates (spec 10.2, 10.5) on a real
// database as role `authenticated`.

import { assert, assertEquals, assertMatch } from "@std/assert";
import { runTool, sameProduct, shelfLife } from "../../functions/_shared/tools.ts";
import { ctxFor, dbTest, err, newUser, ok, type Sql } from "./pg_db.ts";

const p = (name: string, category: string | null = null, quantity: string | null = null) => ({ name, category, quantity });
const DAY = 86_400_000;

Deno.test("same product despite Polish endings", () => {
  assert(sameProduct("Mleko", "mleka"));
  assert(sameProduct("chleb", "chleba"));
  assert(sameProduct("Jabłka", "jablko"));
  assert(!sameProduct("mleko", "masło"));
  assert(!sameProduct("pomidory", "pomarańcze"));
  assert(!sameProduct("mleko owsiane", "mleko"));
});

Deno.test("shelf life: category table, staples from purchase intervals", () => {
  assertEquals(shelfLife("bread", 1, null, null), 3);
  assertEquals(shelfLife("dry", 2, 10, 60), 60); // fewer than 3 purchases: table
  assertEquals(shelfLife("dairy", 3, 4, 6), 5); // median of last interval and previous estimate
  assertEquals(shelfLife("unknown", 1, null, null), 14);
});

async function items(sql: Sql, user: string) {
  return await sql`select name, category, quantity, times_added, status, added_at, estimated_gone_at
    from pantry_items where user_id = ${user} order by name`;
}

dbTest("update_pantry adds products with estimates and creates the Lodówka tile once", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user); // now = 2026-11-30T10:00Z
  const out = ok(await runTool("update_pantry", { added: [p("mleko", "dairy", "2 l"), p("chleb", "bread"), p("kasza")], removed: [] }, ctx));
  assertEquals(out.result.tile_created, true);
  assertEquals(out.tables, ["pantry_items", "tiles"]);
  const rows = await items(sql, user);
  assertEquals(rows.map((r) => [r.name, r.category, r.times_added, r.status]), [
    ["chleb", "bread", 1, "in_stock"], ["kasza", "other", 1, "in_stock"], ["mleko", "dairy", 1, "in_stock"],
  ]);
  assertEquals(rows[2].estimated_gone_at.toISOString(), "2026-12-05T10:00:00.000Z"); // dairy 5 days
  assertEquals(rows[0].estimated_gone_at.toISOString(), "2026-12-03T10:00:00.000Z"); // bread 3 days
  const [tile] = await sql`select key, title, icon, blocks from tiles where id = ${out.result.tile_id as string}`;
  assertEquals([tile.key, tile.title, tile.icon], ["lodowka", "Lodówka", "snowflake"]);
  assertEquals(tile.blocks[1], { type: "chips", source: { kind: "pantry", filter: "running_out" } });

  // Seen again soon: still there, not a new purchase; no second tile.
  const again = ok(await runTool("update_pantry", { added: [p("Mleka")], removed: [] }, ctx));
  assertEquals((again.result.added as { still_there?: boolean }[])[0].still_there, true);
  assertEquals(again.result.tile_id, undefined);
  assertEquals((await items(sql, user))[2].times_added, 1);
});

dbTest("removed marks gone; buying again counts and staples learn their interval", async (sql) => {
  const user = await newUser(sql);
  const base = ctxFor(sql, user);
  const at = (days: number) => ({ ...base, now: new Date(base.now.getTime() + days * DAY) });
  ok(await runTool("update_pantry", { added: [p("mleko", "dairy")], removed: [] }, at(0)));
  const gone = ok(await runTool("update_pantry", { added: [], removed: [p("mleko"), p("kawior")] }, at(3)));
  assertEquals(gone.result.not_found, ["kawior"]);
  assertEquals((await items(sql, user))[0].status, "gone");

  ok(await runTool("update_pantry", { added: [p("mleko")], removed: [] }, at(4))); // 2nd purchase
  let [m] = await items(sql, user);
  assertEquals([m.status, m.times_added], ["in_stock", 2]);
  assertEquals(m.estimated_gone_at.getTime() - m.added_at.getTime(), 5 * DAY);

  // 3rd purchase after the estimate passed (day 4 + 5 = 9; bought on day 12):
  // median of last interval (8) and previous estimate (5) = 6.5 → 7 days.
  ok(await runTool("update_pantry", { added: [p("mleko")], removed: [] }, at(12)));
  [m] = await items(sql, user);
  assertEquals(m.times_added, 3);
  assertEquals(Math.round((m.estimated_gone_at.getTime() - m.added_at.getTime()) / DAY), 7);
});

dbTest("update_pantry rejects bad arguments", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const cases: [Record<string, unknown>, RegExp][] = [
    [{ added: [], removed: [] }, /co najmniej jeden/],
    [{ added: [p("")], removed: [] }, /name/],
    [{ added: [p("mleko", "nabiał")], removed: [] }, /category/],
    [{ added: Array.from({ length: 41 }, (_, i) => p(`p${i}`)), removed: [] }, /40/],
    [{ added: "mleko", removed: [] }, /added/],
  ];
  for (const [args, re] of cases) assertMatch(err(await runTool("update_pantry", args, ctx)), re);
});
