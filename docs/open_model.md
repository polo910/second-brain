# Model open source przez API zgodne z OpenAI (spec 10.1, etap 6)

Backend woła AI tylko przez `supabase/functions/_shared/llm_provider.ts`. Oprócz adaptera
Anthropic jest `OpenAiCompatibleProvider` — dowolny serwer z API Chat Completions
(vLLM, SGLang, llama.cpp server, hostowane inference).

## Konfiguracja (sekrety funkcji albo zmienne lokalne)

| Zmienna | Wartość |
|---|---|
| `LLM_PROVIDER` | `openai_compatible` (domyślnie `anthropic`) |
| `LLM_BASE_URL` | korzeń API, np. `http://vllm:8000/v1` |
| `LLM_API_KEY` | klucz serwera, jeśli wymaga (vLLM: `--api-key`) |
| `LLM_MODEL_FAST` | model szybki (wymagany) |
| `LLM_MODEL_STRONG` | model mocny (gdy brak — ten sam co szybki) |

Wymagania wobec serwera i modelu:

- wywołania narzędzi (`tools`, `tool_choice` auto) w trybie strumieniowym — w vLLM
  `--enable-auto-tool-choice --tool-call-parser <parser modelu>`;
- `response_format: json_schema` (vLLM: dekodowanie z gramatyką) — używa go `refresh_tiles`
  i `daily_digest`;
- zdjęcia lodówki tylko z modelem wizyjnym (inaczej mocny tier dostaje `image_url` i zwróci błąd);
- warto włączyć cache prefiksu (vLLM `--enable-prefix-caching`): stały prompt systemowy jest
  zawsze na początku, kontekst dnia po nim.

Polskie wiadomości i reguły z promptu wymagają mocnego modelu wielojęzycznego; mały model
zwykle nie przejdzie progu `/evals`.

## Przebieg `/evals` na otwartym modelu

```sh
cd evals
LLM_PROVIDER=openai_compatible LLM_BASE_URL=http://localhost:8000/v1 \
LLM_MODEL_FAST=<model> LLM_MODEL_STRONG=<model> \
  npx deno@2.9.6 run --config ../supabase/functions/deno.json --allow-env --allow-net --allow-read run.ts
```

Kryterium jak dla modelu domyślnego: ≥ 90% przypadków w 3 przebiegach z rzędu (spec 12).
Przy porównaniu zapisz w `docs/decisions.md` model, wersję serwera, wynik każdego przebiegu
i medianę czasu odpowiedzi. Zdjęcia: `evals/fridge/run.ts` z tymi samymi zmiennymi
(cel ≤ 2 poprawki na zdjęcie).

## Przed przełączeniem produkcji

- Ekran zgody na AI nazywa dostawcę (wytyczna App Store 5.1.2(i)) — nowy dostawca = nowa
  wersja zgody (`aiConsentVersion`) i nowa zgoda użytkowników; aktualizacja polityki
  prywatności, `docs/store_privacy.md` i DPA z firmą hostującą model.
- `ai_usage` liczy tokeny tak samo (`cached` = `prompt_tokens_details.cached_tokens`, jeśli
  serwer je podaje); koszt na osobę przeliczyć wg `docs/costs.md`.
