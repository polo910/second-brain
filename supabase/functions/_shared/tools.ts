// Tool definitions for the chat model (spec 10.2), in the neutral
// {name, description, schema} format from llm_provider.ts.
//
// Schemas use the strict-mode subset shared by providers (10.2):
// additionalProperties: false on every object, every property in
// `required`, optional values as a type with null, and no maxLength,
// minimum or pattern. Lengths, ranges and formats are checked by the
// backend when the tool runs (tools.ts part 2), not here.
//
// `log_metric` and `update_pantry` come later (stage 3).

import type { Db, Row } from "./db.ts";
import type { ToolDef } from "./llm_provider.ts";

/** Closed list of tile icons; must match `tileIcons` in app/lib/tiles/icons.dart. */
export const iconNames = [
  "sparkle", "check_square", "list_checks", "heart", "barbell", "shopping_cart",
  "basket", "snowflake", "lightbulb", "cake", "gift", "calendar", "clock",
  "alarm", "bell", "book_open", "books", "graduation_cap", "briefcase",
  "laptop", "house", "broom", "washing_machine", "plant", "leaf", "flower",
  "sun", "moon", "cloud", "drop", "coffee", "fork_knife", "cooking_pot",
  "carrot", "pill", "first_aid", "tooth", "bathtub", "shower", "bed",
  "person_simple_run", "bicycle", "heartbeat", "brain", "smiley",
  "music_notes", "film_strip", "game_controller", "paint_brush", "pencil",
  "notebook", "airplane", "car", "map_pin", "wallet", "piggy_bank",
  "credit_card", "receipt", "phone", "chats", "users", "baby", "dog", "cat",
  "paw_print", "star", "target", "trophy", "flag", "scales",
] as const;

export const tints = ["blush", "lavender", "sky", "sand", "mint", "cloud"] as const;
export const sizes = ["small", "medium", "large"] as const;
export const pins = ["none", "top", "bottom"] as const;
export const blockTypes = [
  "status", "next_up", "progress", "checklist", "chips", "countdown", "chart", "stat", "slider",
] as const;
export const itemKinds = ["task", "idea", "shopping", "note"] as const;
export const dueWindows = ["morning", "afternoon", "evening", "before_main", "after_main"] as const;
export const deletableTables = ["items", "routines", "events", "metric_entries"] as const;
export const searchTables = ["items", "routines", "events"] as const;
export const themes = ["powder", "cool", "warm", "cute", "dark", "system"] as const;

// --- schema helpers -------------------------------------------------------

type Schema = Record<string, unknown>;

/** Object schema: every property is required (strict subset). */
function obj(properties: Record<string, Schema>): Schema {
  return {
    type: "object",
    additionalProperties: false,
    properties,
    required: Object.keys(properties),
  };
}

const str = (description?: string): Schema => ({ type: "string", ...(description ? { description } : {}) });
const nullable = (type: string, description?: string): Schema => ({
  type: [type, "null"],
  ...(description ? { description } : {}),
});
const enumOf = (values: readonly string[], description?: string): Schema => ({
  type: "string",
  enum: [...values],
  ...(description ? { description } : {}),
});
const nullableEnum = (values: readonly string[], description?: string): Schema => ({
  type: ["string", "null"],
  enum: [...values, null],
  ...(description ? { description } : {}),
});
const arrayOf = (items: Schema, description?: string): Schema => ({
  type: "array",
  items,
  ...(description ? { description } : {}),
});
const orNull = (schema: Schema, description?: string): Schema => ({
  anyOf: [schema, { type: "null" }],
  ...(description ? { description } : {}),
});

const uuid = (description = "id z kontekstu") => str(description);
const date = (description: string) => str(`${description}, RRRR-MM-DD`);
const time = "HH:MM";

// --- tile blocks (4.1, 4.2) ----------------------------------------------

const sourceSchema = obj({
  kind: enumOf(["today", "items", "routines", "metric", "events", "pantry"]),
  scope: nullableEnum(
    ["today", "tile", "backlog", "bare_minimum", "all"],
    "items: today|tile|backlog; routines: today|tile|bare_minimum; events: tile|all",
  ),
  item_kind: nullableEnum([...itemKinds, "inbox"], "tylko items"),
  key: nullable("string", "tylko metric: klucz metryki"),
  range_days: nullable("integer", "tylko metric"),
  agg: nullableEnum(["max", "avg", "sum", "last"], "tylko metric"),
  bucket: nullableEnum(["day", "week"], "tylko metric"),
  limit: nullable("integer", "tylko events"),
  filter: nullableEnum(["all", "running_out"], "tylko pantry"),
});

