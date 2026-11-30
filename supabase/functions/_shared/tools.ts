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
