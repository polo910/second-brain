// Golden images of the main screens in all 5 themes and at 200% text
// (stage 8, C3). Regenerate after an intended visual change with:
//   flutter test --update-goldens test/goldens
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/settings/settings_screen.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';
import 'package:second_brain/theme/tokens.dart';

import '../helpers/app_fonts.dart';
import '../helpers/fake_chat_api.dart';
import '../helpers/pump_app.dart';

/// Nudge and urgent tiles animate forever: pump a fixed time.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  setUpAll(loadAppFonts);

  final variants = <(String, AppThemeId, double)>[
    for (final id in AppThemeId.values) (id.name, id, 1),
    ('powder_text200', AppThemeId.powder, 2),
    ('dark_text200', AppThemeId.dark, 2),
  ];

  for (final (name, theme, scale) in variants) {
    group(name, () {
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
          textScale: scale,
          overrides: [
            clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
            ...o,
          ],
        );
      }

      testWidgets('dashboard', (tester) async {
        await pump(tester, const DashboardScreen());
        await settle(tester);
        await expectLater(
          find.byType(DashboardScreen),
          matchesGoldenFile('screens/dashboard_$name.png'),
        );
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
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('screens/tile_panel_$name.png'),
        );
      });

      testWidgets('chat', (tester) async {
        final api = FakeChatApi();
        await pump(
          tester,
          const ChatScreen(),
          o: [chatApiProvider.overrideWithValue(api)],
        );
        await tester.enterText(find.byType(TextField), 'kup mleko i chleb');
        await tester.tap(find.byTooltip('Wyślij'));
        await tester.pump();
        await api.emit(tester, [
          const ChatDelta('Dodałem mleko i chleb do listy zakupów.'),
          const ChatDone('m1'),
        ]);
        await settle(tester);
        await expectLater(
          find.byType(ChatScreen),
          matchesGoldenFile('screens/chat_$name.png'),
        );
      });

      testWidgets('settings', (tester) async {
        await pump(tester, const SettingsScreen());
        await settle(tester);
        await expectLater(
          find.byType(SettingsScreen),
          matchesGoldenFile('screens/settings_$name.png'),
        );
      });
    });
  }
}
