import 'package:flutter_test/flutter_test.dart';
import 'package:speech_edge/main.dart';

void main() {
  testWidgets('SpeechEdge demo renders', (tester) async {
    await tester.pumpWidget(const SpeechEdgeDemoApp());

    expect(find.text('SpeechEdge Demo'), findsOneWidget);
    expect(find.text('Connect WS'), findsOneWidget);
    expect(find.text('Start Capture'), findsOneWidget);
  });
}
