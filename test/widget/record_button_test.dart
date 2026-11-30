import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidicam/shared/widgets/record_button.dart';

void main() {
  group('RecordButton Widget Tests', () {
    testWidgets('Renders idle state and fires onTap', (WidgetTester tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: RecordButton(
                isRecording: false,
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      );

      // Verify widget exists
      expect(find.byType(RecordButton), findsOneWidget);

      // Tap and verify callback
      await tester.tap(find.byType(RecordButton));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('Renders recording active state', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: RecordButton(
                isRecording: true,
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(RecordButton), findsOneWidget);
    });
  });
}
