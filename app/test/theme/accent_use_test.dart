import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/theme/tokens.dart';
import 'package:second_brain/tiles/icons.dart';

import '../helpers/fake_chat_api.dart';
import '../helpers/pump_app.dart';

/// Spec 6: on an `accent` fill, text and icons are `onAccent`; the accent
/// as a text or thin icon color on a light background is `accentStrong`.
void main() {
  for (final MapEntry(key: id, value: t) in themeTokens.entries) {
    group(id.name, () {
      testWidgets('"Rozmowa": accent fill, onAccent label and icon', (
        tester,
      ) async {
        await pumpThemed(
          tester,
          const Scaffold(body: Center(child: ChatButton())),
          theme: id,
        );
        final fab = tester.widget<FloatingActionButton>(
          find.byType(FloatingActionButton),
        );
        expect(fab.backgroundColor, t.accent);
        expect(fab.foregroundColor, t.onAccent);
        final label = tester.widget<Text>(find.text('Rozmowa'));
        expect(label.style!.color, t.onAccent);
      });

      testWidgets('filled buttons: onAccent on accent', (tester) async {
        await pumpThemed(
          tester,
          Scaffold(
            body: Center(
              child: FilledButton(onPressed: () {}, child: const Text('OK')),
            ),
          ),
          theme: id,
        );
        final material = tester.widget<Material>(
          find.descendant(
            of: find.byType(FilledButton),
            matching: find.byType(Material),
          ),
        );
        expect(material.color, t.accent);
        expect(material.textStyle!.color, t.onAccent);
      });

      testWidgets('chat send icon is accentStrong, readable on the bar', (
        tester,
      ) async {
        await pumpThemed(
          tester,
          const ChatScreen(),
          theme: id,
          overrides: [chatApiProvider.overrideWithValue(FakeChatApi())],
        );
        final icon = tester.widget<Icon>(find.byIcon(AppIcons.paperPlane));
        expect(icon.color, t.accentStrong);
        expect(contrastRatio(icon.color!, t.surface), greaterThanOrEqualTo(3));
      });
    });
  }
}
