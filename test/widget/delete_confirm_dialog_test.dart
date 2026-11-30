import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidicam/features/library/models/recording_item.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/features/library/views/widgets/delete_confirm_dialog.dart';

void main() {
  testWidgets('DeleteConfirmDialog confirms or cancels deletion', (WidgetTester tester) async {
    final item = RecordingItem(
      id: 'test-1',
      filePath: '/path/video.mp4',
      fileName: 'VID_20261019_SINGLE.mp4',
      mode: RecordingMode.single,
      createdAt: DateTime.now(),
      durationMs: 12000,
      fileSizeBytes: 4000000,
    );

    bool? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () async {
                  result = await showDialog<bool>(
                    context: context,
                    builder: (context) => DeleteConfirmDialog(item: item),
                  );
                },
                child: const Text('Open Dialog'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Dialog'));
    await tester.pumpAndSettle();

    expect(find.text('Delete Recording?'), findsOneWidget);
    expect(find.textContaining('VID_20261019_SINGLE.mp4'), findsOneWidget);

    // Tap Delete Permanently
    await tester.tap(find.text('Delete Permanently'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });
}
