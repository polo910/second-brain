// Spec 12: logs never hold message text or item titles, only ids, types and
// error codes. Every console call in the Edge Functions may print fixed text
// and an error's or a tool's name, nothing else.

import { assert } from "@std/assert";

async function* tsFiles(dir: URL): AsyncGenerator<URL> {
  for await (const e of Deno.readDir(dir)) {
    if (e.isDirectory) yield* tsFiles(new URL(`${e.name}/`, dir));
    else if (e.name.endsWith(".ts")) yield new URL(e.name, dir);
  }
}

Deno.test("console calls in functions log only fixed text and error names", async () => {
  const root = new URL("../../functions/", import.meta.url);
  let seen = 0, total = 0;
  for await (const f of tsFiles(root)) {
    const lines = (await Deno.readTextFile(f)).split("\n");
    lines.forEach((line, i) => {
      if (/console\.\w+\(/.test(line)) total++;
      const call = line.match(/console\.(log|info|warn|error|debug)\((.*)\);?\s*$/);
      if (!call) return;
      seen++;
      const where = `${f.pathname}:${i + 1}`;
      const args = call[2];
      // Pieces that are not plain string text: ${…} in templates and any
      // argument outside quotes.
      const dynamic = [
        ...[...args.matchAll(/\$\{([^}]*)\}/g)].map((m) => m[1]),
        ...args.replace(/`[^`]*`|"[^"]*"|'[^']*'/g, "").split(",").map((s) => s.trim()).filter(Boolean),
      ];
      for (const d of dynamic) {
        if (d === "name") continue; // a tool's name (a type, not user content)
        assert(/\.name\b/.test(d), `${where}: logs "${d}"; only error names are allowed`);
        assert(!/content|title|text|message|body|fact/i.test(d), `${where}: logs "${d}"`);
      }
    });
  }
  assert(seen > 0, "found the console calls");
  assert(seen === total, "every console call fits on one line, so it is checked");
});
