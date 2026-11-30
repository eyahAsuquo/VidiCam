import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';

class FileUtils {
  FileUtils._();

  /// Directory where completed, finalized videos are preserved.
  static Future<Directory> getCompletedRecordingsDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final recordingsDir = Directory(p.join(appDocDir.path, 'Recordings'));
    if (!await recordingsDir.exists()) {
      await recordingsDir.create(recursive: true);
    }
    return recordingsDir;
  }

  /// Temporary scratch directory for in-flight recording buffers.
  static Future<Directory> getTempRecordingsDirectory() async {
    final tempDir = await getTemporaryDirectory();
    final inFlightDir = Directory(p.join(tempDir.path, 'VidiCam_InFlight'));
    if (!await inFlightDir.exists()) {
      await inFlightDir.create(recursive: true);
    }
    return inFlightDir;
  }

  /// Generates a unique, non-colliding filename for a temporary recording.
  static Future<String> generateTempFilePath({required RecordingMode mode}) async {
    final tempDir = await getTempRecordingsDirectory();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final millis = DateTime.now().millisecond;
    final modeTag = mode == RecordingMode.dual ? 'DUAL' : 'SINGLE';
    final fileName = 'REC_${timestamp}_${millis}_$modeTag.tmp.mp4';
    return p.join(tempDir.path, fileName);
  }

  /// Finalizes an in-flight temporary file by moving it to the persistent completed directory.
  static Future<File> finalizeRecordingFile({
    required String tempPath,
    required RecordingMode mode,
  }) async {
    final tempFile = File(tempPath);
    if (!await tempFile.exists()) {
      throw FileSystemException('Temporary recording file does not exist', tempPath);
    }

    final completedDir = await getCompletedRecordingsDirectory();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final modeTag = mode == RecordingMode.dual ? 'DUAL' : 'SINGLE';
    final completedFileName = 'VID_${timestamp}_$modeTag.mp4';
    var finalPath = p.join(completedDir.path, completedFileName);

    // Collision defense
    var counter = 1;
    while (await File(finalPath).exists()) {
      finalPath = p.join(completedDir.path, 'VID_${timestamp}_${modeTag}_$counter.mp4');
      counter++;
    }

    // Rename/move atomic operation
    return await tempFile.rename(finalPath);
  }

  /// Cleans up orphaned .tmp files left from crashes or interruptions,
  /// but attempts to recover any valid completed-sized temp files.
  static Future<List<File>> cleanOrphanedTempFiles() async {
    final recovered = <File>[];
    try {
      final tempDir = await getTempRecordingsDirectory();
      if (!await tempDir.exists()) return recovered;

      final entities = tempDir.listSync();
      for (final entity in entities) {
        if (entity is File && entity.path.endsWith('.tmp.mp4')) {
          final stat = entity.statSync();
          // If the temp file is older than 5 minutes and has significant size (> 100KB),
          // preserve it by moving to recovered recordings instead of deleting!
          final age = DateTime.now().difference(stat.modified);
          if (age.inMinutes >= 5) {
            if (stat.size > 102400) {
              final completedDir = await getCompletedRecordingsDirectory();
              final recoveredPath = p.join(
                completedDir.path,
                'RECOVERED_${p.basenameWithoutExtension(entity.path)}.mp4',
              );
              try {
                final moved = entity.renameSync(recoveredPath);
                recovered.add(moved);
              } catch (_) {
                entity.deleteSync();
              }
            } else {
              try {
                entity.deleteSync();
              } catch (_) {}
            }
          }
        }
      }
    } catch (_) {}
    return recovered;
  }
}
