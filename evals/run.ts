// Eval runner (spec 13, stage 2): sends every case to the real model with the
// chat prompt, the tools and the fixture context, and checks the first
// turn's tool calls. Costs money: run by hand, not in CI.
//
//   cd evals && ANTHROPIC_API_KEY=… npx deno@2.9.6 run \
//     --config ../supabase/functions/deno.json --allow-env --allow-net --allow-read run.ts [case-id…]

import { AnthropicProvider, type Part } from "../supabase/functions/_shared/llm_provider.ts";
import { chatSystemPrompt, onboardingSystemPrompt } from "../supabase/functions/_shared/prompts.ts";
import { tools } from "../supabase/functions/_shared/tools.ts";
import cases from "./cases.json" with { type: "json" };
import { fixtureContext } from "./fixture.ts";
import { type Call, type Case, grade } from "./match.ts";

const only = new Set(Deno.args);
const list = (cases.cases as Case[]).filter((c) => only.size === 0 || only.has(c.id));
const provider = AnthropicProvider.fromEnv();

let passed = 0;
for (const c of list) {
  const res = await provider.chatWithTools({
    tier: c.mode === "onboarding" ? "strong" : "fast",
    system: c.mode === "onboarding" ? onboardingSystemPrompt : chatSystemPrompt,
    context: fixtureContext,
    messages: [{ role: "user", parts: [{ type: "text", text: c.text }] }],
    tools,
  });
  const calls: Call[] = res.message.parts
    .filter((p): p is Extract<Part, { type: "tool_call" }> => p.type === "tool_call")
    .map((p) => ({ name: p.name, args: p.args }));
  const problems = grade(c, calls);
  if (problems.length === 0) passed++;
  console.log(`${problems.length ? "FAIL" : "ok  "} ${c.id}${problems.length ? "\n     " + problems.join("\n     ") : ""}`);
  if (problems.length) console.log(`     got: ${JSON.stringify(calls)}`);
}
console.log(`\n${passed}/${list.length} passed`);
