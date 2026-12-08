// The app picks the confirmation button label ("Schowaj" / "Usuń") by the
// start of the server's question (contract 8.5 has only token + question).
// The starts live in app_pl.arb; the server's fixed questions must begin
// with them.

import { assert } from "@std/assert";

Deno.test("confirmation questions start as the app expects", async () => {
  const arb = JSON.parse(await Deno.readTextFile(new URL("../../../app/lib/l10n/app_pl.arb", import.meta.url)));
  const tools = await Deno.readTextFile(new URL("../../functions/_shared/tools.ts", import.meta.url));
  const archive = arb.confirmArchiveQuestionStart as string;
  const del = arb.confirmDeleteQuestionStart as string;
  assert(archive && del, "keys in app_pl.arb");
  assert(tools.includes("const question = `" + archive + " kafelek"), `archive_tile asks "${archive} …"`);
  assert(tools.includes("const question = `" + del + " ${rows.length}"), `delete_records asks "${del} …"`);
});
