// A moved entry never disappears (stage 93): only tiles that would list it
// are offered, and a list of one kind shows it as that kind.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/block_sources.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/block_values.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/block_data.dart';

Tile tile(String id, BlockType type, Source source) => Tile(
  id: id,
  userId: 'u1',
  key: id,
  title: id,
  icon: 'star',
  tint: TileTint.sky,
  size: TileSize.medium,
  position: 0,
  blocks: [Block(type: type, source: source)],
);

void main() {
  test('targets fit the entry; the kind follows the target list', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    const items = Source(kind: SourceKind.items, scope: 'tile');
    // Same blocks as the templates of tools.ts.
    final tiles = [
      tile('tasks', BlockType.checklist, items),
      tile('home', BlockType.checklist, items),
      tile(
        'shopping',
        BlockType.chips,
        const Source(
          kind: SourceKind.items,
          scope: 'tile',
          itemKind: 'shopping',
        ),
      ),
      tile(
        'routines',
        BlockType.checklist,
        const Source(kind: SourceKind.routines, scope: 'tile'),
      ),
      tile(
        'pantry',
        BlockType.chips,
        const Source(kind: SourceKind.pantry, filter: 'running_out'),
      ),
      tile('today', BlockType.checklist, const Source(kind: SourceKind.today)),
    ];
    await db.saveTiles(tiles);
    await db.applyRemoteRows('items', [
      {
        'id': 'i1',
        'user_id': 'u1',
        'tile_id': 'tasks',
        'kind': 'task',
        'title': 'mleko',
      },
    ]);
    final c = ProviderContainer(
      overrides: [localDbProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    c.listen(dashboardTilesProvider, (_, _) {});
    await pumpEventQueue();
    final actions = c.read(entryActionsProvider);
    const milk = ListEntry(id: 'i1', label: 'mleko', source: EntrySource.item);
    List<String> targets(ListEntry e) => [
      for (final t in actions.moveTargets('tasks', e)) t.id,
    ];
    expect(targets(milk), unorderedEquals(['home', 'shopping']));
    expect(
      targets(
        const ListEntry(id: 'r1', label: 'x', source: EntrySource.routine),
      ),
      ['routines'],
    );

    Future<List<String>> shown(String id) async {
      final t = tiles.firstWhere((t) => t.id == id);
      final data = BlockSources(
        await db.sourceSnapshot(),
        DateTime(2026, 12, 23, 10),
      ).forTiles([t])[id]!;
      return [for (final e in (data.first! as EntriesData).entries) e.label];
    }

    await actions.move('tasks', 0, milk, 'shopping');
    expect(await shown('shopping'), ['mleko']);
    expect((await db.select(db.items).getSingle()).kind, 'shopping');
    await actions.move('shopping', 0, milk, 'home');
    expect(await shown('home'), ['mleko']);
  });
}
