import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/block_sources.dart';
import 'package:second_brain/tiles/forecast.dart';

void main() {
  final vectors = jsonDecode(
    File('../supabase/functions/_shared/forecast_vectors.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;

  for (final c in (vectors['cases'] as List).cast<Map<String, dynamic>>()) {
    test('forecast: ${c['name']}', () {
      final entries = [
        for (final e in (c['entries'] as List).cast<Map<String, dynamic>>())
          (parseDay(e['day'] as String), (e['value'] as num).toDouble()),
      ];
      final f = forecast(
        entries,
        parseDay(c['today'] as String),
        c['agg'] as String,
      );
      final expect_ = c['expect'] as Map<String, dynamic>?;
      if (expect_ == null) {
        expect(f, isNull);
        return;
      }
      expect(f, isNotNull);
      expect(
        [
          for (final p in f!.points) {'day': isoDay(p.day), 'value': p.value},
        ],
        [
          for (final p
              in (expect_['points'] as List).cast<Map<String, dynamic>>())
            {'day': p['day'], 'value': (p['value'] as num).toDouble()},
        ],
      );
      expect(f.value, (expect_['value'] as num).toDouble());
      expect(f.month, expect_['month']);
    });
  }
}
