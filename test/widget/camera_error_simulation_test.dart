import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/features/camera/controllers/camera_controller.dart';
import 'package:vidicam/features/camera/data/permission_service.dart';
import 'package:vidicam/features/camera/views/camera_screen.dart';
import 'package:vidicam/features/library/controllers/library_controller.dart';
import 'package:vidicam/features/library/data/local_video_library_repository.dart';
import 'package:vidicam/features/settings/controllers/settings_controller.dart';
import 'package:vidicam/features/settings/data/shared_prefs_settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('CameraScreen transitions from setup to error view and switches to demo mode', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settingsController =
        SettingsController(SharedPrefsSettingsRepository());
    await settingsController.loadSettings();

    final libraryController = LibraryController(LocalVideoLibraryRepository());
    final permissionService = PermissionService();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(
            value: settingsController,
          ),
          ChangeNotifierProvider<LibraryController>.value(
            value: libraryController,
          ),
          ChangeNotifierProvider<CameraController>(
            create: (_) => CameraController(
              permissionRepository: permissionService,
            ),
          ),
        ],
        child: const MaterialApp(
          home: CameraScreen(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Camera Hardware Unavailable'), findsOneWidget);
    expect(find.text('Enable Emulator Demo Mode'), findsOneWidget);

    await tester.tap(find.text('Enable Emulator Demo Mode'));
    await tester.pump();

    expect(find.textContaining('EMULATOR DEMO'), findsOneWidget);
  });
}
