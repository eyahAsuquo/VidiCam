import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'providers/camera_provider.dart';
import 'services/permission/permission_service.dart';
import 'services/settings/settings_service.dart';
import 'services/storage/video_library_service.dart';
import 'ui/screens/camera/camera_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set immersive dark status bar styling
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize Core Services
  final settingsService = SettingsService();
  await settingsService.loadSettings();

  final libraryService = VideoLibraryService();
  await libraryService.initializeLibrary();

  final permissionService = PermissionService();

  runApp(
    VidiCamApp(
      settingsService: settingsService,
      libraryService: libraryService,
      permissionService: permissionService,
    ),
  );
}

class VidiCamApp extends StatelessWidget {
  final SettingsService? settingsService;
  final VideoLibraryService? libraryService;
  final PermissionService? permissionService;

  const VidiCamApp({
    super.key,
    this.settingsService,
    this.libraryService,
    this.permissionService,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(
          value: settingsService ?? SettingsService(),
        ),
        ChangeNotifierProvider<VideoLibraryService>.value(
          value: libraryService ?? VideoLibraryService(),
        ),
        Provider<PermissionService>.value(
          value: permissionService ?? PermissionService(),
        ),
        ChangeNotifierProvider<CameraProvider>(
          create: (_) => CameraProvider(),
        ),
      ],
      child: MaterialApp(
        title: 'VidiCam',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: CameraScreen(
          settingsService: settingsService,
          libraryService: libraryService,
          permissionService: permissionService,
        ),
      ),
    );
  }
}
