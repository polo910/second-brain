// Fridge photo score (spec 13, stage 4): how many products the user would
// have to correct on the list the model saved from a photo. A correction is
// a missing product (expected, not saved) or an extra one (saved, not in
// the photo). Names match like update_pantry does (Polish endings).
// Done when the average over 10 photos is at most 2.

import { sameProduct } from "../../supabase/functions/_shared/tools.ts";

export interface FridgeCase {
  id: string;
  /** File name in evals/fridge/photos/ (not in the repository). */
  photo: string;
  /** Products clearly visible in the photo, as a person would list them. */
  expect: string[];
  /** Products that may or may not be listed without counting either way
   *  (e.g. half hidden behind something). */
  optional?: string[];
}

export interface Score {
  missing: string[];
  extra: string[];
  corrections: number;
}

/** Each saved name is matched to at most one expected name. */
export function score(c: FridgeCase, saved: string[]): Score {
  const left = [...saved];
  const missing: string[] = [];
  for (const e of c.expect) {
    const i = left.findIndex((s) => sameProduct(s, e));
    if (i < 0) missing.push(e);
    else left.splice(i, 1);
  }
  const extra = left.filter((s) => !(c.optional ?? []).some((o) => sameProduct(s, o)));
  return { missing, extra, corrections: missing.length + extra.length };
}

export const target = { photos: 10, maxAverage: 2 };

/** Average corrections per photo and whether the stage-4 criterion holds. */
export function summary(scores: Score[]): { average: number; passed: boolean } {
  const average = scores.length ? scores.reduce((a, s) => a + s.corrections, 0) / scores.length : Infinity;
  return { average, passed: scores.length >= target.photos && average <= target.maxAverage };
}
