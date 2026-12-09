// Routine schedules (spec 9.1). Same algorithm and the same test vectors
// (schedule_vectors.json) as the app's lib/schedule.
//
// Dates are calendar days ("YYYY-MM-DD") in the user's time zone; rules
// are evaluated on days, so daylight saving time only matters when turning
// an instant into the user's day (localDay) or a local time into an
// instant (zonedInstant).

export type Freq = "DAILY" | "WEEKLY" | "MONTHLY" | "YEARLY";
const WEEKDAYS = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"] as const;

export interface RRule {
  freq: Freq;
  interval: number;
  /** 1 = Monday … 7 = Sunday. */
  byDay: number[];
  /** 1..31 or -1..-31 (from the end of the month). */
  byMonthDay: number[];
}

export class RRuleError extends Error {}

/** Parses the allowed subset: FREQ, INTERVAL, BYDAY, BYMONTHDAY. */
export function parseRRule(text: string): RRule {
  const rule: RRule = { freq: "DAILY", interval: 1, byDay: [], byMonthDay: [] };
  let hasFreq = false;
  const seen = new Set<string>();
  for (const part of text.trim().replace(/^RRULE:/i, "").split(";")) {
    if (!part) continue;
    const [rawKey, value] = part.split("=");
    const key = rawKey?.toUpperCase();
    if (!key || value === undefined || value === "") throw new RRuleError(`bad part ${part}`);
    if (seen.has(key)) throw new RRuleError(`duplicate ${key}`);
    seen.add(key);
    switch (key) {
      case "FREQ":
        if (!["DAILY", "WEEKLY", "MONTHLY", "YEARLY"].includes(value.toUpperCase())) {
          throw new RRuleError(`FREQ ${value} not allowed`);
        }
        rule.freq = value.toUpperCase() as Freq;
        hasFreq = true;
        break;
      case "INTERVAL": {
        const n = Number(value);
        if (!Number.isInteger(n) || n < 1 || n > 366) throw new RRuleError("bad INTERVAL");
        rule.interval = n;
        break;
      }
      case "BYDAY":
        rule.byDay = value.split(",").map((d) => {
          const i = WEEKDAYS.indexOf(d.toUpperCase() as typeof WEEKDAYS[number]);
          // Prefixed days like 1MO are BYSETPOS-like and not allowed.
          if (i < 0) throw new RRuleError(`BYDAY ${d} not allowed`);
          return i + 1;
        });
        break;
      case "BYMONTHDAY":
        rule.byMonthDay = value.split(",").map((d) => {
          const n = Number(d);
          if (!Number.isInteger(n) || n === 0 || n < -31 || n > 31) {
            throw new RRuleError(`BYMONTHDAY ${d} not allowed`);
          }
          return n;
        });
        break;
      default:
        // COUNT, UNTIL, BYSETPOS and everything else (9.1).
        throw new RRuleError(`${key} not allowed`);
    }
  }
  if (!hasFreq) throw new RRuleError("FREQ required");
  if (rule.byMonthDay.length && (rule.freq === "DAILY" || rule.freq === "WEEKLY")) {
    throw new RRuleError("BYMONTHDAY needs MONTHLY or YEARLY");
  }
  return rule;
}

// ---- plain calendar-day arithmetic (UTC midnight, no time zone) ----

const DAY = 86_400_000;

export function toDays(date: string): number {
  const [y, m, d] = date.split("-").map(Number);
  return Date.UTC(y, m - 1, d) / DAY;
}

export function fromDays(days: number): string {
  return new Date(days * DAY).toISOString().slice(0, 10);
}

export function addDays(date: string, n: number): string {
  return fromDays(toDays(date) + n);
}

/** 1 = Monday … 7 = Sunday. */
export function weekday(date: string): number {
  return ((new Date(toDays(date) * DAY).getUTCDay() + 6) % 7) + 1;
}

function daysInMonth(y: number, m: number): number {
  return new Date(Date.UTC(y, m, 0)).getUTCDate();
}

