import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/services/permission/permission_service.dart';
import 'package:vidicam/services/settings/settings_service.dart';
import 'package:vidicam/services/storage/video_library_service.dart';
import 'package:vidicam/ui/screens/camera/camera_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('CameraScreen transitions from setup to error view and switches to demo mode', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settingsService = SettingsService();
    await settingsService.loadSettings();

    final libraryService = VideoLibraryService();
    final permissionService = PermissionService();

    await tester.pumpWidget(
      MaterialApp(
        home: CameraScreen(
          settingsService: settingsService,
          libraryService: libraryService,
          permissionService: permissionService,
        ),
      ),
    );

    // Initial pump
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Verify error UI is shown rather than endless loading spinner
    expect(find.text('Camera Hardware Unavailable'), findsOneWidget);
    expect(find.text('Enable Emulator Demo Mode'), findsOneWidget);

    // Tap 'Enable Emulator Demo Mode'
    await tester.tap(find.text('Enable Emulator Demo Mode'));
    await tester.pump();

    // Verify demo mode viewfinder is active
    expect(find.textContaining('EMULATOR DEMO'), findsOneWidget);
  });
}
