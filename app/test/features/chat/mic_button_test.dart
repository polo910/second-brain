import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:second_brain/data/speech.dart';
import 'package:second_brain/features/chat/mic_button.dart';

import '../../helpers/pump_app.dart';

class FakeSpeech implements SpeechInput {
  var available = true;
  void Function(String, bool)? listener;
  var stopped = 0;

  @override
  Future<bool> start(void Function(String text, bool isFinal) onText) async {
    if (!available) return false;
    listener = onText;
    return true;
  }

  @override
  Future<void> stop() async => stopped++;
}

void main() {
  late FakeSpeech speech;
  late TextEditingController input;

  setUp(() {
    speech = FakeSpeech();
    input = TextEditingController();
  });

  Future<void> pumpMic(WidgetTester tester) => pumpThemed(
    tester,
    Scaffold(
      body: Row(
        children: [
          Expanded(child: TextField(controller: input)),
          MicButton(controller: input),
        ],
      ),
    ),
    overrides: [speechInputProvider.overrideWithValue(speech)],
  );

  testWidgets('speech goes into the field after typed text', (tester) async {
    await pumpMic(tester);
    input.text = 'kup ';
    await tester.tap(find.byTooltip('Mów'));
    await tester.pump();
    expect(find.byTooltip('Zatrzymaj'), findsOneWidget);
    speech.listener!('mleko i', false);
    await tester.pump();
    expect(input.text, 'kup mleko i');
    speech.listener!('mleko i chleb', true);
    await tester.pump();
    expect(input.text, 'kup mleko i chleb');
    expect(find.byTooltip('Mów'), findsOneWidget, reason: 'stops after final');
  });

  testWidgets('tapping again stops listening', (tester) async {
    await pumpMic(tester);
    await tester.tap(find.byTooltip('Mów'));
    await tester.pump();
    await tester.tap(find.byTooltip('Zatrzymaj'));
    await tester.pump();
    expect(speech.stopped, 1);
    expect(find.byTooltip('Mów'), findsOneWidget);
  });

  testWidgets('no recognizer or permission: says so', (tester) async {
    speech.available = false;
    await pumpMic(tester);
    await tester.tap(find.byTooltip('Mów'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Rozpoznawanie mowy nie jest dostępne'),
      findsOneWidget,
    );
    expect(find.byTooltip('Mów'), findsOneWidget);
  });
}
