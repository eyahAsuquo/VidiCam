import 'package:vidicam/features/camera/models/dual_camera_layout.dart';

/// Abstraction for merging flip-segments and compositing 2-step dual videos.
abstract interface class VideoComposerRepository {
  Future<String> mergeSegments({
    required List<String> segmentPaths,
    required String outputPath,
  });

  Future<String> composeDualVideo({
    required String mainPath,
    required String reactionPath,
    required String outputPath,
    required DualCameraLayout layout,
  });
}
