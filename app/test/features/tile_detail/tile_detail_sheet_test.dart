import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/block_values.dart';
import 'package:second_brain/features/dashboard/reorder.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/features/onboarding/ai_consent.dart';
import 'package:second_brain/features/settings/motion.dart';
import 'package:second_brain/features/settings/settings_screen.dart';
import 'package:second_brain/tiles/soft_tile.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/block_data.dart';
import 'package:second_brain/tiles/blocks.dart';

import '../../helpers/fake_chat_api.dart';
import '../../helpers/pump_app.dart';

Future<ProviderContainer> pumpDashboard(
  WidgetTester tester, {
  List extra = const [],
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpThemed(
    tester,
    const DashboardScreen(),
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ...extra,
    ],
    textScale: textScale,
  );
  return ProviderScope.containerOf(
    tester.element(find.byType(DashboardScreen)),
  );
}

Future<void> openToday(WidgetTester tester) async {
  await tester.tap(find.text('Na dziś'));
  await settle(tester);
}

Tile tileById(ProviderContainer c, String id) =>
    c.read(dashboardTilesProvider).firstWhere((t) => t.id == id);

Finder inSheet(Finder f) =>
    find.descendant(of: find.byType(TileDetailSheet), matching: f);

void expect48(WidgetTester tester, Finder f) {
  final size = tester.getSize(f);
  expect(size.height, greaterThanOrEqualTo(48), reason: '$f');
  expect(size.width, greaterThanOrEqualTo(48), reason: '$f');
}

