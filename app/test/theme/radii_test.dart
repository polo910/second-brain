import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/theme/radii.dart';

/// Corner radii come from `AppRadii` (or `tileRadius`), never a bare number.
final numericRadius = RegExp(r'Radius\.circular\(\s*\d');

void main() {
  test('no numeric corner radii in lib/', () {
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      final path = f.path.replaceAll(r'\', '/');
      if (f is! File || !path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        if (numericRadius.hasMatch(line)) found.add('$path:${i + 1}: $line');
      }
    }
    expect(found, isEmpty);
  });

  test('the pattern finds numbers and skips tokens', () {
    expect(numericRadius.hasMatch('BorderRadius.circular(14)'), isTrue);
    expect(numericRadius.hasMatch('Radius.circular(28))'), isTrue);
    expect(
      numericRadius.hasMatch('BorderRadius.circular(AppRadii.inset)'),
      isFalse,
    );
    expect(numericRadius.hasMatch('Radius.circular(radius)'), isFalse);
  });

  test('scale keeps the previous values', () {
    expect(
      [
        AppRadii.handle,
        AppRadii.checkbox,
        AppRadii.row,
        AppRadii.inset,
        AppRadii.photo,
        AppRadii.bubble,
        AppRadii.field,
        AppRadii.sheet,
      ],
      [2, 7, 12, 14, 16, 20, 22, 28],
    );
  });
}
