import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/memory_api.dart';
import 'package:second_brain/features/settings/memory_screen.dart';

import '../../helpers/pump_app.dart';

class FakeMemoryApi implements MemoryApi {
  FakeMemoryApi(this.facts);
  final List<MemoryFact> facts;
  var failList = false;
  var failDelete = false;
  final deleted = <String>[];

  @override
  Future<List<MemoryFact>> list() async {
    if (failList) throw const MemoryFailure();
    return [...facts];
  }

  @override
  Future<void> delete(String id) async {
    if (failDelete) throw const MemoryFailure();
    deleted.add(id);
    facts.removeWhere((f) => f.id == id);
  }
}

Future<FakeMemoryApi> pumpMemory(
  WidgetTester tester,
  List<MemoryFact> facts, {
  bool failList = false,
  double textScale = 1,
}) async {
  final api = FakeMemoryApi(facts)..failList = failList;
  await pumpThemed(
    tester,
    const MemoryScreen(),
    overrides: [memoryApiProvider.overrideWithValue(api)],
    textScale: textScale,
  );
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets('lists facts; deleting asks first and removes one', (
    tester,
  ) async {
    final api = await pumpMemory(tester, [
      const MemoryFact(id: 'f1', fact: 'Ma psa Burka'),
      const MemoryFact(id: 'f2', fact: 'Pracuje zdalnie we wtorki'),
    ]);
    expect(find.text('Co o mnie pamiętasz'), findsOneWidget);
    expect(find.text('Ma psa Burka'), findsOneWidget);
    expect(find.text('Pracuje zdalnie we wtorki'), findsOneWidget);

    await tester.tap(find.byTooltip('Usuń').first);
    await tester.pumpAndSettle();
    expect(find.text('Usunąć ten fakt?'), findsOneWidget);
    await tester.tap(find.text('Anuluj'));
    await tester.pumpAndSettle();
    expect(api.deleted, isEmpty);

    await tester.tap(find.byTooltip('Usuń').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await tester.pumpAndSettle();
    expect(api.deleted, ['f1']);
    expect(find.text('Ma psa Burka'), findsNothing);
    expect(find.text('Pracuje zdalnie we wtorki'), findsOneWidget);
    expect(find.text('Usunięte'), findsOneWidget);
  });

  testWidgets('empty list says so', (tester) async {
    await pumpMemory(tester, []);
    expect(find.text('Na razie nic tu nie ma.'), findsOneWidget);
  });

  testWidgets('offline: plain message and retry', (tester) async {
    final api = await pumpMemory(tester, [
      const MemoryFact(id: 'f1', fact: 'Ma psa Burka'),
    ], failList: true);
    expect(
      find.text('Nie udało się wczytać. Sprawdź połączenie.'),
      findsOneWidget,
    );
    api.failList = false;
    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pumpAndSettle();
    expect(find.text('Ma psa Burka'), findsOneWidget);
  });

  testWidgets('a failed delete keeps the fact and says so', (tester) async {
    final api = await pumpMemory(tester, [
      const MemoryFact(id: 'f1', fact: 'Ma psa Burka'),
    ]);
    api.failDelete = true;
    await tester.tap(find.byTooltip('Usuń'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await tester.pumpAndSettle();
    expect(find.text('Ma psa Burka'), findsOneWidget);
    expect(find.textContaining('Nie udało się'), findsOneWidget);
  });

  testWidgets('60 facts of 300 characters with emoji at 200% text: the '
      'list scrolls to the last one and the delete dialog fits', (
    tester,
  ) async {
    // remember_fact accepts up to 300 characters (tools.ts).
    String long(int i) {
      final head = 'Fakt $i 🐕‍🦺 ';
      return head + 'bardzo długi opis 🧠 ' * 13;
    }

    final facts = [
      for (var i = 0; i < 60; i++) MemoryFact(id: 'f$i', fact: long(i)),
    ];
    expect(
      facts.every((f) => f.fact.length > 270 && f.fact.length <= 300),
      isTrue,
    );
    final api = await pumpMemory(tester, facts, textScale: 2);
    expect(tester.takeException(), isNull);

    final last = find.textContaining('Fakt 59 ');
    await tester.scrollUntilVisible(last, 500, maxScrolls: 400);
    await tester.pumpAndSettle();
    expect(last, findsOneWidget);
    expect(tester.takeException(), isNull);

    final tile = find.ancestor(of: last, matching: find.byType(ListTile));
    await tester.tap(
      find.descendant(of: tile, matching: find.byTooltip('Usuń')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Usunąć ten fakt?'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'dialog overflowed');

    final confirm = find.widgetWithText(FilledButton, 'Usuń');
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(api.deleted, ['f59']);
    expect(tester.takeException(), isNull);
  });
}
