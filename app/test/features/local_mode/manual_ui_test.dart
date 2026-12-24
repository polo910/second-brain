// Local mode by hand (92.4): inbox → tile, new tile, adding, editing,
// deleting, hiding and showing again — all on screen.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/data/tile.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/local_mode/entry_form.dart';
import 'package:second_brain/features/local_mode/inbox.dart';
import 'package:second_brain/features/local_mode/manual_entry.dart';
import 'package:second_brain/features/onboarding/auth_gate.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/local_mode.dart';
import '../../helpers/pump_app.dart';

final now = DateTime(2026, 12, 23, 10);

Future<(OnDeviceDb, ManualEntry)> pumpDashboard(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = memoryOnDeviceDb(clock: () => now);
  final id = await db.ensureUser();
  await db.patchRow('profiles', id, {
    'onboarded_at': '2026-12-23T08:00:00.000Z',
  });
  await pumpThemed(
    tester,
    const AuthGate(),
    overrides: localOverrides(db, clock: () => now),
  );
  await settle(tester);
  return (db, ManualEntry(db, id, () => now));
}

Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('quick add → inbox → purchase on a new "Zakupy" tile; undo', (
    tester,
  ) async {
    final (db, _) = await pumpDashboard(tester);
    expect(find.byKey(const Key('inbox-button')), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'mleko');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(find.text('Zapisano'), findsOneWidget);
    expect(find.text('Skrzynka: 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('inbox-button')));
    await settle(tester);
    expect(find.byType(InboxSheet), findsOneWidget);
    await tapText(tester, 'mleko');
    expect(find.byType(EntryForm), findsOneWidget);
    await tapText(tester, 'Zakup');
    expect(find.text('Nowy: Zakupy'), findsOneWidget);
    await tapText(tester, 'Zapisz');
    expect(find.text('Dodano do: Zakupy'), findsOneWidget);
    expect(find.text('Skrzynka jest pusta.'), findsOneWidget);
    final item = await db.select(db.items).getSingle();
    expect((item.kind, item.title), ('shopping', 'mleko'));

    await tapText(tester, 'Cofnij');
    expect((await db.select(db.items).getSingle()).kind, 'inbox');
    await finish(tester);
  });

  testWidgets('a reminder needs a day and an hour', (tester) async {
    final (db, _) = await pumpDashboard(tester);
    await tester.enterText(find.byType(TextField).first, 'odebrać paczkę');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tester.tap(find.byKey(const Key('inbox-button')));
    await settle(tester);
    await tapText(tester, 'odebrać paczkę');
    await tapText(tester, 'Przypomnienie');
    FilledButton save() => tester.widget(find.byKey(const Key('entry-save')));
    expect(save().onPressed, isNull);
    await tapText(tester, 'Wybierz dzień');
    await tapText(tester, '24');
    await tapText(tester, 'OK');
    expect(find.text('Dzień: 24.12.2026'), findsOneWidget);
    expect(save().onPressed, isNull);
    await tapText(tester, 'Wybierz godzinę');
    await tapText(tester, 'OK');
    expect(find.text('Godzina: 09:00'), findsOneWidget);
    await tapText(tester, 'Zapisz');
    final item = await db.select(db.items).getSingle();
    expect(
      (item.kind, item.dueDate, item.dueTime),
      ('task', '2026-12-24', '09:00'),
    );
    await finish(tester);
  });

  testWidgets('a reminder for an hour that has passed cannot be saved', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await tester.enterText(find.byType(TextField).first, 'telefon');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tester.tap(find.byKey(const Key('inbox-button')));
    await settle(tester);
    await tapText(tester, 'telefon');
    await tapText(tester, 'Przypomnienie');
    await tapText(tester, 'Wybierz dzień');
    await tapText(tester, 'OK'); // today, 23.12, it is 10:00
    await tapText(tester, 'Wybierz godzinę');
    await tapText(tester, 'OK'); // 09:00
    FilledButton save() => tester.widget(find.byKey(const Key('entry-save')));
    expect(save().onPressed, isNull);
    expect(find.text('Ta godzina już minęła.'), findsOneWidget);
    await tapText(tester, 'Dzień: 23.12.2026');
    await tapText(tester, '24');
    await tapText(tester, 'OK');
    expect(save().onPressed, isNotNull);
    expect(find.text('Ta godzina już minęła.'), findsNothing);
    await finish(tester);
  });

  testWidgets('an event on a past day repeats every year, so it is never '
      'saved out of sight', (tester) async {
    final (db, entry) = await pumpDashboard(tester);
    await entry.addTile(TileTemplate.events, 'Urodziny');
    await settle(tester);
    await tapText(tester, 'Urodziny');
    await tester.tap(find.byKey(const Key('add-entry')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('entry-title')), 'Ola');
    await settle(tester);
    await tapText(tester, 'Wybierz dzień');
    await tapText(tester, '12');
    await tapText(tester, 'OK');
    final yearly = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(yearly).value, isTrue);
    expect(tester.widget<SwitchListTile>(yearly).onChanged, isNull);
    await tester.tap(find.byKey(const Key('entry-save')));
    await settle(tester);
    final event = await db.select(db.events).getSingle();
    expect((event.date, event.yearly), ('2026-12-12', true));
    expect(find.text('Ola'), findsWidgets);
    await finish(tester);
  });

  testWidgets('new metric tile, a measurement with a comma', (tester) async {
    final (db, _) = await pumpDashboard(tester);
    await tapText(tester, 'Dodaj kafelek');
    await tapText(tester, 'Pomiar z wykresem');
    await tester.enterText(find.byKey(const Key('tile-name')), 'Waga');
    await tester.enterText(find.byKey(const Key('tile-unit')), 'kg');
    await settle(tester);
    await tapText(tester, 'Zapisz');
    expect(find.text('Waga'), findsOneWidget);

    await tapText(tester, 'Waga');
    await tester.tap(find.byKey(const Key('add-entry')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('entry-value')), '71,5');
    await settle(tester);
    await tapText(tester, 'Zapisz');
    expect((await db.select(db.metricEntries).getSingle()).value, 71.5);
    await finish(tester);
  });

  testWidgets('tile view: add to "Na dziś", edit, delete the tile', (
    tester,
  ) async {
    final (db, entry) = await pumpDashboard(tester);
    await tapText(tester, 'Na dziś');
    expect(find.text('Powiedz AI'), findsNothing);
    expect(find.text('Usuń kafelek'), findsNothing, reason: 'fixed tile');
    await tester.tap(find.byKey(const Key('add-entry')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('entry-title')), 'pranie');
    await settle(tester);
    expect(find.text('Dzień: 23.12.2026'), findsOneWidget);
    await tapText(tester, 'Zapisz');
    var item = await db.select(db.items).getSingle();
    expect((item.title, item.dueDate), ('pranie', '2026-12-23'));

    final row = find.descendant(
      of: find.byType(TileDetailSheet),
      matching: find.text('pranie'),
    );
    await tester.longPress(row);
    await settle(tester);
    await tapText(tester, 'Edytuj');
    await tester.enterText(find.byKey(const Key('entry-title')), 'zmywanie');
    await tester.tap(find.byTooltip('Wyczyść'));
    await settle(tester);
    await tapText(tester, 'Zapisz');
    item = await db.select(db.items).getSingle();
    expect((item.title, item.dueDate), ('zmywanie', null));
    Navigator.of(tester.element(find.byType(TileDetailSheet))).pop();
    await settle(tester);

    // Without a day it stays visible on its tile.
    expect(find.text('zmywanie'), findsOneWidget);
    await tapText(tester, 'Zadania');
    await tapText(tester, 'Usuń kafelek');
    expect(find.textContaining('zniknie 1 pozycja'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń kafelek'));
    await settle(tester);
    expect(find.byType(TileDetailSheet), findsNothing);
    expect((await db.allTiles()).length, 2);
    expect(await entry.contentsOf(item.tileId!), 0);
    await finish(tester);
  });

  testWidgets('a hidden tile can be shown again', (tester) async {
    final (db, entry) = await pumpDashboard(tester);
    await entry.addTile(TileTemplate.tasks, 'Dom');
    await settle(tester);
    await tapText(tester, 'Dom');
    await tapText(tester, 'Schowaj kafelek');
    await settle(tester, frames: 60);
    expect(
      (await db.allTiles()).firstWhere((t) => t.title == 'Dom').state,
      TileState.archived,
    );
    await tapText(tester, 'Schowane: 1');
    await tapText(tester, 'Pokaż');
    expect(
      (await db.allTiles()).firstWhere((t) => t.title == 'Dom').state,
      TileState.active,
    );
    await finish(tester);
  });

  testWidgets('routine form: weekdays and part of the day', (tester) async {
    final (db, _) = await pumpDashboard(tester);
    await tapText(tester, 'Bare minimum');
    await tester.tap(find.byKey(const Key('add-entry')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('entry-title')), 'spacer');
    await tapText(tester, 'pon.');
    await tapText(tester, 'Wieczorem');
    await tapText(tester, 'Zapisz');
    final r = await db.select(db.routines).getSingle();
    expect(
      (r.rrule, r.timeOfDay, r.isBareMinimum, r.tileId),
      ('FREQ=WEEKLY;BYDAY=MO', 'evening', true, null),
    );
    await finish(tester);
  });

  testWidgets('nothing of this shows outside local mode', (tester) async {
    await pumpThemed(
      tester,
      const DashboardScreen(),
      overrides: [
        localModeProvider.overrideWithValue(false),
        localDbProvider.overrideWithValue(null),
      ],
    );
    await settle(tester);
    expect(find.text('Dodaj kafelek'), findsNothing);
    expect(find.byKey(const Key('inbox-button')), findsNothing);
    await finish(tester);
  });
}
