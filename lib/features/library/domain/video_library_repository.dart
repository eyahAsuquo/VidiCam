import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import '../models/recording_item.dart';

/// Abstraction for local video library persistence and reconciliation.
abstract interface class VideoLibraryRepository {
  Future<List<RecordingItem>> loadAndReconcile();

  Future<RecordingItem> addRecording({
    required String filePath,
    required RecordingMode mode,
    DualCameraLayout? layout,
    required int durationMs,
    int width = 1280,
    int height = 720,
    int fps = 30,
  });

  Future<void> deleteRecording(RecordingItem item);
  Future<void> clearAll();
}
