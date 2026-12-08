import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/data/chat_api.dart';

/// Chat API driven by the test: each request gets a stream the test feeds.
class FakeChatApi implements ChatApi {
  final requests = <ChatRequest>[];
  final streams = <StreamController<ChatEvent>>[];

  @override
  Stream<ChatEvent> send(ChatRequest request) {
    requests.add(request);
    final c = StreamController<ChatEvent>();
    streams.add(c);
    return c.stream;
  }

  Future<void> emit(
    WidgetTester tester,
    List<ChatEvent> events, {
    bool close = true,
  }) async {
    for (final e in events) {
      streams.last.add(e);
    }
    if (close) await streams.last.close();
    await tester.pump();
    await tester.pump();
  }
}
