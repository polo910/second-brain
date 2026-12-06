import { assert, assertEquals } from "@std/assert";
import { iconNames, toolByName, tools } from "../../functions/_shared/tools.ts";

// Keywords outside the strict-mode subset shared by providers (10.2).
const forbidden = [
  "maxLength", "minLength", "minimum", "maximum", "exclusiveMinimum",
  "exclusiveMaximum", "multipleOf", "pattern", "minItems", "maxItems",
  "oneOf", "not", "if", "then", "else", "patternProperties",
];

/** Returns subset violations found in [schema], with JSON-pointer-ish paths. */
function violations(schema: unknown, path: string): string[] {
  if (typeof schema !== "object" || schema === null) return [`${path}: not an object`];
  const s = schema as Record<string, unknown>;
  const out: string[] = [];
  for (const k of forbidden) if (k in s) out.push(`${path}: uses ${k}`);
  if (Array.isArray(s.anyOf)) {
    s.anyOf.forEach((sub, i) => out.push(...violations(sub, `${path}/anyOf/${i}`)));
    return out;
  }
  if (!("type" in s)) out.push(`${path}: no type`);
  const types = Array.isArray(s.type) ? s.type : [s.type];
  if (types.includes("object")) {
    if (s.additionalProperties !== false) out.push(`${path}: additionalProperties is not false`);
    const props = (s.properties ?? {}) as Record<string, unknown>;
    const required = (s.required ?? []) as string[];
    assertEquals([...required].sort(), Object.keys(props).sort(), `${path}: required != properties`);
    for (const [k, v] of Object.entries(props)) out.push(...violations(v, `${path}/${k}`));
  }
  if (types.includes("array")) out.push(...violations(s.items, `${path}/items`));
  if (Array.isArray(s.enum) && s.enum.includes(null) && !types.includes("null")) {
    out.push(`${path}: enum has null but type does not`);
  }
  return out;
}

Deno.test("tool list matches spec 10.2 (update_pantry comes with the fridge)", () => {
  assertEquals(tools.map((t) => t.name).sort(), [
    "add_items", "archive_tile", "complete_items", "create_event", "create_routine",
    "create_tile", "delete_records", "forget_fact", "get_day_overview", "log_metric", "log_routine",
    "remember_fact", "search", "update_item", "update_profile", "update_routine", "update_tile",
  ]);
  assertEquals(toolByName.size, tools.length);
});

Deno.test("every tool schema stays in the strict-mode subset", () => {
  for (const t of tools) {
    assert(t.description.length > 0, `${t.name}: no description`);
    assertEquals((t.schema as { type: string }).type, "object");
    assertEquals(violations(t.schema, t.name), []);
  }
});

Deno.test("checker catches subset violations", () => {
  const bad = {
    type: "object",
    properties: { a: { type: "string", maxLength: 5 }, b: { type: "object", properties: {} } },
    required: ["a", "b"],
  };
  assertEquals(violations(bad, "x"), [
    "x: additionalProperties is not false",
    "x/a: uses maxLength",
    "x/b: additionalProperties is not false",
  ]);
});

Deno.test("create_routine schema matches the example in spec 10.2", () => {
  const s = toolByName.get("create_routine")!.schema as {
    properties: Record<string, { type: unknown; enum?: unknown }>;
    required: string[];
  };
  assertEquals(s.required, [
    "title", "schedule_kind", "rrule", "interval_days", "quota_count", "time_of_day", "is_bare_minimum", "tile_hint",
  ]);
  assertEquals(s.properties.schedule_kind.enum, ["fixed", "interval", "quota"]);
  assertEquals(s.properties.rrule.type, ["string", "null"]);
  assertEquals(s.properties.is_bare_minimum.type, "boolean");
});

Deno.test("icon list matches the app and is pasted into create_tile", async () => {
  const dart = await Deno.readTextFile(new URL("../../../app/lib/tiles/icons.dart", import.meta.url));
  const appIcons = [...dart.matchAll(/^ {2}'([a-z_]+)': IconData/gm)].map((m) => m[1]);
  assertEquals([...iconNames], appIcons);
  const desc = toolByName.get("create_tile")!.description;
  for (const name of iconNames) assert(desc.includes(name), name);
});
