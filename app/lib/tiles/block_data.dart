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
}

/// Where a list entry comes from, so a tap knows what to change.
enum EntrySource { sample, item, routine, event, pantry }

class ListEntry {
  const ListEntry({
    required this.id,
    required this.label,
    this.done = false,
    this.source = EntrySource.sample,
  });
  final String id;
  final String label;
  final bool done;
  final EntrySource source;

  ListEntry copyWith({bool? done}) =>
      ListEntry(id: id, label: label, done: done ?? this.done, source: source);
}

/// Data for `checklist` and `chips`.
class EntriesData extends BlockData {
  const EntriesData(this.entries);
  final List<ListEntry> entries;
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
}

/// One point of a metric series: the start of its bucket and the value.
class SeriesPoint {
  const SeriesPoint(this.day, this.value);
  final DateTime day;
  final double value;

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
}

/// Data for `slider`: today's value of its metric, if any (4.1).
class SliderData extends BlockData {
  const SliderData(this.value);
  final double? value;
}
