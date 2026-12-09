import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/today_widget.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';

import 'block_sources_test.dart' as h;

class FakeStore implements TodayWidgetStore {
  final saved = <Map<String, Object?>>[];

  @override
  Future<void> save(Map<String, Object?> data) async => saved.add(data);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('writes progress and the next open thing after every change', () async {
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.items).insert(h.item('i1', 'Pranie', due: '2026-11-24'));
    await db
        .into(db.routines)
        .insert(h.routine('r1', 'Zęby', kind: 'fixed', nextDue: '2026-11-24'));
    final store = FakeStore();
    final container = ProviderContainer(
      overrides: [
        localDbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => h.now),
        todayWidgetStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    container.read(todayWidgetSyncProvider);
    await pumpEventQueue();

    expect(store.saved.single, {
      'today_day': '2026-11-24',
      'today_done': 0,
      'today_total': 2,
      'today_next': 'Pranie',
    });

    await db.patchRow('items', 'i1', {
      'done_at': DateTime(2026, 11, 24, 9).toUtc().toIso8601String(),
    });
    await pumpEventQueue();
    expect(store.saved.last['today_done'], 1);
    expect(store.saved.last['today_next'], 'Zęby');

    // A change that does not touch today writes nothing new.
    final count = store.saved.length;
    await db.into(db.items).insert(h.item('i2', 'Kiedyś', due: '2026-12-24'));
    await pumpEventQueue();
    expect(store.saved.length, count);

    await db.insertRow('routine_logs', {
      'id': 'log1',
      'user_id': 'u',
      'routine_id': 'r1',
      'done_on': '2026-11-24',
      'done_at': DateTime(2026, 11, 24, 9).toUtc().toIso8601String(),
    });
    await pumpEventQueue();
    expect(store.saved.last, {
      'today_day': '2026-11-24',
      'today_done': 2,
      'today_total': 2,
      'today_next': null,
    });
  });

  test('nothing is written in demo mode (no local db)', () async {
    final store = FakeStore();
    final container = ProviderContainer(
      overrides: [
        localDbProvider.overrideWithValue(null),
        todayWidgetStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    container.read(todayWidgetSyncProvider);
    await pumpEventQueue();
    expect(store.saved, isEmpty);
  });
}
