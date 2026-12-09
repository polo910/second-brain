import 'dart:typed_data';

import 'package:drift/native.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:second_brain/data/auth_service.dart';
import 'package:second_brain/data/chat_api.dart';
import 'package:second_brain/data/local_db.dart';
import 'package:second_brain/data/photo.dart';
import 'package:second_brain/features/chat/chat_screen.dart';
import 'package:second_brain/tiles/icons.dart';

import '../../helpers/fake_chat_api.dart';
import '../../helpers/pump_app.dart';

class FakeReportApi implements ReportApi {
  final reports = <(String, String)>[];

  @override
  Future<void> report(String messageId, String reason) async =>
      reports.add((messageId, reason));
}

final reportApi = FakeReportApi();

Future<FakeChatApi> pumpChat(WidgetTester tester) async {
  final api = FakeChatApi();
  await pumpThemed(
    tester,
    const ChatScreen(),
    overrides: [
      chatApiProvider.overrideWithValue(api),
      reportApiProvider.overrideWithValue(reportApi),
    ],
  );
  return api;
}

Future<void> type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.byTooltip('Wyślij'));
  await tester.pump();
}

void main() {
  testWidgets('input stays above the system navigation bar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.reset);
    await pumpChat(tester);
    final field = tester.getRect(find.byType(TextField));
    expect(field.bottom, lessThanOrEqualTo(844 - 48));
  });

  testWidgets('a streamed answer rebuilds only its own bubble, not the '
      'history (40.1)', (tester) async {
    final api = await pumpChat(tester);
    for (var i = 0; i < 4; i++) {
      await type(tester, 'wiadomość $i');
      await api.emit(tester, [ChatDelta('odpowiedź $i'), const ChatDone('m')]);
    }
    await tester.pump();
    final before = Map.of(debugBubbleBuilds);
    expect(before.length, greaterThanOrEqualTo(8));

    await type(tester, 'nowa');
    for (var i = 0; i < 20; i++) {
      await api.emit(tester, [ChatDelta('słowo$i ')], close: false);
    }
    await api.emit(tester, [const ChatDone('m')]);

    for (final id in before.keys) {
      expect(
        debugBubbleBuilds[id],
        before[id],
        reason: 'old bubble $id rebuilt while the answer streamed',
      );
    }
    final streamed = debugBubbleBuilds.entries
        .where((e) => !before.containsKey(e.key))
        .map((e) => e.value);
    expect(streamed, hasLength(2), reason: 'new question and answer');
    expect(find.textContaining('słowo19'), findsOneWidget);
  });

  testWidgets('labelled as AI; empty state', (tester) async {
    await pumpChat(tester);
    expect(find.text('Asystent AI'), findsOneWidget);
    expect(find.textContaining('zapiszę i przypomnę'), findsOneWidget);
  });

  testWidgets('streams the answer and shows "Zapisuję…" while tools run', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'kup mleko');
    expect(find.text('kup mleko'), findsOneWidget);
    expect(api.requests.single.text, 'kup mleko');
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );

    await api.emit(tester, [
      const ChatTool('add_items', 'started'),
    ], close: false);
    expect(find.text('Zapisuję…'), findsOneWidget);
    // Send is disabled while the answer is coming.
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, AppIcons.paperPlane),
          )
          .onPressed,
      isNull,
    );

    await api.emit(tester, [
      const ChatTool('add_items', 'done'),
      const ChatDelta('Dodane '),
      const ChatDelta('do Zakupów.'),
      const ChatChanges(['items'], ['i1']),
      const ChatDone('m1'),
    ]);
    expect(find.text('Zapisuję…'), findsNothing);
    expect(find.text('Dodane do Zakupów.'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, AppIcons.paperPlane),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('confirmation buttons send the decision once', (tester) async {
    final api = await pumpChat(tester);
    await type(tester, 'schowaj siłownię');
    await api.emit(tester, [
      const ChatConfirm('tok', 'Schować kafelek „Siłownia”?'),
      const ChatDelta('Pokazuję przyciski.'),
      const ChatDone('m1'),
    ]);
    expect(find.widgetWithText(FilledButton, 'Schowaj'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Zostaw'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Schowaj'));
    await tester.pump();
    final r = api.requests.last;
    expect([r.confirmToken, r.confirmAccept, r.text], ['tok', true, null]);
    expect(find.widgetWithText(FilledButton, 'Schowaj'), findsNothing);
    expect(find.text('Schowaj'), findsOneWidget); // the user's bubble

    await api.emit(tester, [const ChatDelta('Gotowe.'), const ChatDone('m2')]);
    expect(find.text('Gotowe.'), findsOneWidget);
  });

  testWidgets('offline: hint and retry with the same client_msg_id', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'hej');
    await api.emit(tester, [const ChatFailure('offline', retryable: true)]);
    expect(
      find.text('Brak połączenia — wrzuć to przez pulpit, posortuję później'),
      findsWidgets,
    );
    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    expect(api.requests, hasLength(2));
    expect(api.requests[1].clientMsgId, api.requests[0].clientMsgId);

    await api.emit(tester, [const ChatDelta('Jestem.'), const ChatDone('m')]);
    expect(find.text('Jestem.'), findsOneWidget);
    expect(find.text('Spróbuj ponownie'), findsNothing);
  });

  testWidgets('offline: "Zapisz do Skrzynki" keeps the text as inbox once', (
    tester,
  ) async {
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = FakeChatApi();
    await pumpThemed(
      tester,
      const ChatScreen(),
      overrides: [
        chatApiProvider.overrideWithValue(api),
        reportApiProvider.overrideWithValue(reportApi),
        localDbProvider.overrideWithValue(db),
        authUserProvider.overrideWithValue(const AsyncData(AuthUser(id: 'u1'))),
      ],
    );
    await type(tester, 'kupić baterie');
    await api.emit(tester, [const ChatFailure('offline', retryable: true)]);
    await tester.tap(find.text('Zapisz do Skrzynki'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(
      find.text('Zapisane w Skrzynce — posortuję, gdy wróci internet'),
      findsOneWidget,
    );
    expect(find.text('Zapisz do Skrzynki'), findsNothing);
    expect(find.text('Spróbuj ponownie'), findsNothing);
    final items = await tester.runAsync(() => db.select(db.items).get());
    expect(items!.map((i) => (i.kind, i.title, i.userId)), [
      ('inbox', 'kupić baterie', 'u1'),
    ]);
  });

  Future<(LocalDb, FakeChatApi)> pumpWithDb(WidgetTester tester) async {
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    final api = FakeChatApi();
    await pumpThemed(
      tester,
      const ChatScreen(),
      overrides: [
        chatApiProvider.overrideWithValue(api),
        reportApiProvider.overrideWithValue(reportApi),
        localDbProvider.overrideWithValue(db),
        authUserProvider.overrideWithValue(const AsyncData(AuthUser(id: 'u1'))),
      ],
    );
    return (db, api);
  }

  testWidgets(
    'AI not answering: "Zapisz do Skrzynki" keeps the text (spec 1)',
    (tester) async {
      final (db, api) = await pumpWithDb(tester);
      await type(tester, 'pomysł: apka do roślin');
      await api.emit(tester, [
        const ChatDelta('Hm'),
        const ChatFailure('llm_unavailable', retryable: true),
      ]);
      expect(find.text('Spróbuj ponownie'), findsOneWidget);
      await tester.tap(find.text('Zapisz do Skrzynki'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(
        find.text('Zapisane w Skrzynce — posortuję później'),
        findsOneWidget,
      );
      expect(find.text('Zapisz do Skrzynki'), findsNothing);
      final items = await tester.runAsync(() => db.select(db.items).get());
      expect(items!.map((i) => (i.kind, i.title)), [
        ('inbox', 'pomysł: apka do roślin'),
      ]);
    },
  );

  testWidgets('AI stopped after a saved tool: retry only, no inbox copy', (
    tester,
  ) async {
    final (db, api) = await pumpWithDb(tester);
    await type(tester, 'kupić wodę i baterie');
    await api.emit(tester, [
      const ChatTool('add_item', 'started'),
      const ChatTool('add_item', 'done'),
      const ChatDelta('Przerwałem w połowie — część rzeczy już zapisałem.'),
      const ChatFailure('llm_unavailable', retryable: true),
    ]);
    expect(find.text('Spróbuj ponownie'), findsOneWidget);
    expect(find.text('Zapisz do Skrzynki'), findsNothing);
  });

  testWidgets('a failed tool alone still offers the inbox', (tester) async {
    final (_, api) = await pumpWithDb(tester);
    await type(tester, 'hej');
    await api.emit(tester, [
      const ChatTool('add_item', 'started'),
      const ChatTool('add_item', 'failed'),
      const ChatFailure('llm_unavailable', retryable: true),
    ]);
    expect(find.text('Zapisz do Skrzynki'), findsOneWidget);
  });

  testWidgets('no AI consent: the text can still go to the inbox', (
    tester,
  ) async {
    final (db, api) = await pumpWithDb(tester);
    await type(tester, 'kupić wodę');
    await api.emit(tester, [
      const ChatFailure('consent_required', retryable: false),
    ]);
    expect(find.text('Spróbuj ponownie'), findsNothing);
    await tester.tap(find.text('Zapisz do Skrzynki'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(
      find.text('Zapisane w Skrzynce — posortuję później'),
      findsOneWidget,
    );
    final items = await tester.runAsync(() => db.select(db.items).get());
    expect(items!.map((i) => (i.kind, i.title)), [('inbox', 'kupić wodę')]);
  });

  testWidgets('rate limit: no "Zapisz do Skrzynki" (the server answered)', (
    tester,
  ) async {
    final (_, api) = await pumpWithDb(tester);
    await type(tester, 'hej');
    await api.emit(tester, [
      const ChatFailure('rate_limited', retryable: true),
    ]);
    expect(find.text('Spróbuj ponownie'), findsOneWidget);
    expect(find.text('Zapisz do Skrzynki'), findsNothing);
  });

  testWidgets('no "Zapisz do Skrzynki" without a local database (demo)', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'hej');
    await api.emit(tester, [const ChatFailure('offline', retryable: true)]);
    expect(find.text('Spróbuj ponownie'), findsOneWidget);
    expect(find.text('Zapisz do Skrzynki'), findsNothing);
  });

  testWidgets('answer cut off without "done": offline hint and retry', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'hej');
    // The connection drops mid-answer: the stream just ends.
    await api.emit(tester, [const ChatDelta('Zapisu')]);
    expect(find.text('Spróbuj ponownie'), findsOneWidget);
    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    expect(api.requests, hasLength(2));
    expect(api.requests[1].clientMsgId, api.requests[0].clientMsgId);
  });

  testWidgets('server errors in plain words; no retry without consent', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'a');
    await api.emit(tester, [
      const ChatFailure('rate_limited', retryable: true),
    ]);
    expect(
      find.text('Za dużo wiadomości naraz. Spróbuj za chwilę.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    await api.emit(tester, [const ChatFailure('consent_required')]);
    expect(find.textContaining('Bez zgody na AI'), findsOneWidget);
    expect(find.text('Spróbuj ponownie'), findsNothing);
  });

  testWidgets('"Zgłoś" under a finished answer sends the reason once', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'hej');
    await api.emit(tester, [const ChatDelta('Cześć.'), const ChatDone('m1')]);
    await tester.tap(find.text('Zgłoś'));
    await tester.pumpAndSettle();
    expect(find.text('Co jest nie tak z odpowiedzią?'), findsOneWidget);
    await tester.tap(find.text('Niewłaściwa'));
    await tester.pumpAndSettle();
    expect(reportApi.reports, [('m1', 'inappropriate')]);
    expect(find.text('Dziękuję, zgłoszone'), findsOneWidget);
    expect(find.text('Zgłoś'), findsNothing);
  });

  testWidgets('no "Zgłoś" while streaming or for failed answers', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'hej');
    await api.emit(tester, [const ChatDelta('Pisz')], close: false);
    expect(find.text('Zgłoś'), findsNothing);
    await api.emit(tester, [const ChatFailure('llm_unavailable')]);
    expect(find.text('Zgłoś'), findsNothing);
  });

  group('photo', () {
    final tinyPng = Uint8List.fromList(const [
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0,
      0,
      0,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      1,
      8,
      6,
      0,
      0,
      0,
      0x1F,
      0x15,
      0xC4,
      0x89,
      0,
      0,
      0,
      0x0D,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9C,
      0x63,
      0xF8,
      0xCF,
      0xC0,
      0xF0,
      0x1F,
      0,
      0x05,
      0x00,
      0x01,
      0xFF,
      0x89,
      0x99,
      0x3D,
      0x1D,
      0,
      0,
      0,
      0,
      0x49,
      0x45,
      0x4E,
      0x44,
      0xAE,
      0x42,
      0x60,
      0x82,
    ]);

    Future<(FakeChatApi, FakeUploader)> pumpWithPhoto(
      WidgetTester tester, {
      bool uploadFails = false,
    }) async {
      final api = FakeChatApi();
      final uploader = FakeUploader(fail: uploadFails);
      await pumpThemed(
        tester,
        const ChatScreen(),
        overrides: [
          chatApiProvider.overrideWithValue(api),
          reportApiProvider.overrideWithValue(reportApi),
          photoUploaderProvider.overrideWithValue(uploader),
          photoPickerProvider.overrideWithValue(FakePicker(tinyPng)),
          photoPreparerProvider.overrideWithValue((b) async => b),
        ],
      );
      return (api, uploader);
    }

    testWidgets(
      'camera button: pick, upload, then only the path goes to chat',
      (tester) async {
        final (api, uploader) = await pumpWithPhoto(tester);
        await tester.enterText(find.byType(TextField), 'co mam w lodówce?');
        await tester.tap(find.byTooltip('Dodaj zdjęcie'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Wybierz z galerii'));
        await tester.pumpAndSettle();
        expect(uploader.uploaded.single, tinyPng);
        final req = api.requests.single;
        expect(req.imagePath, 'u1/photo.jpg');
        expect(req.text, 'co mam w lodówce?');
        expect(req.toJson()['image_path'], 'u1/photo.jpg');
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('co mam w lodówce?'), findsOneWidget);
      },
    );

    testWidgets('a failed upload says so and sends nothing', (tester) async {
      final (api, _) = await pumpWithPhoto(tester, uploadFails: true);
      await tester.tap(find.byTooltip('Dodaj zdjęcie'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zrób zdjęcie'));
      await tester.pumpAndSettle();
      expect(api.requests, isEmpty);
      expect(
        find.text('Nie udało się wysłać zdjęcia. Spróbuj jeszcze raz.'),
        findsOneWidget,
      );
    });

    testWidgets('no button without an account (demo)', (tester) async {
      await pumpChat(tester);
      expect(find.byTooltip('Dodaj zdjęcie'), findsNothing);
    });
  });

  testWidgets('stream error mid-answer: each retry repeats the same request', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'dodaj mleko');
    for (var i = 0; i < 2; i++) {
      api.streams.last.add(const ChatDelta('Dod'));
      api.streams.last.addError(Exception('connection reset'));
      await api.emit(tester, const []);
      await tester.tap(find.text('Spróbuj ponownie'));
      await tester.pump();
    }
    expect(api.requests, hasLength(3));
    expect(api.requests.map((r) => r.clientMsgId).toSet(), hasLength(1));
    expect(api.requests.map((r) => r.text).toSet(), {'dodaj mleko'});
    // A new message is a new operation: a new id.
    await api.emit(tester, [const ChatDelta('Dodane.'), const ChatDone('m')]);
    await type(tester, 'i chleb');
    expect(api.requests.last.clientMsgId, isNot(api.requests[0].clientMsgId));
  });

  testWidgets('confirmation cut off: retry keeps its id and token', (
    tester,
  ) async {
    final api = await pumpChat(tester);
    await type(tester, 'schowaj siłownię');
    await api.emit(tester, [
      const ChatConfirm('tok', 'Schować kafelek „Siłownia”?'),
      const ChatDone('m1'),
    ]);
    await tester.tap(find.widgetWithText(FilledButton, 'Schowaj'));
    await tester.pump();
    await api.emit(tester, [const ChatDelta('Scho')]); // dropped
    await tester.tap(find.text('Spróbuj ponownie'));
    await tester.pump();
    final first = api.requests[1], again = api.requests[2];
    expect(again.clientMsgId, first.clientMsgId);
    expect(
      [again.confirmToken, again.confirmAccept],
      [first.confirmToken, first.confirmAccept],
    );
  });

  testWidgets('"Zapisano · Cofnij" for 6 s after the assistant saves (4.6)', (
    tester,
  ) async {
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.applyRemoteRows('items', [
      {'id': 'i1', 'user_id': 'u', 'kind': 'shopping', 'title': 'mleko'},
    ]);
    final api = FakeChatApi();
    await pumpThemed(
      tester,
      const ChatScreen(),
      overrides: [
        chatApiProvider.overrideWithValue(api),
        reportApiProvider.overrideWithValue(reportApi),
        localDbProvider.overrideWithValue(db),
      ],
    );
    await type(tester, 'kup mleko');
    await api.emit(tester, [
      const ChatDelta('Dodane.'),
      const ChatChanges(['items'], ['i1']),
      const ChatDone('m1'),
    ]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Zapisano'), findsOneWidget);
    await tester.tap(find.text('Cofnij'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final row = await tester.runAsync(
      () => db
          .customSelect("SELECT deleted_at FROM items WHERE id = 'i1'")
          .getSingle(),
    );
    expect(row!.data['deleted_at'], isNotNull);

    // Nothing to undo (only updates): no bar.
    await tester.pumpAndSettle(const Duration(seconds: 7));
    await type(tester, 'zmień termin');
    await api.emit(tester, [
      const ChatChanges(['items'], []),
      const ChatDone('m2'),
    ]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Zapisano'), findsNothing);
  });
}

class FakePicker implements PhotoPicker {
  FakePicker(this.bytes);
  final Uint8List bytes;

  @override
  Future<Uint8List?> pick(PhotoSource source) async => bytes;
}

class FakeUploader implements PhotoUploader {
  FakeUploader({this.fail = false});
  final bool fail;
  final uploaded = <Uint8List>[];

  @override
  Future<String> upload(Uint8List jpeg) async {
    if (fail) throw const PhotoFailure();
    uploaded.add(jpeg);
    return 'u1/photo.jpg';
  }
}
