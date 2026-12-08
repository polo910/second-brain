// Performance guards (stage 29): build counters while the dashboard scrolls,
// a tile panel opens, a tile is pressed or dragged.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<DashboardScreenState> pumpDashboard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ],
    );
    await tester.pump(const Duration(seconds: 2));
    return tester.state<DashboardScreenState>(find.byType(DashboardScreen));
  }

  testWidgets('scrolling the dashboard rebuilds neither it nor the tiles', (
    tester,
  ) async {
    final state = await pumpDashboard(tester);
    final list = find.byType(ListView);
    final builds = state.buildCount;
    debugTileBuilds.clear();
    for (var i = 0; i < 6; i++) {
      await tester.drag(list, const Offset(0, -150));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(state.scroll.offset, greaterThan(300), reason: 'list scrolled');
    for (var i = 0; i < 6; i++) {
      await tester.drag(list, const Offset(0, 150));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(state.scroll.offset, 0);
    expect(state.buildCount, builds, reason: 'dashboard not rebuilt');
    expect(debugTileBuilds, isEmpty, reason: 'tiles not rebuilt');
  });
}
