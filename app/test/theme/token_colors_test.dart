import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/theme/tokens.dart';

import '../helpers/pump_app.dart';

/// Color literals outside `lib/theme/`. Allowed: transparent, and the
/// white highlights of crystals and bubbles (they sit on tints, not text).
final colorLiteral = RegExp(r'Color\(0x|\bColors\.(?!transparent\b)\w+');
const allowedWhite = {'lib/tiles/soft_tile.dart', 'lib/tiles/low_poly.dart'};

/// Text in a color other than these tokens (spec 6). `positive` and
/// `gentle` are fills only.
Set<Color> textColors(ThemeTokens t) => {
  t.text,
  t.textMuted,
  t.accentStrong,
  t.onAccent,
};

void main() {
  test('no color literals in lib/ outside the theme (33.2)', () {
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      final path = f.path.replaceAll(r'\', '/');
      if (f is! File || !path.endsWith('.dart')) continue;
      if (path.startsWith('lib/theme/') || path.endsWith('.g.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        for (final m in colorLiteral.allMatches(line)) {
          if (m.group(0) == 'Colors.white' && allowedWhite.contains(path)) {
            continue;
          }
          found.add('$path:${i + 1}: $line');
        }
      }
    }
    expect(found, isEmpty);
  });

  test('the pattern finds literals and skips transparent', () {
    expect(colorLiteral.hasMatch('Color(0xFFFF0000)'), isTrue);
    expect(colorLiteral.hasMatch('Colors.red'), isTrue);
    expect(colorLiteral.hasMatch('Colors.transparent'), isFalse);
    expect(colorLiteral.hasMatch('tokens.text'), isFalse);
  });

  for (final id in [AppThemeId.powder, AppThemeId.dark]) {
    testWidgets('${id.name}: dashboard and panel text uses text tokens only '
        '(33.2)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpThemed(
        tester,
        const DashboardScreen(),
        theme: id,
        overrides: [
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 24, 9)),
        ],
      );
      await tester.pump(const Duration(seconds: 1));
      final allowed = textColors(themeTokens[id]!);

      void check(String where) {
        final bad = <String>{};
        for (final p in tester.renderObjectList<RenderParagraph>(
          find.byType(RichText),
        )) {
          void visit(InlineSpan span, Color? inherited) {
            final color = span.style?.color ?? inherited;
            if (span is TextSpan && (span.text ?? '').trim().isNotEmpty) {
              if (color != null && !allowed.contains(color.withAlpha(255))) {
                bad.add('"${span.text}" $color');
              }
            }
            if (span is TextSpan) {
              for (final c in span.children ?? const <InlineSpan>[]) {
                visit(c, color);
              }
            }
          }

          visit(p.text, null);
        }
        expect(bad, isEmpty, reason: where);
      }

      check('dashboard');
      await tester.tap(find.text('Na dziś'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      check('panel');
    });
  }
}
