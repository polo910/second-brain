import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/soft_body.dart';
import 'package:second_brain/tiles/soft_tile.dart';
import 'package:second_brain/tiles/soft_tile_painter.dart';

import '../helpers/pump_app.dart';

Tile tile({TileAttention attention = TileAttention.calm}) => Tile(
  id: 't',
  userId: 'u',
  key: 'k',
  title: 'Test',
  icon: 'sparkle',
  tint: TileTint.mint,
  size: TileSize.small,
  position: 0,
  attention: attention,
);

Future<void> pumpTile(WidgetTester tester, SoftTile child) => pumpThemed(
  tester,
  Scaffold(
    body: Center(child: SizedBox(width: 178, height: 160, child: child)),
  ),
);

double scaleOf(WidgetTester tester) =>
    tester.state<SoftTileState>(find.byType(SoftTile)).scale;

void main() {
  group('100% celebration (11.3)', () {
    test('hop goes 1 → 1.04 → 1', () {
      expect(hopScale(0), 1);
      expect(hopScale(1 / 3), closeTo(1.04, 1e-9));
      expect(hopScale(2 / 3), 1);
      expect(hopScale(1), 1);
    });

    testWidgets('reaching 100% hops once with bubbles', (tester) async {
      await pumpTile(tester, SoftTile(tile: tile(), size: TileSize.small));
      expect(find.byKey(const Key('bubbles')), findsNothing);
      await pumpTile(
        tester,
        SoftTile(tile: tile(), size: TileSize.small, complete: true),
      );
      await tester.pump(celebrateDuration * 0.3);
      expect(scaleOf(tester), greaterThan(1.03));
      expect(find.byKey(const Key('bubbles')), findsOneWidget);
      await tester.pump(celebrateDuration);
      expect(scaleOf(tester), 1);
      expect(find.byKey(const Key('bubbles')), findsNothing);
      // Staying at 100% does not hop again.
      await pumpTile(
        tester,
        SoftTile(tile: tile(), size: TileSize.small, complete: true),
      );
      await tester.pump(celebrateDuration * 0.3);
      expect(find.byKey(const Key('bubbles')), findsNothing);
    });

    testWidgets('already complete when shown: no hop', (tester) async {
      await pumpTile(
        tester,
        SoftTile(tile: tile(), size: TileSize.small, complete: true),
      );
      await tester.pump(celebrateDuration * 0.3);
      expect(find.byKey(const Key('bubbles')), findsNothing);
    });

    testWidgets('reduced motion: no hop, no bubbles', (tester) async {
      await pumpTile(
        tester,
        SoftTile(tile: tile(), size: TileSize.small, reduceMotion: true),
      );
      await pumpTile(
        tester,
        SoftTile(
          tile: tile(),
          size: TileSize.small,
          reduceMotion: true,
          complete: true,
        ),
      );
      await tester.pump(celebrateDuration * 0.3);
      expect(find.byKey(const Key('bubbles')), findsNothing);
    });
  });

  group('SoftBody behaviours', () {
    SoftBody body() => SoftBody(size: const Size(178, 160), radius: 22);

    test('drag: leading edge flattens, trailing edge bulges', () {
      final b = body();
      for (var i = 0; i < 30; i++) {
        b.drag(const Offset(2000, 0)); // speeding up the whole time
        b.advance(1 / 60);
      }
      // Point 8 is on the right edge (leading), 24 on the left (trailing).
      final right = b.offsets[8].dx;
      final left = b.offsets[24].dx;
      expect(right, lessThan(-1), reason: 'right edge pushed inward');
      expect(left, lessThan(-1), reason: 'left edge bulges outward (−x)');
    });

    test('drag with zero acceleration settles back to rest', () {
      final b = body()..drag(const Offset(2000, 0));
      for (var i = 0; i < 20; i++) {
        b.advance(1 / 60);
      }
      b.drag(Offset.zero);
      for (var i = 0; i < 120 && !b.isAtRest; i++) {
        b.advance(1 / 60);
      }
      expect(b.isAtRest, isTrue);
    });

    test('bump dents near the contact and recovers', () {
      final b = body()..bump(const Offset(178, 80));
      b.advance(4 / 120);
      expect(b.offsets[8].dx, lessThan(0));
      expect(b.offsets[24], Offset.zero);
      for (var i = 0; i < 120 && !b.isAtRest; i++) {
        b.advance(1 / 60);
      }
      expect(b.isAtRest, isTrue);
    });

    test('breathing wave stays within ±2% of the shorter side', () {
      final b = body();
      for (final phase in [0.0, 1.0, 2.5, 4.0]) {
        for (final o in b.waveOffsets(phase)) {
          expect(o.distance, lessThanOrEqualTo(0.02 * 160 + 1e-9));
        }
      }
      expect(
        b.waveOffsets(math.pi / 2).map((o) => o.distance).reduce(math.max),
        closeTo(3.2, 0.01),
      );
    });
  });

  group('SoftTile', () {
    testWidgets(
      'press scales slightly (tiny extra to the dent) with light haptics, release restores',
      (tester) async {
        final calls = <MethodCall>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            calls.add(call);
            return null;
          },
        );
        Offset? pressedAt;
        var released = false;
        await pumpTile(
          tester,
          SoftTile(
            tile: tile(),
            size: TileSize.small,
            onPress: (p) => pressedAt = p,
            onRelease: () => released = true,
          ),
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(SoftTile)),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(scaleOf(tester), closeTo(pressedScale, 1e-9));
        expect(pressedAt, isNotNull);
        expect(
          calls.where(
            (c) =>
                c.method == 'HapticFeedback.vibrate' &&
                c.arguments == 'HapticFeedbackType.lightImpact',
          ),
          hasLength(1),
        );
        await gesture.up();
        await tester.pump();
        expect(scaleOf(tester), 1);
        expect(released, isTrue);
      },
    );

    testWidgets('appear grows 0 → 1.04 → 1', (tester) async {
      await pumpTile(
        tester,
        SoftTile(tile: tile(), size: TileSize.small, appear: true),
      );
      expect(scaleOf(tester), closeTo(0, 1e-9));
      var peak = 0.0;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        peak = math.max(peak, scaleOf(tester));
      }
      expect(peak, closeTo(1.04, 0.005));
      expect(scaleOf(tester), 1);
    });

    test('appearScale and nudgeScale curves', () {
      expect(appearScale(0), 0);
      expect(appearScale(0.6), closeTo(1.04, 1e-9));
      expect(appearScale(1), closeTo(1, 1e-9));
      expect(nudgeScale(0), 1);
      expect(nudgeScale(0.5), closeTo(1.015, 1e-9));
    });

    testWidgets('nudge pulses scale every 2.5 s', (tester) async {
      await pumpTile(
        tester,
        SoftTile(
          tile: tile(attention: TileAttention.nudge),
          size: TileSize.small,
        ),
      );
      expect(scaleOf(tester), closeTo(1, 1e-6));
      await tester.pump(const Duration(milliseconds: 1250));
      expect(scaleOf(tester), closeTo(1.015, 1e-3));
      await tester.pump(const Duration(milliseconds: 1250));
      expect(scaleOf(tester), closeTo(1, 1e-3));
    });

    testWidgets('urgent breathes the outline instead of scaling', (
      tester,
    ) async {
      await pumpTile(
        tester,
        SoftTile(
          tile: tile(attention: TileAttention.urgent),
          size: TileSize.small,
        ),
      );
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter)
          .whereType<SoftTilePainter>()
          .single;
      expect(painter.breath, isNotNull);
      await tester.pump(const Duration(milliseconds: 750));
      expect(painter.breath!.value, closeTo(0.25, 0.01));
      expect(scaleOf(tester), 1);
      final path = painter.outline(const Size(178, 160)).getBounds();
      // Phase 0.25: top and bottom centers bulge out by 2% (3.2 px),
      // sides go in (corners stay put, so the width barely changes).
      expect(path.height, closeTo(160 + 2 * 0.02 * 160, 0.6));
      expect(path.width, lessThan(178));
    });

    testWidgets('calm tile has no attention animation', (tester) async {
      await pumpTile(tester, SoftTile(tile: tile(), size: TileSize.small));
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter)
          .whereType<SoftTilePainter>()
          .single;
      expect(painter.breath, isNull);
      await tester.pump(const Duration(milliseconds: 1250));
      expect(scaleOf(tester), 1);
    });
  });
}
