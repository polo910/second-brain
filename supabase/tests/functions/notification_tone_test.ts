// Spec 11, tone: short, kind, no exclamation marks and never "zapomniałeś".
// Fixed server texts (digest, event reminders) checked here; the app's
// notification texts in app/test/notifications/planner_test.dart.

import { assert, assertEquals } from "@std/assert";
import { digestTexts } from "../../functions/daily_digest/digest.ts";
import { reminderBody } from "../../functions/_shared/tools.ts";

Deno.test("fixed notification texts: no '!' and no 'zapomnia'", async () => {
  const tools = await Deno.readTextFile(new URL("../../functions/_shared/tools.ts", import.meta.url));
  const body = tools.slice(tools.indexOf("function reminderBody"));
  const reminder = body.slice(0, body.indexOf("\n}\n"));
  assert(reminder.includes("Dziś: "), "reminderBody found");
  const samples = [0, 1, 7].map((d) => reminderBody("Urodziny mamy", d));
  assertEquals(samples, ["Dziś: Urodziny mamy", "Jutro: Urodziny mamy", "Urodziny mamy za 7 dni"]);
  // maintenance plans yearly reminders with the same texts, no copy of its own.
  const maintenance = await Deno.readTextFile(new URL("../../functions/maintenance/maintenance.ts", import.meta.url));
  assert(!maintenance.includes("function reminderBody"), "maintenance reuses reminderBody");
  for (const text of [...Object.values(digestTexts), reminder, ...samples]) {
    assert(!text.includes("!"), text);
    assert(!text.toLowerCase().includes("zapomnia"), text);
    // Spec 1 pkt 4: no backlog, blame or pressure (same list as app/test/l10n/tone_test.dart).
    for (const w of ["zaległ", "spóźni", "nie zrobił", "musisz", "znowu", "porażk", "po terminie"]) {
      assert(!text.toLowerCase().includes(w), `${text}: ${w}`);
    }
  }
});
