// refresh_tiles (spec 10.4, 8.2): writes the AI texts of tiles (status,
// next_up, attention) and suggests an order. Called by the scheduler with
// the secret key, so every query filters by user_id explicitly.
// Numbers are computed here; the model only puts them into words, and its
// answer is checked again (ids from the input, 120 chars, known numbers).

import { hasAiConsent } from "../_shared/consent.ts";
import { userToday } from "../_shared/context.ts";
import type { Db, Row } from "../_shared/db.ts";
import { type LlmProvider, recordUsage } from "../_shared/llm_provider.ts";
import { refreshPrompt } from "../_shared/prompts.ts";
import { metricSummary } from "../_shared/forecast.ts";
import { addDays, localDay, occursOn, parseRRule, weekday, zonedInstant } from "../_shared/schedule.ts";
import { nextEventDate } from "../_shared/tools.ts";

export const refreshLimits = { usersPerRun: 20, statusMax: 120, inactiveDays: 7, retryMinutes: 15 };

export const refreshSchema = {
  type: "object",
  additionalProperties: false,
  properties: {
    tiles: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        properties: {
          tile_id: { type: "string" },
          status: { type: "string" },
          next_up: {
            anyOf: [
              { type: "null" },
              {
                type: "object",
                additionalProperties: false,
                properties: {
                  text: { type: "string" },
                  item_id: { type: ["string", "null"] },
                  routine_id: { type: ["string", "null"] },
                  duration_min: { type: ["integer", "null"] },
                },
                required: ["text", "item_id", "routine_id", "duration_min"],
              },
            ],
          },
          attention: { type: "string", enum: ["calm", "nudge", "urgent"] },
          suggested_rank: { type: ["integer", "null"] },
        },
        required: ["tile_id", "status", "next_up", "attention", "suggested_rank"],
      },
    },
  },
  required: ["tiles"],
};

export interface TileText {
  tile_id: string;
  status: string;
  next_up: { text: string; item_id: string | null; routine_id: string | null; duration_min: number | null } | null;
  attention: "calm" | "nudge" | "urgent";
  suggested_rank: number | null;
}

export interface RefreshDeps {
  admin: Db;
  provider: LlmProvider;
  now: () => Date;
}

const hhmm = (t: unknown, fallback: string) => String(t ?? fallback).slice(0, 5);
const iso = (d: Date) => d.toISOString();

/** Next planned refresh (10.4): day_start, 13:00 and 15 min before the digest, in the user's zone. */
export function nextRefreshAt(profile: Row, now: Date): Date {
  const tz = (profile.timezone as string) ?? "Europe/Warsaw";
  const [dh, dm] = hhmm(profile.evening_digest_at, "21:00").split(":").map(Number);
  const before = Math.max(dh * 60 + dm - 15, 0);
  const beforeDigest = `${String(Math.floor(before / 60)).padStart(2, "0")}:${String(before % 60).padStart(2, "0")}`;
  const times = [hhmm(profile.day_start, "08:00"), "13:00", beforeDigest].sort();
  const localToday = userToday({ timezone: tz, day_rollover: "00:00" }, now);
  for (const day of [localToday, addDays(localToday, 1)]) {
    for (const t of times) {
      const at = zonedInstant(day, t, tz);
      if (at > now) return at;
    }
  }
  return zonedInstant(addDays(localToday, 2), times[0], tz);
}

/** End of the user's current day (the next day_rollover): status_valid_until. */
export function endOfUserDay(profile: Row, now: Date): Date {
  const today = userToday(profile, now);
  return zonedInstant(addDays(today, 1), hhmm(profile.day_rollover, "04:00"), (profile.timezone as string) ?? "Europe/Warsaw");
}

interface UserData {
  items: Row[];
  routines: Row[];
  logs: Row[];
  events: Row[];
  /** Live metrics and their entries with `day` (user day), oldest first. */
  metrics?: Row[];
  metricEntries?: Row[];
  /** In-stock pantry items with `running_out` (estimate passed), computed by code. */
  pantry?: Row[];
}

function routineDueToday(r: Row, logs: Row[], today: string): boolean {
  if (r.schedule_kind === "fixed") {
    try {
      return (r.starts_on as string) <= today && occursOn(parseRRule(r.rrule as string), r.starts_on as string, today);
    } catch {
      return false;
    }
  }
  if (r.schedule_kind === "interval") return r.next_due_on != null && (r.next_due_on as string) <= today;
  const monday = addDays(today, 1 - weekday(today));
  const done = logs.filter((l) => l.routine_id === r.id && (l.done_on as string) >= monday).length;
  return done < (r.quota_count as number);
}

