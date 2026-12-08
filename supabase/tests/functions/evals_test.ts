// /evals (spec 13): the cases are well-formed and refer to real tools,
// argument names and fixture ids; the matcher works. The real model run
// (evals/run.ts) is manual.

import { assert, assertEquals } from "@std/assert";
import cases from "../../../evals/cases.json" with { type: "json" };
import { type Case, grade, matches, resolve } from "../../../evals/match.ts";
import { toolByName } from "../../functions/_shared/tools.ts";

const list = cases.cases as Case[];

Deno.test("30–50 cases with unique ids", () => {
  assert(list.length >= 30 && list.length <= 50, `${list.length} cases`);
  assertEquals(new Set(list.map((c) => c.id)).size, list.length);
  for (const c of list) assert(c.text.trim().length > 0, c.id);
});

/** Every key in `args` must exist in the tool's schema, at every depth. */
function unknownKeys(args: unknown, schema: Record<string, unknown>, path: string): string[] {
  if (!args || typeof args !== "object") return [];
  if (Array.isArray(args)) {
    const items = (schema.items ?? (schema.anyOf as Record<string, unknown>[] | undefined)?.find((s) => s.items)?.items) as
      | Record<string, unknown>
      | undefined;
    return items ? args.flatMap((a, i) => unknownKeys(a, items, `${path}[${i}]`)) : [];
  }
  const s = (schema.properties ? schema : (schema.anyOf as Record<string, unknown>[] | undefined)?.find((x) => x.properties)) as
    | { properties: Record<string, Record<string, unknown>> }
    | undefined;
  if (!s) return [`${path}: not an object in the schema`];
  return Object.entries(args).flatMap(([k, v]) =>
    k in s.properties ? unknownKeys(v, s.properties[k], `${path}.${k}`) : [`${path}.${k}`]
  );
}

Deno.test("cases use real tools, argument names and fixture ids", () => {
  for (const c of list) {
    for (const e of c.expect) {
      const tool = toolByName.get(e.tool);
      assert(tool, `${c.id}: unknown tool ${e.tool}`);
      assertEquals(unknownKeys(e.args, tool.schema, e.tool), [], c.id);
      resolve(e.args); // throws on an unknown $id
    }
    for (const f of c.forbid ?? []) assert(toolByName.has(f), `${c.id}: unknown forbidden tool ${f}`);
    if (c.expect_none) assertEquals(c.expect, [], c.id);
  }
  // Every tool appears in at least one case.
  const used = new Set(list.flatMap((c) => c.expect.map((e) => e.tool)));
  for (const name of toolByName.keys()) assert(used.has(name), `no case for ${name}`);
});

Deno.test("matcher: contains, any, list subsets, nested objects", () => {
  assert(matches("~mleko", "Kupić MLEKO"));
  assert(!matches("~mleko", null));
  assert(matches("*", 0) && !matches("*", null));
  assert(matches([{ title: "~a" }, { title: "~b" }], [{ title: "b" }, { title: "a", x: 1 }]));
  assert(!matches([{ title: "~a" }, { title: "~a" }], [{ title: "a" }]), "each element used once");
  assert(matches({ changes: { due_date: "2026-12-01" } }, { changes: { due_date: "2026-12-01", title: null } }));
  assert(!matches(3, "3"));

  const c = list.find((x) => x.id === "complete-two")!;
  const ids = resolve(c.expect[0].args) as { item_ids: string[] };
  assertEquals(grade(c, [{ name: "complete_items", args: { item_ids: [...ids.item_ids].reverse() } }]), []);
  assertEquals(grade(c, [{ name: "complete_items", args: { item_ids: [ids.item_ids[0]] } }]).length, 1);
  const none = list.find((x) => x.id === "small-talk")!;
  assertEquals(grade(none, []), []);
  assertEquals(grade(none, [{ name: "search", args: {} }]).length, 1);
});

Deno.test("spec 2 scenarios A and G have cases", () => {
  const a = list.find((c) => c.id === "onboarding-scenario-a");
  assert(a, "scenario A");
  assertEquals(a.mode, "onboarding");
  // Three routine types (9.1) and one yearly event, each from one sentence.
  const kinds = a.expect.filter((e) => e.tool === "create_routine").map((e) => e.args.schedule_kind);
  assertEquals(new Set(kinds), new Set(["fixed", "interval", "quota"]));
  assert(a.expect.some((e) => e.tool === "create_event" && e.args.yearly === true));

  const g = list.find((c) => c.id === "move-to-other-tile");
  assert(g, "scenario G");
  const call = { name: "update_item", args: resolve(g.expect[0].args) };
  assertEquals(grade(g, [call]), []);
  assert(grade(g, [{ name: "add_items", args: {} }]).length > 0, "adding a copy is not a move");
});
