import { assertEquals } from "@std/assert";
import { tools } from "../../functions/_shared/tools.ts";

// The tool table of spec 10.2 is a binding contract (CLAUDE.md): every tool
// it names exists, and every argument it lists is a property of the schema.
const spec = await Deno.readTextFile(new URL("../../../docs/spec.md", import.meta.url));
const section = spec.slice(spec.indexOf("### 10.2"), spec.indexOf("**Dopasowanie `tile_hint`.**"));

// Polish words in the argument column that are not argument names.
const words = new Set(["zmiany", "w", "tym", "lub", "i", "wspólne", "nazwa", "kategoria", "ilość", "false"]);

function specTools(): Map<string, string[]> {
  const out = new Map<string, string[]>();
  for (const line of section.split("\n")) {
    const m = line.match(/^\| `(\w+)` \| ([^|]*) \|/);
    if (!m) continue;
    const args = m[2]
      .replace(/\([^)]* \/ [^)]*\)/g, "") // allowed values like (items / routines)
      .replaceAll("\\_", "_").replaceAll("\\[", "[").replaceAll("\\]", "]")
      .split(/[^\p{L}\p{N}_]+/u)
      .filter((t) => /^[a-z_]+$/.test(t) && !words.has(t));
    out.set(m[1], [...new Set(args)]);
  }
  return out;
}

/** Every property name anywhere in a JSON schema. */
function propertyNames(schema: unknown, out = new Set<string>()): Set<string> {
  if (Array.isArray(schema)) schema.forEach((s) => propertyNames(s, out));
  else if (schema && typeof schema === "object") {
    const s = schema as Record<string, unknown>;
    if (s.properties && typeof s.properties === "object") {
      for (const k of Object.keys(s.properties)) out.add(k);
    }
    for (const v of Object.values(s)) propertyNames(v, out);
  }
  return out;
}

Deno.test("spec 10.2 tools and tools.ts are the same set", () => {
  const names = specTools();
  assertEquals(names.size, 18, "the table was parsed");
  assertEquals([...names.keys()].sort(), tools.map((t) => t.name).sort());
});

Deno.test("every argument in spec 10.2 is in the tool schema", () => {
  const missing: string[] = [];
  for (const [name, args] of specTools()) {
    const props = propertyNames(tools.find((t) => t.name === name)?.schema);
    for (const a of args) if (!props.has(a)) missing.push(`${name}.${a}`);
  }
  assertEquals(missing, []);
});
