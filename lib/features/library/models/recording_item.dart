import 'dart:convert';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';

class RecordingItem {
  final String id;
  final String filePath;
  final String fileName;
  final RecordingMode mode;
  final DualCameraLayout? layout;
  final DateTime createdAt;
  final int durationMs;
  final int fileSizeBytes;
  final int width;
  final int height;
  final int fps;
  final bool isCompleted;

  const RecordingItem({
    required this.id,
    required this.filePath,
    required this.fileName,
    required this.mode,
    this.layout,
    required this.createdAt,
    required this.durationMs,
    required this.fileSizeBytes,
    this.width = 1280,
    this.height = 720,
    this.fps = 30,
    this.isCompleted = true,
  });

  RecordingItem copyWith({
    String? id,
    String? filePath,
    String? fileName,
    RecordingMode? mode,
    DualCameraLayout? layout,
    DateTime? createdAt,
    int? durationMs,
    int? fileSizeBytes,
    int? width,
    int? height,
    int? fps,
    bool? isCompleted,
  }) {
    return RecordingItem(
      id: id ?? this.id,
      filePath: filePath ?? this.filePath,
      fileName: fileName ?? this.fileName,
      mode: mode ?? this.mode,
      layout: layout ?? this.layout,
      createdAt: createdAt ?? this.createdAt,
      durationMs: durationMs ?? this.durationMs,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      width: width ?? this.width,
      height: height ?? this.height,
      fps: fps ?? this.fps,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'filePath': filePath,
      'fileName': fileName,
      'mode': mode.name,
      'layout': layout?.name,
      'createdAt': createdAt.toIso8601String(),
      'durationMs': durationMs,
      'fileSizeBytes': fileSizeBytes,
      'width': width,
      'height': height,
      'fps': fps,
      'isCompleted': isCompleted,
    };
  }

  factory RecordingItem.fromMap(Map<String, dynamic> map) {
    return RecordingItem(
      id: map['id'] as String,
      filePath: map['filePath'] as String,
      fileName: map['fileName'] as String? ?? 'video.mp4',
      mode: (map['mode'] as String?) == 'dual' ? RecordingMode.dual : RecordingMode.single,
      layout: map['layout'] != null
          ? ((map['layout'] as String) == 'split' ? DualCameraLayout.split : DualCameraLayout.pip)
          : null,
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      fileSizeBytes: (map['fileSizeBytes'] as num?)?.toInt() ?? 0,
      width: (map['width'] as num?)?.toInt() ?? 1280,
      height: (map['height'] as num?)?.toInt() ?? 720,
      fps: (map['fps'] as num?)?.toInt() ?? 30,
      isCompleted: map['isCompleted'] as bool? ?? true,
    );
  }

  String toJson() => json.encode(toMap());

  factory RecordingItem.fromJson(String source) =>
      RecordingItem.fromMap(json.decode(source) as Map<String, dynamic>);
}
