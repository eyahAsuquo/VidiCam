import 'package:flutter/foundation.dart';
import 'package:vidicam/core/error/error_mapper.dart';
import 'package:vidicam/core/error/failure.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import '../domain/video_library_repository.dart';
import '../models/recording_item.dart';

/// Thin ChangeNotifier controller managing recorded video library state.
class LibraryController extends ChangeNotifier {
  final VideoLibraryRepository _repository;

  List<RecordingItem> _recordings = [];
  bool _isLoading = true;
  StorageFailure? _failure;

  LibraryController(this._repository);

  List<RecordingItem> get recordings => List.unmodifiable(_recordings);
  bool get isLoading => _isLoading;
  StorageFailure? get failure => _failure;
  String? get error => _failure?.message;

  Future<void> initializeLibrary() async {
    _isLoading = true;
    _failure = null;
    notifyListeners();

    try {
      _recordings = await _repository.loadAndReconcile();
    } catch (e) {
      _failure =
          ErrorMapper.toStorageFailure(e, prefix: 'Failed to load video library');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<RecordingItem> addRecording({
    required String filePath,
    required RecordingMode mode,
    DualCameraLayout? layout,
    required int durationMs,
    int width = 1280,
    int height = 720,
    int fps = 30,
  }) async {
    final item = await _repository.addRecording(
      filePath: filePath,
      mode: mode,
      layout: layout,
      durationMs: durationMs,
      width: width,
      height: height,
      fps: fps,
    );
    _recordings.removeWhere((r) => r.filePath == filePath);
    _recordings.insert(0, item);
    notifyListeners();
    return item;
  }

  Future<bool> deleteRecording(RecordingItem item) async {
    try {
      await _repository.deleteRecording(item);
      _recordings.removeWhere(
          (r) => r.id == item.id || r.filePath == item.filePath);
      notifyListeners();
      return true;
    } catch (e) {
      _failure =
          ErrorMapper.toStorageFailure(e, prefix: 'Failed to delete recording');
      notifyListeners();
      return false;
    }
  }

  Future<void> clearAll() async {
    try {
      await _repository.clearAll();
      _recordings = [];
      notifyListeners();
    } catch (e) {
      _failure =
          ErrorMapper.toStorageFailure(e, prefix: 'Failed to clear library');
      notifyListeners();
    }
  }
}
