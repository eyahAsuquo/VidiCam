import 'dart:io';
import 'package:gal/gal.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/features/library/models/recording_item.dart';
import '../domain/gallery_export_repository.dart';

/// `gal`-backed implementation of [GalleryExportRepository].
class GalGalleryExportRepository implements GalleryExportRepository {
  @override
  Future<GalleryExportResult> exportToGallery(RecordingItem item) async {
    try {
      final file = File(item.filePath);
      if (!await file.exists()) {
        return const GalleryExportResult(
          isSuccess: false,
          errorMessage: 'Video file does not exist on disk.',
        );
      }

      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        final granted = await Gal.requestAccess();
        if (!granted) {
          return const GalleryExportResult(
            isSuccess: false,
            errorMessage: 'Photo library access was denied.',
          );
        }
      }

      await Gal.putVideo(item.filePath, album: AppStrings.galleryAlbumName);
      return const GalleryExportResult(isSuccess: true);
    } on GalException catch (e) {
      return GalleryExportResult(
        isSuccess: false,
        errorMessage: e.type.message,
      );
    } catch (e) {
      return GalleryExportResult(
        isSuccess: false,
        errorMessage: 'Failed to export video: $e',
      );
    }
  }
}
