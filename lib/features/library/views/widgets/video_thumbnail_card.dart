import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/core/utils/formatters.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/library/models/recording_item.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';

class VideoThumbnailCard extends StatelessWidget {
  final RecordingItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const VideoThumbnailCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail Preview Container
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: Container(
                      color: AppColors.surfaceElevated,
                      child: Center(
                        child: Icon(
                          item.mode == RecordingMode.dual
                              ? Icons.filter_none
                              : Icons.play_circle_outline,
                          size: 44,
                          color: item.mode == RecordingMode.dual
                              ? AppColors.accentCyan.withValues(alpha: 0.6)
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),

                  // Duration Badge in bottom-right corner of preview
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.overlayDark,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        Formatters.formatDuration(item.durationMs),
                        style: AppTypography.timer.copyWith(fontSize: 11),
                      ),
                    ),
                  ),

                  // Mode Tag in top-left
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: item.mode == RecordingMode.dual
                            ? AppColors.accentCyan.withValues(alpha: 0.85)
                            : AppColors.surfaceGlass,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item.mode == RecordingMode.dual
                            ? 'DUAL • ${item.layout?.shortName ?? "PiP"}'
                            : 'SINGLE',
                        style: AppTypography.badge.copyWith(
                          fontSize: 9,
                          color: item.mode == RecordingMode.dual
                              ? Colors.black
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Video Info Metadata
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleMedium.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        Formatters.formatFileSize(item.fileSizeBytes),
                        style: AppTypography.caption,
                      ),
                      Text(
                        Formatters.formatDateTime(item.createdAt),
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
