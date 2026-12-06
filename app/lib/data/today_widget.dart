import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../features/dashboard/dashboard_screen.dart' show clockProvider;
import 'block_sources.dart';
import 'local_db.dart';

/// What the system "Na dziś" widget shows (spec 13, etap 6): progress of
/// the day and the next open thing. Same entries as the `today` source.
class TodaySummary {
  const TodaySummary({
    required this.day,
    required this.done,
    required this.total,
    this.next,
  });

  factory TodaySummary.from(BlockSources sources) {
    final entries = [
      ...sources.todayItems(),
      ...sources.routineEntries(sources.dueToday()),
    ];
    return TodaySummary(
      day: isoDay(sources.today),
      done: entries.where((e) => e.done).length,
      total: entries.length,
      next: entries.where((e) => !e.done).firstOrNull?.label,
    );
  }

  final String day;
  final int done;
  final int total;
  final String? next;

  /// Keys read by the native widget layouts.
  Map<String, Object?> toWidgetData() => {
    'today_day': day,
    'today_done': done,
    'today_total': total,
    'today_next': next,
  };

  @override
  bool operator ==(Object other) =>
      other is TodaySummary &&
      other.day == day &&
      other.done == done &&
      other.total == total &&
      other.next == next;

  @override
  int get hashCode => Object.hash(day, done, total, next);
}

/// Storage the native widget reads, behind an interface; tests use a fake.
abstract class TodayWidgetStore {
  Future<void> save(Map<String, Object?> data);
}

class DeviceTodayWidgetStore implements TodayWidgetStore {
  /// Must match the native widget names (Android provider class, iOS kind).
  static const androidName = 'TodayWidgetProvider';
  static const iOSName = 'TodayWidget';

  /// iOS shares data with the widget extension through this App Group.
  static const appGroupId = 'group.com.secondbrain.secondBrain';

  @override
  Future<void> save(Map<String, Object?> data) async {
    try {
      await HomeWidget.setAppGroupId(appGroupId);
      for (final e in data.entries) {
        await HomeWidget.saveWidgetData<Object>(e.key, e.value);
      }
      await HomeWidget.updateWidget(androidName: androidName, iOSName: iOSName);
    } on Object {
      // No widget on this platform or not set up natively yet.
    }
  }
}

final todayWidgetStoreProvider = Provider<TodayWidgetStore>(
  (ref) => DeviceTodayWidgetStore(),
);

/// Writes the summary for the widget after every change of the local
/// data, only when it differs from what was written last.
final todayWidgetSyncProvider = Provider<void>((ref) {
  final db = ref.watch(localDbProvider);
  if (db == null) return;
  final store = ref.watch(todayWidgetStoreProvider);
  final clock = ref.watch(clockProvider);
  TodaySummary? last;
  Future<void> write() async {
    final summary = TodaySummary.from(
      BlockSources(await db.sourceSnapshot(), clock()),
    );
    if (summary == last) return;
    last = summary;
    await store.save(summary.toWidgetData());
  }

  // One write at a time, in order, so an older summary never wins.
  var queue = Future<void>.value();
  void schedule() => queue = queue.then((_) => write());
  schedule();
  final sub = db.watchSources().listen((_) => schedule());
  ref.onDispose(sub.cancel);
});
