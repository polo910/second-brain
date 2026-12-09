// Cutting texts to limits without breaking emoji (spec 11: push up to 110
// characters; 10.4: status up to 120; 10.2: titles up to 80).

import { assert, assertEquals } from "@std/assert";
import { clip } from "../../functions/_shared/text.ts";
import { checkText } from "../../functions/refresh_tiles/refresh.ts";

const lone = /[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/;

Deno.test("clip: fits as is; longer is cut with … and never splits an emoji", () => {
  assertEquals(clip("Pranie", 80), "Pranie");
  assertEquals(clip("a".repeat(80), 80), "a".repeat(80));
  assertEquals(clip("a".repeat(81), 80), "a".repeat(79) + "…");
  assertEquals(clip("słowo ".repeat(4), 18), "słowo słowo słowo…"); // trailing space dropped
  for (let pad = 100; pad < 112; pad++) {
    const out = clip("x".repeat(pad) + "🏋️💪🎉".repeat(5), 110);
    assert(out.length <= 110, `${pad}: ${out.length}`);
    assert(out.endsWith("…"));
    assert(!lone.test(out), `${pad}: half an emoji`);
  }
});

Deno.test("tile status and next_up keep whole emoji at the limit (10.4)", () => {
  const sent = { open_items: [], routines: [] };
  for (let pad = 115; pad < 121; pad++) {
    const t = checkText({
      tile_id: "t", status: "a".repeat(pad) + "😊😊😊😊", attention: "calm", suggested_rank: null,
      next_up: { text: "b".repeat(pad - 40) + "😊😊😊", item_id: null, routine_id: null, duration_min: null },
    }, sent, new Set())!;
    assert(t.status.length <= 120 && !lone.test(t.status), `status ${pad}`);
    assert(t.next_up!.text.length <= 80 && !lone.test(t.next_up!.text), `next_up ${pad}`);
  }
});
