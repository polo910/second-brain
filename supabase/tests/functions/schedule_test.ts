import { assertEquals, assertThrows } from "@std/assert";
import {
  localDay,
  nextDueOn,
  nextOccurrence,
  parseRRule,
  type RoutineSchedule,
  RRuleError,
  zonedInstant,
} from "../../functions/_shared/schedule.ts";
import vectors from "../../functions/_shared/schedule_vectors.json" with { type: "json" };

for (const v of vectors.occurrences) {
  Deno.test(`occurrences: ${v.name}`, () => {
    const rule = parseRRule(v.rrule);
    const got: string[] = [];
    let from = v.from;
    for (let i = 0; i < v.expect.length; i++) {
      const next = nextOccurrence(rule, v.starts_on, from)!;
      got.push(next);
      const d = new Date(next + "T00:00:00Z");
      d.setUTCDate(d.getUTCDate() + 1);
      from = d.toISOString().slice(0, 10);
    }
    assertEquals(got, v.expect);
  });
}

Deno.test("rules outside the allowed subset are rejected", () => {
  for (const r of vectors.invalid) {
    assertThrows(() => parseRRule(r), RRuleError, undefined, r);
  }
});

for (const v of vectors.next_due) {
  Deno.test(`next_due_on: ${v.name}`, () => {
    assertEquals(nextDueOn(v.routine as RoutineSchedule, v.today, v.last_done), v.expect);
  });
}

for (const v of vectors.local_day) {
  Deno.test(`local day: ${v.name}`, () => {
    assertEquals(localDay(new Date(v.instant), v.tz, v.rollover), v.expect);
  });
}

for (const v of vectors.zoned) {
  Deno.test(`zoned instant: ${v.name}`, () => {
    assertEquals(zonedInstant(v.date, v.time, v.tz).toISOString(), v.expect);
  });
}
