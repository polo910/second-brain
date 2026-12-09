import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every interface text in `app_pl.arb` is used somewhere in `lib/`, so the
/// translation file holds no dead strings that nobody ever sees.
void main() {
  test('every l10n key is used in the app code', () {
    final arb = jsonDecode(
      File('lib/l10n/app_pl.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final keys = [
      for (final k in arb.keys)
        if (!k.startsWith('@')) k,
    ];
    final code = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.contains(
              '${Platform.pathSeparator}l10n${Platform.pathSeparator}',
            ))
          f.readAsStringSync(),
    ].join('\n');
    expect(keys.length, greaterThan(100));
    final unused = [
      for (final k in keys)
        if (!RegExp('\\b$k\\b').hasMatch(code)) k,
    ];
    expect(unused, isEmpty);
  });
}
