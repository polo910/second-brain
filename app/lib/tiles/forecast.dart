import 'package:flutter/foundation.dart' show listEquals;

import '../data/block_sources.dart' show isoDay;
import 'block_data.dart';

/// Training forecast (spec 10.5), computed by code, never by the model.
/// Linear regression over weekly buckets (Monday start) of the last
/// 8 weeks; needs at least 5 entries spanning 14+ days; nothing when
/// flat (4-week gain under 1%) or falling. Same rules as
/// `supabase/functions/_shared/forecast.ts` (shared vectors).
class Forecast {
  const Forecast(this.points);

  /// 4 weekly points after the last bucket.
  final List<SeriesPoint> points;

  double get value => points.last.value;

  /// YYYY-MM of the last point.
  String get month => isoDay(points.last.day).substring(0, 7);

  @override
  bool operator ==(Object other) =>
      other is Forecast && listEquals(other.points, points);

  @override
  int get hashCode => Object.hashAll(points);
}

/// [entries] are (user day, value) in recording order; [today] the user day.
Forecast? forecast(
  List<(DateTime, double)> entries,
  DateTime today,
  String agg,
) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  int between(DateTime a, DateTime b) => DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  DateTime plusDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

  final to = day(today);
  final from = plusDays(to, -55);
  final list = [
    for (final (d, v) in entries)
      if (!day(d).isBefore(from) && !day(d).isAfter(to)) (day(d), v),
  ];
  if (list.length < 5) return null;
  final days = [for (final (d, _) in list) d]..sort();
  if (between(days.first, days.last) < 14) return null;

  final sorted = [...list]..sort((a, b) => a.$1.compareTo(b.$1));
  final buckets = <DateTime, List<double>>{};
  for (final (d, v) in sorted) {
    (buckets[plusDays(d, 1 - d.weekday)] ??= []).add(v);
  }
  final weeks = buckets.keys.toList()..sort();
  if (weeks.length < 2) return null;

  final xs = [for (final w in weeks) between(weeks.first, w) / 7];
  final ys = [for (final w in weeks) _aggregate(buckets[w]!, agg)];
  final mx = xs.reduce((a, b) => a + b) / xs.length;
  final my = ys.reduce((a, b) => a + b) / ys.length;
  var sxy = 0.0, sxx = 0.0;
  for (var i = 0; i < xs.length; i++) {
    sxy += (xs[i] - mx) * (ys[i] - my);
    sxx += (xs[i] - mx) * (xs[i] - mx);
  }
  final slope = sxy / sxx;
  final intercept = my - slope * mx;
  final last = xs.last;
  if (slope <= 0 || slope * 4 < 0.01 * (intercept + slope * last).abs()) {
    return null;
  }
  return Forecast([
    for (var k = 1; k <= 4; k++)
      SeriesPoint(
        plusDays(weeks.last, 7 * k),
        ((intercept + slope * (last + k)) * 10).round() / 10,
      ),
  ]);
}

double _aggregate(List<double> v, String agg) => switch (agg) {
  'max' => v.reduce((a, b) => a > b ? a : b),
  'sum' => v.reduce((a, b) => a + b),
  'avg' => v.reduce((a, b) => a + b) / v.length,
  _ => v.last,
};
