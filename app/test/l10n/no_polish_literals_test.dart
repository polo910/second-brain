import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Interface texts go through l10n (CLAUDE.md): no string literal with
/// Polish letters in `lib/`, except the generated l10n files and the demo
/// tiles' content (sample user data, not interface).
const allowed = {
  'lib/features/dashboard/sample_tiles.dart',
  // Matches the server's confirmation question to pick the button label
  // (task 28.2 replaces it).
  'lib/features/chat/chat_screen.dart',
};

final polishLiteral = RegExp(
  r"""(['"])[^'"\n]*[ąćęłńóśźżĄĆĘŁŃÓŚŹŻ][^'"\n]*\1""",
);

void main() {
  test('no Polish string literals outside l10n', () {
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      final path = f.path.replaceAll(r'\', '/');
      if (f is! File || !path.endsWith('.dart')) continue;
      if (path.startsWith('lib/l10n/') || path.endsWith('.g.dart')) continue;
      if (allowed.contains(path)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue; // comments and docs
        final code = line.split(' // ').first;
        if (polishLiteral.hasMatch(code)) found.add('$path:${i + 1}: $line');
      }
    }
    expect(found, isEmpty);
  });

  test('the pattern finds a Polish literal and skips plain ones', () {
    expect(polishLiteral.hasMatch("Text('Zażółć')"), isTrue);
    expect(polishLiteral.hasMatch('title: "Siłownia"'), isTrue);
    expect(polishLiteral.hasMatch("key: 'gym'"), isFalse);
  });
}
