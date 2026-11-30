import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import 'package:vidicam/core/error/error_mapper.dart';
import 'package:vidicam/core/error/failure.dart';
import 'package:vidicam/features/library/models/recording_item.dart';
import '../domain/gallery_export_repository.dart';

/// Thin ChangeNotifier controller managing video review, playback, and gallery export.
class VideoPlaybackController extends ChangeNotifier {
  final GalleryExportRepository _exportRepository;
  VideoPlayerController? _controller;

  bool _isInitialized = false;
  bool _isPlaying = false;
  bool _isExporting = false;
  PlaybackFailure? _failure;

  VideoPlaybackController(this._exportRepository);

  VideoPlayerController? get controller => _controller;
  bool get isInitialized => _isInitialized;
  bool get isPlaying => _isPlaying;
  bool get isExporting => _isExporting;
  PlaybackFailure? get failure => _failure;
  String? get errorMessage => _failure?.message;

  Future<void> initialize(String filePath) async {
    _failure = null;
    final file = File(filePath);
    if (!await file.exists()) {
      _failure = PlaybackFailure('The video file could not be found at $filePath');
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
      _failure = ErrorMapper.toPlaybackFailure(e);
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
      return await _exportRepository.exportToGallery(item);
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
