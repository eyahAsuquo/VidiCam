import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/app.dart';
import 'package:vidicam/features/camera/data/permission_service.dart';
import 'package:vidicam/features/library/controllers/library_controller.dart';
import 'package:vidicam/features/library/data/local_video_library_repository.dart';
import 'package:vidicam/features/settings/controllers/settings_controller.dart';
import 'package:vidicam/features/settings/data/shared_prefs_settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('VidiCamApp smoke test initializes and renders camera view', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settingsController =
        SettingsController(SharedPrefsSettingsRepository());
    await settingsController.loadSettings();

    final libraryController = LibraryController(LocalVideoLibraryRepository());
    final permissionService = PermissionService();

    await tester.pumpWidget(
      VidiCamApp(
        settingsController: settingsController,
        libraryController: libraryController,
        permissionRepository: permissionService,
      ),
    );

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
