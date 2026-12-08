// Spec 11, tone: short, kind, no exclamation marks and never "zapomniałeś".
// Fixed server texts (digest, event reminders) checked here; the app's
// notification texts in app/test/notifications/planner_test.dart.

import { assert } from "@std/assert";
import { digestTexts } from "../../functions/daily_digest/digest.ts";

Deno.test("fixed notification texts: no '!' and no 'zapomnia'", async () => {
  const tools = await Deno.readTextFile(new URL("../../functions/_shared/tools.ts", import.meta.url));
  const body = tools.slice(tools.indexOf("function reminderBody"));
  const reminder = body.slice(0, body.indexOf("\n}\n"));
  assert(reminder.includes("Dziś: "), "reminderBody found");
  for (const text of [...Object.values(digestTexts), reminder]) {
    assert(!text.includes("!"), text);
    assert(!text.toLowerCase().includes("zapomnia"), text);
  }
});
