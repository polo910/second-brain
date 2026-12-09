// Tool definitions for the chat model (spec 10.2), in the neutral
// {name, description, schema} format from llm_provider.ts.
//
// Schemas use the strict-mode subset shared by providers (10.2):
// additionalProperties: false on every object, every property in
// `required`, optional values as a type with null, and no maxLength,
// minimum or pattern. Lengths, ranges and formats are checked by the
// backend when the tool runs (tools.ts part 2), not here.
//

import type { Db, Row } from "./db.ts";
import type { ToolDef } from "./llm_provider.ts";
import { addDays, nextDueOn, occursOn, parseRRule, RRuleError, weekday, zonedInstant } from "./schedule.ts";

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

export const pantryCategories = ["dairy", "bread", "produce", "meat", "dry", "other"] as const;

const pantryItem = obj({
  name: str("nazwa produktu w mianowniku, np. mleko"),
  category: nullableEnum(pantryCategories, "dairy nabiał, bread pieczywo, produce warzywa i owoce, meat mięso, dry suche"),
  quantity: nullable("string", "np. 2 l, pół bochenka"),
});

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
    name: "log_metric",
    description:
      "Zapisuje pomiar (np. przysiad 80 kg, waga 72,5 kg, sen 7 h). Tworzy metrykę, jeśli jej nie ma. " +
      "Dla tej samej rzeczy używaj zawsze tego samego key (lista metryk w kontekście).",
    schema: obj({
      key: str("snake_case z jednostką, np. squat_kg, body_weight_kg, sleep_h"),
      label: str("krótka nazwa, np. Przysiad"),
      unit: nullable("string", "np. kg, powt., h, km"),
      value: { type: "number" },
      meta: orNull(
        obj({ sets: nullable("integer"), reps: nullable("integer") }),
        "serie i powtórzenia, np. 5x5; null, gdy nie dotyczy",
      ),
      recorded_at: nullable("string", "RRRR-MM-DD; null = teraz"),
      tile_hint: tileHint,
    }),
  },
  {
    name: "update_pantry",
    description:
      "Aktualizuje spiżarnię/lodówkę: added = kupione albo widoczne na zdjęciu, removed = skończyło się. " +
      "Brak produktu na zdjęciu nie znaczy, że się skończył.",
    schema: obj({
      added: arrayOf(pantryItem),
      removed: arrayOf(pantryItem),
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
      "Zwraca dane dnia: zadania, rutyny, wydarzenia, główny blok dnia, zajęcia z kalendarza telefonu (jeśli są) i znane fakty. Plan układasz sam.",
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
  /** The user's `profiles` row (time zone, day_start, evening_start, main_block…). */
  profile: Row;
  /** Secret-key client for tables the user may only read (`reminders`).
   *  Every query through it sets user_id explicitly. */
  admin: Db;
  /** The message carries a fridge photo: the pantry may only grow (10.5). */
  photo?: boolean;
  /** Events from the phone's calendar sent by the app (spec 13, read only). */
  calendar?: CalendarEntry[];
}

/** One phone calendar event: local date, optional HH:MM times. */
export interface CalendarEntry {
  title: string;
  date: string;
  start: string | null;
  end: string | null;
}

/** An action that waits for the user's button (10.2): the chat stores it in
 *  the assistant message's `meta.confirm` and sends the `confirm` event. */
export interface PendingConfirm {
  token: string;
  question: string;
  action: Row;
}

export type ToolOutcome =
  | { ok: true; result: Row; tables: string[]; undoIds: string[]; confirm?: PendingConfirm }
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

const softDeleted = new Set(["items", "routines", "events", "metric_entries"]);

/** Ids from [table] that belong to the user (RLS) and are not deleted. */
async function owned(ctx: ToolCtx, table: string, list: string[]): Promise<Row[]> {
  const rows = await ctx.db.select(table, {
    in: { column: "id", values: list },
    ...(softDeleted.has(table) ? { isNull: ["deleted_at"] } : {}),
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
export type TileKind = "tasks" | "shopping" | "notes" | "routines" | "events" | "metric" | "pantry";

const templates: Record<Exclude<TileKind, "metric" | "pantry">, { icon: string; tint: string; blocks: Row[] }> = {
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

/** Template for a metric tile (10.2): status + chart + stat of that metric. */
export function metricTemplate(key: string, weight: boolean): { icon: string; tint: string; blocks: Row[] } {
  return {
    icon: weight ? "barbell" : "heartbeat",
    tint: "lavender",
    blocks: [
      { type: "status" },
      {
        type: "chart",
        variant: "line",
        source: { kind: "metric", key, range_days: 56, agg: weight ? "max" : "last", bucket: "week" },
      },
      { type: "stat", variant: "number", source: { kind: "metric", key, range_days: 56, agg: "last", bucket: "day" } },
    ],
  };
}

/** "Siłownia domowa" -> "silownia_domowa" (same rule as SQL match_tile). */
export function keyFromName(name: string): string {
  const k = name.normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[łŁ]/g, "l")
    .toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "").slice(0, 40).replace(/_+$/, "");
  return /^[a-z]/.test(k) ? k : `tile_${k}`.slice(0, 40).replace(/_+$/, "");
}

/** Dashboard group (4.5): pinned top, active, sleeping, pinned bottom. */
function dashboardGroup(pinned: unknown, state: unknown): number {
  if (pinned === "top") return 0;
  if (pinned === "bottom") return 3;
  return state === "sleeping" ? 2 : 1;
}

/**
 * Spec 6: a new tile does not take the tint of the tile it lands next to.
 * It goes last in its dashboard group (highest position), so its
 * neighbours are the last tile before it and the first one after it
 * (a sleeping tile or Bare minimum). With the same tint as either it gets
 * the least used other tint; ties go by the order of `tints`.
 */
export async function pickTint(ctx: ToolCtx, wanted: string, pinned = "none"): Promise<string> {
  const shown = (await ctx.db.select("tiles", {}))
    .filter((t) => t.state !== "archived")
    .map((t) => ({ tint: t.tint as string, g: dashboardGroup(t.pinned, t.state), t }))
    .sort((a, b) =>
      a.g - b.g ||
      (a.t.position as number) - (b.t.position as number) ||
      String(a.t.created_at).localeCompare(String(b.t.created_at))
    );
  const g = dashboardGroup(pinned, "active");
  const before = shown.filter((x) => x.g <= g).at(-1);
  const after = shown.find((x) => x.g > g);
  const neighbours = new Set([before?.tint, after?.tint]);
  if (!neighbours.has(wanted)) return wanted;
  const uses = new Map<string, number>(tints.map((t) => [t, 0]));
  for (const x of shown) uses.set(x.tint, (uses.get(x.tint) ?? 0) + 1);
  return tints
    .filter((t) => !neighbours.has(t))
    .reduce((best, t) => (uses.get(t)! < uses.get(best)! ? t : best));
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
  template?: { icon: string; tint: string; blocks: Row[] },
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
  const t = template ?? templates[kind as Exclude<TileKind, "metric" | "pantry">];
  const title = hint.charAt(0).toUpperCase() + hint.slice(1);
  const [tile] = await ctx.db.insert("tiles", [{
    user_id: ctx.userId,
    key: keyFromName(hint),
    title,
    icon: t.icon,
    tint: await pickTint(ctx, t.tint),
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
    tint: await pickTint(ctx, tint, pinned),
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
      ...quietHoursNote(items.map((it) => it.due_time), ctx.profile),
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
  return {
    result: { item_id: item.id, changed: Object.keys(patch), ...quietHoursNote([patch.due_time], ctx.profile) },
    tables: ["items"],
    undoIds: [],
  };
};

// --- routines ------------------------------------------------------------------

const hhmm = (t: unknown) => String(t ?? "").slice(0, 5);

/**
 * Spec 11: a clock time given outright fires even in quiet hours, and the
 * assistant says so ("to w Twojej ciszy nocnej, przypomnę mimo to").
 * Returns a note for the tool result when one of [times] falls inside
 * `quiet_from`–`quiet_to` (also across midnight); parts of the day are
 * moved by the planner and need no note.
 */
export function quietHoursNote(times: unknown[], profile: Row): Row {
  const from = hhmm(profile.quiet_from ?? "22:30");
  const to = hhmm(profile.quiet_to ?? "07:30");
  const inQuiet = (t: string) => from <= to ? t >= from && t < to : t >= from || t < to;
  const hit = times.map(hhmm).find((t) => /^\d\d:\d\d$/.test(t) && inQuiet(t));
  if (!hit) return {};
  return {
    quiet_hours_note:
      `${hit} wypada w ciszy nocnej (${from}–${to}); przypomnę mimo to. Powiedz to użytkownikowi krótko.`,
  };
}

/** Clock time for a routine's time_of_day (spec 11: parts of the day). */
export function routineTime(timeOfDay: string | null, profile: Row): string | null {
  if (!timeOfDay) return null;
  const plus = (t: string, min: number) => {
    const [h, m] = t.split(":").map(Number);
    const total = Math.min(h * 60 + m + min, 23 * 60 + 59);
    return `${String(Math.floor(total / 60)).padStart(2, "0")}:${String(total % 60).padStart(2, "0")}`;
  };
  switch (timeOfDay) {
    case "morning":
      return plus(hhmm(profile.day_start ?? "08:00"), 30);
    case "afternoon":
      return "14:00";
    case "evening":
      return hhmm(profile.evening_start ?? "19:30");
    default:
      return timeOfDay;
  }
}

function timeOfDay(v: unknown): string | null {
  if (v == null) return null;
  if (v === "morning" || v === "afternoon" || v === "evening") return v;
  return clock(v, "time_of_day");
}

interface ScheduleFields {
  schedule_kind: "fixed" | "interval" | "quota";
  rrule: string | null;
  interval_days: number | null;
  quota_count: number | null;
}

/** Checks the fields of the chosen schedule kind; the others become null (9.1). */
function schedule(a: Row): ScheduleFields {
  const kind = oneOf(a.schedule_kind as string, ["fixed", "interval", "quota"] as const, "schedule_kind");
  const out: ScheduleFields = { schedule_kind: kind, rrule: null, interval_days: null, quota_count: null };
  if (kind === "fixed") {
    if (typeof a.rrule !== "string") fail("fixed wymaga rrule, np. FREQ=WEEKLY;BYDAY=SA.");
    try {
      parseRRule(a.rrule as string);
    } catch (e) {
      if (e instanceof RRuleError) fail(`rrule: ${e.message}. Dozwolone: FREQ, INTERVAL, BYDAY, BYMONTHDAY.`);
      throw e;
    }
    out.rrule = (a.rrule as string).trim().replace(/^RRULE:/i, "").toUpperCase();
  }
  if (kind === "interval") out.interval_days = int(a.interval_days, "interval_days", 1, 365);
  if (kind === "quota") out.quota_count = int(a.quota_count, "quota_count", 1, 21);
  return out;
}

async function lastDone(ctx: ToolCtx, routineId: string): Promise<string | null> {
  const [log] = await ctx.db.select("routine_logs", { eq: { routine_id: routineId } }, {
    order: { column: "done_on", ascending: false },
    limit: 1,
  });
  return (log?.done_on as string) ?? null;
}

function dueOn(r: ScheduleFields & { starts_on: string }, today: string, last: string | null) {
  return nextDueOn({ ...r }, today, last);
}

handlers.create_routine = async (a, ctx) => {
  const title = text(a.title, "title", 80);
  const sched = schedule(a);
  const time = timeOfDay(a.time_of_day);
  const isBare = a.is_bare_minimum === true;
  const tile = await resolveTile(ctx, null, a.tile_hint, "routines");
  const next = dueOn({ ...sched, starts_on: ctx.today }, ctx.today, null);
  const [row] = await ctx.db.insert("routines", [{
    user_id: ctx.userId,
    tile_id: tile?.id ?? null,
    title,
    ...sched,
    starts_on: ctx.today,
    time_of_day: time,
    is_bare_minimum: isBare,
    next_due_on: next,
  }]);
  const undo = [row.id as string, ...(tile?.created ? [tile.id] : [])];
  return {
    result: {
      routine_id: row.id,
      next_due_on: next,
      time: routineTime(time, ctx.profile),
      tile_id: tile?.id ?? null,
      tile_title: tile?.title ?? null,
      ...(tile?.created ? { tile_created: true } : {}),
      ...quietHoursNote([time], ctx.profile),
    },
    tables: tile ? ["routines", "tiles"] : ["routines"],
    undoIds: undo,
  };
};

handlers.update_routine = async (a, ctx) => {
  const [r] = await owned(ctx, "routines", [id(a.routine_id, "routine_id")]);
  const c = (a.changes ?? {}) as Row;
  const patch: Row = {};
  if (c.title != null) patch.title = text(c.title, "title", 80);
  if (c.time_of_day != null) patch.time_of_day = timeOfDay(c.time_of_day);
  if (c.is_bare_minimum != null) patch.is_bare_minimum = c.is_bare_minimum === true;
  if (c.active != null) patch.active = c.active === true;
  if (c.tile_id != null) patch.tile_id = (await resolveTile(ctx, c.tile_id, null, "routines"))!.id;
  const scheduleChanged = ["schedule_kind", "rrule", "interval_days", "quota_count"].some((k) => c[k] != null);
  if (scheduleChanged) {
    // Fields not given keep their current value when the kind stays the same.
    const kind = (c.schedule_kind ?? r.schedule_kind) as string;
    const same = kind === r.schedule_kind;
    Object.assign(patch, schedule({
      schedule_kind: kind,
      rrule: c.rrule ?? (same ? r.rrule : null),
      interval_days: c.interval_days ?? (same ? r.interval_days : null),
      quota_count: c.quota_count ?? (same ? r.quota_count : null),
    }));
  }
  if (Object.keys(patch).length === 0) fail("changes: nic do zmiany.");
  if (scheduleChanged || patch.active === true) {
    const merged = { ...r, ...patch } as unknown as ScheduleFields & { starts_on: string };
    patch.next_due_on = dueOn(merged, ctx.today, await lastDone(ctx, r.id as string));
  }
  await ctx.db.update("routines", patch, { eq: { id: r.id } });
  return {
    result: {
      routine_id: r.id,
      changed: Object.keys(patch),
      next_due_on: patch.next_due_on ?? r.next_due_on,
      ...quietHoursNote([patch.time_of_day], ctx.profile),
    },
    tables: ["routines"],
    undoIds: [],
  };
};

/// UUID v5 in the URL namespace, the same as `Uuid().v5(Namespace.url, …)`
/// in the app: rows that both sides may create offline get one id (8.6).
export async function uuidV5(name: string): Promise<string> {
  const ns = "6ba7b8119dad11d180b400c04fd430c8".match(/../g)!.map((h) => parseInt(h, 16));
  const bytes = new Uint8Array([...ns, ...new TextEncoder().encode(name)]);
  const b = new Uint8Array(await crypto.subtle.digest("SHA-1", bytes)).slice(0, 16);
  b[6] = (b[6] & 0x0f) | 0x50;
  b[8] = (b[8] & 0x3f) | 0x80;
  const hex = [...b].map((x) => x.toString(16).padStart(2, "0")).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

/// Id of a routine log (`routineLogId` in the app): one row per routine and
/// day (`unique (routine_id, done_on)`) wherever it was checked off.
export const routineLogId = (routineId: string, day: string) => uuidV5(`routine-log:${routineId}:${day}`);

/// Id of a metric (`metricIdFor` in the app): one row per user and key
/// (`unique (user_id, key)`) whether the slider or the AI created it.
export const metricId = (userId: string, key: string) => uuidV5(`metric:${userId}:${key}`);

handlers.log_routine = async (a, ctx) => {
  const [r] = await owned(ctx, "routines", [id(a.routine_id, "routine_id")]);
  const doneOn = a.done_on == null ? ctx.today : day(a.done_on, "done_on", ctx.today);
  if (doneOn > ctx.today) fail("done_on: nie można odhaczyć przyszłego dnia.");
  if (doneOn < addDays(ctx.today, -7)) fail("done_on: najwyżej 7 dni wstecz.");
  const [existing] = await ctx.db.select("routine_logs", { eq: { routine_id: r.id, done_on: doneOn } });
  const log = existing ?? (await ctx.db.insert("routine_logs", [{
    id: await routineLogId(r.id as string, doneOn), user_id: ctx.userId, routine_id: r.id, done_on: doneOn,
  }]))[0];
  const next = dueOn(r as unknown as ScheduleFields & { starts_on: string }, ctx.today, await lastDone(ctx, r.id as string));
  await ctx.db.update("routines", { next_due_on: next }, { eq: { id: r.id } });
  return {
    result: { routine_id: r.id, done_on: doneOn, next_due_on: next, ...(existing ? { already_done: true } : {}) },
    tables: ["routine_logs", "routines"],
    undoIds: existing ? [] : [log.id as string],
  };
};

// --- events and server reminders (spec 11) ----------------------------------------

/** Next date of an event on or after `today`; yearly 29.02 falls on 28.02 in other years. */
export function nextEventDate(date: string, yearly: boolean, today: string): string | null {
  if (!yearly) return date >= today ? date : null;
  const [, mm, dd] = date.split("-");
  for (let year = Number(today.slice(0, 4)); ; year++) {
    const leap = (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0;
    const d = `${year}-${mm}-${mm === "02" && dd === "29" && !leap ? "28" : dd}`;
    if (d >= today) return d;
  }
}

/** Reminder instants: days before at day_start + 60 min in the user's zone; only future ones. */
export function eventReminders(
  eventDate: string,
  daysBefore: number[],
  profile: Row,
  now: Date,
): { fire_at: string; days: number }[] {
  const [h, m] = hhmm(profile.day_start ?? "08:00").split(":").map(Number);
  const total = Math.min(h * 60 + m + 60, 23 * 60 + 59);
  const time = `${String(Math.floor(total / 60)).padStart(2, "0")}:${String(total % 60).padStart(2, "0")}`;
  const tz = (profile.timezone as string) ?? "Europe/Warsaw";
  return [...new Set(daysBefore)]
    .map((days) => ({ fire_at: zonedInstant(addDays(eventDate, -days), time, tz), days }))
    .filter((r) => r.fire_at > now)
    .sort((a, b) => a.fire_at.getTime() - b.fire_at.getTime())
    .map((r) => ({ fire_at: r.fire_at.toISOString(), days: r.days }));
}

/** Event reminder text (spec 11): "Dziś: …", "Jutro: …", "… za 7 dni". */
export function reminderBody(title: string, days: number): string {
  if (days === 0) return `Dziś: ${title}`;
  if (days === 1) return `Jutro: ${title}`;
  return `${title} za ${days} dni`;
}

handlers.create_event = async (a, ctx) => {
  const title = text(a.title, "title", 80);
  const date = day(a.date, "date", ctx.today);
  const time = a.time == null ? null : clock(a.time, "time");
  const yearly = a.yearly === true;
  let remind = [7, 1, 0];
  if (a.remind_days_before != null) {
    if (!Array.isArray(a.remind_days_before) || a.remind_days_before.length > 5) {
      fail("remind_days_before: lista do 5 liczb.");
    }
    remind = [...new Set((a.remind_days_before as unknown[]).map((d) => int(d, "remind_days_before", 0, 60)))]
      .sort((x, y) => y - x);
  }
  const tile = await resolveTile(ctx, null, a.tile_hint, "events");
  const [ev] = await ctx.db.insert("events", [{
    user_id: ctx.userId,
    tile_id: tile?.id ?? null,
    title,
    date,
    time,
    yearly,
    remind_days_before: remind,
  }]);
  const next = nextEventDate(date, yearly, ctx.today);
  const reminders = next ? eventReminders(next, remind, ctx.profile, ctx.now) : [];
  if (reminders.length) {
    await ctx.admin.insert("reminders", reminders.map((r) => ({
      user_id: ctx.userId,
      source_type: "event",
      source_id: ev.id,
      fire_at: r.fire_at,
      title,
      body: reminderBody(title, r.days),
    })));
  }
  return {
    result: {
      event_id: ev.id,
      next_date: next,
      reminders: reminders.map((r) => r.fire_at),
      tile_id: tile?.id ?? null,
      tile_title: tile?.title ?? null,
      ...(tile?.created ? { tile_created: true } : {}),
    },
    tables: tile ? ["events", "tiles"] : ["events"],
    undoIds: [ev.id as string, ...(tile?.created ? [tile.id] : [])],
  };
};

// --- metrics (10.2, 10.5) ------------------------------------------------------

const weightUnits = new Set(["kg", "lb", "lbs"]);
const bodyWeightRe = /waga|masa|weight|body/i;

/** Forecast on by default for lifted weights, not for body weight (10.5). */
export function forecastByDefault(key: string, label: string, unit: string | null): boolean {
  return unit != null && weightUnits.has(unit.toLowerCase()) && !bodyWeightRe.test(`${key} ${label}`);
}

handlers.log_metric = async (a, ctx) => {
  const key = typeof a.key === "string" ? a.key.trim() : "";
  if (!metricKeyRe.test(key)) fail("key: snake_case, małe litery i cyfry, do 40 znaków, np. squat_kg.");
  const label = text(a.label, "label", 40);
  const unit = optText(a.unit, "unit", 12);
  const value = num(a.value, "value");
  if (Math.abs(value) > 1_000_000) fail("value: liczba poza zakresem.");
  let meta: Row | null = null;
  if (a.meta != null) {
    if (typeof a.meta !== "object" || Array.isArray(a.meta)) fail("meta: obiekt {sets, reps} albo null.");
    const m = a.meta as Row;
    meta = {};
    if (m.sets != null) meta.sets = int(m.sets, "meta.sets", 1, 100);
    if (m.reps != null) meta.reps = int(m.reps, "meta.reps", 1, 1000);
    if (Object.keys(meta).length === 0) meta = null;
  }
  let recordedAt = ctx.now.toISOString();
  if (a.recorded_at != null) {
    const d = day(a.recorded_at, "recorded_at", ctx.today);
    if (d > ctx.today) fail("recorded_at: pomiar nie może być z przyszłości.");
    if (d < ctx.today) recordedAt = zonedInstant(d, "12:00", (ctx.profile.timezone as string) ?? "Europe/Warsaw").toISOString();
  }

  const [existing] = await ctx.db.select("metrics", { eq: { key } });
  if (existing && unit && existing.unit && String(existing.unit).toLowerCase() !== unit.toLowerCase()) {
    fail(`unit: metryka ${key} jest w ${existing.unit}; przelicz wartość albo użyj innego key.`);
  }
  const weight = forecastByDefault(key, label, unit ?? (existing?.unit as string | null) ?? null);
  const metric = existing ?? (await ctx.db.insert("metrics", [{
    id: await metricId(ctx.userId, key), user_id: ctx.userId, key, label, unit, show_forecast: weight,
  }]))[0];
  const [entry] = await ctx.db.insert("metric_entries", [{
    user_id: ctx.userId, metric_id: metric.id, value, meta, recorded_at: recordedAt,
  }]);
  const tile = await resolveTile(ctx, null, a.tile_hint, "metric", metricTemplate(key, weight));
  const tables = ["metric_entries", ...(existing ? [] : ["metrics"]), ...(tile ? ["tiles"] : [])];
  return {
    result: {
      metric_entry_id: entry.id,
      metric_id: metric.id,
      ...(existing ? {} : { metric_created: true }),
      value,
      unit: metric.unit ?? null,
      tile_id: tile?.id ?? null,
      tile_title: tile?.title ?? null,
      ...(tile?.created ? { tile_created: true } : {}),
    },
    tables,
    undoIds: [entry.id as string, ...(tile?.created ? [tile.id] : [])],
  };
};

// --- pantry (10.2, 10.5) ---------------------------------------------------------

/** Typical shelf life per category in days (10.5); a stock estimate, not food safety. */
export const shelfLifeDays: Record<string, number> = { bread: 3, meat: 2, dairy: 5, produce: 7, other: 14, dry: 60 };

/** "Mleko " -> "mleko", "Jabłka" -> "jablka". */
export function normalizeName(name: string): string {
  return name.normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[łŁ]/g, "l").toLowerCase().replace(/\s+/g, " ").trim();
}

/** Same product despite Polish endings ("mleko"/"mleka", "chleb"/"chleba"):
 *  equal, or a common prefix of 4+ letters that leaves at most 2 letters. */
export function sameProduct(a: string, b: string): boolean {
  const x = normalizeName(a), y = normalizeName(b);
  if (x === y) return true;
  let p = 0;
  while (p < x.length && p < y.length && x[p] === y[p]) p++;
  return p >= 4 && Math.max(x.length, y.length) - p <= 2 && !x.includes(" ") && !y.includes(" ");
}

const DAY_MS = 86_400_000;
const median = (v: number[]) => {
  const s = [...v].sort((a, b) => a - b);
  return s.length % 2 ? s[(s.length - 1) / 2] : (s[s.length / 2 - 1] + s[s.length / 2]) / 2;
};

/** Days until a product is probably gone (10.5): the category table; for a
 *  staple (bought 3+ times) the median of the last purchase interval and
 *  the previous estimate (the schema keeps no purchase history). */
export function shelfLife(category: string, timesAdded: number, lastIntervalDays: number | null, previousDays: number | null): number {
  const table = shelfLifeDays[category] ?? shelfLifeDays.other;
  if (timesAdded < 3 || lastIntervalDays == null) return table;
  return Math.max(1, Math.round(median([lastIntervalDays, previousDays ?? table])));
}

function pantryArgs(v: unknown, field: string): { name: string; category: string | null; quantity: string | null }[] {
  if (!Array.isArray(v)) fail(`${field}: oczekiwano listy.`);
  if ((v as unknown[]).length > 40) fail(`${field}: najwyżej 40 produktów naraz.`);
  return (v as Row[]).map((p, i) => ({
    name: text(p?.name, `${field}[${i}].name`, 60),
    category: p?.category == null ? null : oneOf(p.category as string, pantryCategories, `${field}[${i}].category`),
    quantity: optText(p?.quantity, `${field}[${i}].quantity`, 30),
  }));
}

const pantryTemplate = {
  icon: "snowflake",
  tint: "sky",
  blocks: [{ type: "status" }, { type: "chips", source: { kind: "pantry", filter: "running_out" } }],
};

handlers.update_pantry = async (a, ctx) => {
  const added = pantryArgs(a.added, "added");
  const removed = pantryArgs(a.removed, "removed");
  if (!added.length && !removed.length) fail("Podaj co najmniej jeden produkt w added albo removed.");
  if (ctx.photo && removed.length) {
    fail("Przy zdjęciu tylko added: brak produktu na zdjęciu nie znaczy, że się skończył.");
  }
  const stock = await ctx.db.select("pantry_items", {});
  const now = ctx.now;
  const out: Row[] = [];
  for (const p of added) {
    const found = stock.find((s) => sameProduct(s.name as string, p.name));
    const category = p.category ?? (found?.category as string | undefined) ?? "other";
    if (!found) {
      const days = shelfLife(category, 1, null, null);
      const [row] = await ctx.db.insert("pantry_items", [{
        user_id: ctx.userId, name: p.name, category, quantity: p.quantity, times_added: 1,
        added_at: now.toISOString(), estimated_gone_at: new Date(now.getTime() + days * DAY_MS).toISOString(),
      }]);
      stock.push(row);
      out.push({ id: row.id, name: p.name, times_added: 1, estimated_gone_at: row.estimated_gone_at });
      continue;
    }
    // Bought again: it was gone or we thought it ran out. Otherwise the
    // photo only shows it is still there.
    const goneAt = found.estimated_gone_at ? Date.parse(found.estimated_gone_at as string) : null;
    const repurchase = found.status === "gone" || (goneAt !== null && goneAt <= now.getTime());
    const patch: Row = { status: "in_stock", category, ...(p.quantity ? { quantity: p.quantity } : {}) };
    if (repurchase) {
      const addedAt = Date.parse(found.added_at as string);
      const times = (found.times_added as number) + 1;
      const days = shelfLife(
        category,
        times,
        (now.getTime() - addedAt) / DAY_MS,
        goneAt === null ? null : (goneAt - addedAt) / DAY_MS,
      );
      Object.assign(patch, {
        times_added: times,
        added_at: now.toISOString(),
        estimated_gone_at: new Date(now.getTime() + days * DAY_MS).toISOString(),
      });
    }
    await ctx.db.update("pantry_items", patch, { eq: { id: found.id } });
    Object.assign(found, patch);
    out.push({ id: found.id, name: found.name, times_added: found.times_added, estimated_gone_at: found.estimated_gone_at, ...(repurchase ? {} : { still_there: true }) });
  }
  const gone: string[] = [];
  const notFound: string[] = [];
  for (const p of removed) {
    const found = stock.find((s) => s.status !== "gone" && sameProduct(s.name as string, p.name));
    if (!found) {
      notFound.push(p.name);
      continue;
    }
    await ctx.db.update("pantry_items", { status: "gone" }, { eq: { id: found.id } });
    found.status = "gone";
    gone.push(found.id as string);
  }
  // First pantry data: a Lodówka tile (10.2 template), unless one shows the pantry already.
  const tiles = await ctx.db.select("tiles", {});
  const hasPantryTile = tiles.some((t) => ((t.blocks as Row[]) ?? []).some((b) => (b.source as Row | undefined)?.kind === "pantry"));
  let tile: ResolvedTile | null = null;
  if (!hasPantryTile) tile = await resolveTile(ctx, null, "Lodówka", "pantry", pantryTemplate);
  return {
    result: {
      added: out,
      removed_ids: gone,
      ...(notFound.length ? { not_found: notFound } : {}),
      ...(tile ? { tile_id: tile.id, tile_title: tile.title, ...(tile.created ? { tile_created: true } : {}) } : {}),
    },
    tables: tile ? ["pantry_items", "tiles"] : ["pantry_items"],
    undoIds: tile?.created ? [tile.id] : [],
  };
};

// --- memory facts (spec 12: no health data in memory) ------------------------------

// Word stems of health topics, matched on text without Polish characters.
// A limit, not a guarantee (spec 12): the prompt says the same.
const healthRe = new RegExp(
  "\\b(" + [
    "lek(i|u|ow|ami|ach|owy|owe)?\\b", "lekarz", "tabletk", "pigul", "dawk", "recept", "\\d*mg\\b",
    "diagnoz", "zdiagnoz", "adhd", "add\\b", "autyz", "asperger", "depresj", "nerwic",
    "zaburzen", "psychiatr", "psycholog", "terapi", "terapeut", "chor(y|a|e|oba|oby|obe|obie|uje|ob)\\b",
    "szpital", "ciaz", "cukrzyc", "insulin", "astm", "epileps", "migren", "nowotw", "raka?\\b",
    "hiv\\b", "ocd\\b", "ptsd\\b", "bipolar", "dwubiegun", "schizofren", "antydepres", "bezsenn",
    "zdrowi", "medyczn", "alergi", "uczulon",
  ].join("|") + ")",
  "i",
);

export function mentionsHealth(fact: string): boolean {
  const plain = fact.normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[łŁ]/g, "l").toLowerCase();
  return healthRe.test(plain);
}

handlers.remember_fact = async (a, ctx) => {
  const fact = text(a.fact, "fact", 300);
  if (mentionsHealth(fact)) {
    fail("Nie zapisuję informacji o zdrowiu w pamięci (prywatność). Nie zapisuj tego faktu; możesz powiedzieć to użytkownikowi.");
  }
  if (a.fact_id != null) {
    const [f] = await owned(ctx, "memory_facts", [id(a.fact_id, "fact_id")]);
    await ctx.db.update("memory_facts", { fact }, { eq: { id: f.id } });
    return { result: { fact_id: f.id, updated: true }, tables: ["memory_facts"], undoIds: [] };
  }
  const [f] = await ctx.db.insert("memory_facts", [{ user_id: ctx.userId, fact }]);
  return { result: { fact_id: f.id, updated: false }, tables: ["memory_facts"], undoIds: [f.id as string] };
};

handlers.forget_fact = async (a, ctx) => {
  const [f] = await owned(ctx, "memory_facts", [id(a.fact_id, "fact_id")]);
  await ctx.db.delete("memory_facts", { eq: { id: f.id } });
  return { result: { fact_id: f.id, forgotten: true }, tables: ["memory_facts"], undoIds: [] };
};

// --- profile ----------------------------------------------------------------------------

handlers.update_profile = async (a, ctx) => {
  const c = (a.changes ?? {}) as Row;
  const patch: Row = {};
  for (const f of ["evening_digest_at", "day_start", "evening_start", "quiet_from", "quiet_to"]) {
    if (c[f] != null) patch[f] = clock(c[f], f);
  }
  if (c.theme != null) patch.theme = oneOf(c.theme as string, themes, "theme");
  if (c.display_name != null) patch.display_name = text(c.display_name, "display_name", 40);
  if (c.main_block != null) {
    const b = c.main_block as Row;
    if (!Array.isArray(b.days) || b.days.length === 0) fail("main_block.days: co najmniej jeden dzień.");
    const days = [...new Set((b.days as unknown[]).map((d) => int(d, "main_block.days", 1, 7)))].sort();
    const from = clock(b.from, "main_block.from");
    const to = clock(b.to, "main_block.to");
    if (from >= to) fail("main_block: from musi być przed to.");
    patch.main_block = { label: text(b.label, "main_block.label", 40), days, from, to };
  }
  if (Object.keys(patch).length === 0) fail("changes: nic do zmiany.");
  await ctx.db.update("profiles", patch, { eq: { id: ctx.userId } });
  return { result: { changed: Object.keys(patch) }, tables: ["profiles"], undoIds: [] };
};

// --- search and day overview ---------------------------------------------------------

handlers.search = async (a, ctx) => {
  const query = text(a.query, "query", 100);
  let tables: string[] | null = null;
  if (a.tables != null) {
    if (!Array.isArray(a.tables)) fail("tables: lista albo null.");
    tables = [...new Set((a.tables as unknown[]).map((t) => oneOf(t as string, searchTables, "tables")))];
  }
  const rows = (await ctx.db.rpc("search_records", { query, tables })) as Row[] | null;
  const hits = (rows ?? []).map(({ score: _score, ...hit }) => hit);
  return { result: { hits, ...(hits.length ? {} : { note: "Nic nie znaleziono." }) }, tables: [], undoIds: [] };
};

/** Monday of the week containing `date`. */
const weekStart = (date: string) => addDays(date, 1 - weekday(date));

/** Clock ranges of the day windows (`due_window`) for planning (10.5),
 *  from the profile: day start, evening start, quiet hours, main block. */
export function dayWindows(
  profile: Row,
  mainBlock: { from: string; to: string } | null,
): Record<string, string> {
  const start = hhmm(profile.day_start ?? "08:00");
  const evening = hhmm(profile.evening_start ?? "19:30");
  const night = hhmm(profile.quiet_from ?? "22:30");
  const noon = start < "12:00" ? "12:00" : start;
  const out: Record<string, string> = {
    morning: `${start}–${noon}`,
    afternoon: `${noon}–${evening}`,
    evening: `${evening}–${night}`,
  };
  if (mainBlock) {
    out.before_main = `${start}–${mainBlock.from}`;
    out.after_main = `${mainBlock.to}–${evening}`;
  }
  return out;
}

handlers.get_day_overview = async (a, ctx) => {
  const date = day(a.date, "date", ctx.today);
  const isToday = date === ctx.today;

  const openItems = await ctx.db.select("items", { isNull: ["done_at", "deleted_at"] });
  const tasks = openItems
    .filter((i) => i.due_date != null && (isToday ? (i.due_date as string) <= date : i.due_date === date))
    .sort((x, y) => String(x.due_time ?? "99").localeCompare(String(y.due_time ?? "99")))
    .slice(0, 30)
    .map((i) => ({
      id: i.id,
      title: i.title,
      kind: i.kind,
      due_date: i.due_date,
      due_time: i.due_time ? hhmm(i.due_time) : null,
      due_window: i.due_window,
      estimated_min: i.estimated_min,
      priority: i.priority,
    }));

  const routines = (await ctx.db.select("routines", { eq: { active: true }, isNull: ["deleted_at"] }));
  const logs = routines.length
    ? await ctx.db.select("routine_logs", { in: { column: "routine_id", values: routines.map((r) => r.id) } })
    : [];
  const routineList = [];
  for (const r of routines) {
    const done = logs.some((l) => l.routine_id === r.id && l.done_on === date);
    let due = false;
    let note: string | undefined;
    if (r.schedule_kind === "fixed") {
      try {
        due = (r.starts_on as string) <= date && occursOn(parseRRule(r.rrule as string), r.starts_on as string, date);
      } catch { /* a stored rule outside the subset is skipped */ }
    } else if (r.schedule_kind === "interval") {
      due = r.next_due_on != null && (r.next_due_on as string) <= date;
    } else {
      const from = weekStart(date);
      const count = logs.filter((l) => l.routine_id === r.id && (l.done_on as string) >= from && (l.done_on as string) <= addDays(from, 6)).length;
      due = count < (r.quota_count as number) || done;
      note = `${count} z ${r.quota_count} w tym tygodniu`;
    }
    if (due || done) {
      routineList.push({
        id: r.id,
        title: r.title,
        time: routineTime(r.time_of_day as string | null, ctx.profile),
        done,
        is_bare_minimum: r.is_bare_minimum,
        ...(note ? { note } : {}),
      });
    }
  }

  const events = (await ctx.db.select("events", { isNull: ["deleted_at"] }))
    .filter((e) => nextEventDate(e.date as string, e.yearly === true, date) === date)
    .map((e) => ({ id: e.id, title: e.title, time: e.time ? hhmm(e.time) : null, yearly: e.yearly }));

  const mb = ctx.profile.main_block as { label: string; days: number[]; from: string; to: string } | null;
  const mainBlock = mb && mb.days?.includes(weekday(date)) ? mb : null;

  const facts = (await ctx.db.select("memory_facts", {}, { order: { column: "updated_at", ascending: false }, limit: 50 }))
    .map((f) => ({ id: f.id, fact: f.fact }));

  return {
    result: {
      date,
      weekday: weekday(date),
      main_block: mainBlock,
      windows: dayWindows(ctx.profile, mainBlock),
      tasks,
      routines: routineList,
      events,
      // Classes and meetings from the phone's calendar, when the app sent them.
      ...(ctx.calendar
        ? {
          calendar: ctx.calendar
            .filter((c) => c.date === date)
            .sort((x, y) => (x.start ?? "").localeCompare(y.start ?? ""))
            .map((c) => ({ title: c.title, start: c.start, end: c.end })),
        }
        : {}),
      facts,
    },
    tables: [],
    undoIds: [],
  };
};

// --- confirmations (10.2, 8.5): archive_tile and delete_records > 5 ---------------------

/** Polish plural: 1 rzecz, 2–4 rzeczy, 5+ rzeczy (with 12–14 as 5+). */
export function plural(n: number, one: string, few: string, many: string): string {
  if (n === 1) return one;
  const d = n % 10, t = n % 100;
  return d >= 2 && d <= 4 && (t < 12 || t > 14) ? few : many;
}

const recordNouns: Record<string, [string, string, string]> = {
  items: ["rzecz", "rzeczy", "rzeczy"],
  routines: ["rutynę", "rutyny", "rutyn"],
  events: ["wydarzenie", "wydarzenia", "wydarzeń"],
  metric_entries: ["pomiar", "pomiary", "pomiarów"],
};

/** Tiles every account has (9.2); they cannot be archived. */
const fixedTiles = new Set(["today", "bare_minimum"]);

const waiting = (question: string) => ({
  status: "confirmation_required",
  note: `Użytkownik zobaczy pytanie „${question}” z przyciskami. Nic jeszcze nie zrobiono; nie mów, że zrobione.`,
});

handlers.archive_tile = async (a, ctx) => {
  const [tile] = await owned(ctx, "tiles", [id(a.tile_id, "tile_id")]);
  if (fixedTiles.has(tile.key as string)) fail("Tego kafelka nie można schować.");
  if (tile.state === "archived") fail("Ten kafelek jest już schowany.");
  const reason = text(a.reason, "reason", 200);
  const question = `Schować kafelek „${tile.title}”?`;
  return {
    result: waiting(question),
    tables: [],
    undoIds: [],
    confirm: { token: crypto.randomUUID(), question, action: { tool: "archive_tile", tile_id: tile.id, reason } },
  };
};

/** Soft delete (8.6); returns ids that were actually deleted now. */
async function softDelete(ctx: ToolCtx, table: string, list: string[]): Promise<string[]> {
  const rows = await ctx.db.update(table, { deleted_at: ctx.now.toISOString() }, {
    in: { column: "id", values: list },
    isNull: ["deleted_at"],
  });
  const done = rows.map((r) => r.id as string);
  if (table === "events" && done.length) {
    // Unsent server reminders of deleted events would still arrive.
    await ctx.admin.delete("reminders", {
      eq: { user_id: ctx.userId, source_type: "event" },
      in: { column: "source_id", values: done },
      isNull: ["sent_at"],
    });
  }
  return done;
}

const deletedTables = (table: string) => (table === "events" ? [table, "reminders"] : [table]);

handlers.delete_records = async (a, ctx) => {
  const table = oneOf(a.table as string, deletableTables, "table");
  const list = ids(a.ids, "ids", 100);
  const rows = await owned(ctx, table, list);
  if (rows.length > 5) {
    const [one, few, many] = recordNouns[table];
    const question = `Usunąć ${rows.length} ${plural(rows.length, one, few, many)}?`;
    return {
      result: waiting(question),
      tables: [],
      undoIds: [],
      confirm: { token: crypto.randomUUID(), question, action: { tool: "delete_records", table, ids: list } },
    };
  }
  const done = await softDelete(ctx, table, list);
  return { result: { deleted: done.length }, tables: deletedTables(table), undoIds: done };
};

/** Runs a confirmed action, checking ownership again (the data may have changed). */
async function runConfirmed(action: Row, ctx: ToolCtx): Promise<ToolOutcome> {
  try {
    if (action.tool === "archive_tile") {
      const [tile] = await owned(ctx, "tiles", [id(action.tile_id, "tile_id")]);
      await ctx.db.update("tiles", { state: "archived" }, { eq: { id: tile.id } });
      return { ok: true, result: { tile_id: tile.id, archived: true }, tables: ["tiles"], undoIds: [tile.id as string] };
    }
    if (action.tool === "delete_records") {
      const table = oneOf(action.table as string, deletableTables, "table");
      // Rows deleted in the meantime are simply skipped.
      const done = await softDelete(ctx, table, ids(action.ids, "ids", 100));
      return { ok: true, result: { deleted: done.length }, tables: deletedTables(table), undoIds: done };
    }
    return { ok: false, error: "Nieznane działanie." };
  } catch (e) {
    if (e instanceof ToolInputError) return { ok: false, error: e.message };
    console.error(`confirmed action failed: ${e instanceof Error ? e.name : "error"}`);
    return { ok: false, error: "Nie udało się (błąd serwera)." };
  }
}

/** How long a confirmation button works. */
export const confirmTtlMs = 24 * 3600_000;

const expiredButton = { ok: false as const, error: "Ten przycisk już nie działa." };

/**
 * Handles `confirm: {token, accept}` from the app. The pending action lives
 * in `meta.confirm` of the assistant message that asked; it runs at most
 * once, and only after the user tapped "accept".
 */
export async function resolveConfirm(token: unknown, accept: boolean, ctx: ToolCtx): Promise<ToolOutcome> {
  if (typeof token !== "string" || !uuidRe.test(token)) return expiredButton;
  const [msg] = await ctx.db.select("messages", { eq: { "meta->confirm->>token": token.toLowerCase() } });
  if (!msg) return expiredButton;
  const meta = (msg.meta ?? {}) as Row;
  const pending = meta.confirm as (PendingConfirm & { created_at?: string; used_at?: string }) | undefined;
  const fresh = pending?.created_at && ctx.now.getTime() - Date.parse(pending.created_at) <= confirmTtlMs;
  if (!pending || pending.used_at || !fresh) return expiredButton;
  // Mark it used first: a second tap must not run the action again.
  await ctx.db.update("messages", {
    meta: { ...meta, confirm: { ...pending, used_at: ctx.now.toISOString(), accepted: accept } },
  }, { eq: { id: msg.id } });
  if (!accept) return { ok: true, result: { kept: true }, tables: [], undoIds: [] };
  return await runConfirmed(pending.action, ctx);
}

/** What the chat stores in `messages.meta.confirm` for a pending action. */
export function confirmMeta(c: PendingConfirm, now: Date): Row {
  return { token: c.token, question: c.question, action: c.action, created_at: now.toISOString() };
}
