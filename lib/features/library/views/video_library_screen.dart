import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/core/utils/formatters.dart';
import 'package:vidicam/features/library/controllers/library_controller.dart';
import 'package:vidicam/features/library/models/recording_item.dart';
import 'package:vidicam/features/review/views/video_review_screen.dart';
import 'widgets/delete_confirm_dialog.dart';
import 'widgets/empty_library_view.dart';
import 'widgets/video_thumbnail_card.dart';

class VideoLibraryScreen extends StatelessWidget {
  const VideoLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(AppStrings.videoLibraryTitle, style: AppTypography.titleLarge),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Consumer<LibraryController>(
        builder: (context, controller, _) {
          if (controller.isLoading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.recordingRed),
            );
          }

          if (controller.error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Text(
                  controller.error!,
                  style: AppTypography.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final recordings = controller.recordings;
          if (recordings.isEmpty) {
            return EmptyLibraryView(
              onRecordFirst: () => Navigator.of(context).pop(),
            );
          }

          final totalBytes =
              recordings.fold<int>(0, (acc, r) => acc + r.fileSizeBytes);

          return RefreshIndicator(
            color: AppColors.recordingRed,
            backgroundColor: AppColors.surfaceElevated,
            onRefresh: controller.initializeLibrary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20.0, vertical: 8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${recordings.length} ${recordings.length == 1 ? "Video" : "Videos"}',
                        style: AppTypography.titleMedium.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Storage: ${Formatters.formatFileSize(totalBytes)}',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                const Divider(color: AppColors.cardBorder, height: 1),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.82,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: recordings.length,
                    itemBuilder: (context, index) {
                      final item = recordings[index];
                      return VideoThumbnailCard(
                        item: item,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => VideoReviewScreen(item: item),
                            ),
                          );
                        },
                        onDelete: () =>
                            _confirmDelete(context, controller, item),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    LibraryController controller,
    RecordingItem item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteConfirmDialog(item: item),
    );

    if (confirmed == true) {
      await controller.deleteRecording(item);
    }
  }
}