/** Metric entries with the user day they belong to (day_rollover, zone). */
export function withUserDays(entries: Row[], profile: Row): Row[] {
  const tz = (profile.timezone as string) ?? "Europe/Warsaw";
  const rollover = String(profile.day_rollover ?? "04:00").slice(0, 5);
  return entries.map((e) => ({ ...e, day: localDay(new Date(e.recorded_at as string), tz, rollover) }));
}

/** What one tile shows, computed by code from its block sources (4.2). */
export function tileInput(tile: Row, d: UserData, today: string): Row {
  const items = new Map<string, Row>();
  const routines = new Map<string, Row>();
  const events = new Map<string, Row>();
  const metrics = new Map<string, Row>();
  let hasPantry = false;
  const doneToday = (r: Row) => d.logs.some((l) => l.routine_id === r.id && l.done_on === today);
  for (const b of (tile.blocks as Row[]) ?? []) {
    const s = b.source as Row | undefined;
    if (!s) continue;
    if (s.kind === "today") {
      d.items.filter((i) => i.due_date != null && (i.due_date as string) <= today).forEach((i) => items.set(i.id as string, i));
      d.routines.filter((r) => routineDueToday(r, d.logs, today) || doneToday(r)).forEach((r) => routines.set(r.id as string, r));
    }
    if (s.kind === "items") {
      d.items.filter((i) =>
        (s.scope === "tile" ? i.tile_id === tile.id : s.scope === "backlog" ? i.due_date == null : i.due_date != null && (i.due_date as string) <= today) &&
        (s.item_kind == null || i.kind === s.item_kind)
      ).forEach((i) => items.set(i.id as string, i));
    }
    if (s.kind === "routines") {
      d.routines.filter((r) =>
        s.scope === "tile" ? r.tile_id === tile.id : s.scope === "bare_minimum" ? r.is_bare_minimum === true : routineDueToday(r, d.logs, today)
      ).forEach((r) => routines.set(r.id as string, r));
    }
    if (s.kind === "events") {
      d.events.filter((e) => s.scope === "all" || e.tile_id === tile.id).forEach((e) => events.set(e.id as string, e));
    }
    if (s.kind === "pantry") hasPantry = true;
    if (s.kind === "metric" && !metrics.has(s.key as string)) {
      const m = (d.metrics ?? []).find((x) => x.key === s.key);
      if (m) {
        const entries = (d.metricEntries ?? []).filter((e) => e.metric_id === m.id)
          .map((e) => ({ day: e.day as string, value: Number(e.value) }));
        metrics.set(s.key as string, metricSummary(m, entries, today, (s.agg as string) ?? "max"));
      }
    }
  }
  const open = [...items.values()].filter((i) => i.done_at == null);
  const doneItems = [...items.values()].filter((i) => i.done_at != null && String(i.done_at).slice(0, 10) >= addDays(today, -1));
  const upcoming = [...events.values()]
    .map((e) => ({ e, next: nextEventDate(e.date as string, e.yearly === true, today) }))
    .filter((x) => x.next)
    .sort((a, b) => a.next!.localeCompare(b.next!))
    .slice(0, 5);
  const daysBetween = (a: string, b: string) => Math.round((Date.parse(b) - Date.parse(a)) / 86_400_000);
  return {
    tile_id: tile.id,
    key: tile.key,
    title: tile.title,
    can_rank: tile.pinned === "none" && tile.user_positioned !== true,
    open_items: open.slice(0, 10).map((i) => ({
      id: i.id, title: i.title, ...(i.due_date ? { due_date: i.due_date } : {}), ...(i.estimated_min ? { estimated_min: i.estimated_min } : {}),
      // An idea whose time to come back has come (10.5).
      ...(i.kind === "idea" && i.resurface_at != null && String(i.resurface_at).slice(0, 10) <= today ? { resurface: true } : {}),
    })),
    open_count: open.length,
    done_recently: doneItems.length,
    routines: [...routines.values()].slice(0, 10).map((r) => ({
      id: r.id, title: r.title, done_today: doneToday(r), due_today: routineDueToday(r, d.logs, today),
    })),
    events: upcoming.map(({ e, next }) => ({ id: e.id, title: e.title, date: next, days_left: daysBetween(today, next!) })),
    ...(metrics.size ? { metrics: [...metrics.values()] } : {}),
    ...(hasPantry
      ? {
        pantry: {
          // "Pewnie się kończy": a stock estimate, never food safety (10.5).
          probably_running_out: (d.pantry ?? []).filter((p) => p.running_out).slice(0, 8).map((p) => p.name),
          in_stock_count: (d.pantry ?? []).length,
        },
      }
      : {}),
  };
}

