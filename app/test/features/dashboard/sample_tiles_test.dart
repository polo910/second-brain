import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/sample_tiles.dart';
import 'package:second_brain/tiles/block_data.dart';
import 'package:second_brain/tiles/blocks.dart';

void main() {
  final now = DateTime(2026, 11, 24, 9);

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('demo mode shows every kind of block', () {
    final data = container().read(sampleBlockDataProvider);
    final shown = <String>{};
    for (final tile in sampleTiles) {
      final values = data[tile.id]!;
      expect(values.length, tile.blocks.length, reason: tile.id);
      for (final (i, block) in tile.blocks.indexed) {
        final widget = buildBlock(
          tile: tile,
          block: block,
          size: tile.size,
          now: now,
          data: values[i],
        );
        if (widget != null) {
          shown.add('${block.type.json}/${block.variant ?? ''}');
          shown.add(block.type.json);
        }
      }
    }
    for (final type in BlockType.values) {
      expect(shown, contains(type.json));
    }
    expect(shown, containsAll(['chart/line', 'chart/week_bars']));
    expect(shown, containsAll(['stat/number', 'stat/streak']));
  });

  test('gym metric: a dozen-plus entries over 8 weeks with a forecast', () {
    final squats = sampleSquats(now);
    expect(squats.length, greaterThanOrEqualTo(12));
    final span = squats.last.$1.difference(squats.first.$1).inDays;
    expect(span, inInclusiveRange(49, 56));
    final chart = container()
        .read(sampleBlockDataProvider)['sample-gym']!
        .whereType<MetricSeriesData>()
        .single;
    expect(chart.points.length, greaterThanOrEqualTo(8));
    expect(chart.forecast, isNotNull);
  });

  test('demo slider updates today and its week bar', () {
    final c = container();
    c.read(sampleBlockDataProvider.notifier).setEnergy(9);
    final energy = c.read(sampleBlockDataProvider)['sample-energy']!;
    expect((energy[0]! as SliderData).value, 9);
    expect((energy[1]! as MetricSeriesData).points.last.value, 9);
  });
}
