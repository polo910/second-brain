import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../tiles/block_data.dart';
import '../../tiles/blocks.dart';
import '../../tiles/icons.dart';
import '../../tiles/soft_body.dart';
import '../../tiles/soft_body_simulator.dart';
import '../../tiles/soft_tile.dart';
import '../../tiles/tile_card.dart';
import 'grid_layout.dart';
import 'sample_tiles.dart';

/// Tiles shown on the dashboard (stage 0: sample data).
final dashboardTilesProvider = Provider<List<Tile>>((ref) => sampleTiles);

/// Block values by tile id (stage 0: sample data).
final blockDataProvider = Provider<Map<String, List<BlockData?>>>(
  (ref) => ref.watch(sampleBlockDataProvider),
);

/// Current time; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Greeting by time of day.
String greetingFor(DateTime now, AppLocalizations l10n) {
  final h = now.hour;
  if (h >= 4 && h < 12) return l10n.greetingMorning;
  if (h >= 12 && h < 18) return l10n.greetingAfternoon;
  if (h >= 18 && h < 22) return l10n.greetingEvening;
  return l10n.greetingNight;
}

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => DashboardScreenState();
}

class DashboardScreenState extends ConsumerState<DashboardScreen>
    with SingleTickerProviderStateMixin {
  late final simulator = SoftBodySimulator(this);

  /// Last computed layout (for finding neighbors of a touched tile).
  GridLayout? layout;

  @override
  void dispose() {
    simulator.dispose();
    super.dispose();
  }

  /// Gives [tileId] and its neighbors soft bodies; returns them by id.
  Map<String, SoftBody> activateAround(String tileId) {
    final current = layout;
    if (current == null) return const {};
    final ids = {tileId, ...neighborsOf(current, tileId)};
    return {
      for (final p in current.placements)
        if (ids.contains(p.tile.id))
          p.tile.id: simulator.activate(
            p.tile.id,
            p.rect.size,
            tileRadius(p.size),
          ),
    };
  }

  /// Tile ids already shown; tiles not in it appear with the drop animation.
  Set<String>? _seen;

  bool _isNew(String id) {
    final seen = _seen;
    if (seen == null || seen.contains(id)) return false;
    seen.add(id);
    // Outline wobbles while the tile grows.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) activateAround(id)[id]?.displaceAll(3);
    });
    return true;
  }

  void press(String tileId, Offset local) {
    activateAround(tileId)[tileId]?.press(local);
  }

  void release(String tileId) {
    simulator.handleFor(tileId).body?.release();
  }

  /// Dragged tile [a] touches tile [b]: both dent where they meet.
  void bumpBetween(String a, String b) {
    final rects = {
      for (final p in layout?.placements ?? const <TilePlacement>[])
        p.tile.id: p.rect,
    };
    final ra = rects[a];
    final rb = rects[b];
    if (ra == null || rb == null) return;
    final bodies = activateAround(a)..addAll(activateAround(b));
    final contact = Offset(
      (ra.center.dx + rb.center.dx) / 2,
      (ra.center.dy + rb.center.dy) / 2,
    );
    bodies[a]?.bump(contact - ra.topLeft);
    bodies[b]?.bump(contact - rb.topLeft);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tiles = ref.watch(dashboardTilesProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 112),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                gridMargin,
                24,
                gridMargin,
                12,
              ),
              child: Text(
                greetingFor(now, l10n),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(gridMargin, 0, gridMargin, 20),
              child: QuickAddField(),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final layout = this.layout = layoutGrid(
                  tiles,
                  constraints.maxWidth,
                );
                final data = ref.watch(blockDataProvider);
                final firstBuild = _seen == null;
                final grid = SizedBox(
                  height: layout.height,
                  child: Stack(
                    children: [
                      for (final p in layout.placements)
                        Positioned.fromRect(
                          rect: p.rect,
                          child: SoftTile(
                            key: ValueKey(p.tile.id),
                            tile: p.tile,
                            size: p.size,
                            handle: simulator.handleFor(p.tile.id),
                            appear: _isNew(p.tile.id),
                            onPress: (local) => press(p.tile.id, local),
                            onRelease: () => release(p.tile.id),
                            children: _blocks(ref, p, data, now),
                          ),
                        ),
                    ],
                  ),
                );
                if (firstBuild) _seen = {for (final t in tiles) t.id};
                return grid;
              },
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: const ChatButton(),
    );
  }
}

List<Widget> _blocks(
  WidgetRef ref,
  TilePlacement p,
  Map<String, List<BlockData?>> data,
  DateTime now,
) {
  final values = data[p.tile.id] ?? const [];
  return [
    for (var i = 0; i < p.tile.blocks.length; i++)
      ?buildBlock(
        tile: p.tile,
        block: p.tile.blocks[i],
        size: p.size,
        now: now,
        data: i < values.length ? values[i] : null,
        onToggle: (entryId) => ref
            .read(sampleBlockDataProvider.notifier)
            .toggle(p.tile.id, i, entryId),
      ),
  ];
}

/// "Wrzuć coś…" field. Sending is wired up with quick_add in stage 2.
class QuickAddField extends StatelessWidget {
  const QuickAddField({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return TextField(
      style: textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context).quickAddHint,
        hintStyle: textTheme.bodyMedium!.copyWith(color: tokens.textMuted),
        prefixIcon: Icon(AppIcons.plus, color: tokens.textMuted),
        filled: true,
        fillColor: tokens.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// Floating "Rozmowa" button. Opens the chat in stage 2.
class ChatButton extends StatelessWidget {
  const ChatButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColors.of(context);
    return FloatingActionButton.extended(
      onPressed: onPressed ?? () {},
      backgroundColor: tokens.accent,
      foregroundColor: tokens.onAccent,
      elevation: 2,
      shape: const StadiumBorder(),
      icon: const Icon(AppIcons.chatsCircle),
      label: Text(
        AppLocalizations.of(context).chatButton,
        style: Theme.of(context).textTheme.labelLarge!
            .copyWith(color: tokens.onAccent),
      ),
    );
  }
}
