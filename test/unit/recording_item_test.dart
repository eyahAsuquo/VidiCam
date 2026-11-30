import 'package:flutter_test/flutter_test.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/library/models/recording_item.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';

void main() {
  group('RecordingItem Model Tests', () {
    test('Serializes to and from Map correctly for Single camera mode', () {
      final now = DateTime.now();
      final item = RecordingItem(
        id: 'rec-001',
        filePath: '/data/videos/VID_20261019_SINGLE.mp4',
        fileName: 'VID_20261019_SINGLE.mp4',
        mode: RecordingMode.single,
        createdAt: now,
        durationMs: 45000,
        fileSizeBytes: 24500000,
        width: 1280,
        height: 720,
        fps: 30,
        isCompleted: true,
      );

      final map = item.toMap();
      expect(map['id'], 'rec-001');
      expect(map['mode'], 'single');
      expect(map['layout'], isNull);
      expect(map['durationMs'], 45000);
      expect(map['width'], 1280);
      expect(map['height'], 720);

      final fromMap = RecordingItem.fromMap(map);
      expect(fromMap.id, item.id);
      expect(fromMap.filePath, item.filePath);
      expect(fromMap.mode, RecordingMode.single);
      expect(fromMap.durationMs, 45000);
      expect(fromMap.fileSizeBytes, 24500000);
    });

    test('Serializes to and from Map correctly for Dual camera mode with layout', () {
      final now = DateTime.now();
      final item = RecordingItem(
        id: 'rec-002',
        filePath: '/data/videos/VID_20261019_DUAL.mp4',
        fileName: 'VID_20261019_DUAL.mp4',
        mode: RecordingMode.dual,
        layout: DualCameraLayout.split,
        createdAt: now,
        durationMs: 120000,
        fileSizeBytes: 65000000,
        width: 1280,
        height: 720,
        fps: 30,
        isCompleted: true,
      );

      final map = item.toMap();
      expect(map['mode'], 'dual');
      expect(map['layout'], 'split');

      final fromMap = RecordingItem.fromMap(map);
      expect(fromMap.mode, RecordingMode.dual);
      expect(fromMap.layout, DualCameraLayout.split);
    });

    test('copyWith properly updates fields while keeping originals', () {
      final item = RecordingItem(
        id: 'rec-003',
        filePath: '/data/videos/VID_test.mp4',
        fileName: 'VID_test.mp4',
        mode: RecordingMode.single,
        createdAt: DateTime.now(),
        durationMs: 1000,
        fileSizeBytes: 5000,
      );

      final updated = item.copyWith(durationMs: 25000, isCompleted: true);
      expect(updated.id, item.id);
      expect(updated.durationMs, 25000);
      expect(updated.fileSizeBytes, 5000);
    });
  });
}
