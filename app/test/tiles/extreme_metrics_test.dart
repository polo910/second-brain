import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/l10n/app_localizations_pl.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/block_data.dart';
import 'package:second_brain/tiles/blocks.dart';
import 'package:second_brain/tiles/forecast.dart';

import '../helpers/app_fonts.dart';
import '../helpers/pump_app.dart';

/// 41.3: metric blocks with extreme data never throw and never show
/// "NaN" or "Infinity".
final now = DateTime(2026, 11, 24, 10);
final day0 = DateTime(2026, 11, 24);

List<SeriesPoint> series(List<double> values) => [
  for (var i = 0; i < values.length; i++)
    SeriesPoint(
      DateTime(day0.year, day0.month, day0.day - values.length + 1 + i),
      values[i],
    ),
];

final cases = <String, List<double>>{
  'one point': [80],
  'all equal': [5, 5, 5, 5, 5, 5],
  'negative': [-12.5, -3, -40, -0.1],
  'huge': [1e9, 2.5e9, 1e12],
  'tiny fractions': [0.01, 0.02, 0.015, 0.0001],
  'crossing zero': [-5, 0, 5, -5, 0, 5],
  '365 points': [for (var i = 0; i < 365; i++) (i % 17) * 1.5 + i / 10],
};

Tile tile(TileSize size) => Tile(
  id: 't',
  userId: 'u',
  key: 'k',
  title: 'Siłownia',
  icon: 'barbell',
  tint: TileTint.sky,
  size: size,
  position: 0,
);

void expectNoBadNumbers(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final text = w.data ?? w.textSpan?.toPlainText() ?? '';
    expect(text, isNot(contains('NaN')));
    expect(text, isNot(contains('Infinity')));
    expect(text, isNot(contains('∞')));
  }
  final semantics = tester.getSemantics(find.byType(Scaffold));
  void visit(SemanticsNode n) {
    expect(n.label, isNot(contains('NaN')));
    expect(n.label, isNot(contains('Infinity')));
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  visit(semantics);
}

void main() {
  setUpAll(loadAppFonts);

  for (final MapEntry(key: name, value: values) in cases.entries) {
    for (final variant in ['line', 'week_bars']) {
      for (final size in TileSize.values) {
        testWidgets('chart $variant, $name, ${size.name}', (tester) async {
          final handle = tester.ensureSemantics();
          final data = MetricSeriesData(
            label: 'Przysiad',
            unit: 'kg',
            points: series(values),
          );
          await pumpThemed(
            tester,
            Scaffold(
              body: Center(
                child: SizedBox(
                  width: size == TileSize.small ? 160 : 340,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ?buildBlock(
                        tile: tile(size),
                        block: Block(type: BlockType.chart, variant: variant),
                        size: size,
                        now: now,
                        data: data,
                        pickPoints: size == TileSize.large,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expectNoBadNumbers(tester);
          if (size == TileSize.large && variant == 'line') {
            // Dragging over the chart picks points without errors.
            final chart = find.byType(ChartLineBlock);
            final g = await tester.startGesture(tester.getCenter(chart));
            await g.moveBy(const Offset(-100, 0));
            await g.moveBy(const Offset(200, 0));
            await g.up();
            await tester.pumpAndSettle();
            expectNoBadNumbers(tester);
          }
          handle.dispose();
        });
      }
    }

    test('screen reader text and forecast, $name', () {
      final l10n = AppLocalizationsPl();
      final points = series(values);
      final text = chartSemanticText(
        l10n,
        MetricSeriesData(label: 'Przysiad', unit: 'kg', points: points),
      );
      expect(text, isNot(contains('NaN')));
      expect(text, isNot(contains('Infinity')));
      for (final agg in ['max', 'avg', 'sum', 'last']) {
        final f = forecast(
          [for (final p in points) (p.day, p.value)],
          day0,
          agg,
        );
        for (final p in f?.points ?? const <SeriesPoint>[]) {
          expect(p.value.isFinite, isTrue, reason: '$agg forecast');
        }
      }
    });
  }

  for (final value in [0.0, -7.25, 1e12, 0.0001]) {
    testWidgets('stat number $value', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpThemed(
        tester,
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 160,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ?buildBlock(
                    tile: tile(TileSize.small),
                    block: const Block(type: BlockType.stat, variant: 'number'),
                    size: TileSize.small,
                    now: now,
                    data: StatData(
                      value: value,
                      unit: 'kg',
                      last7: const [],
                      streak: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectNoBadNumbers(tester);
      handle.dispose();
    });
  }
}
