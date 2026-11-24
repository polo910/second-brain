import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../tiles/icons.dart';
import '../../tiles/tile_card.dart';
import 'grid_layout.dart';
import 'sample_tiles.dart';

/// Tiles shown on the dashboard (stage 0: sample data).
final dashboardTilesProvider = Provider<List<Tile>>((ref) => sampleTiles);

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

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                final layout = layoutGrid(tiles, constraints.maxWidth);
                return SizedBox(
                  height: layout.height,
                  child: Stack(
                    children: [
                      for (final p in layout.placements)
                        Positioned.fromRect(
                          rect: p.rect,
                          child: TileCard(tile: p.tile, size: p.size),
                        ),
                    ],
                  ),
                );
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
