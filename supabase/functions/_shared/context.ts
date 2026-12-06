// The changing part of every chat request (spec 10.3): profile and local
// time, a 14-day calendar, tiles as one-liners, today's open items, active
// routines, events for 14 days, metrics, memory facts and support lines.
// Plus the last 20 messages as the conversation history.
// Kept short on purpose: it is sent with every request.

import type { Db, Row } from "./db.ts";
import { metricSummary } from "./forecast.ts";
import type { Msg } from "./llm_provider.ts";
import { countryFor, supportLines } from "./prompts.ts";
import { addDays, localDay, weekday } from "./schedule.ts";
import { nextEventDate, routineTime } from "./tools.ts";

const weekdays = ["", "pon", "wt", "śr", "czw", "pt", "sob", "nd"];
const weekdaysLong = ["", "poniedziałek", "wtorek", "środa", "czwartek", "piątek", "sobota", "niedziela"];

const hhmm = (t: unknown) => String(t ?? "").slice(0, 5);

/** The user's day (after day_rollover) for `now`. */
export function userToday(profile: Row, now: Date): string {
  return localDay(now, (profile.timezone as string) ?? "Europe/Warsaw", hhmm(profile.day_rollover ?? "04:00"));
}

/** "- squat_kg: Przysiad (kg) · ostatnio 80 (2026-11-23) · prognoza 90 w 2026-12" */
function metricLine(m: Row, entries: Row[], profile: Row, today: string): string {
  const tz = (profile.timezone as string) ?? "Europe/Warsaw";
  const rollover = hhmm(profile.day_rollover ?? "04:00");
  const own = entries.filter((e) => e.metric_id === m.id)
    .map((e) => ({ day: localDay(new Date(e.recorded_at as string), tz, rollover), value: Number(e.value) }));
  const s = metricSummary(m, own, today) as {
    last?: { value: number; date: string };
    forecast?: { value: number; month: string };
  };
  return [
    `- ${m.key}: ${m.label}${m.unit ? ` (${m.unit})` : ""}`,
    s.last ? `ostatnio ${s.last.value} (${s.last.date})` : null,
    s.forecast ? `prognoza ${s.forecast.value} w ${s.forecast.month}` : null,
  ].filter(Boolean).join(" · ");
}

/** "## Spiżarnia": what is in stock (soonest running out marked) and the
 *  user's staples (bought 3+ times) that are gone or running out (10.5). */
function pantryLines(pantry: Row[], now: Date): string[] {
  if (!pantry.length) return [];
  const runningOut = (p: Row) => p.estimated_gone_at != null && Date.parse(String(p.estimated_gone_at)) <= now.getTime();
  const inStock = pantry.filter((p) => p.status === "in_stock");
  const staples = pantry.filter((p) => (p.times_added as number) >= 3 && (p.status === "gone" || runningOut(p)));
  return [
    "## Spiżarnia",
    `na stanie: ${
      inStock.length
        ? inStock.slice(0, 40).map((p) => `${p.name}${p.quantity ? ` (${p.quantity})` : ""}${runningOut(p) ? " – pewnie się kończy" : ""}`).join(", ")
        : "nic"
    }`,
    `stałe do kupienia: ${staples.length ? staples.slice(0, 15).map((p) => p.name).join(", ") : "brak"}`,
    "",
  ];
}

function localClock(now: Date, tz: string): string {
  return new Intl.DateTimeFormat("pl-PL", { timeZone: tz, hour: "2-digit", minute: "2-digit", hourCycle: "h23" })
    .format(now);
}

/** "2026-11-30 pon (dziś), 2026-12-01 wt (jutro), …" — the model must not count dates itself. */
export function calendar(today: string, days = 14): string {
  return Array.from({ length: days }, (_, i) => {
    const d = addDays(today, i);
    const tag = i === 0 ? " (dziś)" : i === 1 ? " (jutro)" : "";
    return `${d} ${weekdays[weekday(d)]}${tag}`;
  }).join(", ");
}