const blockSchema = obj({
  type: enumOf(blockTypes),
  variant: nullableEnum(
    ["bar", "drop", "line", "week_bars", "number", "streak"],
    "progress: bar|drop; chart: line|week_bars; stat: number|streak",
  ),
  source: orNull(sourceSchema, "źródło danych; null dla status, next_up, slider"),
  max_visible: nullable("integer", "checklist, chips"),
  label: nullable("string", "stat, slider"),
  metric_key: nullable("string", "tylko slider"),
  min: nullable("number", "tylko slider"),
  max: nullable("number", "tylko slider"),
  step: nullable("number", "tylko slider"),
});

const blocksSchema = arrayOf(
  blockSchema,
  "Układ kafelka i źródła danych, bez wartości. Najwyżej jeden status i jeden next_up; " +
    "small do 2 klocków, medium do 3, large do 5.",
);

// --- tools -----------------------------------------------------------------

const tileHint = nullable(
  "string",
  "Nazwa kategorii dla nowej kategorii, np. Siłownia; dla istniejącego kafelka podaj tile_id",
);

const itemFields = {
  title: str("do 80 znaków"),
  details: nullable("string"),
  due_date: nullable("string", "RRRR-MM-DD w strefie użytkownika; null = bez terminu"),
  due_time: nullable("string", `${time}, tylko gdy użytkownik podał godzinę`),
  due_window: nullableEnum(dueWindows),
  estimated_min: nullable("integer"),
  priority: { type: ["integer", "null"], enum: [1, 2, 3, null], description: "1 wysoki, 2 normalny, 3 kiedyś" },
};

const scheduleFields = {
  schedule_kind: enumOf(["fixed", "interval", "quota"]),
  rrule: nullable("string", "tylko fixed, np. FREQ=WEEKLY;BYDAY=SA"),
  interval_days: nullable("integer", "tylko interval"),
  quota_count: nullable("integer", "tylko quota: ile razy w tygodniu"),
  time_of_day: nullable("string", `morning | afternoon | evening | ${time}`),
};

