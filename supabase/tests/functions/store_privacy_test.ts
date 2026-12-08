// Store privacy forms (spec 12): the data inventory covers every table the
// export contains and every processor the data goes to.

import { assert, assertEquals } from "@std/assert";
import inventory from "../../../docs/data_inventory.json" with { type: "json" };
import { exportTables } from "../../functions/account/account.ts";

Deno.test("inventory covers every exported table once", () => {
  const tables = inventory.tables.map((t) => t.table);
  assertEquals(new Set(tables).size, tables.length, "no duplicates");
  assertEquals([...tables].sort(), [...exportTables].sort());
  for (const t of inventory.tables) {
    assert(t.data && t.app_privacy && t.data_safety && t.purpose, t.table);
  }
});

Deno.test("photos, account e-mail, phone calendar and every processor are declared", () => {
  const other = inventory.other_data.map((d) => d.data).join(" ");
  assert(other.includes("zdjęcia") && other.includes("e-mail") && other.includes("kalendarza"));
  const to = inventory.flows.map((f) => f.to);
  for (const p of ["Supabase", "dostawca LLM", "Google (FCM)", "Apple (APNs)"]) assert(to.includes(p), p);
  assertEquals(inventory.answers.tracking, false);
  assertEquals(inventory.answers.deletion_in_app, true);
});

Deno.test("the markdown answers mention every App Privacy category from the inventory", async () => {
  const md = await Deno.readTextFile(new URL("../../../docs/store_privacy.md", import.meta.url));
  const categories = [...inventory.tables, ...inventory.other_data]
    .flatMap((t) => t.app_privacy.split(";").map((c) => c.trim().split(" › ")[1]))
    .filter((c): c is string => !!c && c !== "Other Data");
  for (const c of new Set(categories)) assert(md.includes(c), c);
});
