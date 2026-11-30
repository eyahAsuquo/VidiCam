import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/features/camera/views/widgets/camera_mode_switch.dart';

void main() {
  group('CameraModeSwitch Widget Tests', () {
    testWidgets('Renders Single and Dual options and invokes onModeChanged', (WidgetTester tester) async {
      RecordingMode currentMode = RecordingMode.single;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  return CameraModeSwitch(
                    selectedMode: currentMode,
                    onModeChanged: (mode) {
                      setState(() => currentMode = mode);
                    },
                    isRecording: false,
                    isDualSupported: true,
                  );
                },
              ),
            ),
          ),
        ),
      );

      expect(find.text('Single'), findsOneWidget);
      expect(find.text('Dual'), findsOneWidget);

      // Tap Dual
      await tester.tap(find.text('Dual'));
      await tester.pumpAndSettle();

      expect(currentMode, RecordingMode.dual);
    });

    testWidgets('Shows locked mode indicator while recording', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CameraModeSwitch(
                selectedMode: RecordingMode.dual,
                onModeChanged: (_) {},
                isRecording: true,
                isDualSupported: true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('DUAL CAMERA'), findsOneWidget);
    });
  });
}
