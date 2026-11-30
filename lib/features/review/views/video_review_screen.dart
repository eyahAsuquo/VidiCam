import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/core/utils/formatters.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/features/library/controllers/library_controller.dart';
import 'package:vidicam/features/library/models/recording_item.dart';
import 'package:vidicam/features/library/views/widgets/delete_confirm_dialog.dart';
import 'package:vidicam/features/review/controllers/video_playback_controller.dart';
import 'package:vidicam/features/review/domain/gallery_export_repository.dart';

class VideoReviewScreen extends StatelessWidget {
  final RecordingItem item;
  final VideoPlaybackController? playbackController;

  const VideoReviewScreen({
    super.key,
    required this.item,
    this.playbackController,
  });

  @override
  Widget build(BuildContext context) {
    if (playbackController != null) {
      return ChangeNotifierProvider<VideoPlaybackController>.value(
        value: playbackController!,
        child: _VideoReviewContent(item: item),
      );
    }
    return ChangeNotifierProvider<VideoPlaybackController>(
      create: (ctx) => VideoPlaybackController(
        ctx.read<GalleryExportRepository>(),
      )..initialize(item.filePath),
      child: _VideoReviewContent(item: item),
    );
  }
}

class _VideoReviewContent extends StatelessWidget {
  final RecordingItem item;

  const _VideoReviewContent({required this.item});

  Future<void> _confirmAndDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteConfirmDialog(item: item),
    );

    if (confirmed == true && context.mounted) {
      await context.read<LibraryController>().deleteRecording(item);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _exportToGallery(
    BuildContext context,
    VideoPlaybackController playback,
  ) async {
    final result = await playback.exportToGallery(item);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceElevated,
          content: result.isSuccess
              ? const Row(
                  children: [
                    Icon(Icons.check_circle,
                        color: AppColors.accentGreen, size: 20),
                    SizedBox(width: 8),
                    Text(AppStrings.savedToGalleryMessage),
                  ],
                )
              : Text(result.errorMessage ?? AppStrings.exportFailedFallback),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(item.fileName, style: AppTypography.titleMedium),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share Video',
            onPressed: () =>
                context.read<VideoPlaybackController>().shareVideo(item.filePath),
          ),
          IconButton(
            icon:
                const Icon(Icons.delete_outline, color: AppColors.recordingRed),
            tooltip: 'Delete Video',
            onPressed: () => _confirmAndDelete(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Consumer<VideoPlaybackController>(
          builder: (context, playback, _) {
            final controller = playback.controller;
            return Column(
              children: [
                Expanded(
                  child: Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (playback.isInitialized && controller != null)
                            ValueListenableBuilder<VideoPlayerValue>(
                              valueListenable: controller,
                              builder: (context, val, _) {
                                final aspectRatio =
                                    (val.size.width > 0 && val.size.height > 0)
                                        ? val.aspectRatio
                                        : (9 / 16);
                                return Center(
                                  child: AspectRatio(
                                    aspectRatio: aspectRatio,
                                    child: VideoPlayer(controller),
                                  ),
                                );
                              },
                            )
                          else if (playback.errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.error_outline,
                                      color: AppColors.recordingRed, size: 48),
                                  const SizedBox(height: 12),
                                  Text(
                                    playback.errorMessage!,
                                    style: AppTypography.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          else
                            const CircularProgressIndicator(
                                color: AppColors.recordingRed),
                          if (playback.isInitialized)
                            GestureDetector(
                              onTap: playback.togglePlayPause,
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                color: Colors.transparent,
                                child: Center(
                                  child: AnimatedOpacity(
                                    opacity: playback.isPlaying ? 0.0 : 0.9,
                                    duration:
                                        const Duration(milliseconds: 200),
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppColors.overlayDark,
                                      ),
                                      child: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 48,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (playback.isInitialized && controller != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      children: [
                        VideoProgressIndicator(
                          controller,
                          allowScrubbing: true,
                          colors: const VideoProgressColors(
                            playedColor: AppColors.recordingRed,
                            bufferedColor: AppColors.surfaceElevated,
                            backgroundColor: AppColors.surface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ValueListenableBuilder(
                              valueListenable: controller,
                              builder: (context, VideoPlayerValue val, _) {
                                return Text(
                                  Formatters.formatDuration(
                                      val.position.inMilliseconds),
                                  style: AppTypography.caption,
                                );
                              },
                            ),
                            Text(
                              Formatters.formatDuration(
                                  controller.value.duration.inMilliseconds),
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: item.mode == RecordingMode.dual
                                      ? AppColors.accentCyan
                                          .withValues(alpha: 0.15)
                                      : AppColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: item.mode == RecordingMode.dual
                                        ? AppColors.accentCyan
                                            .withValues(alpha: 0.4)
                                        : AppColors.cardBorder,
                                  ),
                                ),
                                child: Text(
                                  item.mode == RecordingMode.dual
                                      ? 'DUAL • ${item.layout?.shortName ?? "PiP"}'
                                      : 'SINGLE CAMERA',
                                  style: AppTypography.badge.copyWith(
                                    color: item.mode == RecordingMode.dual
                                        ? AppColors.accentCyan
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                Formatters.formatFileSize(item.fileSizeBytes),
                                style: AppTypography.caption,
                              ),
                            ],
                          ),
                          Text(
                            Formatters.formatDateTime(item.createdAt),
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: playback.isExporting
                              ? null
                              : () => _exportToGallery(context, playback),
                          icon: playback.isExporting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.download_rounded, size: 20),
                          label: Text(
                            playback.isExporting
                                ? 'Saving to Gallery...'
                                : 'Save to System Gallery',
                            style:
                                AppTypography.titleMedium.copyWith(fontSize: 14),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.surfaceElevated,
                            foregroundColor: AppColors.textPrimary,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side:
                                  const BorderSide(color: AppColors.cardBorder),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
