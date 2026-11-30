import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/tile.dart';
import '../../theme/tokens.dart';
import '../../tiles/block_data.dart';
import 'dashboard_screen.dart' show clockProvider;

/// Hardcoded tiles and block values for stage 0.
/// Replaced by the local database in tasks 1.6 and 1.10.
const _src = Source(kind: SourceKind.today);

final sampleTiles = <Tile>[
  const Tile(
    id: 'sample-today',
    userId: 'local',
    key: 'today',
    title: 'Na dziś',
    icon: 'check_square',
    tint: TileTint.lavender,
    size: TileSize.large,
    position: 0,
    blocks: [
      Block(type: BlockType.progress, variant: 'bar', source: _src),
      Block(type: BlockType.nextUp),
      Block(type: BlockType.checklist, source: _src),
    ],
    nextUp: NextUp(text: 'pranie', durationMin: 10),
  ),
  const Tile(
    id: 'sample-gym',
    userId: 'local',
    key: 'gym',
    title: 'Siłownia',
    icon: 'dumbbell',
    tint: TileTint.sky,
    size: TileSize.small,
    position: 1,
    blocks: [Block(type: BlockType.status)],
    statusText: 'Dziś odpoczynek. Pamiętaj o kreatynie.',
  ),
  const Tile(
    id: 'sample-fridge',
    userId: 'local',
    key: 'fridge',
    title: 'Lodówka',
    icon: 'fridge',
    tint: TileTint.mint,
    size: TileSize.small,
    position: 2,
    attention: TileAttention.nudge,
    blocks: [
      Block(
        type: BlockType.chips,
        source: Source(kind: SourceKind.pantry, filter: 'running_out'),
      ),
    ],
  ),
  const Tile(
    id: 'sample-birthdays',
    userId: 'local',
    key: 'birthdays',
    title: 'Urodziny',
    icon: 'cake',
    tint: TileTint.sand,
    size: TileSize.medium,
    position: 3,
    blocks: [
      Block(
        type: BlockType.countdown,
        source: Source(kind: SourceKind.events, scope: 'tile', limit: 1),
      ),
      Block(type: BlockType.status),
    ],
    statusText: 'Może kupić książkę, o której mówił w zeszłym tygodniu?',
  ),
  const Tile(
    id: 'sample-bare-minimum',
    userId: 'local',
    key: 'bare_minimum',
    title: 'Bare minimum',
    icon: 'heart',
    tint: TileTint.blush,
    size: TileSize.small,
    position: 4,
    pinned: TilePinned.bottom,
    blocks: [
      Block(
        type: BlockType.progress,
        variant: 'drop',
        source: Source(kind: SourceKind.routines, scope: 'bare_minimum'),
      ),
    ],
  ),
];

/// Block values by tile id, aligned with each tile's `blocks`.
class SampleBlockData extends Notifier<Map<String, List<BlockData?>>> {
  @override
  Map<String, List<BlockData?>> build() {
    final now = ref.read(clockProvider)();
    return {
      'sample-today': [
        const ProgressData(done: 3, total: 5),
        null,
        const EntriesData([
          ListEntry(id: 't1', label: 'Mycie zębów', done: true),
          ListEntry(id: 't2', label: 'Kreatyna', done: true),
          ListEntry(id: 't3', label: 'Pranie'),
          ListEntry(id: 't4', label: 'Odkurzanie'),
          ListEntry(id: 't5', label: 'Rozciąganie', done: true),
        ]),
      ],
      'sample-gym': [null],
      'sample-fridge': [
        const EntriesData([
          ListEntry(id: 'p1', label: 'mleko'),
          ListEntry(id: 'p2', label: 'jajka'),
          ListEntry(id: 'p3', label: 'masło'),
        ]),
      ],
      'sample-birthdays': [
        CountdownData(title: 'Bartek', date: now.add(const Duration(days: 4))),
        null,
      ],
      'sample-bare-minimum': [const ProgressData(done: 2, total: 3)],
    };
  }

  /// Toggles an entry of a checklist/chips block. Progress blocks in the
  /// same tile follow the checklist (sample data only).
  void toggle(String tileId, int blockIndex, String entryId) {
    final blocks = [...?state[tileId]];
    final data = blocks[blockIndex];
    if (data is! EntriesData) return;
    final entries = [
      for (final e in data.entries)
        e.id == entryId ? e.copyWith(done: !e.done) : e,
    ];
    blocks[blockIndex] = EntriesData(entries);
    for (var i = 0; i < blocks.length; i++) {
      if (blocks[i] is ProgressData) {
        blocks[i] = ProgressData(
          done: entries.where((e) => e.done).length,
          total: entries.length,
        );
      }
    }
    state = {...state, tileId: blocks};
  }

  /// Entries of all list blocks of a tile, with their block index.
  List<(int, ListEntry)> entriesOf(String tileId) => [
    for (final (i, d) in (state[tileId] ?? const <BlockData?>[]).indexed)
      if (d is EntriesData)
        for (final e in d.entries) (i, e),
  ];

  void _editEntries(
    String tileId,
    int blockIndex,
    List<ListEntry> Function(List<ListEntry>) f,
  ) {
    final blocks = [...?state[tileId]];
    final data = blocks[blockIndex];
    if (data is! EntriesData) return;
    blocks[blockIndex] = EntriesData(f([...data.entries]));
    state = {...state, tileId: blocks};
  }

  void rename(String tileId, int blockIndex, String entryId, String label) =>
      _editEntries(
        tileId,
        blockIndex,
        (list) => [
          for (final e in list)
            e.id == entryId
                ? ListEntry(id: e.id, label: label, done: e.done)
                : e,
        ],
      );

  /// Removes an entry; returns where it was so it can be restored.
  (int, ListEntry)? remove(String tileId, int blockIndex, String entryId) {
    final data = state[tileId]?[blockIndex];
    if (data is! EntriesData) return null;
    final at = data.entries.indexWhere((e) => e.id == entryId);
    if (at < 0) return null;
    final entry = data.entries[at];
    _editEntries(tileId, blockIndex, (list) => list..removeAt(at));
    return (at, entry);
  }

  void insert(String tileId, int blockIndex, int at, ListEntry entry) =>
      _editEntries(
        tileId,
        blockIndex,
        (list) => list..insert(at.clamp(0, list.length), entry),
      );

  /// First list block of a tile, or null if it has none.
  int? listBlockOf(String tileId) {
    final i = (state[tileId] ?? const <BlockData?>[]).indexWhere(
      (d) => d is EntriesData,
    );
    return i < 0 ? null : i;
  }

  void move(String fromTile, int blockIndex, String entryId, String toTile) {
    final target = listBlockOf(toTile);
    if (target == null) return;
    final removed = remove(fromTile, blockIndex, entryId);
    if (removed == null) return;
    _editEntries(toTile, target, (list) => list..add(removed.$2));
  }
}

final sampleBlockDataProvider =
    NotifierProvider<SampleBlockData, Map<String, List<BlockData?>>>(
      SampleBlockData.new,
    );
