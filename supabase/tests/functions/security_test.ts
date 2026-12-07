// Static checks before a merge (stage 8, C2): every Edge Function checks
// who calls it, and no secret is committed.
import { assert } from "@std/assert";

const functionsDir = new URL("../../functions/", import.meta.url);
const repoRoot = new URL("../../../", import.meta.url);

Deno.test("every Edge Function checks the caller before doing work", async () => {
  const names: string[] = [];
  for await (const e of Deno.readDir(functionsDir)) {
    if (e.isDirectory && !e.name.startsWith("_")) names.push(e.name);
  }
  assert(names.length >= 7, `found only ${names}`);
  for (const name of names) {
    const src = await Deno.readTextFile(new URL(`${name}/index.ts`, functionsDir));
    // Scheduled functions: the secret key; app functions: a verified user.
    const guard = src.search(/requireSecret\(req\)|auth\.getUser\(\)/);
    assert(guard >= 0, `${name}: no requireSecret(req) or auth.getUser()`);
    if (src.includes("auth.getUser()")) {
      assert(
        /if \(error \|\| !data\.user\) throw new ApiError\("unauthorized"/.test(src),
        `${name}: getUser() result not checked`,
      );
    }
    // Nothing reads the body or touches data before the guard.
    for (const use of ["readJson(", "adminClient()"]) {
      const at = src.indexOf(use, src.indexOf("Deno.serve"));
      if (at >= 0) assert(at > guard, `${name}: ${use} before the caller check`);
    }
  }
});

const skipDirs = new Set([
  ".git", ".dart_tool", "build", "node_modules", ".idea", "photos", "ios", "android",
  "macos", "linux", "windows", "web", "Pods", ".gradle",
]);

async function* files(dir: URL): AsyncGenerator<URL> {
  for await (const e of Deno.readDir(dir)) {
    if (e.isDirectory) {
      if (!skipDirs.has(e.name)) yield* files(new URL(`${e.name}/`, dir));
    } else if (e.isFile && e.name !== ".env" && !/^\.env\.(?!example$)/.test(e.name)) {
      yield new URL(e.name, dir);
    }
  }
}

// Real-looking keys only; placeholders like sb_secret_… or sb_secret_abc in
// tests are short and do not match.
const secretPatterns: [string, RegExp][] = [
  ["Supabase secret key", /sb_secret_[A-Za-z0-9_-]{20,}/],
  ["JWT (service role / anon)", /eyJ[A-Za-z0-9_-]{20,}\.eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}/],
  ["Anthropic key", /sk-ant-[A-Za-z0-9_-]{20,}/],
  ["OpenAI key", /sk-(proj-)?[A-Za-z0-9]{32,}/],
  ["Google API key", /AIza[0-9A-Za-z_-]{35}/],
  // A key body must follow (a test that builds a PEM at runtime is fine).
  ["private key", /-----BEGIN (RSA |EC )?PRIVATE KEY-----(\\n|\s)+[A-Za-z0-9+/]{40,}/],
];

Deno.test("no secrets in the repository", async () => {
  const found: string[] = [];
  let scanned = 0;
  for await (const file of files(repoRoot)) {
    if (!/\.(dart|ts|js|json|sql|md|yaml|yml|toml|sh|arb|example|txt|plist|xml|gradle|kts)$/.test(file.pathname)) continue;
    const text = await Deno.readTextFile(file);
    scanned++;
    for (const [name, re] of secretPatterns) {
      if (re.test(text)) found.push(`${name} in ${file.pathname.slice(repoRoot.pathname.length)}`);
    }
  }
  assert(scanned > 100, `scanned only ${scanned} files`);
  assert(found.length === 0, found.join("\n"));
});
