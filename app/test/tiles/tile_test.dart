import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/tile.dart';

// Example from spec 4.2 (ids replaced by sample values).
const exampleJson = '''
{
  "id": "11111111-1111-1111-1111-111111111111",
  "user_id": "22222222-2222-2222-2222-222222222222",
  "key": "gym",
  "title": "Siłownia",
  "icon": "dumbbell",
  "tint": "lavender",
  "size": "medium",
  "position": 3,
  "user_positioned": false,
  "pinned": "none",
  "state": "active",
  "attention": "calm",
  "blocks": [
    { "type": "status" },
    { "type": "chart", "variant": "line",
      "source": { "kind": "metric", "key": "squat_kg", "range_days": 56, "agg": "max", "bucket": "week" } },
    { "type": "next_up" }
  ],
  "status_text": "Dziś odpoczynek po wczorajszym treningu. Pamiętaj o kreatynie.",
  "status_valid_until": "2026-11-17T03:00:00Z",
  "next_up": { "text": "Czwartek: nogi", "item_id": null, "routine_id": "33333333-3333-3333-3333-333333333333", "duration_min": 60 },
  "generated_at": "2026-11-16T07:00:00Z"
}
''';

Map<String, dynamic> example() =>
    jsonDecode(exampleJson) as Map<String, dynamic>;

void main() {
  test('parses the contract example', () {
    final tile = Tile.fromJson(example());

    expect(tile.key, 'gym');
    expect(tile.title, 'Siłownia');
    expect(tile.icon, 'dumbbell');
    expect(tile.tint, TileTint.lavender);
    expect(tile.size, TileSize.medium);
    expect(tile.position, 3);
    expect(tile.userPositioned, isFalse);
    expect(tile.pinned, TilePinned.none);
    expect(tile.state, TileState.active);
    expect(tile.attention, TileAttention.calm);
    expect(tile.blocks.map((b) => b.type), [
      BlockType.status,
      BlockType.chart,
      BlockType.nextUp,
    ]);

    final chart = tile.blocks[1];
    expect(chart.variant, 'line');
    expect(chart.source!.kind, SourceKind.metric);
    expect(chart.source!.key, 'squat_kg');
    expect(chart.source!.rangeDays, 56);
    expect(chart.source!.agg, 'max');
    expect(chart.source!.bucket, 'week');

    expect(tile.statusText, startsWith('Dziś odpoczynek'));
    expect(tile.statusValidUntil, DateTime.utc(2026, 11, 17, 3));
    expect(tile.nextUp!.text, 'Czwartek: nogi');
    expect(tile.nextUp!.itemId, isNull);
    expect(tile.nextUp!.durationMin, 60);
    expect(tile.generatedAt, DateTime.utc(2026, 11, 16, 7));
  });

  test('toJson round-trips the example', () {
    final json = Tile.fromJson(example()).toJson();
    final expected = example();
    for (final field in ['status_valid_until', 'generated_at']) {
      expect(
        DateTime.parse(json[field] as String),
        DateTime.parse(expected[field] as String),
      );
      json.remove(field);
      expected.remove(field);
    }
    expect(json, expected);
  });

  test('parses all source kinds and block fields', () {
    final json = example()
      ..['blocks'] = [
        {
          'type': 'progress',
          'variant': 'bar',
          'source': {'kind': 'today'},
        },
        {
          'type': 'checklist',
          'max_visible': 4,
          'source': {'kind': 'items', 'scope': 'backlog', 'item_kind': 'task'},
        },
        {
          'type': 'stat',
          'variant': 'streak',
          'label': 'dni',
          'source': {'kind': 'routines', 'scope': 'bare_minimum'},
        },
        {
          'type': 'countdown',
          'source': {'kind': 'events', 'scope': 'all', 'limit': 3},
        },
        {
          'type': 'chips',
          'source': {'kind': 'pantry', 'filter': 'running_out'},
        },
        {
          'type': 'slider',
          'metric_key': 'energy',
          'min': 1,
          'max': 5,
          'step': 1,
          'label': 'Energia',
        },
      ];
    final tile = Tile.fromJson(json);
    expect(tile.blocks.map((b) => b.source?.kind), [
      SourceKind.today,
      SourceKind.items,
      SourceKind.routines,
      SourceKind.events,
      SourceKind.pantry,
      null,
    ]);
    expect(tile.blocks[1].maxVisible, 4);
    expect(tile.blocks[1].source!.itemKind, 'task');
    expect(tile.blocks[3].source!.limit, 3);
    expect(tile.blocks[4].source!.filter, 'running_out');
    final slider = tile.blocks[5];
    expect(
      [slider.metricKey, slider.min, slider.max, slider.step, slider.label],
      ['energy', 1, 5, 1, 'Energia'],
    );
    expect(Tile.fromJson(tile.toJson()).toJson(), tile.toJson());
  });

  test('skips unknown block types', () {
    final json = example()
      ..['blocks'] = [
        {'type': 'hologram'},
        {'type': 'status'},
      ];
    expect(Tile.fromJson(json).blocks.single.type, BlockType.status);
  });

  test('defaults optional fields', () {
    final json = example()
      ..remove('pinned')
      ..remove('state')
      ..remove('attention')
      ..remove('user_positioned')
      ..remove('blocks')
      ..remove('next_up')
      ..remove('status_text')
      ..remove('status_valid_until')
      ..remove('generated_at');
    final tile = Tile.fromJson(json);
    expect(tile.pinned, TilePinned.none);
    expect(tile.state, TileState.active);
    expect(tile.attention, TileAttention.calm);
    expect(tile.userPositioned, isFalse);
    expect(tile.blocks, isEmpty);
    expect(tile.nextUp, isNull);
  });

  test('rejects invalid enum values and missing fields', () {
    expect(
      () => Tile.fromJson(example()..['tint'] = 'red'),
      throwsFormatException,
    );
    expect(
      () => Tile.fromJson(example()..['size'] = 'huge'),
      throwsFormatException,
    );
    expect(
      () => Tile.fromJson(example()..remove('title')),
      throwsFormatException,
    );
  });

  test('AI texts hide after status_valid_until', () {
    final tile = Tile.fromJson(example());
    expect(tile.aiTextVisibleAt(DateTime.utc(2026, 11, 17, 2, 59)), isTrue);
    expect(tile.aiTextVisibleAt(DateTime.utc(2026, 11, 17, 3)), isFalse);
  });
}
