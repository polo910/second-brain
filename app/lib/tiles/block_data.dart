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
enum EntrySource { sample, item, routine, event }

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
