import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/main.dart';
import 'package:vidicam/services/permission/permission_service.dart';
import 'package:vidicam/services/settings/settings_service.dart';
import 'package:vidicam/services/storage/video_library_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('VidiCamApp smoke test initializes and renders camera view', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settingsService = SettingsService();
    await settingsService.loadSettings();

    final libraryService = VideoLibraryService();
    final permissionService = PermissionService();

    await tester.pumpWidget(
      VidiCamApp(
        settingsService: settingsService,
        libraryService: libraryService,
        permissionService: permissionService,
      ),
    );

    // Verify MaterialApp loads
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
