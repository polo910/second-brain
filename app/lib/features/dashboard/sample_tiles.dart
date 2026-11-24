import '../../data/tile.dart';
import '../../theme/tokens.dart';

/// Hardcoded tiles for stage 0. Replaced by the local database in task 1.6.
const sampleTiles = <Tile>[
  Tile(
    id: 'sample-today',
    userId: 'local',
    key: 'today',
    title: 'Na dziś',
    icon: 'check_square',
    tint: TileTint.lavender,
    size: TileSize.medium,
    position: 0,
  ),
  Tile(
    id: 'sample-gym',
    userId: 'local',
    key: 'gym',
    title: 'Siłownia',
    icon: 'dumbbell',
    tint: TileTint.sky,
    size: TileSize.small,
    position: 1,
  ),
  Tile(
    id: 'sample-fridge',
    userId: 'local',
    key: 'fridge',
    title: 'Lodówka',
    icon: 'fridge',
    tint: TileTint.mint,
    size: TileSize.small,
    position: 2,
    attention: TileAttention.nudge,
  ),
  Tile(
    id: 'sample-ideas',
    userId: 'local',
    key: 'ideas',
    title: 'Pomysły',
    icon: 'lightbulb',
    tint: TileTint.sand,
    size: TileSize.medium,
    position: 3,
  ),
  Tile(
    id: 'sample-bare-minimum',
    userId: 'local',
    key: 'bare_minimum',
    title: 'Bare minimum',
    icon: 'heart',
    tint: TileTint.blush,
    size: TileSize.medium,
    position: 4,
    pinned: TilePinned.bottom,
  ),
];