export const tools: ToolDef[] = [
  {
    name: "create_tile",
    description:
      "Tworzy kafelek na pulpicie. Jeśli kafelek o tym key już istnieje, zwraca jego id i budzi go. " +
      `Dozwolone ikony: ${iconNames.join(", ")}.`,
    schema: obj({
      key: str("stały identyfikator kategorii w snake_case, np. gym, shopping"),
      title: str("do 80 znaków"),
      icon: str("nazwa z listy ikon"),
      tint: enumOf(tints),
      size: enumOf(sizes),
      blocks: blocksSchema,
      pinned: nullableEnum(pins, "domyślnie none"),
    }),
  },
  {
    name: "update_tile",
    description:
      "Zmienia kafelek. Pole null = bez zmian. Kolejności na pulpicie nie zmienia.",
    schema: obj({
      tile_id: uuid(),
      changes: obj({
        title: nullable("string"),
        icon: nullable("string", "nazwa z listy ikon z create_tile"),
        tint: nullableEnum(tints),
        size: nullableEnum(sizes),
        blocks: orNull(blocksSchema),
        pinned: nullableEnum(pins),
      }),
    }),
  },
  {
    name: "archive_tile",
    description:
      "Proponuje schowanie kafelka. Nie wykonuje się od razu: użytkownik musi potwierdzić przyciskiem.",
    schema: obj({ tile_id: uuid(), reason: str("krótko, dlaczego") }),
  },
  {
    name: "add_items",
    description:
      "Zapisuje od 1 do 20 rzeczy naraz (zadania, pomysły, zakupy, notatki). Cała lista zakupów to jedno wywołanie.",
    schema: obj({
      items: arrayOf(obj({ kind: enumOf(itemKinds), ...itemFields }), "1–20 pozycji"),
      tile_id: nullable("string", "istniejący kafelek"),
      tile_hint: tileHint,
    }),
  },
  {
    name: "complete_items",
    description: "Oznacza rzeczy jako zrobione.",
    schema: obj({ item_ids: arrayOf(str(), "id z kontekstu lub z search") }),
  },
  {
    name: "update_item",
    description:
      "Zmienia rzecz: termin, kafelek, tytuł, cofnięcie odhaczenia (done: false). Pole null = bez zmian; " +
      "pola do wyczyszczenia (np. termin → kiedyś) wymień w clear.",
    schema: obj({
      item_id: uuid(),
      changes: obj({
        ...Object.fromEntries(
          Object.entries(itemFields).map(([k, v]) => [k, k === "title" ? nullable("string", "do 80 znaków") : v]),
        ),
        tile_id: nullable("string"),
        done: nullable("boolean", "true = zrobione, false = cofnij odhaczenie"),
      }),
      clear: arrayOf(
        enumOf(["details", "due_date", "due_time", "due_window", "estimated_min", "tile_id"]),
        "pola do wyczyszczenia; zwykle pusta lista",
      ),
    }),
  },
  {
    name: "create_routine",
    description:
      "Tworzy cykliczną rzecz do przypominania. fixed = stałe dni wg RRULE (np. co sobotę); " +
      "interval = co N dni od ostatniego wykonania (np. włosy co 2 dni); quota = N razy w tygodniu bez stałych dni.",
    schema: obj({
      title: str("do 80 znaków"),
      ...scheduleFields,
      is_bare_minimum: { type: "boolean" },
      tile_hint: nullable("string", "Nazwa kategorii kafelka, np. Rutyny, Siłownia"),
    }),
  },
  {
    name: "update_routine",
    description: "Zmienia rutynę: porę, częstotliwość, wstrzymanie (active: false). Pole null = bez zmian.",
    schema: obj({
      routine_id: uuid(),
      changes: obj({
        title: nullable("string"),
        schedule_kind: nullableEnum(["fixed", "interval", "quota"]),
        rrule: scheduleFields.rrule,
        interval_days: scheduleFields.interval_days,
        quota_count: scheduleFields.quota_count,
        time_of_day: scheduleFields.time_of_day,
        is_bare_minimum: nullable("boolean"),
        active: nullable("boolean"),
        tile_id: nullable("string"),
      }),
    }),
  },
  {
    name: "log_routine",
    description: "Odhacza rutynę jako zrobioną.",
    schema: obj({
      routine_id: uuid(),
      done_on: nullable("string", "RRRR-MM-DD; null = bieżąca doba"),
    }),
  },
  {
    name: "create_event",
    description: "Zapisuje wydarzenie z datą (urodziny, termin) i ustawia przypomnienia.",
    schema: obj({
      title: str("do 80 znaków"),
      date: date("data wydarzenia"),
      time: nullable("string", time),
      yearly: { type: "boolean", description: "co roku, np. urodziny" },
      remind_days_before: orNull(arrayOf({ type: "integer" }), "dni przed, 0 = w dniu; null = 7, 1, 0"),
      tile_hint: tileHint,
    }),
  },
  {
    name: "remember_fact",
    description:
      "Zapamiętuje trwały fakt o użytkowniku albo nadpisuje istniejący (fact_id). Nie zapisuj diagnoz ani leków.",
    schema: obj({ fact: str("jedno zdanie"), fact_id: nullable("string", "id faktu do nadpisania") }),
  },
  {
    name: "forget_fact",
    description: "Usuwa zapamiętany fakt.",
    schema: obj({ fact_id: uuid() }),
  },
  {
    name: "delete_records",
    description:
      "Usuwa rekordy (z możliwością Cofnij). Więcej niż 5 naraz wymaga potwierdzenia przez użytkownika.",
    schema: obj({ table: enumOf(deletableTables), ids: arrayOf(str()) }),
  },
  {
    name: "update_profile",
    description: "Zmienia ustawienia użytkownika, np. „podsumowanie rób o 20”, „zajęcia mam 9–16”. Pole null = bez zmian.",
    schema: obj({
      changes: obj({
        evening_digest_at: nullable("string", time),
        day_start: nullable("string", time),
        evening_start: nullable("string", time),
        quiet_from: nullable("string", time),
        quiet_to: nullable("string", time),
        theme: nullableEnum(themes),
        main_block: orNull(
          obj({
            label: str("np. zajęcia, praca"),
            days: arrayOf({ type: "integer" }, "dni tygodnia 1 = pon … 7 = nd"),
            from: str(time),
            to: str(time),
          }),
          "główny blok dnia",
        ),
        display_name: nullable("string"),
      }),
    }),
  },
  {
    name: "search",
    description:
      "Szuka w rzeczach, rutynach i wydarzeniach (podobieństwo, znosi odmianę). Zwraca do 10 trafień z id.",
    schema: obj({
      query: str(),
      tables: orNull(arrayOf(enumOf(searchTables)), "null = wszystkie"),
    }),
  },
  {
    name: "get_day_overview",
    description:
      "Zwraca dane dnia: zadania, rutyny, wydarzenia, główny blok dnia i znane fakty. Plan układasz sam.",
    schema: obj({ date: date("dzień") }),
  },
];

