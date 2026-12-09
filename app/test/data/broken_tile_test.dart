import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/theme/tokens.dart';

Tile tile(String id, int position) => Tile(
  id: id,
  userId: 'u1',
  key: id,
  title: 'Kafelek $id',
  icon: 'sparkle',
  tint: TileTint.sky,
  size: TileSize.medium,
  position: position,
  blocks: const [Block(type: BlockType.status)],
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LocalDb db;

  setUp(() => db = LocalDb(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> corrupt(String id, String column, String value) =>
      db.customUpdate(
        'UPDATE tiles SET $column = ? WHERE id = ?',
        variables: [Variable.withString(value), Variable.withString(id)],
      );

  for (final (column, value) in [
    ('tint', 'ultraviolet'),
    ('size', 'huge'),
    ('blocks', '{not json'),
    ('next_up', '[1, 2'),
    ('blocks', '{"type": "status"}'),
  ]) {
    test('a tile with bad $column is skipped, the others stay', () async {
      await db.saveTiles([tile('a', 0), tile('b', 1), tile('c', 2)]);
      await corrupt('b', column, value);

      expect([for (final t in await db.allTiles()) t.id], ['a', 'c']);
      final watched = await db.watchTiles().first;
      expect([for (final t in watched) t.id], ['a', 'c']);
    });
  }

  test(
    'a block with an unknown source kind is skipped like an unknown type',
    () {
      final t = Tile.fromJson({
        ...tile('a', 0).toJson(),
        'blocks': [
          {'type': 'status'},
          {
            'type': 'checklist',
            'source': {'kind': 'telepathy'},
          },
          {'type': 'hologram'},
        ],
      });
      expect([for (final b in t.blocks) b.type], [BlockType.status]);
    },
  );
}
