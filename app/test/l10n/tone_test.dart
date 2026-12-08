import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Spec 1 pkt 4 ("zero poczucia winy"): no talk of backlog, blame or
/// pressure anywhere in the interface. A warm "Cześć!" is the only
/// exclamation allowed.
const guiltWords = [
  'zaległ',
  'zapomniałeś',
  'zapomniałaś',
  'spóźni',
  'nie zrobił',
  'musisz',
  'znowu',
  'porażk',
  'termin minął',
  'po terminie',
];

void main() {
  final arb = jsonDecode(
    File('lib/l10n/app_pl.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  final texts = {
    for (final e in arb.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
  };

  test('interface texts never shame or pressure', () {
    expect(texts.length, greaterThan(100));
    final found = [
      for (final MapEntry(:key, :value) in texts.entries)
        for (final w in guiltWords)
          if (value.toLowerCase().contains(w)) '$key: „$w”',
    ];
    expect(found, isEmpty);
  });

  test('exclamation marks only in a greeting', () {
    final found = [
      for (final MapEntry(:key, :value) in texts.entries)
        if (value.replaceAll('Cześć!', '').contains('!')) key,
    ];
    expect(found, isEmpty);
  });

  test('the check itself catches guilt wording', () {
    bool flagged(String s) => guiltWords.any(s.toLowerCase().contains);
    expect(flagged('Masz 3 zaległe zadania'), isTrue);
    expect(flagged('Znowu nie zrobiłeś treningu'), isTrue);
    expect(flagged('Na dziś: pranie'), isFalse);
  });
}
