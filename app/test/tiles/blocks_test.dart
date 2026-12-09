import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/l10n/app_localizations_pl.dart';
import 'package:second_brain/theme/app_theme.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/block_data.dart';
import 'package:second_brain/tiles/blocks.dart';
import 'package:second_brain/tiles/fit_column.dart';
import 'package:second_brain/tiles/forecast.dart';
import 'package:second_brain/tiles/icons.dart';
import 'package:second_brain/tiles/low_poly.dart';

import '../helpers/app_fonts.dart';
import '../helpers/pump_app.dart';

final now = DateTime(2026, 11, 24, 10);

Tile tileWith({String? statusText, NextUp? nextUp, DateTime? validUntil}) =>
    Tile(
      id: 't',
      userId: 'u',
      key: 'k',
      title: 'Test',
      icon: 'sparkle',
      tint: TileTint.lavender,
      size: TileSize.medium,
      position: 0,
      statusText: statusText,
      nextUp: nextUp,
      statusValidUntil: validUntil,
    );

Future<void> pumpBlock(WidgetTester tester, Widget? block) async {
  await pumpThemed(
    tester,
    Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [?block]),
      ),
    ),
  );
}

const entries = [
  ListEntry(id: 'a', label: 'Mycie zębów', done: true),
  ListEntry(id: 'b', label: 'Pranie'),
  ListEntry(id: 'c', label: 'Odkurzanie'),
  ListEntry(id: 'd', label: 'Rozciąganie'),
  ListEntry(id: 'e', label: 'Kreatyna'),
  ListEntry(id: 'f', label: 'Woda'),
];

Widget? block(
  BlockType type, {
  Tile? tile,
  String? variant,
  int? maxVisible,
  BlockData? data,
  TileSize size = TileSize.medium,
  void Function(String)? onToggle,
}) => buildBlock(
  tile: tile ?? tileWith(),
  block: Block(type: type, variant: variant, maxVisible: maxVisible),
  size: size,
  now: now,
  data: data,
  onToggle: onToggle == null ? null : (e) => onToggle(e.id),
);

