// Fridge photo runner (spec 13, stage 4): sends each photo with the chat
// prompt and the photo instruction to the strong model, takes the products
// from its update_pantry call and scores them. Costs money: run by hand.
//
//   cd evals/fridge && ANTHROPIC_API_KEY=… npx deno@2.9.6 run \
//     --config ../../supabase/functions/deno.json --allow-env --allow-net --allow-read run.ts
//
// Open-source model on an OpenAI-compatible server: see docs/open_model.md
// (LLM_PROVIDER=openai_compatible, LLM_BASE_URL, LLM_MODEL_FAST/STRONG).

import { providerFromEnv, type Part } from "../../supabase/functions/_shared/llm_provider.ts";
import { chatSystemPrompt, photoInstruction } from "../../supabase/functions/_shared/prompts.ts";
import { base64 } from "../../supabase/functions/_shared/storage.ts";
import { tools } from "../../supabase/functions/_shared/tools.ts";
import { fixtureContext } from "../fixture.ts";
import cases from "./cases.json" with { type: "json" };
import { type FridgeCase, type Score, score, summary } from "./score.ts";

const provider = providerFromEnv();
const scores: Score[] = [];
for (const c of cases.cases as FridgeCase[]) {
  let bytes: Uint8Array;
  try {
    bytes = await Deno.readFile(new URL(`./photos/${c.photo}`, import.meta.url));
  } catch {
    console.log(`skip ${c.id}: no photos/${c.photo}`);
    continue;
  }
  const res = await provider.chatWithTools({
    tier: "strong",
    system: chatSystemPrompt,
    context: fixtureContext,
    messages: [{
      role: "user",
      parts: [{ type: "image", mediaType: "image/jpeg", base64: base64(bytes) }, { type: "text", text: photoInstruction }],
    }],
    tools,
  });
  const saved = res.message.parts
    .filter((p): p is Extract<Part, { type: "tool_call" }> => p.type === "tool_call" && p.name === "update_pantry")
    .flatMap((p) => ((p.args as { added?: { name: string }[] }).added ?? []).map((a) => a.name));
  const s = score(c, saved);
  scores.push(s);
  console.log(`${c.id}: ${s.corrections} poprawek  brak: ${s.missing.join(", ") || "—"}  nadmiar: ${s.extra.join(", ") || "—"}`);
}
const { average, passed } = summary(scores);
console.log(`\nśrednio ${average.toFixed(2)} poprawki na zdjęcie (${scores.length} zdjęć) → ${passed ? "OK" : "jeszcze nie"}`);
