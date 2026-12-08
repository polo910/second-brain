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
}
