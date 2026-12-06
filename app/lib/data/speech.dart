import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Speech to text behind an interface (spec 13, etap 6); tests use a fake.
abstract class SpeechInput {
  /// Starts listening in Polish; [onText] gets the words so far and
  /// whether they are final. False when speech is not available
  /// (no permission, no recognizer).
  Future<bool> start(void Function(String text, bool isFinal) onText);
  Future<void> stop();
}

class DeviceSpeechInput implements SpeechInput {
  final _speech = SpeechToText();
  bool _ready = false;

  @override
  Future<bool> start(void Function(String text, bool isFinal) onText) async {
    try {
      _ready = _ready || await _speech.initialize();
      if (!_ready) return false;
      await _speech.listen(
        onResult: (r) => onText(r.recognizedWords, r.finalResult),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          localeId: 'pl_PL',
        ),
      );
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _speech.stop();
    } on Object {
      // Nothing to stop.
    }
  }
}

final speechInputProvider = Provider<SpeechInput>((ref) => DeviceSpeechInput());