export const toolByName: ReadonlyMap<string, ToolDef> = new Map(tools.map((t) => [t.name, t]));

// ===========================================================================
// Execution (10.2). Every argument is checked here: strict mode guarantees
// the shape of the arguments, not their sense. A failed check goes back to
// the model as the tool result, so it can fix the call.
// ===========================================================================


export interface ToolCtx {
  db: Db;
  userId: string;
  /** Current user day (after day_rollover), YYYY-MM-DD. */
  today: string;
  now: Date;
}

export type ToolOutcome =
  | { ok: true; result: Row; tables: string[]; undoIds: string[] }
  | { ok: false; error: string };

/** A problem with the model's arguments; the message goes back to the model. */
export class ToolInputError extends Error {}

type Handler = (args: Row, ctx: ToolCtx) => Promise<Omit<Extract<ToolOutcome, { ok: true }>, "ok">>;

const handlers: Record<string, Handler> = {};

export async function runTool(name: string, args: unknown, ctx: ToolCtx): Promise<ToolOutcome> {
  const handler = handlers[name];
  if (!handler) return { ok: false, error: `Nieznane narzędzie ${name}.` };
  if (typeof args !== "object" || args === null || Array.isArray(args)) {
    return { ok: false, error: "Argumenty muszą być obiektem." };
  }
  try {
    return { ok: true, ...(await handler(args as Row, ctx)) };
  } catch (e) {
    if (e instanceof ToolInputError) return { ok: false, error: e.message };
    // No user content in logs (spec 12).
    console.error(`tool ${name} failed: ${e instanceof Error ? e.name : "error"}`);
    return { ok: false, error: "Nie udało się zapisać (błąd serwera). Powiedz o tym użytkownikowi." };
  }
}

// --- argument checks -------------------------------------------------------

const fail = (msg: string): never => {
  throw new ToolInputError(msg);
};

function text(v: unknown, field: string, max: number): string {
  if (typeof v !== "string") fail(`${field}: oczekiwano tekstu.`);
  const s = (v as string).trim().replace(/\s+/g, " ");
  if (s.length === 0) fail(`${field}: pusty tekst.`);
  if (s.length > max) fail(`${field}: najwyżej ${max} znaków.`);
  return s;
}

function optText(v: unknown, field: string, max: number): string | null {
  return v === null || v === undefined ? null : text(v, field, max);
}

function oneOf<T extends string>(v: unknown, values: readonly T[], field: string): T {
  if (!values.includes(v as T)) fail(`${field}: dozwolone ${values.join(", ")}.`);
  return v as T;
}

function int(v: unknown, field: string, min: number, max: number): number {
  if (typeof v !== "number" || !Number.isInteger(v) || v < min || v > max) {
    fail(`${field}: liczba całkowita ${min}–${max}.`);
  }
  return v as number;
}

function num(v: unknown, field: string): number {
  if (typeof v !== "number" || !Number.isFinite(v)) fail(`${field}: oczekiwano liczby.`);
  return v as number;
}

const uuidRe = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function id(v: unknown, field: string): string {
  if (typeof v !== "string" || !uuidRe.test(v)) fail(`${field}: nieprawidłowe id (użyj id z kontekstu).`);
  return (v as string).toLowerCase();
}

function ids(v: unknown, field: string, max: number): string[] {
  if (!Array.isArray(v) || v.length === 0) fail(`${field}: podaj co najmniej jedno id.`);
  const list = [...new Set((v as unknown[]).map((x) => id(x, field)))];
  if (list.length > max) fail(`${field}: najwyżej ${max} naraz.`);
  return list;
}

