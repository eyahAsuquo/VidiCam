import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidicam/features/library/views/widgets/empty_library_view.dart';

void main() {
  testWidgets('EmptyLibraryView displays prompt and button fires callback', (WidgetTester tester) async {
    bool tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyLibraryView(
            onRecordFirst: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('No Videos Recorded Yet'), findsOneWidget);
    expect(find.text('Start Recording'), findsOneWidget);

    await tester.tap(find.text('Start Recording'));
    await tester.pump();

    expect(tapped, isTrue);
  });
}
