import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/tiles/blocks.dart';

import '../helpers/app_fonts.dart';
import '../helpers/pump_app.dart';

/// Spec 5.1 / 5.4: the tile panel at 200% system text — touch targets of
/// at least 48 pt (checkboxes, labels, slider) and nothing overflows.
void main() {
  setUpAll(loadAppFonts);

  for (final id in [
    'sample-today',
    'sample-gym',
    'sample-energy',
    'sample-fridge',
  ]) {
    testWidgets('$id panel at 200% text', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpThemed(
        tester,
        const DashboardScreen(),
        textScale: 2,
        overrides: [
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        ],
      );
      await settle(tester, frames: 40);
      unawaited(
        openTileDetail(tester.element(find.byType(DashboardScreen)), id),
      );
      await settle(tester, frames: 40);
      expect(find.byType(TileDetailSheet), findsOneWidget);
      expect(tester.takeException(), isNull);

      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();

      // Scroll through the whole panel: no overflow further down either.
      final list = find.descendant(
        of: find.byType(TileDetailSheet),
        matching: find.byType(Scrollable),
      );
      for (var i = 0; i < 6; i++) {
        await tester.drag(list.first, const Offset(0, -300));
        await settle(tester, frames: 10);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('slider keeps a 48 pt touch target at 200% text', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      textScale: 2,
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ],
    );
    await settle(tester, frames: 40);
    unawaited(
      openTileDetail(
        tester.element(find.byType(DashboardScreen)),
        'sample-energy',
      ),
    );
    await settle(tester, frames: 40);
    final slider = find.descendant(
      of: find.byType(TileDetailSheet),
      matching: find.byType(Slider),
    );
    expect(slider, findsOneWidget);
    expect(tester.getSize(slider).height, greaterThanOrEqualTo(48));
    expect(find.byType(SliderBlock), findsWidgets);
  });
}
