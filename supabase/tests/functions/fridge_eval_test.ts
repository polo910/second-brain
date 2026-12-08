// Fridge photo score (spec 13, stage 4): the counting is right; the real
// model run (evals/fridge/run.ts) is manual.

import { assert, assertEquals } from "@std/assert";
import cases from "../../../evals/fridge/cases.json" with { type: "json" };
import { type FridgeCase, score, summary } from "../../../evals/fridge/score.ts";

const c: FridgeCase = { id: "t", photo: "t.jpg", expect: ["mleko", "jajka", "masło", "pomidory"], optional: ["keczup"] };

Deno.test("fridge score: missing and extra products are corrections", () => {
  assertEquals(score(c, ["Mleka", "jajko", "masło", "pomidory"]).corrections, 0);
  assertEquals(score(c, ["mleko", "jajka", "keczup"]), { missing: ["masło", "pomidory"], extra: [], corrections: 2 });
  assertEquals(score(c, ["mleko", "jajka", "masło", "pomidory", "piwo", "mleko"]), {
    missing: [], extra: ["piwo", "mleko"], corrections: 2,
  });
});

Deno.test("fridge summary: 10 photos, average at most 2", () => {
  const ok = Array.from({ length: 10 }, (_, i) => ({ missing: [], extra: [], corrections: i % 2 ? 3 : 1 }));
  assertEquals(summary(ok), { average: 2, passed: true });
  assertEquals(summary(ok.slice(0, 9)).passed, false, "fewer than 10 photos");
  assertEquals(summary([...ok.slice(1), { missing: [], extra: [], corrections: 4 }]).passed, false);
});

Deno.test("fridge cases are well-formed", () => {
  const list = cases.cases as FridgeCase[];
  assert(list.length >= 1);
  assertEquals(new Set(list.map((x) => x.id)).size, list.length);
  for (const x of list) assert(x.photo.endsWith(".jpg") && x.expect.length > 0, x.id);
});