function addYears(day: string, n: number): string {
  const d = new Date(day + "T00:00:00Z");
  d.setUTCFullYear(d.getUTCFullYear() + n);
  return d.toISOString().slice(0, 10);
}

/** A calendar day no further than a year back and 5 years ahead (10.2). */
export function day(v: unknown, field: string, today: string): string {
  const s = typeof v === "string" ? v : "";
  const ok = /^\d{4}-\d{2}-\d{2}$/.test(s) && new Date(s + "T00:00:00Z").toISOString().startsWith(s);
  if (!ok) fail(`${field}: data w formacie RRRR-MM-DD.`);
  if (s < addYears(today, -1) || s > addYears(today, 5)) {
    fail(`${field}: data musi być między ${addYears(today, -1)} a ${addYears(today, 5)}.`);
  }
  return s;
}

function clock(v: unknown, field: string): string {
  if (typeof v !== "string" || !/^([01]\d|2[0-3]):[0-5]\d$/.test(v)) fail(`${field}: godzina HH:MM.`);
  return v as string;
}

/** Ids from [table] that belong to the user (RLS) and are not deleted. */
async function owned(ctx: ToolCtx, table: string, list: string[]): Promise<Row[]> {
  const rows = await ctx.db.select(table, {
    in: { column: "id", values: list },
    ...(table === "tiles" ? {} : { isNull: ["deleted_at"] }),
  });
  const found = new Set(rows.map((r) => r.id));
  const missing = list.filter((x) => !found.has(x));
  if (missing.length) fail(`Nie znaleziono: ${missing.join(", ")} (${table}). Użyj id z kontekstu albo search.`);
  return rows;
}

// --- tiles -------------------------------------------------------------------

const iconAliases: Record<string, string> = { dumbbell: "barbell", gym: "barbell", fridge: "snowflake" };

/** Known icon name, alias resolved; unknown names become `sparkle` (4.2). */
export function iconName(v: unknown): string {
  const name = typeof v === "string" ? v.trim().toLowerCase() : "";
  const resolved = iconAliases[name] ?? name;
  return (iconNames as readonly string[]).includes(resolved) ? resolved : "sparkle";
}

const maxBlocks: Record<string, number> = { small: 2, medium: 3, large: 5 };

const blockRules: Record<string, { sources: string[]; variants?: string[] }> = {
  status: { sources: [] },
  next_up: { sources: [] },
  progress: { sources: ["today", "items", "routines"], variants: ["bar", "drop"] },
  checklist: { sources: ["today", "items", "routines", "events", "pantry"] },
  chips: { sources: ["items", "pantry"] },
  countdown: { sources: ["events"] },
  chart: { sources: ["metric"], variants: ["line", "week_bars"] },
  stat: { sources: ["routines", "metric"], variants: ["number", "streak"] },
  slider: { sources: [] },
};

const metricKeyRe = /^[a-z][a-z0-9_]{0,39}$/;

function source(v: unknown, field: string, allowed: string[]): Row {
  if (typeof v !== "object" || v === null) fail(`${field}: ten klocek wymaga source (${allowed.join(", ")}).`);
  const s = v as Row;
  const kind = oneOf(s.kind as string, allowed, `${field}.kind`);
  const out: Row = { kind };
  switch (kind) {
    case "items":
      out.scope = oneOf(s.scope as string, ["today", "tile", "backlog"], `${field}.scope`);
      if (s.item_kind != null) out.item_kind = oneOf(s.item_kind as string, [...itemKinds, "inbox"], `${field}.item_kind`);
      break;
    case "routines":
      out.scope = oneOf(s.scope as string, ["today", "tile", "bare_minimum"], `${field}.scope`);
      break;
    case "metric":
      if (typeof s.key !== "string" || !metricKeyRe.test(s.key)) fail(`${field}.key: klucz metryki w snake_case.`);
      out.key = s.key;
      out.range_days = s.range_days == null ? 56 : int(s.range_days, `${field}.range_days`, 1, 366);
      out.agg = s.agg == null ? "last" : oneOf(s.agg as string, ["max", "avg", "sum", "last"], `${field}.agg`);
      out.bucket = s.bucket == null ? "day" : oneOf(s.bucket as string, ["day", "week"], `${field}.bucket`);
      break;
    case "events":
      out.scope = s.scope == null ? "all" : oneOf(s.scope as string, ["tile", "all"], `${field}.scope`);
      out.limit = s.limit == null ? 3 : int(s.limit, `${field}.limit`, 1, 20);
      break;
    case "pantry":
      out.filter = s.filter == null ? "all" : oneOf(s.filter as string, ["all", "running_out"], `${field}.filter`);
      break;
  }
  return out;
}

