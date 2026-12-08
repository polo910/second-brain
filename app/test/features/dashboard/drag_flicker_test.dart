import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/tiles/tile_card.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

/// D1: dragging a tile must not flicker. Frame by frame the dragged tile is
/// drawn exactly once, fully opaque, on top, and neither its position nor
/// its outline jumps between frames.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('dragged tile does not flicker frame by frame', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
      ],
    );
    await tester.pump(const Duration(seconds: 1));

    const id = 'sample-gym';
    final state = tester.state<DashboardScreenState>(
      find.byType(DashboardScreen),
    );
    final cards = find.byWidgetPredicate(
      (w) => w is TileCard && w.tile.id == id,
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Siłownia')),
    );
    await tester.pump(dragDelay + const Duration(milliseconds: 50));
    expect(state.draggingId, id);
    // Lift animation settles.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    List<Offset>? outlineOf() {
      final body = state.simulator.handleFor(id).body;
      return body == null
          ? null
          : [for (var i = 0; i < body.count; i++) body.offsets[i]];
    }

    // Null outline = plain rounded rect (all offsets zero).
    var lastOutline = outlineOf();
    Offset? lastTopLeft = tester.getTopLeft(cards);
    var worstOutline = 0.0;
    var worstMove = 0.0;
    // Up over "Na dziś", then down past a few tiles and back: the order
    // changes several times on the way.
    final path = [
      for (var i = 0; i < 12; i++) const Offset(0, -24),
      for (var i = 0; i < 30; i++) const Offset(3, 30),
      for (var i = 0; i < 20; i++) const Offset(-3, -30),
    ];
    for (final step in path) {
      // Android delivers several move events per frame, close together.
      for (var k = 0; k < 3; k++) {
        await gesture.moveBy(step / 3);
      }
      await tester.pump(const Duration(milliseconds: 16));

      // Drawn exactly once.
      expect(cards, findsOneWidget);
      // Fully opaque: no fading ancestor.
      for (final o in tester.widgetList<Opacity>(
        find.ancestor(of: cards, matching: find.byType(Opacity)),
      )) {
        expect(o.opacity, 1);
      }
      for (final f in tester.widgetList<FadeTransition>(
        find.ancestor(of: cards, matching: find.byType(FadeTransition)),
      )) {
        expect(f.opacity.value, 1);
      }
      // Painted last (above the neighbors).
      final stack = tester.widget<Stack>(
        find
            .ancestor(
              of: find.byKey(const ValueKey(id)),
              matching: find.byType(Stack),
            )
            .first,
      );
      expect((stack.children.last.key as ValueKey).value, id);

      final topLeft = tester.getTopLeft(cards);
      final jump = (topLeft - lastTopLeft!).distance - step.distance;
      if (jump > worstMove) worstMove = jump;
      lastTopLeft = topLeft;

      final outline = outlineOf();
      final previous = lastOutline;
      if (previous != null || outline != null) {
        final a = previous ?? List.filled(outline!.length, Offset.zero);
        final b = outline ?? List.filled(a.length, Offset.zero);
        for (var i = 0; i < a.length; i++) {
          final d = (a[i] - b[i]).distance;
          if (d > worstOutline) worstOutline = d;
        }
      }
      lastOutline = outline;
    }
    await gesture.up();
    // While it slides into its slot it stays on top of the neighbors.
    for (var t = 0; t < reorderDuration.inMilliseconds - 40; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      final stack = tester.widget<Stack>(
        find
            .ancestor(
              of: find.byKey(const ValueKey(id)),
              matching: find.byType(Stack),
            )
            .first,
      );
      expect((stack.children.last.key as ValueKey).value, id);
    }
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(state.settlingId, isNull);

    expect(worstMove, lessThan(1), reason: 'position jumped');
    // Free spring motion of the loose walls is up to ~5 px per frame
    // (ω ≈ 13 rad/s, ~20 px amplitude, 60 fps); a snap is a whole max
    // deformation (20–40 px) in one frame.
    expect(worstOutline, lessThan(8), reason: 'outline jumped');
  });
}
