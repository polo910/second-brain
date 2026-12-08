import 'package:drift/native.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/theme/tokens.dart';

import '../../helpers/fake_chat_api.dart';
import '../../helpers/pump_app.dart';

class _NoReports implements ReportApi {
  @override
  Future<void> report(String messageId, String reason) async {}
}

/// Dziennik 23.2: "Cofnij" in the chat's own "Zapisano" bar is readable
/// (≥ 4.5:1 against the bar, as rendered) in all five themes.
void main() {
  for (final theme in AppThemeId.values) {
    testWidgets('${theme.name}: "Cofnij" in the chat bar reaches 4.5:1', (
      tester,
    ) async {
      final db = LocalDb(NativeDatabase.memory());
      addTearDown(db.close);
      final api = FakeChatApi();
      await pumpThemed(
        tester,
        const ChatScreen(),
        theme: theme,
        overrides: [
          chatApiProvider.overrideWithValue(api),
          reportApiProvider.overrideWithValue(_NoReports()),
          localDbProvider.overrideWithValue(db),
        ],
      );
      await tester.enterText(find.byType(TextField), 'kup mleko');
      await tester.tap(find.byTooltip('Wyślij'));
      await tester.pump();
      await api.emit(tester, [
        const ChatDelta('Dodane.'),
        const ChatChanges(['items'], ['i1']),
        const ChatDone('m1'),
      ]);
      await tester.pump(const Duration(milliseconds: 500));

      final bar = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Zapisano'),
              matching: find.byType(Material),
            )
            .first,
      );
      final action = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(SnackBarAction),
          matching: find.byType(RichText),
        ),
      );
      final content = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('Zapisano'),
          matching: find.byType(RichText),
        ),
      );
      final bg = bar.color!;
      expect(contrastRatio(action.text.style!.color!, bg), greaterThan(4.5));
      expect(contrastRatio(content.text.style!.color!, bg), greaterThan(4.5));
      await tester.pump(const Duration(seconds: 7));
    });
  }
}