/** Checks blocks against 4.1 and returns them in the stored form (no nulls). */
export function validateBlocks(v: unknown, size: string): Row[] {
  if (!Array.isArray(v)) fail("blocks: oczekiwano listy.");
  const list = v as unknown[];
  if (list.length > maxBlocks[size]) fail(`blocks: rozmiar ${size} mieści najwyżej ${maxBlocks[size]} klocki.`);
  const seen = new Set<string>();
  return list.map((raw, i) => {
    const field = `blocks[${i}]`;
    if (typeof raw !== "object" || raw === null) fail(`${field}: oczekiwano obiektu.`);
    const b = raw as Row;
    const type = oneOf(b.type as string, blockTypes, `${field}.type`);
    if ((type === "status" || type === "next_up") && seen.has(type)) fail(`blocks: najwyżej jeden ${type}.`);
    seen.add(type);
    const rule = blockRules[type];
    const out: Row = { type };
    if (rule.variants) {
      out.variant = b.variant == null ? rule.variants[0] : oneOf(b.variant as string, rule.variants, `${field}.variant`);
    }
    if (rule.sources.length) out.source = source(b.source, `${field}.source`, rule.sources);
    if ((type === "checklist" || type === "chips") && b.max_visible != null) {
      out.max_visible = int(b.max_visible, `${field}.max_visible`, 1, 20);
    }
    if (type === "stat" && b.label != null) out.label = text(b.label, `${field}.label`, 40);
    if (type === "slider") {
      if (typeof b.metric_key !== "string" || !metricKeyRe.test(b.metric_key)) {
        fail(`${field}.metric_key: klucz metryki w snake_case.`);
      }
      const min = num(b.min, `${field}.min`);
      const max = num(b.max, `${field}.max`);
      const step = num(b.step, `${field}.step`);
      if (min >= max || step <= 0 || step > max - min) fail(`${field}: wymagane min < max i 0 < step ≤ max − min.`);
      Object.assign(out, { metric_key: b.metric_key, min, max, step, label: text(b.label, `${field}.label`, 40) });
    }
    return out;
  });
}

const keyRe = /^[a-z][a-z0-9_]{0,39}$/;

/** Kinds of data a new tile is made for (templates in 10.2). */
export type TileKind = "tasks" | "shopping" | "notes" | "routines" | "events";

const templates: Record<TileKind, { icon: string; tint: string; blocks: Row[] }> = {
  tasks: {
    icon: "list_checks",
    tint: "sky",
    blocks: [
      { type: "progress", variant: "bar", source: { kind: "items", scope: "tile" } },
      { type: "checklist", source: { kind: "items", scope: "tile" } },
    ],
  },
  shopping: {
    icon: "shopping_cart",
    tint: "sand",
    blocks: [{ type: "chips", source: { kind: "items", scope: "tile", item_kind: "shopping" } }],
  },
  notes: {
    icon: "lightbulb",
    tint: "lavender",
    blocks: [{ type: "checklist", source: { kind: "items", scope: "tile" } }],
  },
  routines: {
    icon: "check_square",
    tint: "mint",
    blocks: [
      { type: "progress", variant: "bar", source: { kind: "routines", scope: "tile" } },
      { type: "checklist", source: { kind: "routines", scope: "tile" } },
    ],
  },
  events: {
    icon: "calendar",
    tint: "blush",
    blocks: [
      { type: "countdown", source: { kind: "events", scope: "tile", limit: 3 } },
      { type: "checklist", source: { kind: "events", scope: "tile", limit: 3 } },
    ],
  },
};

/** "Siłownia domowa" -> "silownia_domowa" (same rule as SQL match_tile). */
export function keyFromName(name: string): string {
  const k = name.normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[łŁ]/g, "l")
    .toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "").slice(0, 40).replace(/_+$/, "");
  return /^[a-z]/.test(k) ? k : `tile_${k}`.slice(0, 40).replace(/_+$/, "");
}