function blockSummary(b: Row): string {
  const s = b.source as Row | undefined;
  if (!s) return b.type as string;
  const params = [s.scope, s.item_kind, s.key, s.filter].filter((x) => x != null).join(" ");
  return `${b.type}(${s.kind}${params ? " " + params : ""})`;
}

/** One line per tile: id, key, title, state and what it shows (10.3). */
export function tileLine(t: Row, now: Date): string {
  const blocks = ((t.blocks as Row[]) ?? []).map(blockSummary).join(", ") || "brak klocków";
  const flags = [t.state, t.size, t.pinned !== "none" ? `przypięty ${t.pinned}` : null].filter(Boolean).join(", ");
  const valid = t.status_text && (!t.status_valid_until || Date.parse(t.status_valid_until as string) > now.getTime());
  const status = valid ? ` · status: ${t.status_text}` : "";
  return `- ${t.id} key=${t.key} „${t.title}” [${flags}] ${blocks}${status}`;
}

function routineLine(r: Row, profile: Row, doneToday: boolean): string {
  const sched = r.schedule_kind === "fixed"
    ? `fixed ${r.rrule}`
    : r.schedule_kind === "interval"
    ? `co ${r.interval_days} dni`
    : `${r.quota_count}× w tygodniu`;
  const time = routineTime(r.time_of_day as string | null, profile);
  const parts = [
    sched,
    time ? `godz. ${time}` : null,
    r.next_due_on ? `następny ${r.next_due_on}` : null,
    r.is_bare_minimum ? "bare minimum" : null,
    r.tile_id ? `kafelek ${r.tile_id}` : null,
    doneToday ? "zrobione dziś" : null,
  ].filter(Boolean);
  return `- ${r.id} „${r.title}” (${parts.join(", ")})`;
}

export interface ChatContext {
  /** Text block placed after the cached system prompt. */
  context: string;
  /** Last messages, oldest first. */
  history: Msg[];
  today: string;
}

