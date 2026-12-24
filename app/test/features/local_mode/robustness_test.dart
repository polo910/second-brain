// Local mode under rough use: a database that cannot be opened, very long
// texts and emoji at 200% text size, fast double taps, empty screens.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/on_device_db.dart';
import 'package:second_brain/features/dashboard/dashboard_screen.dart';
import 'package:second_brain/features/local_mode/entry_form.dart';
import 'package:second_brain/features/local_mode/inbox.dart';
import 'package:second_brain/features/local_mode/manual_entry.dart';
import 'package:second_brain/features/local_mode/tile_forms.dart';
import 'package:second_brain/features/onboarding/auth_gate.dart';
import 'package:second_brain/features/tile_detail/tile_detail_sheet.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/local_mode.dart';
import '../../helpers/pump_app.dart';

final now = DateTime(2026, 12, 23, 10);

class _BrokenDb extends OnDeviceDb {
  _BrokenDb() : super(NativeDatabase.memory(), clock: () => now);
  var broken = true;

  @override
  Future<String> ensureUser() =>
      broken ? Future.error(StateError('cannot open')) : super.ensureUser();
}

void main() {
  setUpAll(loadAppFonts);

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }

  testWidgets('the database cannot be opened: says so, trying again works', (
    tester,
  ) async {
    final db = _BrokenDb();
    addTearDown(db.close);
    await pumpThemed(tester, const AuthGate(), overrides: localOverrides(db));
    await settle(tester);
    expect(find.text('Spróbuj ponownie'), findsOneWidget);
    db.broken = false;
    await tester.tap(find.text('Spróbuj ponownie'));
    await settle(tester);
    expect(find.text('Dalej'), findsOneWidget);
    await finish(tester);
  });

  Future<(OnDeviceDb, ManualEntry)> pumpApp(
    WidgetTester tester, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 780);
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
      textScale: textScale,
    );
    await settle(tester);
    return (db, ManualEntry(db, id, () => now));
  }

  BuildContext screen(WidgetTester tester) =>
      tester.element(find.byType(QuickAddField));

  Future<void> close(WidgetTester tester) async {
    Navigator.of(screen(tester)).popUntil((r) => r.isFirst);
    await settle(tester);
  }

  final long =
      'Najdłuższa nazwa świata z emoji 👩‍👩‍👧‍👦🧺 bezspacjiiiiiiiiiiiiii ' *
      4;

  for (final scale in [1.0, 2.0]) {
    testWidgets('empty screens and very long names, text ${scale}x', (
      tester,
    ) async {
      final (db, entry) = await pumpApp(tester, textScale: scale);
      // Every template empty.
      for (final t in TileTemplate.values) {
        await entry.addTile(t, 'Pusty ${t.name}');
      }
      await settle(tester);
      final empty = await db.allTiles();
      for (final tile in empty) {
        unawaitedOpen(openTileDetail(screen(tester), tile.id));
        await settle(tester);
        expect(find.byType(TileDetailSheet), findsOneWidget);
        expect(tester.takeException(), isNull, reason: tile.title);
        await close(tester);
      }
      // Then everything long.
      await db.insertRow('items', {
        'id': 'i1',
        'user_id': entry.userId,
        'kind': 'inbox',
        'title': long,
        'details': long * 5,
      });
      final tiles = [
        for (final t in TileTemplate.values) await entry.addTile(t, long),
      ];
      for (final kind in EntryKind.values) {
        final tile = kind == EntryKind.measurement
            ? tiles[TileTemplate.metric.index]
            : tiles.firstWhere((t) => tileLists(t, kind));
        await entry.save(
          EntryDraft(
            kind: kind,
            title: long,
            tileId: tile.id,
            date: '2026-12-23',
            time: '23:00',
            value: 123456789.125,
          ),
        );
      }
      await db.patchRow('tiles', empty.last.id, {
        'state': 'archived',
        'title': long,
      });
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'dashboard');
      for (final tile in tiles) {
        unawaitedOpen(openTileDetail(screen(tester), tile.id));
        await settle(tester);
        expect(tester.takeException(), isNull, reason: tile.key);
        await close(tester);
      }
      final item = (await db.select(db.items).get()).firstWhere(
        (i) => i.kind == 'inbox',
      );
      for (final (name, sheet) in <(String, Widget)>[
        ('inbox', const InboxSheet()),
        ('hidden', const HiddenTiles()),
        ('tile form', const TileForm()),
        ('sorting', EntryForm(inbox: item)),
        for (final k in EntryKind.values) (k.name, EntryForm(kind: k)),
      ]) {
        unawaitedOpen(showFormSheet<void>(screen(tester), sheet));
        await settle(tester);
        expect(tester.takeException(), isNull, reason: name);
        await close(tester);
      }
      await finish(tester);
    });
  }

  testWidgets('fast double taps save once', (tester) async {
    final (db, _) = await pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'mleko');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(await db.select(db.items).get(), hasLength(1));

    unawaitedOpen(
      showFormSheet<void>(
        screen(tester),
        const EntryForm(kind: EntryKind.shopping),
      ),
    );
    await settle(tester);
    await tester.enterText(find.byKey(const Key('entry-title')), 'chleb');
    await tester.pump();
    final save = find.byKey(const Key('entry-save'));
    await tester.tap(save);
    await tester.tap(save);
    await settle(tester);
    final titles = [for (final i in await db.select(db.items).get()) i.title];
    expect(titles..sort(), ['chleb', 'mleko']);

    unawaitedOpen(showFormSheet<void>(screen(tester), const TileForm()));
    await settle(tester);
    await tester.tap(find.text('Zadania'));
    await settle(tester);
    await tester.tap(find.text('Zapisz'));
    await tester.tap(find.text('Zapisz'), warnIfMissed: false);
    await settle(tester);
    final tiles = (await db.allTiles()).map((t) => t.title);
    expect(tiles.where((t) => t == 'Zadania'), hasLength(1));
    expect(find.byType(DashboardScreen), findsOneWidget);
    await finish(tester);
  });
}

void unawaitedOpen(Future<void> f) => f.ignore();