async function nextPosition(ctx: ToolCtx): Promise<number> {
  const last = await ctx.db.select("tiles", {}, { order: { column: "position", ascending: false }, limit: 1 });
  return last.length ? (last[0].position as number) + 1 : 0;
}

/** Wakes a sleeping or archived tile and marks activity. */
async function touchTile(ctx: ToolCtx, tile: Row): Promise<void> {
  const patch: Row = { last_activity_at: ctx.now.toISOString() };
  if (tile.state !== "active") patch.state = "active";
  await ctx.db.update("tiles", patch, { eq: { id: tile.id } });
}

interface ResolvedTile {
  id: string;
  title: string;
  created: boolean;
}

/** tile_id (must be the user's) or tile_hint (match, else create from template). */
export async function resolveTile(
  ctx: ToolCtx,
  tileId: unknown,
  tileHint: unknown,
  kind: TileKind,
): Promise<ResolvedTile | null> {
  if (tileId != null) {
    const [tile] = await owned(ctx, "tiles", [id(tileId, "tile_id")]);
    await touchTile(ctx, tile);
    return { id: tile.id as string, title: tile.title as string, created: false };
  }
  if (tileHint == null) return null;
  const hint = text(tileHint, "tile_hint", 80);
  const matched = await ctx.db.rpc("match_tile", { hint });
  if (typeof matched === "string") {
    const [tile] = await ctx.db.select("tiles", { eq: { id: matched } });
    await touchTile(ctx, tile);
    return { id: tile.id as string, title: tile.title as string, created: false };
  }
  const t = templates[kind];
  const title = hint.charAt(0).toUpperCase() + hint.slice(1);
  const [tile] = await ctx.db.insert("tiles", [{
    user_id: ctx.userId,
    key: keyFromName(hint),
    title,
    icon: t.icon,
    tint: t.tint,
    size: "medium",
    blocks: t.blocks,
    position: await nextPosition(ctx),
  }]);
  return { id: tile.id as string, title, created: true };
}

handlers.create_tile = async (a, ctx) => {
  const key = typeof a.key === "string" ? a.key.trim() : "";
  if (!keyRe.test(key)) fail("key: snake_case, małe litery i cyfry, do 40 znaków, np. gym.");
  const title = text(a.title, "title", 80);
  const size = oneOf(a.size as string, sizes, "size");
  const tint = oneOf(a.tint as string, tints, "tint");
  const pinned = a.pinned == null ? "none" : oneOf(a.pinned as string, pins, "pinned");
  const blocks = validateBlocks(a.blocks, size);

  const [existing] = await ctx.db.select("tiles", { eq: { key } });
  if (existing) {
    await touchTile(ctx, existing);
    return {
      result: { tile_id: existing.id, existed: true, title: existing.title, note: "Kafelek o tym key już był; nie zmieniono go." },
      tables: ["tiles"],
      undoIds: [],
    };
  }
  const [tile] = await ctx.db.insert("tiles", [{
    user_id: ctx.userId,
    key,
    title,
    icon: iconName(a.icon),
    tint,
    size,
    pinned,
    blocks,
    position: await nextPosition(ctx),
  }]);
  return { result: { tile_id: tile.id, existed: false, icon: tile.icon }, tables: ["tiles"], undoIds: [tile.id as string] };
};

handlers.update_tile = async (a, ctx) => {
  const [tile] = await owned(ctx, "tiles", [id(a.tile_id, "tile_id")]);
  const c = (a.changes ?? {}) as Row;
  const patch: Row = {};
  if (c.title != null) patch.title = text(c.title, "title", 80);
  if (c.icon != null) patch.icon = iconName(c.icon);
  if (c.tint != null) patch.tint = oneOf(c.tint as string, tints, "tint");
  if (c.size != null) patch.size = oneOf(c.size as string, sizes, "size");
  if (c.pinned != null) patch.pinned = oneOf(c.pinned as string, pins, "pinned");
  const size = (patch.size ?? tile.size) as string;
  if (c.blocks != null) patch.blocks = validateBlocks(c.blocks, size);
  else if (patch.size) validateBlocks(tile.blocks, size); // smaller size must still fit
  if (Object.keys(patch).length === 0) fail("changes: nic do zmiany.");
  patch.last_activity_at = ctx.now.toISOString();
  await ctx.db.update("tiles", patch, { eq: { id: tile.id } });
  return { result: { tile_id: tile.id, changed: Object.keys(patch).filter((k) => k !== "last_activity_at") }, tables: ["tiles"], undoIds: [] };
};