export async function buildContext(db: Db, profile: Row, now: Date): Promise<ChatContext> {
  const tz = (profile.timezone as string) ?? "Europe/Warsaw";
  const today = userToday(profile, now);
  const in14 = addDays(today, 13);

  const [tiles, items, routines, logs, events, metrics, entries, pantry, facts, messages] = await Promise.all([
    db.select("tiles", {}, { order: { column: "position", ascending: true } }),
    db.select("items", { isNull: ["done_at", "deleted_at"] }, { order: { column: "due_date", ascending: true } }),
    db.select("routines", { eq: { active: true }, isNull: ["deleted_at"] }),
    db.select("routine_logs", { eq: { done_on: today } }),
    db.select("events", { isNull: ["deleted_at"] }),
    db.select("metrics", {}),
    db.select("metric_entries", {
      isNull: ["deleted_at"],
      gte: { recorded_at: new Date(now.getTime() - 57 * 86_400_000).toISOString() },
    }, { order: { column: "recorded_at", ascending: true } }),
    db.select("pantry_items", {}, { order: { column: "name", ascending: true }, limit: 200 }),
    db.select("memory_facts", {}, { order: { column: "updated_at", ascending: false }, limit: 50 }),
    db.select("messages", { in: { column: "channel", values: ["chat", "onboarding", "digest"] } }, {
      order: { column: "created_at", ascending: false },
      limit: 20,
    }),
  ]);

  const open = items.filter((i) => i.due_date != null && (i.due_date as string) <= today).slice(0, 30);
  const doneToday = new Set(logs.map((l) => l.routine_id));
  const upcoming = events
    .map((e) => ({ e, next: nextEventDate(e.date as string, e.yearly === true, today) }))
    .filter((x) => x.next && x.next <= in14)
    .sort((a, b) => a.next!.localeCompare(b.next!));
  const mb = profile.main_block as { label: string; days: number[]; from: string; to: string } | null;

  const lines: string[] = [
    "## Użytkownik",
    `imię: ${profile.display_name ?? "nie podano"} · język: ${profile.locale ?? "pl"} · strefa: ${tz}`,
    `teraz: ${weekdaysLong[weekday(today)]} ${today}, ${localClock(now, tz)} (doba zaczyna się o ${hhmm(profile.day_rollover ?? "04:00")})`,
    `pobudka ${hhmm(profile.day_start)}, wieczór od ${hhmm(profile.evening_start)}, podsumowanie ${hhmm(profile.evening_digest_at)}, cisza nocna ${hhmm(profile.quiet_from)}–${hhmm(profile.quiet_to)}`,
    `główny blok dnia: ${mb ? `${mb.label}, dni ${mb.days.map((d) => weekdays[d]).join(" ")}, ${mb.from}–${mb.to}` : "brak"}`,
    "",
    "## Kalendarz (14 dni)",
    calendar(today),
    "",
    "## Kafelki",
    ...(tiles.filter((t) => t.state !== "archived").map((t) => tileLine(t, now))),
    ...(tiles.some((t) => t.state === "archived")
      ? [`schowane: ${tiles.filter((t) => t.state === "archived").map((t) => `${t.id} key=${t.key} „${t.title}”`).join("; ")}`]
      : []),
    "",
    "## Otwarte na dziś",
    ...(open.length
      ? open.map((i) => {
        const when = [i.due_date !== today ? `od ${i.due_date}` : null, i.due_time ? hhmm(i.due_time) : null, i.due_window]
          .filter(Boolean).join(" ");
        return `- ${i.id} „${i.title}” (${i.kind}${when ? ", " + when : ""}${i.tile_id ? `, kafelek ${i.tile_id}` : ""})`;
      })
      : ["brak"]),
    "",
    "## Rutyny",
    ...(routines.length ? routines.map((r) => routineLine(r, profile, doneToday.has(r.id))) : ["brak"]),
    "",
    "## Wydarzenia (14 dni)",
    ...(upcoming.length
      ? upcoming.map(({ e, next }) => `- ${e.id} „${e.title}” ${next}${e.time ? " " + hhmm(e.time) : ""}${e.yearly ? " (co roku)" : ""}`)
      : ["brak"]),
    "",
    "## Metryki",
    ...(metrics.length ? metrics.map((m) => metricLine(m, entries, profile, today)) : ["brak"]),
    "",
    ...pantryLines(pantry, now),
    "## Zapamiętane fakty",
    ...(facts.length ? facts.map((f) => `- ${f.id} ${f.fact}`) : ["brak"]),
    "",
    "## Numery wsparcia",
    ...supportLines[countryFor(profile.locale as string)].map((l) => `- ${l}`),
  ];

  const history = normalizeHistory(
    messages.reverse().map((m) => {
      // Tool traces (10.3) live in meta, so the app does not show them; the model sees them.
      const traces = ((m.meta as Row | null)?.traces as string[] | undefined) ?? [];
      return { role: m.role as "user" | "assistant", text: [m.content as string, ...traces].join("\n") };
    }),
  );
  return { context: lines.join("\n"), history, today };
}

/**
 * Turns stored messages into a valid conversation: it starts with the user
 * (an evening digest may come first) and roles alternate (same-role
 * neighbours are joined).
 */
export function normalizeHistory(list: { role: "user" | "assistant"; text: string }[]): Msg[] {
  const out: { role: "user" | "assistant"; texts: string[] }[] = [];
  for (const m of list) {
    const last = out[out.length - 1];
    if (last && last.role === m.role) last.texts.push(m.text);
    else out.push({ role: m.role, texts: [m.text] });
  }
  if (out[0]?.role === "assistant") out.unshift({ role: "user", texts: ["(początek zapisanej rozmowy)"] });
  return out.map((m) => ({ role: m.role, parts: [{ type: "text", text: m.texts.join("\n\n") }] }));
}
