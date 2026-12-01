import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/core/theme/app_theme.dart';
import 'package:vidicam/features/camera/controllers/camera_controller.dart';
import 'package:vidicam/features/camera/data/dual_camera_service.dart';
import 'package:vidicam/features/camera/data/permission_service.dart';
import 'package:vidicam/features/camera/data/single_camera_service.dart';
import 'package:vidicam/features/camera/data/video_composer_service.dart';
import 'package:vidicam/features/camera/domain/permission_repository.dart';
import 'package:vidicam/features/camera/domain/video_composer_repository.dart';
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
  final VideoComposerRepository? videoComposerRepository;

  const VidiCamApp({
    super.key,
    this.settingsController,
    this.libraryController,
    this.permissionRepository,
    this.galleryExportRepository,
    this.videoComposerRepository,
  });

  @override
  Widget build(BuildContext context) {
    final permRepo = permissionRepository ?? PermissionService();
    final exportRepo = galleryExportRepository ?? GalGalleryExportRepository();
    final composerRepo = videoComposerRepository ?? VideoComposerService();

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
        Provider<VideoComposerRepository>.value(value: composerRepo),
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
          create: (ctx) {
            final composer = ctx.read<VideoComposerRepository>();
            return CameraController(
              permissionRepository: ctx.read<PermissionRepository>(),
              videoComposerRepository: composer,
              singleCameraService:
                  SingleCameraService(composerRepository: composer),
              dualCameraService: DualCameraService(),
            );
          },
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
