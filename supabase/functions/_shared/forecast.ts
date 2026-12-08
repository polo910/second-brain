// Training forecast (spec 10.5): computed by code, never by the model.
// Linear regression over weekly buckets (Monday start) of the last 8 weeks;
// needs at least 5 entries spanning 14+ days; nothing when flat or falling.
// Same rules as app/lib/tiles/forecast.dart (shared vectors in
// forecast_vectors.json).

import { addDays, weekday } from "./schedule.ts";

export interface DayValue {
  day: string; // YYYY-MM-DD, user day
  value: number;
}

export interface Forecast {
  /** 4 weekly points after the last bucket. */
  points: DayValue[];
  /** The last point, for the model: "90 kg in December". */
  value: number;
  month: string; // YYYY-MM
}

const daysBetween = (a: string, b: string) => Math.round((Date.parse(b) - Date.parse(a)) / 86_400_000);

function aggregate(values: number[], agg: string): number {
  switch (agg) {
    case "max":
      return Math.max(...values);
    case "sum":
      return values.reduce((a, b) => a + b, 0);
    case "avg":
      return values.reduce((a, b) => a + b, 0) / values.length;
    default:
      return values[values.length - 1];
  }
}

/** [entries] in recording order; [today] is the user day. */
export function forecast(entries: DayValue[], today: string, agg: string): Forecast | null {
  const from = addDays(today, -55);
  const list = entries.filter((e) => e.day >= from && e.day <= today);
  if (list.length < 5) return null;
  const days = list.map((e) => e.day).sort();
  if (daysBetween(days[0], days[days.length - 1]) < 14) return null;

  const buckets = new Map<string, number[]>();
  for (const e of [...list].sort((a, b) => (a.day < b.day ? -1 : a.day > b.day ? 1 : 0))) {
    const week = addDays(e.day, 1 - weekday(e.day));
    buckets.set(week, [...(buckets.get(week) ?? []), e.value]);
  }
  const points = [...buckets.entries()].sort(([a], [b]) => (a < b ? -1 : 1))
    .map(([week, values]) => ({ week, value: aggregate(values, agg) }));
  if (points.length < 2) return null;

  const xs = points.map((p) => daysBetween(points[0].week, p.week) / 7);
  const ys = points.map((p) => p.value);
  const mx = xs.reduce((a, b) => a + b, 0) / xs.length;
  const my = ys.reduce((a, b) => a + b, 0) / ys.length;
  let sxy = 0, sxx = 0;
  xs.forEach((x, i) => {
    sxy += (x - mx) * (ys[i] - my);
    sxx += (x - mx) ** 2;
  });
  const slope = sxy / sxx;
  const intercept = my - slope * mx;
  const last = xs[xs.length - 1];
  if (slope <= 0 || slope * 4 < 0.01 * Math.abs(intercept + slope * last)) return null;

  const lastWeek = points[points.length - 1].week;
  const out = [1, 2, 3, 4].map((k) => ({
    day: addDays(lastWeek, 7 * k),
    value: Math.round((intercept + slope * (last + k)) * 10) / 10,
  }));
  return { points: out, value: out[3].value, month: out[3].day.slice(0, 7) };
}

/** What the model learns about one metric (10.5): numbers computed by
 *  code; the forecast only when the metric shows one. [entries] are the
 *  metric's live entries with their user day, in recording order. */
export function metricSummary(
  metric: Record<string, unknown>,
  entries: { day: string; value: number }[],
  today: string,
  agg = "max",
): Record<string, unknown> {
  const recent = entries.filter((e) => e.day >= addDays(today, -55) && e.day <= today);
  const last = recent[recent.length - 1];
  const first = recent[0];
  const f = metric.show_forecast === true ? forecast(recent, today, agg) : null;
  return {
    key: metric.key,
    label: metric.label,
    ...(metric.unit ? { unit: metric.unit } : {}),
    ...(last ? { last: { value: last.value, date: last.day } } : {}),
    ...(first && first !== last ? { first_in_8_weeks: { value: first.value, date: first.day } } : {}),
    entries_last_7_days: recent.filter((e) => e.day > addDays(today, -7)).length,
    ...(f ? { forecast: { value: f.value, month: f.month } } : {}),
  };
}
