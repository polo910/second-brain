import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/l10n/app_localizations_pl.dart';
import 'package:second_brain/tiles/tile_card.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  test('greeting depends on time of day', () {
    final l10n = AppLocalizationsPl();
    String at(int hour) => greetingFor(DateTime(2026, 11, 24, hour), l10n);
    expect(at(4), 'Dzień dobry');
    expect(at(11), 'Dzień dobry');
    expect(at(12), 'Cześć');
    expect(at(18), 'Dobry wieczór');
    expect(at(22), 'Spokojnej nocy');
    expect(at(2), 'Spokojnej nocy');
  });

  Future<void> pumpDashboard(
    WidgetTester tester, {
    List overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        ...overrides,
      ],
    );
  }

  testWidgets('shows greeting, quick-add field, tiles and chat button', (
    tester,
  ) async {
    await pumpDashboard(tester);
    expect(find.text('Dzień dobry'), findsOneWidget);
    expect(find.text('Wrzuć coś…'), findsOneWidget);
    expect(find.text('Rozmowa'), findsOneWidget);
    expect(find.byType(TileCard), findsWidgets);
  });

  testWidgets('greeting, field and button are visible with no tiles', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      overrides: [dashboardTilesProvider.overrideWithValue(const [])],
    );
    expect(find.text('Dzień dobry'), findsOneWidget);
    expect(find.text('Wrzuć coś…'), findsOneWidget);
    expect(find.text('Rozmowa'), findsOneWidget);
    expect(find.byType(TileCard), findsNothing);
  });

  testWidgets('golden: dashboard', (tester) async {
    await pumpDashboard(tester);
    await expectLater(
      find.byType(DashboardScreen),
      matchesGoldenFile('goldens/dashboard_powder.png'),
    );
  });

  testWidgets('checking an entry updates the sample progress', (tester) async {
    await pumpDashboard(tester);
    expect(find.text('3 z 5'), findsOneWidget);
    await tester.tap(find.text('Pranie'));
    await tester.pump();
    expect(find.text('4 z 5'), findsOneWidget);
  });

  testWidgets('only the touched tile and its neighbors are simulated', (
    tester,
  ) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final bodies = state.activateAround('sample-gym');
    expect(
      bodies.keys,
      unorderedEquals([
        'sample-gym',
        'sample-today',
        'sample-fridge',
        'sample-birthdays',
      ]),
    );
    bodies['sample-gym']!.press(const Offset(40, 40));
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.simulator.isTicking, isTrue);
    bodies['sample-gym']!.release();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(seconds: 2));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.simulator.isTicking, isFalse);
    expect(state.simulator.activeIds, isEmpty);
  });

  testWidgets('pressing a tile simulates it and its neighbors', (tester) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(state.simulator.activeIds, contains('sample-gym'));
    expect(state.simulator.activeIds, isNot(contains('sample-bare-minimum')));
    await gesture.up();
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.simulator.activeIds, isEmpty);
  });

  testWidgets('bumpBetween dents both tiles', (tester) async {
    await pumpDashboard(tester);
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    state.bumpBetween('sample-gym', 'sample-fridge');
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    final gym = state.simulator.handleFor('sample-gym').body!;
    final fridge = state.simulator.handleFor('sample-fridge').body!;
    expect(gym.offsets[8].dx, lessThan(0), reason: 'gym right edge dents');
    expect(fridge.offsets[24].dx, greaterThan(0), reason: 'fridge left edge');
  });
}
