import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/data/today_widget.dart';
import 'package:second_brain/features/dashboard/block_values.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/tiles/block_data.dart';

import '../../data/today_widget_test.dart' show FakeStore;
import '../../helpers/pump_app.dart';

/// Spec 4.2: "today" starts at `day_rollover` (04:00) and AI texts hide
/// after `status_valid_until` — also when the dashboard stays open (or the
/// app waits in the background) across that moment, with nothing changing
/// in the database.
Tile expiring(Tile t, DateTime at) => Tile.fromJson(
  t.toJson()..['status_valid_until'] = at.toUtc().toIso8601String(),
);

void main() {
  test('time boundaries: new user day or an expired AI text', () {
    final gym = expiring(sampleTiles[1], DateTime(2026, 11, 24, 12));
    bool passed(DateTime a, DateTime b) =>
        timeBoundaryPassed(a, b, '04:00', [gym]);
    expect(
      passed(DateTime(2026, 11, 24, 9), DateTime(2026, 11, 24, 11)),
      false,
    );
    expect(
      passed(DateTime(2026, 11, 24, 3, 59), DateTime(2026, 11, 24, 4)),
      true,
    );
    expect(passed(DateTime(2026, 11, 24, 0), DateTime(2026, 11, 24, 3)), false);
    expect(
      passed(DateTime(2026, 11, 24, 11), DateTime(2026, 11, 24, 12)),
      true,
    );
    expect(
      timeBoundaryPassed(
        DateTime(2026, 11, 24, 4, 10),
        DateTime(2026, 11, 24, 4, 40),
        '04:30',
        const [],
      ),
      true,
    );
  });

  testWidgets('the open dashboard moves to the new day and hides an expired '
      'AI text', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.runAsync(
      () => db
          .into(db.items)
          .insert(
            ItemsCompanion.insert(
              id: 'i1',
              userId: 'u1',
              kind: 'task',
              title: 'Pranie',
              dueDate: const Value('2026-11-24'),
            ),
          ),
    );
    await tester.runAsync(
      () => db
          .into(db.items)
          .insert(
            ItemsCompanion.insert(
              id: 'i2',
              userId: 'u1',
              kind: 'task',
              title: 'Zakupy',
              dueDate: const Value('2026-11-25'),
            ),
          ),
    );
    var now = DateTime(2026, 11, 24, 3, 50);
    final store = FakeStore();
    final tiles = [
      sampleTiles[0],
      expiring(sampleTiles[1], DateTime(2026, 11, 24, 3, 55)),
    ];
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        localDbProvider.overrideWithValue(db),
        todayWidgetStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => now),
        dashboardTilesProvider.overrideWith(() => DashboardTiles(tiles)),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    );
    Future<List<String>> today() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      final blocks = container.read(blockDataProvider)['sample-today'];
      final list = blocks?.whereType<EntriesData>().firstOrNull;
      return [for (final e in list?.entries ?? const <ListEntry>[]) e.label];
    }

    // Still yesterday's user day: the task for the 24th is not listed yet.
    expect(await today(), isEmpty);
    expect(find.text('Dziś odpoczynek. Pamiętaj o kreatynie.'), findsOneWidget);

    now = DateTime(2026, 11, 24, 4, 1);
    await tester.pump(const Duration(seconds: 31));
    expect(await today(), ['Pranie']);
    // The home screen widget gets the new day too (not yesterday's data).
    expect(store.saved.last['today_day'], '2026-11-24');
    expect(store.saved.last['today_next'], 'Pranie');
    expect(find.text('Dziś odpoczynek. Pamiętaj o kreatynie.'), findsNothing);

    // Back from the background after a night: caught up on resume, not
    // only on the next tick.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 5));
    now = DateTime(2026, 11, 25, 9);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(await today(), ['Pranie', 'Zakupy']);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a rebuild right after 04:00 (e.g. the nightly refresh '
      'changing tiles) does not hide the new day from the clock check', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.runAsync(
      () => db
          .into(db.items)
          .insert(
            ItemsCompanion.insert(
              id: 'i1',
              userId: 'u1',
              kind: 'task',
              title: 'Pranie',
              dueDate: const Value('2026-11-24'),
            ),
          ),
    );
    var now = DateTime(2026, 11, 24, 3, 50);
    final store = FakeStore();
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        localDbProvider.overrideWithValue(db),
        todayWidgetStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => now),
        dashboardTilesProvider.overrideWith(
          () => DashboardTiles([sampleTiles[0], sampleTiles[1]]),
        ),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DashboardScreen)),
    );
    Future<List<String>> today() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      final blocks = container.read(blockDataProvider)['sample-today'];
      final list = blocks?.whereType<EntriesData>().firstOrNull;
      return [for (final e in list?.entries ?? const <ListEntry>[]) e.label];
    }

    expect(await today(), isEmpty);

    now = DateTime(2026, 11, 24, 4, 0, 5);
    // A tile changes (not items): the dashboard rebuilds before the tick.
    container
        .read(dashboardTilesProvider.notifier)
        .rename(sampleTiles[1].id, 'Trening');
    await tester.pump();
    now = DateTime(2026, 11, 24, 4, 0, 40);
    await tester.pump(const Duration(seconds: 31));
    expect(await today(), ['Pranie']);
    expect(store.saved.last['today_day'], '2026-11-24');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the greeting follows the time of day while the dashboard '
      'stays open (4.5)', (tester) async {
    var now = DateTime(2026, 11, 24, 11, 59);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    await tester.pump();
    expect(find.text('Dzień dobry'), findsOneWidget);
    now = DateTime(2026, 11, 24, 12, 0);
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('Cześć'), findsOneWidget);
    expect(find.text('Dzień dobry'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
