import 'package:flutter/services.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import '../domain/video_composer_repository.dart';

/// Native platform bridge implementing [VideoComposerRepository].
class VideoComposerService implements VideoComposerRepository {
  static const MethodChannel _channel =
      MethodChannel(AppStrings.videoComposerChannel);

  @override
  Future<String> mergeSegments({
    required List<String> segmentPaths,
    required String outputPath,
  }) async {
    final result = await _channel.invokeMethod<String>('mergeSegments', {
      'segmentPaths': segmentPaths,
      'outputPath': outputPath,
    });
    if (result == null || result.isEmpty) {
      throw PlatformException(
        code: 'MERGE_FAILED',
        message: 'Native video merger returned an empty path.',
      );
    }
    return result;
  }

  @override
  Future<String> composeDualVideo({
    required String mainPath,
    required String reactionPath,
    required String outputPath,
    required DualCameraLayout layout,
  }) async {
    final result = await _channel.invokeMethod<String>('composeDualVideo', {
      'mainPath': mainPath,
      'reactionPath': reactionPath,
      'outputPath': outputPath,
      'layout': layout.name,
    });
    if (result == null || result.isEmpty) {
      throw PlatformException(
        code: 'COMPOSE_FAILED',
        message: 'Native dual composer returned an empty path.',
      );
    }
    return result;
  }
}
