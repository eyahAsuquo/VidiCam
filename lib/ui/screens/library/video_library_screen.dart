import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/core/utils/formatters.dart';
import 'package:vidicam/models/recording_item.dart';
import 'package:vidicam/services/storage/video_library_service.dart';
import 'package:vidicam/ui/screens/review/video_review_screen.dart';
import 'widgets/delete_confirm_dialog.dart';
import 'widgets/empty_library_view.dart';
import 'widgets/video_thumbnail_card.dart';

class VideoLibraryScreen extends StatelessWidget {
  final VideoLibraryService? libraryService;

  const VideoLibraryScreen({super.key, this.libraryService});

  @override
  Widget build(BuildContext context) {
    final activeService = libraryService ?? context.watch<VideoLibraryService>();
    final recordings = activeService.recordings;
    final totalBytes = recordings.fold<int>(0, (acc, r) => acc + r.fileSizeBytes);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Video Library', style: AppTypography.titleLarge),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: activeService.isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.recordingRed),
                )
              : activeService.error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Text(
                          activeService.error!,
                          style: AppTypography.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : recordings.isEmpty
                      ? EmptyLibraryView(
                          onRecordFirst: () => Navigator.of(context).pop(),
                        )
                      : RefreshIndicator(
                          color: AppColors.recordingRed,
                          backgroundColor: AppColors.surfaceElevated,
                          onRefresh: () => activeService.initializeLibrary(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Summary Header: Total Videos & Storage Used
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

                              // Responsive Grid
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
                                            builder: (context) =>
                                                VideoReviewScreen(
                                              item: item,
                                              libraryService: activeService,
                                            ),
                                          ),
                                        );
                                      },
                                      onDelete: () =>
                                          _confirmDelete(context, activeService, item),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, VideoLibraryService service, RecordingItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => DeleteConfirmDialog(item: item),
    );

    if (confirmed == true) {
      await service.deleteRecording(item);
    }
  }
}
