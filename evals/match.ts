// Matching model tool calls against the expectations in cases.json.

import { ids } from "./fixture.ts";

export interface Expect {
  tool: string;
  args: Record<string, unknown>;
}

export interface Case {
  id: string;
  text: string;
  mode?: "chat" | "onboarding";
  expect: Expect[];
  forbid?: string[];
  expect_none?: boolean;
}

export interface Call {
  name: string;
  args: unknown;
}

/** Replaces "$name" with the fixture id. */
export function resolve(v: unknown): unknown {
  if (typeof v === "string" && v.startsWith("$")) {
    const id = (ids as Record<string, string>)[v.slice(1)];
    if (!id) throw new Error(`unknown fixture id ${v}`);
    return id;
  }
  if (Array.isArray(v)) return v.map(resolve);
  if (v && typeof v === "object") return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, resolve(x)]));
  return v;
}

/** Does `actual` satisfy `expected` (rules in cases.json "about")? */
export function matches(expected: unknown, actual: unknown): boolean {
  if (expected === "*") return actual !== null && actual !== undefined;
  if (typeof expected === "string" && expected.startsWith("~")) {
    return typeof actual === "string" && actual.toLowerCase().includes(expected.slice(1).toLowerCase());
  }
  if (Array.isArray(expected)) {
    if (!Array.isArray(actual)) return false;
    const used = new Set<number>();
    return expected.every((e) => {
      const i = actual.findIndex((a, j) => !used.has(j) && matches(e, a));
      if (i < 0) return false;
      used.add(i);
      return true;
    });
  }
  if (expected && typeof expected === "object") {
    if (!actual || typeof actual !== "object") return false;
    return Object.entries(expected).every(([k, e]) => matches(e, (actual as Record<string, unknown>)[k]));
  }
  return expected === actual;
}

/** Problems with the calls for one case; empty = pass. */
export function grade(c: Case, calls: Call[]): string[] {
  const problems: string[] = [];
  if (c.expect_none && calls.length) problems.push(`expected no tool, got ${calls.map((x) => x.name).join(", ")}`);
  const used = new Set<number>();
  for (const e of c.expect) {
    const args = resolve(e.args);
    const i = calls.findIndex((x, j) => !used.has(j) && x.name === e.tool && matches(args, x.args));
    if (i < 0) problems.push(`missing ${e.tool} ${JSON.stringify(e.args)}`);
    else used.add(i);
  }
  for (const f of c.forbid ?? []) {
    if (calls.some((x) => x.name === f)) problems.push(`forbidden ${f}`);
  }
  return problems;
}
