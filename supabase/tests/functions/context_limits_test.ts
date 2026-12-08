// Spec 10.3 context limits, checked with an in-memory Db (no Postgres):
// open items for today up to 30, facts up to 50 newest, history from the
// last 20 messages, events only for 14 days, metrics with key/label/unit.

import { assert, assertEquals, assertStringIncludes } from "@std/assert";
import { buildContext } from "../../functions/_shared/context.ts";
import type { Db, Filter, Row, SelectOptions } from "../../functions/_shared/db.ts";

function memoryDb(tables: Record<string, Row[]>): Db {
  const matches = (r: Row, f: Filter) =>
    Object.entries(f.eq ?? {}).every(([k, v]) => r[k] === v) &&
    (!f.in || f.in.values.includes(r[f.in.column])) &&
    (f.isNull ?? []).every((c) => r[c] == null) &&
    Object.entries(f.gte ?? {}).every(([k, v]) => String(r[k]) >= String(v)) &&
    Object.entries(f.lte ?? {}).every(([k, v]) => String(r[k]) <= String(v));
  const unused = () => Promise.reject(new Error("read only"));
  return {
    select(table: string, filter: Filter, options: SelectOptions = {}) {
      let rows = (tables[table] ?? []).filter((r) => matches(r, filter));
      if (options.order) {
        const { column, ascending } = options.order;
        rows = [...rows].sort((a, b) => String(a[column] ?? "").localeCompare(String(b[column] ?? "")) * (ascending ? 1 : -1));
      }
      if (options.limit) rows = rows.slice(0, options.limit);
      return Promise.resolve(rows);
    },
    insert: unused,
    update: unused,
    delete: unused,
    rpc: unused,
  };
}

const pad = (n: number) => String(n).padStart(2, "0");
const section = (context: string, title: string) => {
  const rest = context.split(`## ${title}\n`)[1] ?? "";
  return rest.split("\n\n")[0].split("\n").filter((l) => l.length);
};

Deno.test("context respects the 10.3 limits", async () => {
  const items: Row[] = Array.from({ length: 40 }, (_, i) => ({
    id: `item-${pad(i)}`, kind: "task", title: `Zadanie ${pad(i)}`, due_date: "2026-11-30",
    due_time: null, due_window: null, tile_id: null, done_at: null, deleted_at: null,
  }));
  items.push({ id: "item-future", kind: "task", title: "Jutro", due_date: "2026-12-01", done_at: null, deleted_at: null });
  const facts: Row[] = Array.from({ length: 60 }, (_, i) => ({
    id: `fact-${pad(i)}`, fact: `Fakt ${pad(i)}`, updated_at: `2026-11-01T00:${pad(i)}:00Z`,
  }));
  const messages: Row[] = Array.from({ length: 30 }, (_, i) => ({
    id: `m${i}`, role: i % 2 ? "assistant" : "user", content: `wiadomość ${pad(i)}`, channel: "chat",
    created_at: `2026-11-29T10:${pad(i)}:00Z`, meta: null,
  }));
  const events: Row[] = [
    { id: "ev-in", title: "W zasięgu", date: "2026-12-13", time: null, yearly: false, deleted_at: null },
    { id: "ev-out", title: "Za daleko", date: "2026-12-14", time: null, yearly: false, deleted_at: null },
  ];
  const metrics: Row[] = [{ id: "met", key: "sleep_h", label: "Sen", unit: "h", show_forecast: false }];
  const db = memoryDb({ items, memory_facts: facts, messages, events, metrics });
  const profile: Row = { timezone: "Europe/Warsaw", day_rollover: "04:00", locale: "pl" };

  const { context, history, today } = await buildContext(db, profile, new Date("2026-11-30T09:00:00Z"));
  assertEquals(today, "2026-11-30");

  const open = section(context, "Otwarte na dziś");
  assertEquals(open.length, 30);
  open.forEach((l, i) => assert(l.startsWith(`- item-${pad(i)} „Zadanie ${pad(i)}”`), l));
  assert(!context.includes("„Jutro”"));

  const remembered = section(context, "Zapamiętane fakty");
  assertEquals(remembered.length, 50);
  assertEquals(remembered[0], "- fact-59 Fakt 59");
  assertEquals(remembered[49], "- fact-10 Fakt 10");

  const text = JSON.stringify(history);
  for (let i = 10; i < 30; i++) assertStringIncludes(text, `wiadomość ${pad(i)}`);
  for (let i = 0; i < 10; i++) assert(!text.includes(`wiadomość ${pad(i)}`), `message ${i}`);
  assertEquals(history[0].role, "user");

  // 13 days after today is the last calendar day; 14 days after is out.
  assertEquals(section(context, "Wydarzenia (14 dni)"), ["- ev-in „W zasięgu” 2026-12-13"]);
  assertEquals(section(context, "Metryki"), ["- sleep_h: Sen (h)"]);
});