// --- items -------------------------------------------------------------------

const kindToTile: Record<string, TileKind> = { task: "tasks", shopping: "shopping", idea: "notes", note: "notes" };

function itemPatch(a: Row, ctx: ToolCtx, partial: boolean): Row {
  const out: Row = {};
  if (!partial || a.title != null) out.title = text(a.title, "title", 80);
  if (a.details != null) out.details = optText(a.details, "details", 2000);
  if (a.due_date != null) out.due_date = day(a.due_date, "due_date", ctx.today);
  if (a.due_time != null) out.due_time = clock(a.due_time, "due_time");
  if (a.due_window != null) out.due_window = oneOf(a.due_window as string, dueWindows, "due_window");
  if (a.estimated_min != null) out.estimated_min = int(a.estimated_min, "estimated_min", 1, 1440);
  if (a.priority != null) out.priority = int(a.priority, "priority", 1, 3);
  return out;
}

handlers.add_items = async (a, ctx) => {
  if (!Array.isArray(a.items) || a.items.length < 1 || a.items.length > 20) fail("items: od 1 do 20 pozycji.");
  const items = (a.items as Row[]).map((it, i) => {
    try {
      const row: Row = { kind: oneOf(it.kind as string, itemKinds, "kind"), ...itemPatch(it, ctx, false) };
      if (row.due_time && !row.due_date) fail("due_time wymaga due_date.");
      return row;
    } catch (e) {
      if (e instanceof ToolInputError) fail(`items[${i}].${e.message}`);
      throw e;
    }
  });
  if (a.tile_id != null && a.tile_hint != null) fail("Podaj tile_id albo tile_hint, nie oba.");
  const tile = await resolveTile(ctx, a.tile_id, a.tile_hint, kindToTile[items[0].kind as string]);
  const rows = await ctx.db.insert("items", items.map((it) => ({ ...it, user_id: ctx.userId, tile_id: tile?.id ?? null })));
  const created = rows.map((r) => r.id as string);
  return {
    result: {
      item_ids: created,
      tile_id: tile?.id ?? null,
      tile_title: tile?.title ?? null,
      ...(tile?.created ? { tile_created: true } : {}),
    },
    tables: tile ? ["items", "tiles"] : ["items"],
    undoIds: tile?.created ? [...created, tile.id] : created,
  };
};

handlers.complete_items = async (a, ctx) => {
  const list = ids(a.item_ids, "item_ids", 50);
  const rows = await owned(ctx, "items", list);
  const open = rows.filter((r) => r.done_at == null).map((r) => r.id as string);
  if (open.length) {
    await ctx.db.update("items", { done_at: ctx.now.toISOString() }, { in: { column: "id", values: open } });
  }
  return {
    result: { completed: open.length, already_done: list.length - open.length },
    tables: ["items"],
    undoIds: open,
  };
};

const clearable = ["details", "due_date", "due_time", "due_window", "estimated_min", "tile_id"] as const;

handlers.update_item = async (a, ctx) => {
  const [item] = await owned(ctx, "items", [id(a.item_id, "item_id")]);
  const c = (a.changes ?? {}) as Row;
  const patch = itemPatch(c, ctx, true);
  if (c.tile_id != null) {
    const tile = await resolveTile(ctx, c.tile_id, null, "tasks");
    patch.tile_id = tile!.id;
  }
  if (c.done === true) patch.done_at = item.done_at ?? ctx.now.toISOString();
  if (c.done === false) patch.done_at = null;
  const clear = Array.isArray(a.clear) ? a.clear : [];
  for (const f of clear) {
    const field = oneOf(f as string, clearable, "clear");
    if (field in patch) fail(`clear: pole ${field} jest też w changes.`);
    patch[field] = null;
  }
  const dueDate = "due_date" in patch ? patch.due_date : item.due_date;
  const dueTime = "due_time" in patch ? patch.due_time : item.due_time;
  if (dueTime != null && dueDate == null) fail("due_time wymaga due_date.");
  if (Object.keys(patch).length === 0) fail("changes: nic do zmiany.");
  await ctx.db.update("items", patch, { eq: { id: item.id } });
  return { result: { item_id: item.id, changed: Object.keys(patch) }, tables: ["items"], undoIds: [] };
};