void main() {
  testWidgets('sheet shows status, next_up and charts, not "empty"', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await tester.tap(find.text('Siłownia'));
    await settle(tester);
    expect(
      inSheet(find.text('Dziś odpoczynek. Pamiętaj o kreatynie.')),
      findsOneWidget,
    );
    expect(inSheet(find.byType(ChartLineBlock)), findsOneWidget);
    expect(inSheet(find.text('Na razie nic tu nie ma.')), findsNothing);
  });

  testWidgets('screen readers hear the status, numbers and chart text', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpDashboard(tester);
    await tester.tap(find.text('Siłownia'));
    await settle(tester);
    // Spec 5.4: the hand-drawn chart has a text description, in the panel too.
    expect(
      inSheet(find.bySemanticsLabel(RegExp(r'Dziś odpoczynek.*Przysiad.*80'))),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('next_up shows in the sheet', (tester) async {
    await pumpDashboard(tester);
    await openToday(tester);
    expect(inSheet(find.byType(NextUpBlock)), findsOneWidget);
  });

  testWidgets('"empty" only when a tile has nothing at all', (tester) async {
    await pumpDashboard(
      tester,
      extra: [
        dashboardTilesProvider.overrideWith(
          () => DashboardTiles(const [
            Tile(
              id: 'bare',
              userId: 'local',
              key: 'bare',
              title: 'Pusty',
              icon: 'sparkle',
              tint: TileTint.sky,
              size: TileSize.medium,
              position: 0,
              blocks: [Block(type: BlockType.status)],
            ),
          ]),
        ),
      ],
    );
    await tester.tap(find.text('Pusty'));
    await settle(tester);
    expect(inSheet(find.text('Na razie nic tu nie ma.')), findsOneWidget);
  });

  testWidgets('sheet content ends above the system navigation bar', (
    tester,
  ) async {
    await pumpDashboard(tester);
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    await tester.pump();
    await openToday(tester);
    final list = tester.widget<ListView>(inSheet(find.byType(ListView)).first);
    expect(
      list.padding!.resolve(TextDirection.ltr).bottom,
      greaterThanOrEqualTo(48 + 32),
    );
  });

  testWidgets('tapping a tile opens its view with all entries', (tester) async {
    await pumpDashboard(tester);
    await openToday(tester);
    expect(find.byType(TileDetailSheet), findsOneWidget);
    // Open entries first; done ones collapsed under "Ukończone (3)".
    expect(inSheet(find.text('Pranie')), findsOneWidget);
    expect(inSheet(find.text('Odkurzanie')), findsOneWidget);
    expect(inSheet(find.text('Ukończone (3)')), findsOneWidget);
    expect(inSheet(find.text('Mycie zębów')), findsNothing);
    await tester.tap(inSheet(find.text('Ukończone (3)')));
    await settle(tester);
    expect(inSheet(find.text('Mycie zębów')), findsOneWidget);
  });

  testWidgets('routines done today and pantry products: done ones collapse '
      'at the bottom too (42.6)', (tester) async {
    await pumpDashboard(
      tester,
      extra: [
        dashboardTilesProvider.overrideWith(() => DashboardTiles(sampleTiles)),
        blockDataProvider.overrideWithValue({
          'sample-today': const [
            null,
            null,
            EntriesData([
              ListEntry(
                id: 'r1',
                label: 'Zęby',
                source: EntrySource.routine,
                done: true,
              ),
              ListEntry(id: 'r2', label: 'Włosy', source: EntrySource.routine),
              ListEntry(id: 'p1', label: 'Mleko', source: EntrySource.pantry),
              ListEntry(
                id: 'i1',
                label: 'Pranie',
                source: EntrySource.item,
                done: true,
              ),
            ]),
          ],
        }),
      ],
    );
    await openToday(tester);
    expect(inSheet(find.text('Włosy')), findsOneWidget);
    expect(inSheet(find.text('Mleko')), findsOneWidget);
    expect(inSheet(find.text('Zęby')), findsNothing);
    expect(inSheet(find.text('Ukończone (2)')), findsOneWidget);
    await tester.tap(inSheet(find.text('Ukończone (2)')));
    await settle(tester);
    final done = tester.getTopLeft(inSheet(find.text('Zęby'))).dy;
    expect(
      done,
      greaterThan(tester.getTopLeft(inSheet(find.text('Mleko'))).dy),
    );
    expect(inSheet(find.text('Pranie')), findsOneWidget);
  });

  testWidgets('screen readers: checking a row and moving the slider in the '
      'panel save like a finger does (32.2)', (tester) async {
    final handle = tester.ensureSemantics();
    final c = await pumpDashboard(tester);
    await openToday(tester);
    final row = find.semantics.byLabel('Pranie');
    expect(row, findsOne);
    expect(
      row.evaluate().single,
      isSemantics(hasCheckedState: true, isChecked: false, hasTapAction: true),
    );
    tester.semantics.tap(row);
    await settle(tester);
    expect(inSheet(find.text('Ukończone (4)')), findsOneWidget);
    Navigator.of(tester.element(find.byType(TileDetailSheet))).pop();
    await settle(tester, frames: 40);

    await tester.tap(find.text('Energia').first);
    await settle(tester, frames: 40);
    final slider = find.semantics.byValue('Energia: 6');
    expect(slider, findsOne);
    tester.semantics.increase(slider);
    await settle(tester);
    expect(find.semantics.byValue('Energia: 7'), findsOne);
    final saved = c.read(blockDataProvider)['sample-energy']!.first;
    expect(saved, const SliderData(7));
    tester.semantics.decrease(find.semantics.byValue('Energia: 7'));
    await settle(tester);
    expect(
      c.read(blockDataProvider)['sample-energy']!.first,
      const SliderData(6),
    );
    handle.dispose();
  });

  testWidgets('tapping an entry checks it', (tester) async {
    final c = await pumpDashboard(tester);
    await openToday(tester);
    await tester.tap(inSheet(find.text('Pranie')));
    await settle(tester);
    expect(inSheet(find.text('Ukończone (4)')), findsOneWidget);
    final entries = c
        .read(sampleBlockDataProvider.notifier)
        .entriesOf('sample-today');
    expect(entries.firstWhere((e) => e.$2.id == 't3').$2.done, isTrue);
  });

  testWidgets('swipe left deletes with a 6 s undo bar', (tester) async {
    final c = await pumpDashboard(tester);
    await openToday(tester);
    await tester.drag(inSheet(find.text('Pranie')), const Offset(-500, 0));
    await settle(tester);
    expect(inSheet(find.text('Pranie')), findsNothing);
    expect(find.text('Usunięto: Pranie'), findsOneWidget);
    await tester.tap(find.text('Cofnij'));
    await settle(tester);
    expect(inSheet(find.text('Pranie')), findsOneWidget);
    final ids = [
      for (final e
          in c.read(sampleBlockDataProvider.notifier).entriesOf('sample-today'))
        e.$2.id,
    ];
    expect(ids, ['t1', 't2', 't3', 't4', 't5'], reason: 'restored in place');
  });

  testWidgets('long press opens the entry menu; rename works', (tester) async {
    await pumpDashboard(tester);
    await openToday(tester);
    await tester.longPress(inSheet(find.text('Pranie')));
    await settle(tester);
    expect(find.text('Przenieś do innego kafelka'), findsOneWidget);
    await tester.tap(find.text('Zmień nazwę'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Pranie ręczników');
    await tester.tap(find.text('Zapisz'));
    await settle(tester);
    expect(inSheet(find.text('Pranie ręczników')), findsOneWidget);
  });

  testWidgets('"Zmień termin" only for items; picking a day saves it (31.1)', (
    tester,
  ) async {
    // Demo entries are not items: no due date options.
    await pumpDashboard(tester);
    await openToday(tester);
    await tester.longPress(inSheet(find.text('Pranie')));
    await settle(tester);
    expect(find.text('Zmień termin'), findsNothing);
  });

  testWidgets('signed in: an item gets a due day or none (31.1)', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.items)
        .insert(
          ItemsCompanion.insert(
            id: 'i1',
            userId: 'u1',
            kind: 'task',
            title: 'Pranie',
          ),
        );
    await pumpDashboard(
      tester,
      extra: [
        localDbProvider.overrideWithValue(db),
        dashboardTilesProvider.overrideWith(() => DashboardTiles(sampleTiles)),
        blockDataProvider.overrideWithValue({
          'sample-today': const [
            null,
            null,
            EntriesData([
              ListEntry(id: 'i1', label: 'Pranie', source: EntrySource.item),
              ListEntry(id: 'r1', label: 'Zęby', source: EntrySource.routine),
            ]),
          ],
        }),
      ],
    );
    await openToday(tester);

    // A routine has its own schedule.
    await tester.longPress(inSheet(find.text('Zęby')));
    await settle(tester);
    expect(find.text('Zmień termin'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);

    await tester.longPress(inSheet(find.text('Pranie')));
    await settle(tester);
    await tester.tap(find.text('Zmień termin'));
    await settle(tester);
    await tester.tap(find.text('26'));
    await tester.tap(find.text('OK'));
    await settle(tester);
    var item = await db.select(db.items).getSingle();
    expect(item.dueDate, '2026-11-26');
    final queued = await db.pendingOutbox();
    expect(queued.last.target, 'items');

    await tester.longPress(inSheet(find.text('Pranie')));
    await settle(tester);
    await tester.tap(find.text('Bez terminu'));
    await settle(tester);
    item = await db.select(db.items).getSingle();
    expect(item.dueDate, isNull);
  });

  testWidgets('tapping the chart in the panel shows value and date (31.2)', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await tester.tap(find.text('Siłownia'));
    await settle(tester, frames: 40);
    final chart = inSheet(find.byType(ChartLineBlock));
    expect(chart, findsOneWidget);
    expect(find.byKey(const Key('chart-point')), findsNothing);
    final painted = inSheet(
      find.descendant(of: chart, matching: find.byType(CustomPaint)),
    ).first;
    final box = tester.getRect(painted);

    await tester.tapAt(Offset(box.right - 2, box.center.dy));
    await tester.pump();
    final last = tester.widget<Text>(find.byKey(const Key('chart-point')));
    final data = tester.widget<ChartLineBlock>(chart).data;
    expect(
      last.data,
      startsWith(formatValue(data.points.last.value, data.unit)),
    );
    expect(last.data, contains(' · '));

    await tester.tapAt(Offset(box.left + 2, box.center.dy));
    await tester.pump();
    final first = tester.widget<Text>(find.byKey(const Key('chart-point')));
    expect(
      first.data,
      startsWith(formatValue(data.points.first.value, data.unit)),
    );
    // Screen readers hear it too (not excluded like on the dashboard).
    expect(
      find.bySemanticsLabel(RegExp(RegExp.escape(first.data!))),
      findsOneWidget,
    );
  });

  testWidgets('sliding a finger along the chart moves the picked point '
      '(31.2: hard to hit a point with a fingertip)', (tester) async {
    await pumpDashboard(tester);
    await tester.tap(find.text('Siłownia'));
    await settle(tester, frames: 40);
    final chart = inSheet(find.byType(ChartLineBlock));
    final data = tester.widget<ChartLineBlock>(chart).data;
    expect(data.points.length, greaterThan(2));
    final box = tester.getRect(
      inSheet(find.descendant(of: chart, matching: find.byType(CustomPaint)))
          .first,
    );
    String caption() =>
        tester.widget<Text>(find.byKey(const Key('chart-point'))).data!;

    final gesture = await tester.startGesture(
      Offset(box.left + 2, box.center.dy),
    );
    await tester.pump();
    final seen = <String>{};
    for (var x = box.left + 2; x <= box.right - 2; x += 6) {
      await gesture.moveTo(Offset(x, box.center.dy));
      await tester.pump();
      if (find.byKey(const Key('chart-point')).evaluate().isNotEmpty) {
        seen.add(caption());
      }
    }
    await gesture.up();
    await tester.pump();
    expect(
      caption(),
      startsWith(formatValue(data.points.last.value, data.unit)),
    );
    expect(
      seen.length,
      greaterThan(1),
      reason: 'the pick follows the finger, not only the first touch',
    );
    // The panel did not move or close while sliding sideways.
    expect(chart, findsOneWidget);
  });

  testWidgets('signed in: "Usuń pomiar" deletes the point, "Cofnij" brings '
      'it back (31.3, 31.4)', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.metrics)
        .insert(
          MetricsCompanion.insert(
            id: 'm1',
            userId: 'u1',
            key: 'squat',
            label: 'Przysiad',
            unit: const Value('kg'),
          ),
        );
    for (final (i, day) in [20, 22, 23].indexed) {
      await db
          .into(db.metricEntries)
          .insert(
            MetricEntriesCompanion.insert(
              id: 'e$i',
              userId: 'u1',
              metricId: 'm1',
              value: 80.0 + i * 5,
              recordedAt: Value(DateTime(2026, 11, day, 12)),
            ),
          );
    }
    const gym = Tile(
      id: 'gym',
      userId: 'u1',
      key: 'gym',
      title: 'Siłownia',
      icon: 'barbell',
      tint: TileTint.sky,
      size: TileSize.medium,
      position: 0,
      blocks: [
        Block(
          type: BlockType.chart,
          source: Source(kind: SourceKind.metric, key: 'squat'),
        ),
      ],
    );
    await pumpDashboard(
      tester,
      extra: [
        localDbProvider.overrideWithValue(db),
        dashboardTilesProvider.overrideWith(() => DashboardTiles(const [gym])),
      ],
    );
    await settle(tester, frames: 40);
    await tester.tap(find.text('Siłownia'));
    await settle(tester, frames: 40);
    final chart = inSheet(find.byType(ChartLineBlock));
    expect(tester.widget<ChartLineBlock>(chart).data.points, hasLength(3));
    final box = tester.getRect(
      find.descendant(of: chart, matching: find.byType(CustomPaint)).first,
    );

    await tester.tapAt(Offset(box.right - 2, box.center.dy));
    await tester.pump();
    expect(find.text('90 kg · 23 lis'), findsOneWidget);
    await tester.tap(find.text('Usuń pomiar'));
    await settle(tester, frames: 40);
    final deleted = await (db.select(
      db.metricEntries,
    )..where((e) => e.id.equals('e2'))).getSingle();
    expect(deleted.deletedAt, isNotNull);
    expect(
      (await db.pendingOutbox()).map((o) => '${o.target}:${o.rowId}'),
      contains('metric_entries:e2'),
    );
    expect(tester.widget<ChartLineBlock>(chart).data.points, hasLength(2));
    expect(find.text('Usunięto pomiar'), findsOneWidget);

    await tester.tap(find.text('Cofnij'));
    await settle(tester, frames: 40);
    final back = await (db.select(
      db.metricEntries,
    )..where((e) => e.id.equals('e2'))).getSingle();
    expect(back.deletedAt, isNull);
    expect(tester.widget<ChartLineBlock>(chart).data.points, hasLength(3));
  });

  testWidgets('200% text: entry menu and due day dialog fit, 48 pt targets '
      '(31.5)', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.items)
        .insert(
          ItemsCompanion.insert(
            id: 'i1',
            userId: 'u1',
            kind: 'task',
            title: 'Pranie',
          ),
        );
    await pumpDashboard(
      tester,
      textScale: 2,
      extra: [
        localDbProvider.overrideWithValue(db),
        dashboardTilesProvider.overrideWith(() => DashboardTiles(sampleTiles)),
        blockDataProvider.overrideWithValue({
          'sample-today': const [
            null,
            null,
            EntriesData([
              ListEntry(id: 'i1', label: 'Pranie', source: EntrySource.item),
            ]),
          ],
        }),
      ],
    );
    await settle(tester, frames: 40);

    // Due day: menu and the date dialog.
    await openToday(tester);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      inSheet(find.text('Pranie')),
      100,
      scrollable: inSheet(find.byType(Scrollable)).first,
    );
    await settle(tester);
    await tester.longPress(inSheet(find.text('Pranie')));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect48(
      tester,
      find
          .ancestor(
            of: find.text('Zmień termin'),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.tap(find.text('Zmień termin'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    for (final label in ['OK', 'Anuluj']) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.byType(TextButton),
      );
      expect48(tester, button);
      expect(
        tester.getRect(button).bottom,
        lessThanOrEqualTo(844),
        reason: '$label on screen',
      );
    }
  });

  testWidgets('200% text: "Usuń pomiar" fits next to the caption (31.5)', (
    tester,
  ) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.metrics)
        .insert(
          MetricsCompanion.insert(
            id: 'm1',
            userId: 'u1',
            key: 'squat',
            label: 'Przysiad',
            unit: const Value('kg'),
          ),
        );
    for (final (i, day) in [20, 22, 23].indexed) {
      await db
          .into(db.metricEntries)
          .insert(
            MetricEntriesCompanion.insert(
              id: 'e$i',
              userId: 'u1',
              metricId: 'm1',
              value: 1080.5 + i * 5,
              recordedAt: Value(DateTime(2026, 11, day, 12)),
            ),
          );
    }
    const gym = Tile(
      id: 'gym',
      userId: 'u1',
      key: 'gym',
      title: 'Siłownia',
      icon: 'barbell',
      tint: TileTint.sky,
      size: TileSize.medium,
      position: 0,
      blocks: [
        Block(
          type: BlockType.chart,
          source: Source(kind: SourceKind.metric, key: 'squat'),
        ),
      ],
    );
    await pumpDashboard(
      tester,
      textScale: 2,
      extra: [
        localDbProvider.overrideWithValue(db),
        dashboardTilesProvider.overrideWith(() => DashboardTiles(const [gym])),
      ],
    );
    await settle(tester, frames: 40);
    await tester.tap(find.text('Siłownia'));
    await settle(tester, frames: 40);
    final chart = inSheet(find.byType(ChartLineBlock));
    await tester.scrollUntilVisible(
      chart,
      100,
      scrollable: inSheet(find.byType(Scrollable)).first,
    );
    await settle(tester);
    final box = tester.getRect(
      find.descendant(of: chart, matching: find.byType(CustomPaint)).first,
    );
    await tester.tapAt(Offset(box.right - 2, box.center.dy));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final caption = find.byKey(const Key('chart-point'));
    final delete = find.ancestor(
      of: find.text('Usuń pomiar'),
      matching: find.byType(TextButton),
    );
    expect48(tester, delete);
    // The button is not squeezed in beside the caption: it goes under it,
    // and the caption gets the full width of the chart.
    final captionBox = tester.getRect(caption);
    expect(tester.getRect(delete).top, greaterThanOrEqualTo(captionBox.bottom));
    expect(captionBox.width, closeTo(box.width, 60));
    await tester.ensureVisible(delete);
    await tester.pump();
    await tester.tap(delete);
    await settle(tester, frames: 40);
    expect(tester.takeException(), isNull);
    expect(find.text('Usunięto pomiar'), findsOneWidget);
  });

  testWidgets('demo chart points have no "Usuń pomiar"', (tester) async {
    await pumpDashboard(tester);
    await tester.tap(find.text('Siłownia'));
    await settle(tester, frames: 40);
    final chart = inSheet(find.byType(ChartLineBlock));
    final box = tester.getRect(
      find.descendant(of: chart, matching: find.byType(CustomPaint)).first,
    );
    await tester.tapAt(Offset(box.right - 2, box.center.dy));
    await tester.pump();
    expect(find.byKey(const Key('chart-point')), findsOneWidget);
    expect(find.text('Usuń pomiar'), findsNothing);
  });

  testWidgets('move an entry to another tile', (tester) async {
    final c = await pumpDashboard(tester);
    await openToday(tester);
    await tester.longPress(inSheet(find.text('Odkurzanie')));
    await settle(tester);
    await tester.tap(find.text('Przenieś do innego kafelka'));
    await settle(tester);
    await tester.tap(find.text('Lodówka').last);
    await settle(tester);
    final fridge = c
        .read(sampleBlockDataProvider.notifier)
        .entriesOf('sample-fridge');
    expect(fridge.map((e) => e.$2.label), contains('Odkurzanie'));
    expect(inSheet(find.text('Odkurzanie')), findsNothing);
  });

  testWidgets('header: rename, tint and size', (tester) async {
    final c = await pumpDashboard(tester);
    await openToday(tester);

    await tester.tap(find.byTooltip('Zmień nazwę'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Dzisiaj');
    await tester.tap(find.text('Zapisz'));
    await settle(tester);
    expect(tileById(c, 'sample-today').title, 'Dzisiaj');

    await tester.tap(find.byKey(const Key('tint-mint')));
    await settle(tester);
    expect(tileById(c, 'sample-today').tint, TileTint.mint);

    await tester.tap(find.text('Średni'));
    await settle(tester);
    expect(tileById(c, 'sample-today').size, TileSize.medium);
  });

  testWidgets('move up / down buttons reorder like dragging', (tester) async {
    final c = await pumpDashboard(tester);
    await openToday(tester);
    final up = find.widgetWithText(OutlinedButton, 'Przesuń wyżej');
    expect(
      tester.widget<OutlinedButton>(up).onPressed,
      isNull,
      reason: 'already first',
    );
    await tester.tap(find.text('Przesuń niżej'));
    await settle(tester);
    expect(draggableOrder(c.read(dashboardTilesProvider)).take(2), [
      'sample-gym',
      'sample-today',
    ]);
    expect(tileById(c, 'sample-today').userPositioned, isTrue);
    expect(tester.widget<OutlinedButton>(up).onPressed, isNotNull);
  });

  testWidgets('tint stays with the tile: drag, move buttons, size (33.3)', (
    tester,
  ) async {
    final c = await pumpDashboard(tester);
    Map<String, TileTint> tints() => {
      for (final t in c.read(dashboardTilesProvider)) t.id: t.tint,
    };
    final before = tints();
    expect(before.values.toSet().length, greaterThan(1));

    await openToday(tester);
    await tester.tap(find.text('Przesuń niżej'));
    await settle(tester);
    expect(tints(), before, reason: 'move down');
    await tester.tap(find.text('Mały'));
    await settle(tester);
    expect(tileById(c, 'sample-today').size, TileSize.small);
    expect(tints(), before, reason: 'size');
    Navigator.of(tester.element(find.byType(TileDetailSheet))).pop();
    await settle(tester, frames: 40);

    final order = draggableOrder(c.read(dashboardTilesProvider));
    final drag = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 50));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await drag.up();
    await settle(tester, frames: 60);
    expect(draggableOrder(c.read(dashboardTilesProvider)), isNot(order));
    expect(tints(), before, reason: 'drag');
    // The painted tile keeps its tint too.
    expect(
      tester
          .widget<SoftTile>(
            find.ancestor(
              of: find.text('Siłownia'),
              matching: find.byType(SoftTile),
            ),
          )
          .tile
          .tint,
      before['sample-gym'],
    );
  });

  testWidgets('"Powiedz AI" opens the chat about this tile', (tester) async {
    final api = FakeChatApi();
    final c = await pumpDashboard(
      tester,
      extra: [chatApiProvider.overrideWithValue(api)],
    );
    await c.read(aiConsentProvider.notifier).give();
    await openToday(tester);
    await tester.ensureVisible(find.text('Powiedz AI'));
    await tester.tap(find.text('Powiedz AI'));
    await settle(tester);
    expect(find.byType(ChatScreen), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'przenieś pranie na jutro',
    );
    await tester.tap(find.byTooltip('Wyślij'));
    await tester.pump();
    expect(api.requests.single.tileId, 'sample-today');
  });

  testWidgets('hide tile archives it with undo on the dashboard', (
    tester,
  ) async {
    final c = await pumpDashboard(tester);
    await openToday(tester);
    await tester.tap(find.text('Schowaj kafelek'));
    await settle(tester);
    expect(find.byType(TileDetailSheet), findsNothing);
    expect(tileById(c, 'sample-today').state, TileState.archived);
    expect(find.text('Schowano: Na dziś'), findsOneWidget);
    await tester.tap(find.text('Cofnij'));
    await settle(tester);
    expect(tileById(c, 'sample-today').state, TileState.active);
  });

  testWidgets('undo bar does not follow onto another screen (D2)', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await openToday(tester);
    await tester.tap(find.text('Schowaj kafelek'));
    await settle(tester);
    expect(find.text('Schowano: Na dziś'), findsOneWidget);
    await tester.tap(find.byTooltip('Ustawienia'));
    await settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Schowano: Na dziś'), findsNothing);
    expect(find.text('Cofnij'), findsNothing);
  });

  testWidgets('tiles changed during a chat fill up after it closes (11.5)', (
    tester,
  ) async {
    final c = await pumpDashboard(
      tester,
      extra: [chatApiProvider.overrideWithValue(FakeChatApi())],
    );
    await c.read(aiConsentProvider.notifier).give();
    await tester.tap(find.text('Rozmowa'));
    await settle(tester);
    expect(find.byType(ChatScreen), findsOneWidget);
    // The AI checks "Pranie" in "Na dziś" meanwhile.
    final entries =
        c.read(blockDataProvider)['sample-today']![2]! as EntriesData;
    await c
        .read(entryActionsProvider)
        .toggle('sample-today', 2, entries.entries[2]);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen, skipOffstage: false),
    );
    // Peak of the mean outward offset (along the normals) after closing.
    var peak = 0.0;
    final active = <String>{};
    for (var t = 0; t < 1200; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      active.addAll(state.simulator.activeIds);
      final body = state.simulator.handleFor('sample-today').body;
      if (body == null) continue;
      var outward = 0.0;
      for (var i = 0; i < body.count; i++) {
        outward +=
            body.offsets[i].dx * body.normals[i].dx +
            body.offsets[i].dy * body.normals[i].dy;
      }
      if (outward / body.count > peak) peak = outward / body.count;
    }
    expect(active, contains('sample-today'));
    expect(active, isNot(contains('sample-gym')));
    expect(peak, greaterThan(1));
  });

  testWidgets('reduce motion (app setting): checking to 100% and a chat '
      'that changes a tile — no scaling, transitions within 200 ms (32.4)', (
    tester,
  ) async {
    final c = await pumpDashboard(
      tester,
      extra: [
        chatApiProvider.overrideWithValue(FakeChatApi()),
        reduceMotionSettingProvider.overrideWith(_ReduceOn.new),
      ],
    );
    await c.read(aiConsentProvider.notifier).give();
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );

    void expectStill(String when) {
      for (final t in tester.widgetList<Transform>(
        find.descendant(
          of: find.byType(DashboardScreen),
          matching: find.byType(Transform),
        ),
      )) {
        expect(t.transform.getMaxScaleOnAxis(), closeTo(1, 1e-6), reason: when);
      }
      for (final s in tester.stateList<SoftTileState>(find.byType(SoftTile))) {
        expect(s.scale, 1, reason: when);
      }
      expect(state.simulator.activeIds, isEmpty, reason: when);
    }

    Future<void> frames(Duration total, String when) async {
      for (var t = 0; t < total.inMilliseconds; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        expectStill(when);
      }
    }

    // Check the rest of "Na dziś" (3 of 5 → 5 of 5) on the dashboard.
    final entries =
        c.read(blockDataProvider)['sample-today']![2]! as EntriesData;
    for (final e in entries.entries.where((e) => !e.done)) {
      await tester.tap(find.text(e.label).first);
      await frames(const Duration(milliseconds: 250), 'check ${e.label}');
    }
    expect(find.textContaining('5 z 5'), findsWidgets);
    await frames(const Duration(milliseconds: 1000), '100%');

    // The chat opens with a short fade, not the spreading button.
    await tester.tap(find.text('Rozmowa'));
    await tester.pump();
    expect(find.byKey(const Key('chat-reveal')), findsNothing);
    await tester.pump(const Duration(milliseconds: 201));
    final route = ModalRoute.of(tester.element(find.byType(ChatScreen)))!;
    expect(route.animation!.isCompleted, isTrue);

    // The AI changes "Na dziś" meanwhile; no fill-up after closing.
    await c
        .read(entryActionsProvider)
        .toggle('sample-today', 2, entries.entries.first);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 201));
    expect(route.animation!.isDismissed, isTrue);
    await frames(const Duration(milliseconds: 1200), 'after chat');
  });

  test('chat reveal goes from the button to the whole page (11.6)', () {
    const size = Size(390, 844);
    final start = ChatRevealClipper(0).getClip(size);
    expect(start.width, 160);
    expect(start.height, chatButtonHeight);
    expect(start.center.dx, 195);
    expect(start.tlRadiusX, chatButtonHeight / 2);
    final end = ChatRevealClipper(1).getClip(size);
    expect(end.outerRect, Offset.zero & size);
    expect(end.tlRadiusX, 0);
  });

  testWidgets('"Rozmowa" spreads into the chat panel (11.6)', (tester) async {
    final c = await pumpDashboard(
      tester,
      extra: [chatApiProvider.overrideWithValue(FakeChatApi())],
    );
    await c.read(aiConsentProvider.notifier).give();
    await tester.tap(find.text('Rozmowa'));
    await tester.pump();
    await tester.pump(chatRevealDuration * 0.4);
    RRect clip() {
      final w = tester.widget<ClipRRect>(find.byKey(const Key('chat-reveal')));
      return w.clipper!.getClip(const Size(390, 844));
    }

    final mid = clip();
    expect(mid.width, inExclusiveRange(160, 390));
    expect(mid.height, inExclusiveRange(chatButtonHeight, 844));
    await tester.pump(chatRevealDuration);
    expect(clip().outerRect, const Rect.fromLTWH(0, 0, 390, 844));
    expect(find.byType(ChatScreen), findsOneWidget);
  });

  testWidgets('tint buttons are 48 pt and labelled', (tester) async {
    await pumpDashboard(tester);
    await openToday(tester);
    expect(
      tester.getSize(find.byKey(const Key('tint-sky'))),
      const Size(48, 48),
    );
    expect(find.bySemanticsLabel('błękit'), findsOneWidget);
    expect(find.byType(ChecklistRow), findsWidgets);
  });
}

class _ReduceOn extends ReduceMotionSetting {
  @override
  bool build() => true;
}
