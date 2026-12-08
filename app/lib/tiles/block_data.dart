import 'package:flutter/foundation.dart' show listEquals;

import 'forecast.dart';

/// Values of computed blocks. In stage 0 they come from sample data;
/// from task 1.10 they are computed from the local database.
sealed class BlockData {
  const BlockData();
}

class ProgressData extends BlockData {
  const ProgressData({required this.done, required this.total});
  final int done;
  final int total;

  double get fraction => total == 0 ? 0 : (done / total).clamp(0.0, 1.0);
  int get percent => (fraction * 100).round();

  @override
  bool operator ==(Object other) =>
      other is ProgressData && other.done == done && other.total == total;

  @override
  int get hashCode => Object.hash(done, total);
}

/// Where a list entry comes from, so a tap knows what to change.
enum EntrySource { sample, item, routine, event, pantry }

class ListEntry {
  const ListEntry({
    required this.id,
    required this.label,
    this.done = false,
    this.source = EntrySource.sample,
    this.weekCount,
    this.weekGoal,
    this.runningOut = false,
  });
  final String id;
  final String label;
  final bool done;
  final EntrySource source;

  /// A quota routine's progress, "2 z 3 w tym tygodniu" (spec 9.1).
  final int? weekCount;
  final int? weekGoal;

  /// A pantry product probably running out (spec 10.5): "pewnie się
  /// kończy" for the screen reader. A stock estimate, never food safety.
  final bool runningOut;

  ListEntry copyWith({bool? done}) => ListEntry(
    id: id,
    label: label,
    done: done ?? this.done,
    source: source,
    weekCount: weekCount,
    weekGoal: weekGoal,
    runningOut: runningOut,
  );

  @override
  bool operator ==(Object other) =>
      other is ListEntry &&
      other.id == id &&
      other.label == label &&
      other.done == done &&
      other.source == source &&
      other.weekCount == weekCount &&
      other.weekGoal == weekGoal &&
      other.runningOut == runningOut;

  @override
  int get hashCode =>
      Object.hash(id, label, done, source, weekCount, weekGoal, runningOut);
}

/// Data for `checklist` and `chips`.
class EntriesData extends BlockData {
  const EntriesData(this.entries);
  final List<ListEntry> entries;

  @override
  bool operator ==(Object other) =>
      other is EntriesData && listEquals(other.entries, entries);

  @override
  int get hashCode => Object.hashAll(entries);
}

class CountdownData extends BlockData {
  const CountdownData({required this.title, required this.date});
  final String title;
  final DateTime date;

  /// Whole calendar days from [now] to [date] (0 = today).
  int daysFrom(DateTime now) {
    final a = DateTime.utc(now.year, now.month, now.day);
    final b = DateTime.utc(date.year, date.month, date.day);
    return b.difference(a).inDays;
  }

  @override
  bool operator ==(Object other) =>
      other is CountdownData && other.title == title && other.date == date;

  @override
  int get hashCode => Object.hash(title, date);
}

/// One point of a metric series: the start of its bucket and the value.
class SeriesPoint {
  const SeriesPoint(this.day, this.value, {this.entryIds = const []});
  final DateTime day;
  final double value;

  /// `metric_entries` behind this point (usually one); empty in demo data.
  /// Deleting the point deletes these measurements (4.6).
  final List<String> entryIds;

  /// Equal by what the chart shows; the ids only say what to delete.
  @override
  bool operator ==(Object other) =>
      other is SeriesPoint && other.day == day && other.value == value;

  @override
  int get hashCode => Object.hash(day, value);

  @override
  String toString() => 'SeriesPoint($day, $value)';
}

/// Data for `chart` (source `metric`): the aggregated series, oldest first.
class MetricSeriesData extends BlockData {
  const MetricSeriesData({
    required this.label,
    required this.points,
    this.unit,
    this.showForecast = false,
    this.forecast,
  });
  final String label;
  final String? unit;
  final List<SeriesPoint> points;
  final bool showForecast;

  /// Dashed continuation (10.5); only when the metric shows a forecast.
  final Forecast? forecast;

  @override
  bool operator ==(Object other) =>
      other is MetricSeriesData &&
      other.label == label &&
      other.unit == unit &&
      other.showForecast == showForecast &&
      other.forecast == forecast &&
      listEquals(other.points, points);

  @override
  int get hashCode =>
      Object.hash(label, unit, showForecast, forecast, Object.hashAll(points));
}

/// Data for `stat`: the latest value (metric) and the last 7 user days,
/// oldest first, with whether something was done or measured that day.
class StatData extends BlockData {
  const StatData({
    required this.last7,
    required this.streak,
    this.value,
    this.unit,
    this.label,
  });
  final double? value;
  final String? unit;
  final String? label;
  final List<bool> last7;

  /// Days in a row up to today (today may still be open).
  final int streak;

  @override
  bool operator ==(Object other) =>
      other is StatData &&
      other.value == value &&
      other.unit == unit &&
      other.label == label &&
      other.streak == streak &&
      listEquals(other.last7, last7);

  @override
  int get hashCode =>
      Object.hash(value, unit, label, streak, Object.hashAll(last7));
}

/// Data for `slider`: today's value of its metric, if any (4.1).
class SliderData extends BlockData {
  const SliderData(this.value);
  final double? value;

  @override
  bool operator ==(Object other) => other is SliderData && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
