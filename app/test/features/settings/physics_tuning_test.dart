import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/settings/physics_tuning.dart';
import 'package:second_brain/features/settings/settings_screen.dart';
import 'package:second_brain/tiles/soft_body.dart';

import '../../helpers/pump_app.dart';

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

void main() {
  Future<void> pumpTuning(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(tester, const PhysicsTuningScreen());
  }

  testWidgets('demo Settings open the hidden tuning screen', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(tester, const SettingsScreen());
    await tester.tap(find.text('Strojenie fizyki'));
    await tester.pumpAndSettle();
    expect(find.byType(PhysicsTuningScreen), findsOneWidget);
    expect(find.byKey(const Key('physics-preview')), findsOneWidget);
    for (final s in physicsSliders) {
      expect(find.byKey(Key('physics-${s.name}')), findsOneWidget);
    }
  });

  testWidgets('slider changes params live; reset restores defaults', (
    tester,
  ) async {
    await pumpTuning(tester);
    final container = containerOf(tester);
    await tester.drag(
      find.byKey(const Key('physics-stiffness')),
      const Offset(-120, 0),
    );
    await tester.pump();
    final changed = container.read(softBodyParamsProvider);
    expect(changed.stiffness, lessThan(const SoftBodyParams().stiffness));

    // The preview's simulator picks the new values up.
    final preview = tester.state<PhysicsPreviewState>(
      find.byType(PhysicsPreview),
    );
    expect(preview.simulator.params, same(changed));

    // Pressing the preview builds a body with the tuned values.
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('physics-preview'))),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(preview.simulator.handleFor('preview').body?.params, same(changed));
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Przywróć domyślne'));
    await tester.pump();
    expect(
      container.read(softBodyParamsProvider).stiffness,
      const SoftBodyParams().stiffness,
    );
  });

  testWidgets('"Skopiuj wartości" puts the values on the clipboard', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpTuning(tester);
    await tester.tap(find.text('Skopiuj wartości'));
    await tester.pump();
    expect(copied, physicsValuesText(const SoftBodyParams()));
    expect(copied, contains('stiffness: 180,'));
    expect(copied, contains('dampingRatio: 0.5000,'));
    expect(find.text('Skopiowano do schowka'), findsOneWidget);
  });

  test('copied text lists every slider', () {
    final text = physicsValuesText(const SoftBodyParams());
    for (final s in physicsSliders) {
      expect(text, contains('${s.name}:'));
    }
  });

  testWidgets(
    'preview: several events per frame, no jumps, steady drag settles',
    (tester) async {
      await pumpTuning(tester);
      final preview = tester.state<PhysicsPreviewState>(
        find.byType(PhysicsPreview),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('physics-preview'))),
      );
      // The press dent settles first.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      List<Offset>? outlineOf() {
        final body = preview.simulator.handleFor('preview').body;
        return body == null
            ? null
            : [for (var i = 0; i < body.count; i++) body.offsets[i]];
      }

      var last = outlineOf();
      var worst = 0.0;
      var steadyWorst = 0.0;
      var frame = 0;
      final path = [
        for (var i = 0; i < 20; i++) const Offset(6, 2),
        for (var i = 0; i < 20; i++) const Offset(-6, -2),
        for (var i = 0; i < 20; i++) const Offset(0, 5),
      ];
      for (final step in path) {
        // Android delivers several move events per frame, microseconds apart.
        for (var k = 0; k < 3; k++) {
          await gesture.moveBy(step / 3);
        }
        await tester.pump(const Duration(milliseconds: 16));
        final now = outlineOf();
        if (last != null || now != null) {
          final a = last ?? List.filled(now!.length, Offset.zero);
          final b = now ?? List.filled(a.length, Offset.zero);
          for (var i = 0; i < a.length; i++) {
            final d = (a[i] - b[i]).distance;
            if (d > worst) worst = d;
          }
        }
        last = now;
        // Steady motion settles (spec 5.2): after the start of the first
        // even run the water's lag is gone (it sat at ~13 px before, from
        // pointer events microseconds apart).
        frame++;
        final body = preview.simulator.handleFor('preview').body;
        if (frame > 8 && frame <= 20 && body != null) {
          final lag = body.inertia.distance * body.params.dragGain;
          if (lag > steadyWorst) steadyWorst = lag;
        }
      }
      await gesture.up();
      await tester.pumpAndSettle();
      // Same bound as the dashboard drag (D1): free spring motion stays
      // under ~5 px a frame, a snap is a whole max deformation.
      expect(worst, lessThan(8), reason: 'outline jumped');
      expect(steadyWorst, lessThan(1), reason: 'steady drag stays dented');
    },
  );
}