void main() {
  setUpAll(loadAppFonts);

  group('status and next_up', () {
    testWidgets('status shows the AI text', (tester) async {
      await pumpBlock(
        tester,
        block(BlockType.status, tile: tileWith(statusText: 'Hej')),
      );
      expect(find.text('Hej'), findsOneWidget);
    });

    test('status and next_up are hidden after status_valid_until', () {
      final expired = tileWith(
        statusText: 'Wczoraj',
        nextUp: const NextUp(text: 'x'),
        validUntil: now.subtract(const Duration(minutes: 1)),
      );
      expect(block(BlockType.status, tile: expired), isNull);
      expect(block(BlockType.nextUp, tile: expired), isNull);
      expect(block(BlockType.status), isNull, reason: 'no text');
    });

    testWidgets('next_up with and without duration', (tester) async {
      await pumpBlock(
        tester,
        block(
          BlockType.nextUp,
          tile: tileWith(
            nextUp: const NextUp(text: 'odkurzanie', durationMin: 15),
          ),
        ),
      );
      expect(find.text('Następne: odkurzanie, ~15 min'), findsOneWidget);

      await pumpBlock(
        tester,
        block(
          BlockType.nextUp,
          tile: tileWith(nextUp: const NextUp(text: 'pranie')),
        ),
      );
      expect(find.text('Następne: pranie'), findsOneWidget);
    });
  });

  group('progress', () {
    testWidgets('bar shows "3 z 5"', (tester) async {
      await pumpBlock(
        tester,
        block(
          BlockType.progress,
          variant: 'bar',
          data: const ProgressData(done: 3, total: 5),
        ),
      );
      expect(find.text('3 z 5'), findsOneWidget);
      expect(find.byIcon(AppIcons.check), findsNothing);
      final paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ProgressBarPainter,
        ),
      );
      expect((paint.painter! as ProgressBarPainter).fraction, 0.6);
    });

    ProgressBarPainter barPainter(WidgetTester tester) =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is ProgressBarPainter,
                  ),
                )
                .painter!
            as ProgressBarPainter;

    Future<void> pumpBar(WidgetTester tester, int done, {bool still = false}) =>
        pumpBlock(
          tester,
          MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: block(
              BlockType.progress,
              variant: 'bar',
              data: ProgressData(done: done, total: 5),
            )!,
          ),
        );

    testWidgets('bar pours to the new value with a ripple (11.2)', (
      tester,
    ) async {
      await pumpBar(tester, 3);
      expect(barPainter(tester).ripple, 0);
      await pumpBar(tester, 4);
      await tester.pump(pourDuration * 0.25);
      final mid = barPainter(tester);
      expect(mid.fraction, inExclusiveRange(0.6, 0.8));
      expect(mid.ripple, greaterThan(0));
      await tester.pump(pourDuration);
      expect(barPainter(tester).fraction, closeTo(0.8, 1e-9));
      expect(barPainter(tester).ripple, 0);
    });

    testWidgets('reduced motion: bar jumps to the value', (tester) async {
      await pumpBar(tester, 3, still: true);
      await pumpBar(tester, 4, still: true);
      await tester.pump();
      expect(barPainter(tester).fraction, closeTo(0.8, 1e-9));
      expect(barPainter(tester).ripple, 0);
    });

    testWidgets('drop shows a percentage', (tester) async {
      await pumpBlock(
        tester,
        block(
          BlockType.progress,
          variant: 'drop',
          data: const ProgressData(done: 2, total: 3),
        ),
      );
      expect(find.text('67%'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ProgressDropPainter,
        ),
        findsOneWidget,
      );
    });

    testWidgets('completion shows ✓', (tester) async {
      await pumpBlock(
        tester,
        block(BlockType.progress, data: const ProgressData(done: 5, total: 5)),
      );
      expect(find.byIcon(AppIcons.check), findsOneWidget);
    });

    test('ProgressData handles zero total', () {
      expect(const ProgressData(done: 0, total: 0).fraction, 0);
      expect(const ProgressData(done: 7, total: 5).fraction, 1);
    });

    test('LowPolyPalette darkens in light themes and lightens in dark', () {
      const tint = Color(0xFF808080);
      final light = LowPolyPalette(tint, dark: false).shades;
      final dark = LowPolyPalette(tint, dark: true).shades;
      double l(Color c) => HSLColor.fromColor(c).lightness;
      expect(l(light[0]), lessThan(l(tint)));
      expect(l(light[2]), lessThan(l(light[1])));
      expect(l(dark[0]), greaterThan(l(tint)));
      expect(l(dark[2]), greaterThan(l(dark[1])));
    });

    test('missing data hides the block', () {
      expect(block(BlockType.progress), isNull);
    });
  });

  group('nextUpDone (D4)', () {
    const list = EntriesData([
      ListEntry(id: 'i1', label: 'Pranie', done: true),
      ListEntry(id: 'i2', label: 'Odkurzanie'),
    ]);
    test('by text, ignoring case and spaces', () {
      expect(nextUpDone(const NextUp(text: ' pranie'), [null, list]), isTrue);
      expect(nextUpDone(const NextUp(text: 'odkurzanie'), [list]), isFalse);
    });
    test('by item or routine id before text', () {
      expect(
        nextUpDone(const NextUp(text: 'pranie', itemId: 'i2'), [list]),
        isFalse,
      );
      expect(
        nextUpDone(const NextUp(text: 'x', routineId: 'i1'), [list]),
        isTrue,
      );
    });
    test('no matching entry: shown', () {
      expect(nextUpDone(const NextUp(text: 'nogi'), [list]), isFalse);
      expect(nextUpDone(const NextUp(text: 'nogi'), const []), isFalse);
    });
  });

  group('drop checkbox (11.1)', () {
    Future<void> pumpBox(
      WidgetTester tester,
      bool done, {
      bool still = false,
    }) => pumpBlock(
      tester,
      MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Center(child: DropCheckbox(done: done)),
      ),
    );

    testWidgets('fills like a drop from the center', (tester) async {
      await pumpBox(tester, false);
      final fill = find.byKey(const Key('drop-fill'));
      expect(tester.getSize(fill).width, 0);
      await pumpBox(tester, true);
      await tester.pump(dropFillDuration * 0.3);
      final mid = tester.getSize(fill).width;
      expect(mid, greaterThan(0));
      expect(mid, lessThan(31));
      // Centered: grows from the middle of the box.
      expect(
        tester.getCenter(fill),
        tester.getCenter(find.byType(DropCheckbox)),
      );
      await tester.pump(dropFillDuration);
      expect(tester.getSize(fill).width, 31);
    });

    testWidgets('reduced motion: only a fade', (tester) async {
      await pumpBox(tester, false, still: true);
      await pumpBox(tester, true, still: true);
      await tester.pump(const Duration(milliseconds: 75));
      final o = tester.widget<Opacity>(find.byKey(const Key('drop-fill')));
      expect(o.opacity, inExclusiveRange(0, 1));
      expect(tester.getSize(find.byKey(const Key('drop-fill'))).width, 22);
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        tester.widget<Opacity>(find.byKey(const Key('drop-fill'))).opacity,
        1,
      );
    });
  });

  group('checklist', () {
    testWidgets('shows max_visible entries and "+N więcej"', (tester) async {
      await pumpBlock(
        tester,
        block(
          BlockType.checklist,
          maxVisible: 3,
          data: const EntriesData(entries),
        ),
      );
      expect(find.text('Mycie zębów'), findsOneWidget);
      expect(find.text('Odkurzanie'), findsOneWidget);
      expect(find.text('Rozciąganie'), findsNothing);
      expect(find.text('+3 więcej'), findsOneWidget);
    });

    testWidgets('rows cut by tile height are counted in "+N więcej"', (
      tester,
    ) async {
      // 5 entries, limit 4, but the tile has room for only ~2 rows: the
      // shown rows plus the indicator must account for all 5.
      await pumpBlock(
        tester,
        SizedBox(
          width: 300,
          height: 150,
          child: FitColumn(
            children: [
              block(
                BlockType.checklist,
                maxVisible: 4,
                data: EntriesData(entries.take(5).toList()),
              )!,
            ],
          ),
        ),
      );
      final shownRows = find.byType(ChecklistRow).hitTestable().evaluate();
      expect(shownRows.length, inInclusiveRange(1, 3));
      final hidden = 5 - shownRows.length;
      final label = find.text('+$hidden więcej');
      expect(shownTexts(tester).where((t) => t.contains('więcej')), [
        '+$hidden więcej',
      ]);
      // The indicator may reach into the tile's bottom padding (12 px).
      expect(
        tester.getRect(label).bottom,
        lessThanOrEqualTo(16 + 150 + 12 + 0.01),
      );
    });

    Future<int> rowsShownAt(WidgetTester tester, double height, int n) async {
      await pumpBlock(
        tester,
        SizedBox(
          width: 300,
          height: height,
          child: FitColumn(
            children: [
              block(
                BlockType.checklist,
                maxVisible: 7,
                data: EntriesData(entries.take(n).toList()),
              )!,
            ],
          ),
        ),
      );
      return find.byType(ChecklistRow).hitTestable().evaluate().length;
    }

    testWidgets('free height is used: indicator does not cost a row (D3)', (
      tester,
    ) async {
      // 150 px: 3 rows (144) + "+2 więcej" (17) reaching into the padding;
      // before, the indicator pushed out the third row.
      expect(await rowsShownAt(tester, 150, 5), 3);
      expect(shownTexts(tester).where((t) => t.contains('więcej')), [
        '+2 więcej',
      ]);
    });

    testWidgets('"+N więcej" only when rows really do not fit (D3)', (
      tester,
    ) async {
      expect(await rowsShownAt(tester, 240, 5), 5);
      expect(shownTexts(tester).where((t) => t.contains('więcej')), isEmpty);
    });

    testWidgets('default max_visible depends on tile size', (tester) async {
      await pumpBlock(
        tester,
        block(
          BlockType.checklist,
          size: TileSize.small,
          data: const EntriesData(entries),
        ),
      );
      expect(find.byType(ChecklistRow), findsNWidgets(2));
      expect(find.text('+4 więcej'), findsOneWidget);
    });

    testWidgets('tap toggles and rows are at least 48 pt', (tester) async {
      final toggled = <String>[];
      await pumpBlock(
        tester,
        block(
          BlockType.checklist,
          data: const EntriesData(entries),
          onToggle: toggled.add,
        ),
      );
      await tester.tap(find.text('Pranie'));
      expect(toggled, ['b']);
      for (final row in tester.widgetList(find.byType(ChecklistRow))) {
        expect(
          tester.getSize(find.byWidget(row)).height,
          greaterThanOrEqualTo(48),
        );
      }
    });

    testWidgets('rows expose checked state to screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpBlock(
        tester,
        block(BlockType.checklist, data: const EntriesData(entries)),
      );
      expect(
        tester.getSemantics(find.byType(ChecklistRow).first),
        matchesSemantics(
          label: 'Mycie zębów',
          hasCheckedState: true,
          isChecked: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('chips', () {
    testWidgets('shows labels, ✓ when done, and toggles', (tester) async {
      final toggled = <String>[];
      await pumpBlock(
        tester,
        block(
          BlockType.chips,
          data: const EntriesData([
            ListEntry(id: 'm', label: 'mleko'),
            ListEntry(id: 'j', label: 'jajka', done: true),
          ]),
          onToggle: toggled.add,
        ),
      );
      expect(find.text('mleko'), findsOneWidget);
      expect(find.text('jajka'), findsOneWidget);
      expect(find.byIcon(AppIcons.check), findsOneWidget);
      await tester.tap(find.text('mleko'));
      expect(toggled, ['m']);
      expect(
        tester.getSize(find.byType(TileChip).first).height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  testWidgets('a running-out product says so to the screen reader (10.5)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpBlock(
      tester,
      block(
        BlockType.chips,
        data: const EntriesData([
          ListEntry(
            id: 'm',
            label: 'mleko',
            source: EntrySource.pantry,
            runningOut: true,
          ),
          ListEntry(id: 's', label: 'sól', source: EntrySource.pantry),
        ]),
      ),
    );
    expect(find.bySemanticsLabel('mleko, pewnie się kończy'), findsOneWidget);
    expect(find.bySemanticsLabel('sól'), findsOneWidget);
    expect(find.text('mleko'), findsOneWidget, reason: 'chip text unchanged');
    handle.dispose();
  });

  test('no UI text judges whether food is still good to eat (10.5)', () {
    final arb = File('lib/l10n/app_pl.arb').readAsStringSync().toLowerCase();
    for (final phrase in ['nadaje się', 'do jedzenia', 'zepsu', 'przetermin']) {
      expect(arb.contains(phrase), isFalse, reason: phrase);
    }
  });

  group('countdown', () {
    Future<void> pumpCountdown(WidgetTester tester, int days) => pumpBlock(
      tester,
      block(
        BlockType.countdown,
        data: CountdownData(
          title: 'Urodziny mamy',
          date: DateTime(2026, 11, 24 + days, 8),
        ),
      ),
    );

    testWidgets('today, tomorrow and in N days', (tester) async {
      await pumpCountdown(tester, 0);
      expect(find.text('Urodziny mamy dziś'), findsOneWidget);
      await pumpCountdown(tester, 1);
      expect(find.text('Urodziny mamy jutro'), findsOneWidget);
      await pumpCountdown(tester, 4);
      expect(find.text('Urodziny mamy za 4 dni'), findsOneWidget);
    });

    test('daysFrom counts calendar days', () {
      final d = CountdownData(title: 'x', date: DateTime(2026, 11, 25, 1));
      expect(d.daysFrom(DateTime(2026, 11, 24, 23)), 1);
    });
  });

  testWidgets('golden: all blocks', (tester) async {
    tester.view.physicalSize = const Size(400, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ?block(
                BlockType.status,
                tile: tileWith(statusText: 'Dziś odpoczynek po treningu.'),
              ),
              ?block(
                BlockType.nextUp,
                tile: tileWith(
                  nextUp: const NextUp(text: 'odkurzanie', durationMin: 15),
                ),
              ),
              ?block(
                BlockType.progress,
                data: const ProgressData(done: 3, total: 5),
              ),
              ?block(
                BlockType.progress,
                variant: 'drop',
                data: const ProgressData(done: 3, total: 5),
              ),
              ?block(
                BlockType.checklist,
                maxVisible: 3,
                data: const EntriesData(entries),
              ),
              ?block(
                BlockType.chips,
                data: const EntriesData([
                  ListEntry(id: 'm', label: 'mleko'),
                  ListEntry(id: 'j', label: 'jajka', done: true),
                ]),
              ),
              ?block(
                BlockType.countdown,
                data: CountdownData(
                  title: 'Bartek',
                  date: DateTime(2026, 11, 28),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/blocks_powder.png'),
    );
  });

  group('chart line', () {
    final weekly = [
      for (var i = 0; i < 9; i++)
        SeriesPoint(DateTime(2026, 9, 28 + 7 * i), 75 + i * 5 / 8),
    ];
    final squat = MetricSeriesData(
      label: 'Przysiad',
      unit: 'kg',
      points: weekly,
      showForecast: true,
      forecast: Forecast([
        for (var k = 1; k <= 4; k++)
          SeriesPoint(DateTime(2026, 11, 23 + 7 * k), 80 + k * 0.6),
      ]),
    );

    testWidgets('big number and at most 3 month labels', (tester) async {
      await pumpBlock(tester, block(BlockType.chart, data: squat));
      await tester.pumpAndSettle();
      expect(find.text('80 kg'), findsOneWidget);
      // Sep–Nov measured, forecast into December: first, middle, last.
      expect(find.text('wrz'), findsOneWidget);
      expect(find.text('lis'), findsOneWidget);
      expect(find.text('gru'), findsOneWidget);
      expect(find.text('paź'), findsNothing);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('no points: one encouraging sentence', (tester) async {
      await pumpBlock(
        tester,
        block(
          BlockType.chart,
          data: const MetricSeriesData(label: 'Przysiad', points: []),
        ),
      );
      expect(
        find.text('Pierwszy pomiar pojawi się tu po zapisaniu.'),
        findsOneWidget,
      );
    });

    test('screen reader text with change and forecast', () {
      final l10n = AppLocalizationsPl();
      expect(
        chartSemanticText(l10n, squat),
        'Przysiad: 80 kg, o 5 kg więcej niż 8 tygodni temu, '
        'przy tym tempie 82,4 kg za 4 tygodnie',
      );
      expect(
        chartSemanticText(
          l10n,
          MetricSeriesData(
            label: 'Waga',
            unit: 'kg',
            points: [
              SeriesPoint(DateTime(2026, 11, 2), 74),
              SeriesPoint(DateTime(2026, 11, 16), 72.5),
            ],
          ),
        ),
        'Waga: 72,5 kg, o 1,5 kg mniej niż 2 tygodnie temu',
      );
      expect(
        chartSemanticText(
          l10n,
          MetricSeriesData(
            label: 'Sen',
            unit: 'h',
            points: [SeriesPoint(DateTime(2026, 11, 23), 7)],
          ),
        ),
        'Sen: 7 h',
      );
    });

    test('painter: one measurement is a single hexagon, no line or area', () {
      final painter = ChartLinePainter(
        values: const [80],
        shades: const [Color(0xFF111111), Color(0xFF222222), Color(0xFF333333)],
        line: const Color(0xFF000000),
      );
      expect(
        (Canvas c) => painter.paint(c, const Size(100, 50)),
        paintsExactlyCountTimes(#drawPath, 1),
      );
      expect(
        (Canvas c) => painter.paint(c, const Size(100, 50)),
        paints..path(color: const Color(0xFF000000)),
      );
    });

    testWidgets('one measurement: the number next to the hexagon', (
      tester,
    ) async {
      await pumpBlock(
        tester,
        block(
          BlockType.chart,
          data: MetricSeriesData(
            label: 'Przysiad',
            unit: 'kg',
            points: [SeriesPoint(DateTime(2026, 11, 24), 80)],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('80 kg'), findsOneWidget);
      expect(
        find.text('Pierwszy pomiar pojawi się tu po zapisaniu.'),
        findsNothing,
      );
    });

    test('painter: line 2.5–3 pt with round caps and joins (34.2)', () {
      final painter = ChartLinePainter(
        values: const [1, 3, 2, 4],
        shades: const [Color(0xFF111111), Color(0xFF222222), Color(0xFF333333)],
        line: const Color(0xFF000000),
      );
      final strokes = <Paint>[];
      expect(
        (Canvas canvas) => painter.paint(canvas, const Size(100, 50)),
        paints..everything((method, args) {
          if (method == #drawPath && args[1] is Paint) {
            final paint = args[1] as Paint;
            if (paint.style == PaintingStyle.stroke) strokes.add(paint);
          }
          return true;
        }),
      );
      expect(strokes, isNotEmpty);
      for (final p in strokes) {
        expect(p.strokeWidth, inInclusiveRange(2.5, 3));
        expect(p.strokeCap, StrokeCap.round);
        expect(p.strokeJoin, StrokeJoin.round);
      }
    });

    test('painter: grows from the base, shades follow the slope', () {
      final painter = ChartLinePainter(
        values: const [1, 2, 2, 1],
        shades: const [Color(0xFF111111), Color(0xFF222222), Color(0xFF333333)],
        line: const Color(0xFF000000),
        grow: 0,
      );
      const size = Size(100, 50);
      expect(painter.layout(size).every((p) => p.dy == 50), isTrue);
      final full = ChartLinePainter(
        values: const [1, 2],
        forecast: const [3],
        shades: const [Color(0xFF111111), Color(0xFF222222), Color(0xFF333333)],
        line: const Color(0xFF000000),
      ).layout(size);
      expect(full.length, 3);
      expect(full.first.dy, greaterThan(full.last.dy)); // higher value = up
      expect(ChartLinePainter.slopeShade(1, 2, 1), 0);
      expect(ChartLinePainter.slopeShade(2, 2, 1), 1);
      expect(ChartLinePainter.slopeShade(2, 1, 1), 2);
      expect(ChartLinePainter.hexagon(Offset.zero, 3).length, 6);
    });

    testWidgets('golden: chart line in Powder and Dark', (tester) async {
      tester.view.physicalSize = const Size(400, 420);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Widget panel(AppThemeId theme) => Theme(
        data: buildTheme(themeTokens[theme]!),
        child: Builder(
          builder: (context) => Container(
            color: AppColors.of(context).tint(TileTint.lavender),
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?block(BlockType.chart, data: squat),
                const SizedBox(height: 12),
                ?block(
                  BlockType.chart,
                  data: MetricSeriesData(
                    label: 'Sen',
                    unit: 'h',
                    points: [SeriesPoint(DateTime(2026, 11, 23), 7)],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await pumpThemed(
        tester,
        Scaffold(
          body: Column(
            children: [panel(AppThemeId.powder), panel(AppThemeId.dark)],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/chart_line.png'),
      );
    });
  });

  group('week bars and stat', () {
    final week = MetricSeriesData(
      label: 'Trening',
      unit: 'min',
      points: [
        for (final (i, v) in [60.0, 0.0, 45.0, 0.0, 0.0, 75.0, 30.0].indexed)
          SeriesPoint(DateTime(2026, 11, 18 + i), v),
      ],
    );
    Widget? stat(String variant, StatData data) => buildBlock(
      tile: tileWith(),
      block: Block(type: BlockType.stat, variant: variant),
      size: TileSize.medium,
      now: now,
      data: data,
    );
    const days5of7 = [true, true, false, true, true, false, true];

    testWidgets('week bars show active days', (tester) async {
      await pumpBlock(
        tester,
        buildBlock(
          tile: tileWith(),
          block: const Block(type: BlockType.chart, variant: 'week_bars'),
          size: TileSize.medium,
          now: now,
          data: week,
        ),
      );
      expect(find.text('4 dni w tygodniu'), findsOneWidget);
      final bars = WeekBarsPainter(
        values: [for (final p in week.points) p.value],
        shades: const [Color(0xFF111111), Color(0xFF222222), Color(0xFF333333)],
      ).bars(const Size(70, 30));
      expect(bars.length, 7);
      expect(bars[5].height, 30); // the highest day fills the height
      expect(bars[1].height, WeekBarsPainter.stub);
    });

    testWidgets('week bars grow from the base with a spring (34.1)', (
      tester,
    ) async {
      final block = buildBlock(
        tile: tileWith(),
        block: const Block(type: BlockType.chart, variant: 'week_bars'),
        size: TileSize.medium,
        now: now,
        data: week,
      );
      WeekBarsPainter painter() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<WeekBarsPainter>()
          .single;
      await pumpBlock(tester, block);
      expect(painter().grow, 0);
      await tester.pump(ChartLineBlock.growDuration * 0.5);
      expect(painter().grow, inExclusiveRange(0.3, 1.2));
      await tester.pump(ChartLineBlock.growDuration);
      expect(painter().grow, 1);

      final grown = WeekBarsPainter(
        values: [for (final p in week.points) p.value],
        shades: const [Color(0xFF111111), Color(0xFF222222), Color(0xFF333333)],
        grow: 0.5,
      ).bars(const Size(70, 30));
      expect(grown[5].height, 15);
      expect(grown[5].bottom, 30, reason: 'grows from the base');
    });

    testWidgets('week bars: reduced motion shows them at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpBlock(
        tester,
        buildBlock(
          tile: tileWith(),
          block: const Block(type: BlockType.chart, variant: 'week_bars'),
          size: TileSize.medium,
          now: now,
          data: week,
        ),
      );
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<WeekBarsPainter>()
          .single;
      expect(painter.grow, 1);
    });

    testWidgets('stat number: value with unit and label', (tester) async {
      await pumpBlock(
        tester,
        stat(
          'number',
          const StatData(
            value: 80,
            unit: 'kg',
            label: 'Przysiad',
            last7: [],
            streak: 0,
          ),
        ),
      );
      expect(find.text('80 kg'), findsOneWidget);
      expect(find.text('Przysiad'), findsOneWidget);
      expect(
        stat('number', const StatData(last7: [], streak: 0)),
        isNull,
        reason: 'no value yet → no block',
      );
    });

    testWidgets('streak never shows zero or a broken streak', (tester) async {
      await pumpBlock(
        tester,
        stat('streak', const StatData(last7: days5of7, streak: 4)),
      );
      expect(find.text('4 dni z rzędu'), findsOneWidget);
      await pumpBlock(
        tester,
        stat('streak', const StatData(last7: days5of7, streak: 1)),
      );
      expect(find.text('5 z ostatnich 7 dni'), findsOneWidget);
      await pumpBlock(
        tester,
        stat('streak', StatData(last7: List.filled(7, false), streak: 0)),
      );
      expect(find.textContaining('0'), findsNothing);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    test('screen reader texts', () {
      final l10n = AppLocalizationsPl();
      expect(
        statSemanticText(
          l10n,
          const StatData(last7: days5of7, streak: 4, label: 'Woda'),
          'streak',
        ),
        'Woda: 4 dni z rzędu',
      );
      expect(
        statSemanticText(
          l10n,
          const StatData(
            value: 72.5,
            unit: 'kg',
            label: 'Waga',
            last7: [],
            streak: 0,
          ),
          'number',
        ),
        'Waga: 72,5 kg',
      );
    });

    testWidgets('golden: week bars, stats and slider', (tester) async {
      tester.view.physicalSize = const Size(400, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpThemed(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => Container(
              color: AppColors.of(context).tint(TileTint.mint),
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ?buildBlock(
                    tile: tileWith(),
                    block: const Block(
                      type: BlockType.chart,
                      variant: 'week_bars',
                    ),
                    size: TileSize.medium,
                    now: now,
                    data: week,
                  ),
                  const SizedBox(height: 12),
                  ?stat(
                    'number',
                    const StatData(
                      value: 80,
                      unit: 'kg',
                      label: 'Przysiad',
                      last7: [],
                      streak: 0,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ?stat('streak', const StatData(last7: days5of7, streak: 1)),
                  const SizedBox(height: 12),
                  ?buildBlock(
                    tile: tileWith(),
                    block: const Block(
                      type: BlockType.slider,
                      metricKey: 'energy',
                      min: 1,
                      max: 5,
                      step: 1,
                      label: 'Energia dziś',
                    ),
                    size: TileSize.medium,
                    now: now,
                    data: const SliderData(4),
                    onSlide: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      // Bars finish growing first (34.1).
      await tester.pump(ChartLineBlock.growDuration);
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/week_bars_stat_slider.png'),
      );
    });
  });

  testWidgets('slider label equal to the tile title is hidden but read (D5)', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpBlock(
      tester,
      buildBlock(
        tile: tileWith(),
        block: const Block(
          type: BlockType.slider,
          metricKey: 'energy',
          min: 1,
          max: 5,
          step: 1,
          label: 'test ',
        ),
        size: TileSize.medium,
        now: now,
        onSlide: (_) {},
      ),
    );
    expect(find.text('test '), findsNothing);
    expect(find.bySemanticsLabel('test '), findsOneWidget);
    semantics.dispose();
  });

  group('slider', () {
    Widget? slider({double? value, void Function(double)? onSlide}) =>
        buildBlock(
          tile: tileWith(),
          block: const Block(
            type: BlockType.slider,
            metricKey: 'energy',
            min: 1,
            max: 5,
            step: 1,
            label: 'Energia dziś',
          ),
          size: TileSize.medium,
          now: now,
          data: SliderData(value),
          onSlide: onSlide,
        );

    testWidgets('shows the label, saves on release', (tester) async {
      final saved = <double>[];
      await pumpBlock(tester, slider(onSlide: saved.add));
      expect(find.text('Energia dziś'), findsOneWidget);
      expect(find.text('3'), findsNothing, reason: 'not rated yet');
      final box = tester.getRect(find.byType(Slider));
      await tester.tapAt(Offset(box.right - 4, box.center.dy));
      await tester.pumpAndSettle();
      expect(saved, [5]);
      expect(find.text('5'), findsOneWidget);
      expect(
        tester.getSize(find.byType(Slider)).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('today value and a slider for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpBlock(tester, slider(value: 2, onSlide: (_) {}));
      expect(find.text('2'), findsOneWidget);
      expect(find.semantics.byValue('Energia dziś: 2'), findsOne);
      final node = find.semantics.byValue('Energia dziś: 2').evaluate().single;
      expect(node.increasedValue, 'Energia dziś: 3');
      expect(node.decreasedValue, 'Energia dziś: 1');
      handle.dispose();
    });

    test('crystal knob flattens while dragged', () {
      final still = CrystalThumbShape.corners(Offset.zero, 10, 0);
      final pressed = CrystalThumbShape.corners(Offset.zero, 10, 1);
      double height(List<Offset> p) =>
          p.map((o) => o.dy).reduce(math.max) -
          p.map((o) => o.dy).reduce(math.min);
      expect(still.length, 8);
      expect(height(pressed), lessThan(height(still)));
    });
  });

  testWidgets('quota routine row shows week progress, read with the label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpBlock(
      tester,
      ChecklistRow(
        entry: const ListEntry(
          id: 'g',
          label: 'Trening',
          source: EntrySource.routine,
          weekCount: 2,
          weekGoal: 3,
        ),
        onTap: () {},
      ),
    );
    expect(find.text('Trening'), findsOneWidget);
    expect(find.text('2 z 3 w tym tygodniu'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Trening, 2 z 3 w tym tygodniu'),
      findsOneWidget,
    );

    await pumpBlock(
      tester,
      ChecklistRow(
        entry: const ListEntry(id: 'z', label: 'Zęby'),
        onTap: () {},
      ),
    );
    expect(find.textContaining('w tym tygodniu'), findsNothing);
    handle.dispose();
  });
}

// Texts of the "+N więcej" lines the list column actually shows.
List<String> shownTexts(WidgetTester tester) {
  final list = tester
      .renderObjectList<RenderFitColumn>(find.byType(FitColumn))
      .firstWhere((r) => r.tails > 0);
  final out = <String>[];
  for (final e in find.byType(MoreEntries).evaluate()) {
    final box = e.renderObject! as RenderBox;
    if (box.parent == list && list.isShown(box)) {
      out.add((e.widget as MoreEntries).count.toString());
    }
  }
  return [for (final c in out) '+$c więcej'];
}
