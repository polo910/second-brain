// Release (spec 13, stage 5): one version source in pubspec.yaml, in the
// X.Y.Z+N form both stores accept, documented in docs/release.md.

import { assert, assertMatch } from "@std/assert";

Deno.test("pubspec version is X.Y.Z+N and release.md names it", async () => {
  const pubspec = await Deno.readTextFile(new URL("../../../app/pubspec.yaml", import.meta.url));
  const version = pubspec.match(/^version:\s*(\S+)\s*$/m)?.[1] ?? "";
  assertMatch(version, /^\d+\.\d+\.\d+\+\d+$/);
  const release = await Deno.readTextFile(new URL("../../../docs/release.md", import.meta.url));
  assert(release.includes(`**${version}**`), `docs/release.md should name the current version ${version}`);
});
