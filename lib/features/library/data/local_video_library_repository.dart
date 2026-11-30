import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/core/utils/file_utils.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import '../domain/video_library_repository.dart';
import '../models/recording_item.dart';

/// Filesystem and JSON-manifest implementation of [VideoLibraryRepository].
class LocalVideoLibraryRepository implements VideoLibraryRepository {
  static const _uuid = Uuid();

  @override
  Future<List<RecordingItem>> loadAndReconcile() async {
    await FileUtils.cleanOrphanedTempFiles();

    final completedDir = await FileUtils.getCompletedRecordingsDirectory();
    final manifestFile =
        File(p.join(completedDir.path, AppStrings.recordingsManifestFile));

    final existingManifestMap = <String, RecordingItem>{};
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
            final existing = existingManifestMap[filePath]!;
            validRecordings.add(
              existing.copyWith(
                fileSizeBytes: stat.size,
                isCompleted: true,
              ),
            );
          } else {
            final isDual = fileName.toUpperCase().contains('DUAL');
            final isSplit = fileName.toUpperCase().contains('SPLIT');
            validRecordings.add(
              RecordingItem(
                id: _uuid.v4(),
                filePath: filePath,
                fileName: fileName,
                mode: isDual ? RecordingMode.dual : RecordingMode.single,
                layout: isDual
                    ? (isSplit ? DualCameraLayout.split : DualCameraLayout.pip)
                    : null,
                createdAt: stat.modified,
                durationMs: 0,
                fileSizeBytes: stat.size,
                isCompleted: true,
              ),
            );
          }
        }
      }
    }

    validRecordings.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    await _saveManifest(validRecordings);
    return validRecordings;
  }

  @override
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

    final current = await loadAndReconcile();
    current.removeWhere((r) => r.filePath == filePath);
    current.insert(0, item);
    await _saveManifest(current);
    return item;
  }

  @override
  Future<void> deleteRecording(RecordingItem item) async {
    final file = File(item.filePath);
    if (await file.exists()) {
      await file.delete();
    }
    final current = await loadAndReconcile();
    current.removeWhere((r) => r.id == item.id || r.filePath == item.filePath);
    await _saveManifest(current);
  }

  @override
  Future<void> clearAll() async {
    final completedDir = await FileUtils.getCompletedRecordingsDirectory();
    if (await completedDir.exists()) {
      for (final entity in completedDir.listSync()) {
        if (entity is File && entity.path.endsWith('.mp4')) {
          await entity.delete();
        }
      }
    }
    await _saveManifest(const []);
  }

  Future<void> _saveManifest(List<RecordingItem> items) async {
    final completedDir = await FileUtils.getCompletedRecordingsDirectory();
    final manifestFile =
        File(p.join(completedDir.path, AppStrings.recordingsManifestFile));
    final jsonList = items.map((r) => r.toMap()).toList();
    await manifestFile.writeAsString(json.encode(jsonList));
  }
}
