import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/dashboard/grid_layout.dart';
import 'package:second_brain/l10n/app_localizations_pl.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/block_data.dart';
import 'package:second_brain/tiles/blocks.dart';
import 'package:second_brain/tiles/soft_tile.dart';
import 'package:second_brain/tiles/tile_semantics.dart';

import '../helpers/app_fonts.dart';
import '../helpers/pump_app.dart';

final now = DateTime(2026, 11, 24, 9);

Future<void> pumpDashboard(WidgetTester tester, {double textScale = 1}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpThemed(
    tester,
    const DashboardScreen(),
    overrides: [clockProvider.overrideWithValue(() => now)],
  );
}

void main() {
  setUpAll(loadAppFonts);

  group('tileSemanticLabel', () {
    final l10n = AppLocalizationsPl();
    const gym = Tile(
      id: 'g',
      userId: 'u',
      key: 'gym',
      title: 'Siłownia',
      icon: 'barbell',
      tint: TileTint.sky,
      size: TileSize.medium,
      position: 0,
      blocks: [
        Block(type: BlockType.status),
        Block(type: BlockType.progress),
        Block(type: BlockType.checklist),
        Block(type: BlockType.nextUp),
      ],
      statusText: 'Dziś odpoczynek.',
      nextUp: NextUp(text: 'nogi', durationMin: 60),
    );

    test('title, status, numbers and next up', () {
      final label = tileSemanticLabel(
        tile: gym,
        data: const [
          null,
          ProgressData(done: 3, total: 5),
          EntriesData([ListEntry(id: 'a', label: 'Przysiad')]),
          null,
        ],
        now: now,
        l10n: l10n,
      );
      expect(
        label,
        'Siłownia. Dziś odpoczynek. 3 z 5. Następne: nogi, ~60 min',
      );
    });

    test('attention is announced, expired AI text is not', () {
      final label = tileSemanticLabel(
        tile: gym.copyWith(attention: TileAttention.nudge),
        data: const [],
        now: now,
        l10n: l10n,
      );
      expect(label, startsWith('Siłownia. Do sprawdzenia. Dziś odpoczynek'));

      final expired = Tile.fromJson(
        gym.toJson()..['status_valid_until'] = '2026-11-23T03:00:00Z',
      );
      expect(
        tileSemanticLabel(tile: expired, data: const [], now: now, l10n: l10n),
        'Siłownia',
      );
    });
  });

  testWidgets('tiles expose one label each; list rows stay checkable', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpDashboard(tester);
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Siłownia\. Dziś odpoczynek\. Pamiętaj o kreatynie'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Na dziś\. 3 z 5\. Następne: pranie')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Lodówka\. Do sprawdzenia')),
      findsOneWidget,
    );
    // A checklist row inside the tile is its own checkable control.
    expect(
      tester.getSemantics(find.bySemanticsLabel('Pranie')),
      matchesSemantics(
        label: 'Pranie',
        hasCheckedState: true,
        isChecked: false,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('slider value is in the tile label and the slider stays '
      'adjustable on the dashboard (32.1)', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDashboard(tester);
    expect(
      find.bySemanticsLabel(RegExp(r'^Energia\. Energia: 6\. Energia: ')),
      findsOneWidget,
    );
    // Its own control, not merged into the tile's button.
    final slider = find.semantics.byValue('Energia: 6');
    expect(slider, findsOne);
    final node = slider.evaluate().single;
    expect(node.increasedValue, 'Energia: 7');
    expect(node.getSemanticsData().hasAction(SemanticsAction.increase), isTrue);
    handle.dispose();
  });

  testWidgets('dashboard meets tap target and label guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpDashboard(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  // Text contrast is checked exactly in test/theme (tokens and the
  // composited chip / next-up backgrounds); the pixel-sampling
  // textContrastGuideline misreads text on two stacked light backgrounds.

  testWidgets('rows that do not fit in a tile are hidden, not cut', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpDashboard(tester);
    final tile = tester.getRect(
      find.ancestor(of: find.text('Na dziś'), matching: find.byType(SoftTile)),
    );
    for (final label in ['Mycie zębów', 'Kreatyna', 'Pranie', 'Odkurzanie']) {
      final f = find.bySemanticsLabel(label);
      if (f.evaluate().isEmpty) continue;
      final r = tester.getRect(f);
      expect(
        r.bottom,
        lessThanOrEqualTo(tile.bottom - 16 + 0.5),
        reason: '$label is inside the tile padding',
      );
      expect(r.height, greaterThanOrEqualTo(48));
    }
    handle.dispose();
  });

  testWidgets('200% text: tiles grow taller and nothing overflows', (
    tester,
  ) async {
    await pumpDashboard(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    final h1 = layoutGrid([], 390).height; // sanity: empty grid
    expect(h1, 0);
    final small = tester.getSize(
      find.ancestor(of: find.text('Lodówka'), matching: find.byType(SoftTile)),
    );
    // Column (390 − 32 − 12) / 2 = 173 pt → 155.7 pt, doubled at 200%.
    expect(small.height, closeTo(0.9 * 173 * 2, 0.5));
    expect(find.text('Dzień dobry'), findsOneWidget);
    expect(find.text('Rozmowa'), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('"Na dziś" at ${scale}x text: rows and "+N więcej" fit whole', (
      tester,
    ) async {
      await pumpDashboard(tester, textScale: scale);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      final tile = find.ancestor(
        of: find.text('Na dziś'),
        matching: find.byType(SoftTile),
      );
      final box = tester.getRect(tile);
      final rows = find
          .descendant(of: tile, matching: find.byType(ChecklistRow))
          .hitTestable();
      final shown = rows.evaluate().length;
      expect(shown, greaterThanOrEqualTo(1));
      for (final r in rows.evaluate()) {
        final rect = tester.getRect(find.byWidget(r.widget));
        expect(
          box.top <= rect.top && rect.bottom <= box.bottom,
          isTrue,
          reason: 'row $rect inside tile $box',
        );
      }
      final more = find
          .descendant(of: tile, matching: find.textContaining('więcej'))
          .hitTestable();
      if (shown < 5) {
        // Demo "Na dziś" has 5 entries: the rest is counted, not lost.
        expect(
          find.descendant(
            of: tile,
            matching: find.text('+${5 - shown} więcej'),
          ),
          findsOneWidget,
        );
        final rect = tester.getRect(more);
        expect(
          rect.bottom,
          lessThanOrEqualTo(box.bottom),
          reason: '"+N więcej" $rect inside tile $box',
        );
      } else {
        expect(more, findsNothing);
      }
    });
  }

  test('heightScale is clamped to 1..2', () {
    const t = Tile(
      id: 'a',
      userId: 'u',
      key: 'a',
      title: 'a',
      icon: 'sparkle',
      tint: TileTint.sky,
      size: TileSize.medium,
      position: 0,
    );
    double h(double s) => layoutGrid([t], 390, heightScale: s).height;
    expect(h(0.8), h(1));
    expect(h(3), h(2));
    expect(h(1.5), closeTo(h(1) * 1.5, 1e-9));
  });
}