/** Numbers the text may mention: every number in the input, not counting ids. */
export function allowedNumbers(input: unknown): Set<string> {
  const out = new Set<string>();
  const walk = (v: unknown, key: string) => {
    if (key === "id" || key.endsWith("_id")) return;
    if (typeof v === "number") out.add(String(v));
    else if (typeof v === "string") for (const m of v.matchAll(/\d+/g)) out.add(String(Number(m[0])));
    else if (Array.isArray(v)) v.forEach((x) => walk(x, key));
    else if (v && typeof v === "object") for (const [k, x] of Object.entries(v)) walk(x, k);
  };
  walk(input, "");
  return out;
}

/** The model's text for one tile, or null when it must be rejected (10.4). */
export function checkText(t: TileText, sent: Row, allowed: Set<string>): TileText | null {
  const itemIds = new Set(((sent.open_items as Row[]) ?? []).map((i) => i.id));
  const routineIds = new Set(((sent.routines as Row[]) ?? []).map((r) => r.id));
  if (!["calm", "nudge", "urgent"].includes(t.attention)) return null;
  let status = String(t.status ?? "").trim().replace(/\s+/g, " ");
  if (status.length > refreshLimits.statusMax) status = status.slice(0, refreshLimits.statusMax - 1).trimEnd() + "…";
  let next = t.next_up;
  if (next) {
    if (next.item_id && !itemIds.has(next.item_id)) return null;
    if (next.routine_id && !routineIds.has(next.routine_id)) return null;
    next = { ...next, text: String(next.text ?? "").trim().slice(0, 80) };
    if (!next.text) next = null;
  }
  const texts = [status, next?.text ?? "", next?.duration_min != null ? String(next.duration_min) : ""].join(" ");
  for (const m of texts.matchAll(/\d+/g)) {
    if (!allowed.has(String(Number(m[0])))) return null;
  }
  return { ...t, status, next_up: next };
}

/** Display order of tiles (4.5): pinned top, by position, sleeping, pinned bottom. */
function displayOrder(tiles: Row[]): Row[] {
  const group = (t: Row) => (t.pinned === "top" ? 0 : t.pinned === "bottom" ? 3 : t.state === "sleeping" ? 2 : 1);
  return [...tiles].sort((a, b) => group(a) - group(b) || (a.position as number) - (b.position as number));
}

export async function runRefresh(deps: RefreshDeps): Promise<{ users: number; tiles: number; rejected: number }> {
  const now = deps.now();
  const { admin } = deps;
  const dueTiles = await admin.select("tiles", { lte: { refresh_after: iso(now) } }, { limit: 500 });
  const planned = await admin.select("profiles", { lte: { next_refresh_at: iso(now) } }, {
    limit: refreshLimits.usersPerRun,
  });
  const users = [...new Set([...planned.map((p) => p.id as string), ...dueTiles.map((t) => t.user_id as string)])]
    .slice(0, refreshLimits.usersPerRun);
  const stats = { users: users.length, tiles: 0, rejected: 0 };
  for (const userId of users) {
    try {
      const r = await refreshUser(deps, userId, now);
      stats.tiles += r.tiles;
      stats.rejected += r.rejected;
    } catch (e) {
      console.error(`refresh failed: ${(e as Error)?.name ?? typeof e}`);
      // Try again later, not every minute.
      const later = iso(new Date(now.getTime() + refreshLimits.retryMinutes * 60_000));
      await admin.update("tiles", { refresh_after: later }, { eq: { user_id: userId }, lte: { refresh_after: iso(now) } });
      await admin.update("profiles", { next_refresh_at: later }, { eq: { id: userId } });
    }
  }
  return stats;
}

