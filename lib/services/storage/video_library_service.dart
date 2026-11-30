import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../core/utils/file_utils.dart';
import '../../models/recording_item.dart';
import '../../models/recording_mode.dart';
import '../../models/dual_camera_layout.dart';

class VideoLibraryService extends ChangeNotifier {
  static const _manifestFileName = 'recordings_manifest.json';
  static const _uuid = Uuid();

  List<RecordingItem> _recordings = [];
  bool _isLoading = true;
  String? _error;

  List<RecordingItem> get recordings => List.unmodifiable(_recordings);
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Loads library and reconciles persistent manifest with actual filesystem.
  Future<void> initializeLibrary() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // 1. Recover any interrupted/abandoned temporary files
      await FileUtils.cleanOrphanedTempFiles();

      final completedDir = await FileUtils.getCompletedRecordingsDirectory();
      final manifestFile = File(p.join(completedDir.path, _manifestFileName));

      final existingManifestMap = <String, RecordingItem>{};

      // 2. Read existing manifest if present
      if (await manifestFile.exists()) {
        try {
          final content = await manifestFile.readAsString();
          final List<dynamic> jsonList = json.decode(content);
          for (final item in jsonList) {
            final rec = RecordingItem.fromMap(item as Map<String, dynamic>);
            existingManifestMap[rec.filePath] = rec;
          }
        } catch (e) {
          debugPrint('Error reading manifest, rebuilding: $e');
        }
      }

      // 3. Reconcile with actual filesystem files in directory
      final validRecordings = <RecordingItem>[];
      if (await completedDir.exists()) {
        final dirEntities = completedDir.listSync();
        for (final entity in dirEntities) {
          if (entity is File &&
              entity.path.endsWith('.mp4') &&
              !entity.path.endsWith('.tmp.mp4')) {
            final stat = entity.statSync();
            final filePath = entity.path;
            final fileName = p.basename(filePath);

            if (existingManifestMap.containsKey(filePath)) {
              // Existing item: update file size if changed
              final existing = existingManifestMap[filePath]!;
              validRecordings.add(
                existing.copyWith(
                  fileSizeBytes: stat.size,
                  isCompleted: true,
                ),
              );
            } else {
              // Discovered uncatalogued file (e.g., recovered after crash or external addition)
              final isDual = fileName.toUpperCase().contains('DUAL');
              final isSplit = fileName.toUpperCase().contains('SPLIT');
              final discoveredItem = RecordingItem(
                id: _uuid.v4(),
                filePath: filePath,
                fileName: fileName,
                mode: isDual ? RecordingMode.dual : RecordingMode.single,
                layout: isDual
                    ? (isSplit ? DualCameraLayout.split : DualCameraLayout.pip)
                    : null,
                createdAt: stat.modified,
                durationMs: 0, // duration resolved on playback
                fileSizeBytes: stat.size,
                isCompleted: true,
              );
              validRecordings.add(discoveredItem);
            }
          }
        }
      }

      // 4. Sort newest first
      validRecordings.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _recordings = validRecordings;

      // 5. Persist reconciled manifest
      await _saveManifest();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = 'Failed to load video library: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Adds a newly completed recording to the library.
  Future<RecordingItem> addRecording({
    required String filePath,
    required RecordingMode mode,
    DualCameraLayout? layout,
    required int durationMs,
    int width = 1280,
    int height = 720,
    int fps = 30,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('Recording file does not exist', filePath);
    }

    final stat = await file.stat();
    final item = RecordingItem(
      id: _uuid.v4(),
      filePath: filePath,
      fileName: p.basename(filePath),
      mode: mode,
      layout: layout,
      createdAt: DateTime.now(),
      durationMs: durationMs,
      fileSizeBytes: stat.size,
      width: width,
      height: height,
      fps: fps,
      isCompleted: true,
    );

    // Insert at front (newest first)
    _recordings.insert(0, item);
    await _saveManifest();
    notifyListeners();
    return item;
  }

  /// Deletes a recording from disk and library after confirmation.
  Future<bool> deleteRecording(RecordingItem item) async {
    try {
      final file = File(item.filePath);
      if (await file.exists()) {
        await file.delete();
      }
      _recordings.removeWhere((r) => r.id == item.id || r.filePath == item.filePath);
      await _saveManifest();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Failed to delete recording: $e');
      return false;
    }
  }

  /// Re-check item file existence
  Future<bool> checkFileExists(RecordingItem item) async {
    return await File(item.filePath).exists();
  }

  Future<void> _saveManifest() async {
    try {
      final completedDir = await FileUtils.getCompletedRecordingsDirectory();
      final manifestFile = File(p.join(completedDir.path, _manifestFileName));
      final jsonList = _recordings.map((r) => r.toMap()).toList();
      await manifestFile.writeAsString(json.encode(jsonList), flush: true);
    } catch (e) {
      debugPrint('Failed to save manifest: $e');
    }
  }
}
