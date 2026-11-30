import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vidicam/app.dart';
import 'package:vidicam/features/library/controllers/library_controller.dart';
import 'package:vidicam/features/library/data/local_video_library_repository.dart';
import 'package:vidicam/features/settings/controllers/settings_controller.dart';
import 'package:vidicam/features/settings/data/shared_prefs_settings_repository.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final settingsController =
      SettingsController(SharedPrefsSettingsRepository());
  await settingsController.loadSettings();

  final libraryController = LibraryController(LocalVideoLibraryRepository());
  await libraryController.initializeLibrary();

  runApp(
    VidiCamApp(
      settingsController: settingsController,
      libraryController: libraryController,
    ),
  );
}