async function refreshUser(deps: RefreshDeps, userId: string, now: Date) {
  const { admin } = deps;
  const [profile] = await admin.select("profiles", { eq: { id: userId } });
  const done = async () => {
    await admin.update("tiles", { refresh_after: null }, { eq: { user_id: userId }, lte: { refresh_after: iso(now) } });
    await admin.update("profiles", { next_refresh_at: iso(nextRefreshAt(profile, now)) }, { eq: { id: userId } });
  };
  const lastSeen = profile.last_seen_at ? Date.parse(profile.last_seen_at as string) : null;
  const inactive = lastSeen !== null && now.getTime() - lastSeen > refreshLimits.inactiveDays * 86_400_000;
  if (!hasAiConsent(profile) || inactive) {
    await done();
    return { tiles: 0, rejected: 0 };
  }

  const today = userToday(profile, now);
  const [tiles, items, routines, logs, events, metrics, entries, pantryRows] = await Promise.all([
    admin.select("tiles", { eq: { user_id: userId, state: "active" } }),
    admin.select("items", { eq: { user_id: userId }, isNull: ["deleted_at"] }),
    admin.select("routines", { eq: { user_id: userId, active: true }, isNull: ["deleted_at"] }),
    admin.select("routine_logs", { eq: { user_id: userId }, gte: { done_on: addDays(today, -7) } }),
    admin.select("events", { eq: { user_id: userId }, isNull: ["deleted_at"] }),
    admin.select("metrics", { eq: { user_id: userId } }),
    admin.select("metric_entries", {
      eq: { user_id: userId },
      isNull: ["deleted_at"],
      gte: { recorded_at: iso(new Date(now.getTime() - 57 * 86_400_000)) },
    }, { order: { column: "recorded_at", ascending: true } }),
    admin.select("pantry_items", { eq: { user_id: userId, status: "in_stock" } }),
  ]);
  const metricEntries = withUserDays(entries, profile);
  const pantry = pantryRows.map((p) => ({
    ...p,
    running_out: p.estimated_gone_at != null && Date.parse(String(p.estimated_gone_at)) <= now.getTime(),
  }));
  const data = { items, routines, logs, events, metrics, metricEntries, pantry };
  const sent = new Map(tiles.map((t) => [t.id as string, tileInput(t, data, today)]));
  const input = { today, weekday: weekday(today), name: profile.display_name ?? null, tiles: [...sent.values()] };

  const res = await deps.provider.generateStructured<{ tiles: TileText[] }>({
    tier: "fast",
    system: refreshPrompt,
    input: JSON.stringify(input),
    schema: refreshSchema,
    maxTokens: 4096,
  });
  await recordUsage({
    rpc: async (fn, args) => {
      try {
        await admin.rpc(fn, args);
        return { error: null };
      } catch (e) {
        return { error: e };
      }
    },
  }, userId, "refresh", res.model, res.usage);

  const allowed = allowedNumbers(input);
  const valid = new Map<string, TileText>();
  let rejected = 0;
  for (const t of res.data.tiles ?? []) {
    const s = sent.get(t.tile_id);
    const ok = s && !valid.has(t.tile_id) ? checkText(t, s, allowed) : null;
    if (ok) valid.set(t.tile_id, ok);
    else rejected++;
  }

  // A pantry tile with a passed estimate gets a nudge from code (10.5).
  for (const [id, v] of valid) {
    const p = sent.get(id)?.pantry as { probably_running_out: string[] } | undefined;
    if (p?.probably_running_out.length && v.attention === "calm") v.attention = "nudge";
  }

  // At most 1 urgent and 2 nudge tiles; the rest calm, in display order (4.2).
  // Tiles whose answer was rejected keep their old attention, so they count
  // too (and are lowered when over the cap).
  let urgent = 0, nudge = 0;
  const lowered = new Map<string, string>();
  for (const t of displayOrder(tiles)) {
    const v = valid.get(t.id as string);
    let a = v ? v.attention : String(t.attention ?? "calm");
    if (a === "urgent" && urgent++ >= 1) a = nudge < 2 ? "nudge" : "calm";
    if (a === "nudge" && nudge++ >= 2) a = "calm";
    if (v) v.attention = a as TileText["attention"];
    else if (a !== t.attention) lowered.set(t.id as string, a);
  }
  for (const [id, attention] of lowered) {
    await admin.update("tiles", { attention }, { eq: { id, user_id: userId } });
  }

  // suggested_rank only reorders tiles that are not pinned or placed by hand;
  // they share the positions they already hold (4.5).
  const rankable = tiles
    .filter((t) => t.pinned === "none" && t.user_positioned !== true && valid.get(t.id as string)?.suggested_rank != null)
    .sort((a, b) => (a.position as number) - (b.position as number));
  const slots = rankable.map((t) => t.position as number);
  const byRank = [...rankable].sort((a, b) =>
    valid.get(a.id as string)!.suggested_rank! - valid.get(b.id as string)!.suggested_rank! ||
    (a.position as number) - (b.position as number)
  );
  const newPosition = new Map(byRank.map((t, i) => [t.id as string, slots[i]]));

  const validUntil = iso(endOfUserDay(profile, now));
  for (const t of tiles) {
    const v = valid.get(t.id as string);
    if (!v) continue;
    const patch: Row = {
      status_text: v.status,
      next_up: v.next_up,
      attention: v.attention,
      status_valid_until: validUntil,
      generated_at: iso(now),
      refresh_after: null,
    };
    const pos = newPosition.get(t.id as string);
    if (pos !== undefined && pos !== t.position) patch.position = pos;
    await admin.update("tiles", patch, { eq: { id: t.id, user_id: userId } });
  }
  await done(); // tiles with rejected texts keep the old ones
  return { tiles: valid.size, rejected };
}
