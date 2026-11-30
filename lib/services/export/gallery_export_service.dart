import 'dart:io';
import 'package:gal/gal.dart';
import '../../models/recording_item.dart';

class GalleryExportResult {
  final bool isSuccess;
  final String? errorMessage;

  const GalleryExportResult({
    required this.isSuccess,
    this.errorMessage,
  });
}

class GalleryExportService {
  /// Exports a finalized video file to the system gallery / Photos album.
  /// Only invoked following an explicit user action!
  Future<GalleryExportResult> exportToGallery(RecordingItem item) async {
    try {
      final file = File(item.filePath);
      if (!await file.exists()) {
        return const GalleryExportResult(
          isSuccess: false,
          errorMessage: 'Video file does not exist on disk.',
        );
      }

      // Check / request Gal access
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

      await Gal.putVideo(item.filePath, album: 'VidiCam');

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