/** Does the rule (starting on startsOn) fall on `date`? */
export function occursOn(rule: RRule, startsOn: string, date: string): boolean {
  if (toDays(date) < toDays(startsOn)) return false;
  const [sy, sm, sd] = startsOn.split("-").map(Number);
  const [y, m, d] = date.split("-").map(Number);
  const dayMatches = (days: number[]) => {
    const dim = daysInMonth(y, m);
    return days.some((n) => (n > 0 ? n : dim + 1 + n) === d);
  };
  // BYMONTHDAY picks the days; BYDAY then narrows them (Friday the 13th).
  const byDays = () =>
    (!rule.byMonthDay.length || dayMatches(rule.byMonthDay)) &&
    (!rule.byDay.length || rule.byDay.includes(weekday(date)));
  switch (rule.freq) {
    case "DAILY": {
      if (rule.byDay.length && !rule.byDay.includes(weekday(date))) return false;
      return (toDays(date) - toDays(startsOn)) % rule.interval === 0;
    }
    case "WEEKLY": {
      const days = rule.byDay.length ? rule.byDay : [weekday(startsOn)];
      if (!days.includes(weekday(date))) return false;
      const mondayOf = (s: string) => toDays(s) - (weekday(s) - 1);
      const weeks = (mondayOf(date) - mondayOf(startsOn)) / 7;
      return weeks % rule.interval === 0;
    }
    case "MONTHLY": {
      const months = (y - sy) * 12 + (m - sm);
      if (months % rule.interval !== 0) return false;
      if (rule.byMonthDay.length || rule.byDay.length) return byDays();
      return d === sd; // 31st: months without it are skipped (RFC 5545)
    }
    case "YEARLY": {
      if ((y - sy) % rule.interval !== 0) return false;
      // Without BYMONTH, BYMONTHDAY and BYDAY cover the whole year (RFC 5545).
      if (rule.byMonthDay.length || rule.byDay.length) return byDays();
      return m === sm && d === sd; // 29 Feb: only in leap years (RFC 5545)
    }
  }
}

/** First occurrence on or after `from` (searches up to ~8 years). */
export function nextOccurrence(rule: RRule, startsOn: string, from: string): string | null {
  let day = Math.max(toDays(from), toDays(startsOn));
  const limit = day + 366 * 8 * Math.max(1, rule.freq === "YEARLY" ? rule.interval : 1);
  for (; day <= limit; day++) {
    const date = fromDays(day);
    if (occursOn(rule, startsOn, date)) return date;
  }
  return null;
}

export interface RoutineSchedule {
  schedule_kind: "fixed" | "interval" | "quota";
  rrule?: string | null;
  starts_on: string;
  interval_days?: number | null;
}

/**
 * next_due_on (spec 9.1): fixed → next occurrence of the rule from today
 * (a missed one lapses); interval → last done + N days, or the start day
 * when never done (it may be in the past: it waits on today's list);
 * quota → no fixed day (null).
 */
export function nextDueOn(r: RoutineSchedule, today: string, lastDone?: string | null): string | null {
  switch (r.schedule_kind) {
    case "fixed": {
      const rule = parseRRule(r.rrule ?? "");
      const from = lastDone && toDays(lastDone) >= toDays(today) ? addDays(lastDone, 1) : today;
      return nextOccurrence(rule, r.starts_on, from);
    }
    case "interval":
      return lastDone ? addDays(lastDone, r.interval_days ?? 1) : r.starts_on;
    case "quota":
      return null;
  }
}

// ---- time zones ----

function zonedParts(instant: Date, tz: string) {
  const f = new Intl.DateTimeFormat("en-CA", {
    timeZone: tz, hourCycle: "h23",
    year: "numeric", month: "2-digit", day: "2-digit",
    hour: "2-digit", minute: "2-digit", second: "2-digit",
  });
  const p = Object.fromEntries(f.formatToParts(instant).map((x) => [x.type, x.value]));
  return { date: `${p.year}-${p.month}-${p.day}`, h: Number(p.hour), m: Number(p.minute), s: Number(p.second) };
}

/** The user's day for an instant: the day starts at `rollover` (04:00). */
export function localDay(instant: Date, tz: string, rollover = "04:00"): string {
  const { date, h, m } = zonedParts(instant, tz);
  const [rh, rm] = rollover.split(":").map(Number);
  return h * 60 + m < rh * 60 + rm ? addDays(date, -1) : date;
}

/**
 * Instant of a local date and time in `tz`. A time that does not exist
 * (spring-forward gap) moves forward by the gap; an ambiguous time
 * (fall-back) takes the earlier instant.
 */
export function zonedInstant(date: string, time: string, tz: string): Date {
  const [hh, mm] = time.split(":").map(Number);
  const wanted = toDays(date) * DAY + (hh * 60 + mm) * 60_000;
  const offsetAt = (t: number) => {
    const p = zonedParts(new Date(t), tz);
    return toDays(p.date) * DAY + (p.h * 3600 + p.m * 60 + p.s) * 1000 - t;
  };
  // Try the offsets valid shortly before and after; prefer the earlier hit.
  const candidates = [offsetAt(wanted - 12 * 3600_000), offsetAt(wanted + 12 * 3600_000)]
    .map((off) => wanted - off)
    .sort((a, b) => a - b);
  for (const t of candidates) {
    const p = zonedParts(new Date(t), tz);
    if (p.date === date && p.h === hh && p.m === mm) return new Date(t);
  }
  // In a gap: use the offset from before the gap, which lands after it.
  return new Date(wanted - offsetAt(wanted - 12 * 3600_000));
}
