// Training forecast (spec 10.5) against the vectors shared with the app.

import { assertEquals } from "@std/assert";
import vectors from "../../functions/_shared/forecast_vectors.json" with { type: "json" };
import { forecast } from "../../functions/_shared/forecast.ts";

for (const c of vectors.cases) {
  Deno.test(`forecast: ${c.name}`, () => {
    assertEquals(forecast(c.entries, c.today, c.agg), c.expect);
  });
}
