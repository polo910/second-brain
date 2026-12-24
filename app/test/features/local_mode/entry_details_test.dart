// Long notes, long names and dates keep all their data when an entry is
// sorted out of the inbox or edited.
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart'
    show QuickAddField;
import 'package:second_brain/features/local_mode/entry_form.dart';
import 'package:second_brain/features/local_mode/manual_entry.dart';

import '../../helpers/local_mode.dart';
import '../../helpers/pump_app.dart';

final now = DateTime(2026, 12, 23, 10);
final longNote = 'Zadzwonić do spółdzielni w sprawie kaloryfera 🔧 ' * 6;

/// A phone without free space: writes fail while [fail] is set.
class _FailingDb extends OnDeviceDb {
  _FailingDb() : super(NativeDatabase.memory());
  var fail = false;

  @override
  Future<void> insertRow(String table, Map<String, dynamic> row) => fail
      ? Future.error(StateError('disk full'))
      : super.insertRow(table, row);
}

void main() {
  late OnDeviceDb db;
  late ManualEntry entry;

  Future<void> pumpForm(WidgetTester tester, Widget form) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      Scaffold(
        // The app always has the user loaded (AuthGate watches it).
        body: Consumer(
          builder: (context, ref, _) => ref.watch(manualEntryProvider) == null
              ? const SizedBox()
              : TextButton(
                  onPressed: () => showFormSheet<void>(context, form),
                  child: const Text('otwórz'),
                ),
        ),
      ),
      overrides: localOverrides(db, clock: () => now),
    );
    await settle(tester);
    await tester.tap(find.text('otwórz'));
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<Item> inboxNote(String text) async {
    await db.insertRow('items', {
      'id': 'n1',
      'user_id': entry.userId,
      'kind': 'inbox',
      'title': '${text.substring(0, 60)}…',
      'details': text,
    });
    return db.select(db.items).getSingle();
  }

  // Not in setUp: widget tests need the database in their own zone.
  Future<void> start() async {
    db = memoryOnDeviceDb(clock: () => now);
    entry = ManualEntry(db, await db.ensureUser(), () => now);
  }

  test('a long note made into an event, a routine or a product stays whole '
      'in the inbox', () async {
    await start();
    final note = await inboxNote(longNote);
    for (final d in const [
      EntryDraft(kind: EntryKind.event, title: 'Wizyta', date: '2026-12-29'),
      EntryDraft(kind: EntryKind.routine, title: 'Telefon'),
      EntryDraft(kind: EntryKind.product, title: 'Klucz'),
    ]) {
      final added = await entry.save(d, inbox: note);
      final kept = await db.select(db.items).getSingle();
      expect(
        (kept.deletedAt, kept.kind, kept.details),
        (null, 'inbox', longNote),
      );
      await added.undo();
      expect((await db.select(db.items).getSingle()).deletedAt, isNull);
    }
  });

  testWidgets('a long note made into a task: the whole text can be read and '
      'changed there', (tester) async {
    await start();
    final note = await inboxNote(longNote);
    await pumpForm(tester, EntryForm(inbox: note));
    final field = find.byKey(const Key('entry-details'));
    expect(tester.widget<TextField>(field).controller!.text, longNote);
    await tester.tap(find.byKey(const Key('entry-save')));
    await settle(tester);
    final task = await db.select(db.items).getSingle();
    expect((task.kind, task.details), ('task', longNote.trim()));

    await pumpForm(tester, EntryForm(editing: task));
    await tester.enterText(field, 'krócej');
    await tester.tap(find.byKey(const Key('entry-save')));
    await settle(tester);
    expect((await db.select(db.items).getSingle()).details, 'krócej');
    await finish(tester);
  });

  testWidgets('no note, no extra field', (tester) async {
    await start();
    await pumpForm(tester, const EntryForm(kind: EntryKind.task));
    expect(find.byKey(const Key('entry-details')), findsNothing);
    await finish(tester);
  });

  testWidgets('a name longer than the form allows is not cut while editing', (
    tester,
  ) async {
    await start();
    final name = 'bardzo długa nazwa zadania ' * 5;
    await entry.save(EntryDraft(kind: EntryKind.task, title: name));
    final task = await db.select(db.items).getSingle();
    await pumpForm(tester, EntryForm(editing: task));
    final field = find.byKey(const Key('entry-title'));
    await tester.enterText(field, name.trim().substring(1));
    expect(
      tester.widget<TextField>(field).controller!.text,
      name.trim().substring(1),
    );
    await finish(tester);
  });

  test('editing a purchase keeps the day set for it in the menu', () async {
    await start();
    await entry.save(
      const EntryDraft(kind: EntryKind.shopping, title: 'prezent'),
    );
    final id = (await db.select(db.items).getSingle()).id;
    await db.patchRow('items', id, {'due_date': '2026-12-24'});
    await entry.update(
      'items',
      id,
      const EntryDraft(kind: EntryKind.shopping, title: 'prezent dla Oli'),
    );
    final item = await db.select(db.items).getSingle();
    expect((item.title, item.dueDate), ('prezent dla Oli', '2026-12-24'));
  });

  testWidgets('quick add that cannot be saved: the text stays, says so, and '
      'the field works again', (tester) async {
    await start();
    final broken = _FailingDb();
    addTearDown(broken.close);
    await broken.ensureUser();
    db = broken;
    await pumpForm(tester, const QuickAddField());
    broken.fail = true;
    await tester.enterText(find.byType(TextField), 'ważna rzecz');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(find.text('ważna rzecz'), findsOneWidget);
    expect(find.textContaining('Nie udało się zapisać'), findsOneWidget);
    broken.fail = false;
    await tester.showKeyboard(find.byType(TextField));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect((await db.select(db.items).getSingle()).title, 'ważna rzecz');
    await finish(tester);
  });
}
