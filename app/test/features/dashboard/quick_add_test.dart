import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/prefs.dart';
import 'package:second_brain/data/quick_add_api.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart'
    show QuickAddField;
import 'package:second_brain/features/dashboard/quick_add.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

class FakeQuickAddApi implements QuickAddApi {
  FakeQuickAddApi(this.answer);

  /// Null = the server cannot be used (offline, error).
  final QuickResult? answer;
  final texts = <String>[];

  @override
  Future<QuickResult> add(String clientMsgId, String text) async {
    texts.add(text);
    final a = answer;
    if (a == null) throw const QuickAddUnavailable();
    return a;
  }
}

const sorted = QuickResult(
  saved: [
    QuickSaved(
      table: 'items',
      id: 'i1',
      title: 'mleko',
      tileId: 't1',
      tileTitle: 'Zakupy',
    ),
    QuickSaved(
      table: 'items',
      id: 'i2',
      title: 'chleb',
      tileId: 't1',
      tileTitle: 'Zakupy',
    ),
    QuickSaved(
      table: 'routines',
      id: 'r1',
      title: 'Włosy',
      tileId: 't2',
      tileTitle: 'Rutyny',
    ),
  ],
  undoIds: ['i1', 'i2', 'r1', 't1'],
  fallback: false,
);

