import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import '../models/recording_item.dart';
import '../services/export/gallery_export_service.dart';

/// Provider managing video review, playback state, and gallery exporting.
class VideoPlaybackProvider extends ChangeNotifier {
  final GalleryExportService _exportService;
  VideoPlayerController? _controller;

  bool _isInitialized = false;
  bool _isPlaying = false;
  bool _isExporting = false;
  String? _errorMessage;

  VideoPlaybackProvider({GalleryExportService? exportService})
      : _exportService = exportService ?? GalleryExportService();

  VideoPlayerController? get controller => _controller;
  bool get isInitialized => _isInitialized;
  bool get isPlaying => _isPlaying;
  bool get isExporting => _isExporting;
  String? get errorMessage => _errorMessage;

  Future<void> initialize(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      _errorMessage = 'The video file could not be found at $filePath';
      notifyListeners();
      return;
    }

    _controller = VideoPlayerController.file(file);
    try {
      await _controller!.initialize();
      _controller!.addListener(_onControllerUpdate);
      _isInitialized = true;
      notifyListeners();
      await _controller!.play();
    } catch (e) {
      _errorMessage = 'Failed to load video player: $e';
      notifyListeners();
    }
  }

  void _onControllerUpdate() {
    if (_controller != null) {
      final playing = _controller!.value.isPlaying;
      if (playing != _isPlaying) {
        _isPlaying = playing;
        notifyListeners();
      }
    }
  }

  Future<void> togglePlayPause() async {
    if (_controller == null || !_isInitialized) return;
    if (_controller!.value.isPlaying) {
      await _controller!.pause();
    } else {
      await _controller!.play();
    }
    _isPlaying = _controller!.value.isPlaying;
    notifyListeners();
  }

  Future<GalleryExportResult> exportToGallery(RecordingItem item) async {
    _isExporting = true;
    notifyListeners();

    try {
      final result = await _exportService.exportToGallery(item);
      return result;
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  Future<bool> shareVideo(String filePath) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          text: 'Recorded with VidiCam',
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Error sharing video: $e');
      return false;
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerUpdate);
    _controller?.dispose();
    super.dispose();
  }
}
