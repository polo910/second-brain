// Accessibility sweep (stage 8, C4): every interactive element has a
// label and a touch target of at least 48×48, and text has enough contrast
// — on the main screens, in all 5 themes.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/settings/physics_tuning.dart';
import 'package:second_brain/features/settings/settings_screen.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/theme/tokens.dart';

import '../helpers/app_fonts.dart';
import '../helpers/fake_chat_api.dart';
import '../helpers/pump_app.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// Tap targets ≥ 48, a label on every tappable node, text contrast from
/// the rendered pixels. [pixelContrast] is off where the measurement is
/// known to be wrong: a merged RadioListTile node also holds the radio
/// ring, whose pixels outweigh a short label; those text/background pairs
/// are checked from the tokens in tokens_contrast_test.dart.
Future<void> checkGuidelines(
  WidgetTester tester, {
  bool pixelContrast = true,
}) async {
  final handle = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  if (pixelContrast) {
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }
  handle.dispose();
}

void main() {
  setUpAll(loadAppFonts);

  for (final theme in AppThemeId.values) {
    group(theme.name, () {
      Future<void> pump(
        WidgetTester tester,
        Widget child, {
        List o = const [],
      }) {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        return pumpThemed(
          tester,
          child,
          theme: theme,
          overrides: [
            clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
            ...o,
          ],
        );
      }

      testWidgets('dashboard', (tester) async {
        await pump(tester, const DashboardScreen());
        await settle(tester);
        await checkGuidelines(tester);
      });

      testWidgets('tile panel', (tester) async {
        await pump(tester, const DashboardScreen());
        await settle(tester);
        openTileDetail(
          tester.element(find.byType(DashboardScreen)),
          'sample-gym',
        );
        await settle(tester);
        expect(find.byType(TileDetailSheet), findsOneWidget);
        await checkGuidelines(tester);
      });

      testWidgets('chat', (tester) async {
        final api = FakeChatApi();
        await pump(
          tester,
          const ChatScreen(),
          o: [chatApiProvider.overrideWithValue(api)],
        );
        await tester.enterText(find.byType(TextField), 'kup mleko');
        await tester.tap(find.byTooltip('Wyślij'));
        await tester.pump();
        await api.emit(tester, [
          const ChatDelta('Dodałem mleko.'),
          const ChatDone('m1'),
        ]);
        await settle(tester);
        await checkGuidelines(tester);
      });

      testWidgets('settings', (tester) async {
        await pump(tester, const SettingsScreen());
        await settle(tester);
        await checkGuidelines(tester, pixelContrast: false);
      });

      testWidgets('physics tuning', (tester) async {
        await pump(tester, const PhysicsTuningScreen());
        await settle(tester);
        await checkGuidelines(tester);
      });
    });
  }
}
