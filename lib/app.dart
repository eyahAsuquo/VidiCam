import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/core/theme/app_theme.dart';
import 'package:vidicam/features/camera/controllers/camera_controller.dart';
import 'package:vidicam/features/camera/data/permission_service.dart';
import 'package:vidicam/features/camera/domain/permission_repository.dart';
import 'package:vidicam/features/camera/views/camera_screen.dart';
import 'package:vidicam/features/library/controllers/library_controller.dart';
import 'package:vidicam/features/library/data/local_video_library_repository.dart';
import 'package:vidicam/features/library/domain/video_library_repository.dart';
import 'package:vidicam/features/review/data/gal_gallery_export_repository.dart';
import 'package:vidicam/features/review/domain/gallery_export_repository.dart';
import 'package:vidicam/features/settings/controllers/settings_controller.dart';
import 'package:vidicam/features/settings/data/shared_prefs_settings_repository.dart';
import 'package:vidicam/features/settings/domain/settings_repository.dart';

class VidiCamApp extends StatelessWidget {
  final SettingsController? settingsController;
  final LibraryController? libraryController;
  final PermissionRepository? permissionRepository;
  final GalleryExportRepository? galleryExportRepository;

  const VidiCamApp({
    super.key,
    this.settingsController,
    this.libraryController,
    this.permissionRepository,
    this.galleryExportRepository,
  });

  @override
  Widget build(BuildContext context) {
    final permRepo = permissionRepository ?? PermissionService();
    final exportRepo = galleryExportRepository ?? GalGalleryExportRepository();

    return MultiProvider(
      providers: [
        Provider<SettingsRepository>(
          create: (_) => SharedPrefsSettingsRepository(),
        ),
        Provider<VideoLibraryRepository>(
          create: (_) => LocalVideoLibraryRepository(),
        ),
        Provider<GalleryExportRepository>.value(value: exportRepo),
        Provider<PermissionRepository>.value(value: permRepo),
        if (settingsController != null)
          ChangeNotifierProvider<SettingsController>.value(
            value: settingsController!,
          )
        else
          ChangeNotifierProvider<SettingsController>(
            create: (ctx) =>
                SettingsController(ctx.read<SettingsRepository>()),
          ),
        if (libraryController != null)
          ChangeNotifierProvider<LibraryController>.value(
            value: libraryController!,
          )
        else
          ChangeNotifierProvider<LibraryController>(
            create: (ctx) =>
                LibraryController(ctx.read<VideoLibraryRepository>()),
          ),
        ChangeNotifierProvider<CameraController>(
          create: (ctx) => CameraController(
            permissionRepository: ctx.read<PermissionRepository>(),
          ),
        ),
      ],
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const CameraScreen(),
      ),
    );
  }
}
