import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionStatusResult {
  final bool hasCamera;
  final bool hasMicrophone;
  final bool hasStorage;

  const PermissionStatusResult({
    required this.hasCamera,
    required this.hasMicrophone,
    required this.hasStorage,
  });

  bool get isRecordingReady => hasCamera && hasMicrophone;
}

class PermissionService {
  Future<PermissionStatusResult> checkPermissions() async {
    try {
      if (kIsWeb || (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST'))) {
        return const PermissionStatusResult(
          hasCamera: true,
          hasMicrophone: true,
          hasStorage: true,
        );
      }

      final cameraStatus = await Permission.camera.status
          .timeout(const Duration(seconds: 3), onTimeout: () => PermissionStatus.denied);
      final micStatus = await Permission.microphone.status
          .timeout(const Duration(seconds: 3), onTimeout: () => PermissionStatus.denied);

      bool storageGranted = true;
      try {
        if (Platform.isAndroid) {
          // Check videos permission on Android 13+ (API 33+) or storage on older versions
          final photosStatus = await Permission.videos.status
              .timeout(const Duration(seconds: 2), onTimeout: () => PermissionStatus.denied);
          final storageStatus = await Permission.storage.status
              .timeout(const Duration(seconds: 2), onTimeout: () => PermissionStatus.denied);
          storageGranted = photosStatus.isGranted || storageStatus.isGranted;
        } else if (Platform.isIOS) {
          storageGranted = (await Permission.photos.status
                  .timeout(const Duration(seconds: 2), onTimeout: () => PermissionStatus.denied))
              .isGranted;
        }
      } catch (_) {
        storageGranted = true;
      }

      return PermissionStatusResult(
        hasCamera: cameraStatus.isGranted,
        hasMicrophone: micStatus.isGranted,
        hasStorage: storageGranted,
      );
    } catch (e) {
      debugPrint('Error checking permissions: $e');
      return const PermissionStatusResult(
        hasCamera: false,
        hasMicrophone: false,
        hasStorage: true,
      );
    }
  }

  Future<PermissionStatusResult> requestRecordingPermissions() async {
    try {
      if (kIsWeb || (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST'))) {
        return const PermissionStatusResult(
          hasCamera: true,
          hasMicrophone: true,
          hasStorage: true,
        );
      }

      final statuses = await [
        Permission.camera,
        Permission.microphone,
      ].request().timeout(
        const Duration(seconds: 10),
        onTimeout: () => <Permission, PermissionStatus>{
          Permission.camera: PermissionStatus.denied,
          Permission.microphone: PermissionStatus.denied,
        },
      );

      return PermissionStatusResult(
        hasCamera: statuses[Permission.camera]?.isGranted ?? false,
        hasMicrophone: statuses[Permission.microphone]?.isGranted ?? false,
        hasStorage: true,
      );
    } catch (e) {
      debugPrint('Error requesting recording permissions: $e');
      return const PermissionStatusResult(
        hasCamera: false,
        hasMicrophone: false,
        hasStorage: true,
      );
    }
  }

  Future<bool> requestStoragePermissions() async {
    try {
      if (kIsWeb) return true;
      if (Platform.isAndroid) {
        try {
          final videoStatus = await Permission.videos.request().timeout(
                const Duration(seconds: 5),
                onTimeout: () => PermissionStatus.denied,
              );
          if (videoStatus.isGranted) return true;
        } catch (_) {}
        final storageStatus = await Permission.storage.request().timeout(
              const Duration(seconds: 5),
              onTimeout: () => PermissionStatus.denied,
            );
        return storageStatus.isGranted;
      } else if (Platform.isIOS) {
        final photoStatus = await Permission.photos.request().timeout(
              const Duration(seconds: 5),
              onTimeout: () => PermissionStatus.denied,
            );
        return photoStatus.isGranted;
      }
      return true;
    } catch (e) {
      debugPrint('Error requesting storage permissions: $e');
      return false;
    }
  }

  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } catch (e) {
      debugPrint('Error opening app settings: $e');
      return false;
    }
  }
}