LocalDb memoryDb() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = LocalDb(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

List signedIn(LocalDb db, QuickAddApi api) => [
  localDbProvider.overrideWithValue(db),
  authUserProvider.overrideWithValue(const AsyncData(AuthUser(id: 'u1'))),
  quickAddApiProvider.overrideWithValue(api),
];

/// Offline until [online] is set; remembers the ids it was sent.
class SwitchingQuickAddApi implements QuickAddApi {
  bool online = false;
  final calls = <(String, String)>[];

  @override
  Future<QuickResult> add(String clientMsgId, String text) async {
    if (!online) throw const QuickAddUnavailable();
    calls.add((clientMsgId, text));
    return sorted;
  }
}

ProviderContainer container(List overrides) {
  final c = ProviderContainer(overrides: [...overrides]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test(
    'sorted by the server: tile names for the bar, undo deletes it all',
    () async {
      final db = memoryDb();
      final c = container(signedIn(db, FakeQuickAddApi(sorted)));
      final out = (await c
          .read(quickAddProvider)
          .submit('  mleko, chleb, włosy co 2 dni '))!;
      expect(out.tileTitles, ['Zakupy', 'Rutyny']);
      expect(out.later, isFalse);

      await out.undo();
      final queued = [
        for (final o in await db.pendingOutbox())
          (o.target, o.rowId, jsonDecode(o.payload) as Map),
      ];
      expect(queued.map((q) => (q.$1, q.$2)), [
        ('items', 'i1'),
        ('items', 'i2'),
        ('routines', 'r1'),
        ('tiles', 't1'),
      ]);
      expect(queued[0].$3.keys, ['deleted_at', 'updated_at']);
      expect(queued[3].$3, {'state': 'archived', 'updated_at': isA<String>()});
    },
  );

  test('offline title is cut between characters, not inside a flag', () async {
    final db = memoryDb();
    final c = container(signedIn(db, FakeQuickAddApi(null)));
    // The Polish flag (two code points, four UTF-16 units) sits at the cut.
    final long = '${'a' * 78}🇵🇱🇵🇱 i dalej długi tekst';
    await c.read(quickAddProvider).submit(long);
    final item = await db.select(db.items).getSingle();
    expect(item.title, '${'a' * 78}🇵🇱…');
    expect(item.details, long);
  });

  test(
    'server unusable: saved locally as inbox and queued; undo deletes it',
    () async {
      final db = memoryDb();
      final api = FakeQuickAddApi(null);
      final c = container(signedIn(db, api));
      final long = 'pomysł: ${'a' * 100}';
      final out = (await c.read(quickAddProvider).submit(long))!;
      expect(api.texts, [long]);
      expect(out.later, isTrue);

      final item = await db.select(db.items).getSingle();
      expect([item.kind, item.userId, item.details], ['inbox', 'u1', long]);
      expect(item.title.length, 80);
      expect(item.title.endsWith('…'), isTrue);
      final queued = await db.pendingOutbox();
      expect([queued.single.target, queued.single.op], ['items', 'upsert']);

      await out.undo();
      expect((await db.select(db.items).getSingle()).deletedAt, isNotNull);
    },
  );

  test('entries saved offline are sent once the server answers', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = memoryDb();
    final api = SwitchingQuickAddApi();
    final c = container([
      ...signedIn(db, api),
      prefsProvider.overrideWithValue(prefs),
    ]);
    final quick = c.read(quickAddProvider);
    final long = 'kupić ${'b' * 100}';
    await quick.submit('kupić wodę');
    await quick.submit(long);
    final undone = await quick.submit('pomyłka');
    await undone!.undo();
    expect(prefs.getStringList(QuickAdd.pendingKey), hasLength(3));

    // Still offline: nothing sent, nothing forgotten.
    expect(await quick.retryPending(), 0);
    expect(prefs.getStringList(QuickAdd.pendingKey), hasLength(3));

    api.online = true;
    expect(await quick.retryPending(), 2);
    final items = await (db.select(
      db.items,
    )..orderBy([(i) => OrderingTerm(expression: i.createdAt)])).get();
    // Each entry went with its own id (a retry does not save twice), the
    // full text, and the local inbox rows are gone; the undone one stayed out.
    expect(api.calls, [(items[0].id, 'kupić wodę'), (items[1].id, long)]);
    expect(items.every((i) => i.deletedAt != null), isTrue);
    expect(prefs.getStringList(QuickAdd.pendingKey), isEmpty);
    expect(await quick.retryPending(), 0);
    expect(api.calls, hasLength(2));
  });

  test('empty entry or demo mode saves nothing', () async {
    final db = memoryDb();
    final c = container(signedIn(db, FakeQuickAddApi(sorted)));
    expect(await c.read(quickAddProvider).submit('   '), isNull);
    final demo = container([]);
    expect(await demo.read(quickAddProvider).submit('mleko'), isNull);
  });

  test('spaces and new lines only: nothing sent or saved (41.5)', () async {
    final db = memoryDb();
    final api = FakeQuickAddApi(sorted);
    final c = container(signedIn(db, api));
    expect(await c.read(quickAddProvider).submit(' \n\t \r\n  '), isNull);
    expect(api.texts, isEmpty);
    expect(await db.select(db.items).get(), isEmpty);
  });

  test('offline multi-line entry: one-line title, full text in details '
      '(41.5)', () async {
    final db = memoryDb();
    final c = container(signedIn(db, FakeQuickAddApi(null)));
    await c.read(quickAddProvider).submit('mleko\n\n  chleb\r\nmasło\t');
    final item = await db.select(db.items).getSingle();
    expect(item.title, 'mleko chleb masło');
    expect(item.details, 'mleko\n\n  chleb\r\nmasło');
  });

  test('an entry longer than the server limit is cut to it between '
      'characters, so a retry is never refused forever (41.5)', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = memoryDb();
    final api = SwitchingQuickAddApi();
    final c = container([
      ...signedIn(db, api),
      prefsProvider.overrideWithValue(prefs),
    ]);
    final quick = c.read(quickAddProvider);
    final long = List.filled(1500, 'x😀').join(); // 4500 code units
    await quick.submit(long);
    api.online = true;
    expect(await quick.retryPending(), 1);
    final sent = api.calls.single.$2;
    expect(sent.length, lessThanOrEqualTo(quickAddTextMax));
    expect(long.startsWith(sent), isTrue);
    expect(RegExp(r'[\uD800-\uDBFF]$').hasMatch(sent), isFalse);

    final online = FakeQuickAddApi(sorted);
    await container(signedIn(memoryDb(), online))
        .read(quickAddProvider)
        .submit(long);
    expect(online.texts.single.length, lessThanOrEqualTo(quickAddTextMax));
  });

  testWidgets('field sends on submit and shows the 6 s undo bar', (
    tester,
  ) async {
    final quick = FakeQuickAdd(
      QuickOutcome(
        tileTitles: const ['Zakupy', 'Rutyny'],
        later: false,
        undo: () async {},
      ),
    );
    await pumpThemed(
      tester,
      const Scaffold(body: QuickAddField()),
      overrides: [quickAddProvider.overrideWith((ref) => quick..attach(ref))],
    );
    final field = find.byType(TextField);
    await tester.enterText(field, 'mleko, chleb');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(quick.texts, ['mleko, chleb']);
    expect(find.text('Dodano do: Zakupy, Rutyny'), findsOneWidget);
    expect(find.text('Cofnij'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).duration,
      const Duration(seconds: 6),
    );
    expect(tester.widget<TextField>(field).controller!.text, '');
  });

  testWidgets('demo mode says entries are not saved', (tester) async {
    await pumpThemed(tester, const Scaffold(body: QuickAddField()));
    await tester.enterText(find.byType(TextField), 'mleko');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('W trybie demo wpisy się nie zapisują'), findsOneWidget);
  });

  testWidgets('server fallback (inbox): "posortuję później", undo works', (
    tester,
  ) async {
    final db = memoryDb();
    // The server saved the text unchanged as an inbox item (fallback).
    const inbox = QuickResult(
      saved: [QuickSaved(table: 'items', id: 'x1', title: 'coś tam')],
      undoIds: ['x1'],
      fallback: true,
    );
    await db
        .into(db.items)
        .insert(
          ItemsCompanion.insert(
            id: 'x1',
            userId: 'u1',
            kind: 'inbox',
            title: 'coś tam',
          ),
        );
    await pumpThemed(
      tester,
      const Scaffold(body: QuickAddField()),
      overrides: [...signedIn(db, FakeQuickAddApi(inbox))],
    );
    await tester.enterText(find.byType(TextField), 'coś tam');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Zapisano — posortuję później'), findsOneWidget);
    expect(find.textContaining('Dodano do'), findsNothing);

    await tester.tap(find.text('Cofnij'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final item = await db.select(db.items).getSingle();
    expect(item.deletedAt, isNotNull);
    final queued = await db.pendingOutbox();
    expect([queued.single.target, queued.single.rowId], ['items', 'x1']);
    expect(jsonDecode(queued.single.payload), contains('deleted_at'));
  });
}

/// QuickAdd that returns a fixed outcome (no database, no network).
class FakeQuickAdd implements QuickAdd {
  FakeQuickAdd(this.outcome);
  final QuickOutcome outcome;
  final texts = <String>[];
  late Ref _ref;

  void attach(Ref ref) => _ref = ref;

  @override
  Ref get ref => _ref;

  @override
  Future<QuickOutcome?> submit(String text) async {
    texts.add(text);
    return outcome;
  }

  @override
  Future<int> retryPending() async => 0;

  @override
  Future<bool> retryQueued() async => false;

  @override
  Future<String?> saveLocally(String text) async => null;
}
