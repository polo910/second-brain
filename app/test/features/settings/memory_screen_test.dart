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
}) async {
  final api = FakeMemoryApi(facts)..failList = failList;
  await pumpThemed(
    tester,
    const MemoryScreen(),
    overrides: [memoryApiProvider.overrideWithValue(api)],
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
}
