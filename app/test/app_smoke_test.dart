import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/main.dart';

void main() {
  testWidgets('app starts inside ProviderScope', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SecondBrainApp()));

    expect(find.byType(SecondBrainApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
