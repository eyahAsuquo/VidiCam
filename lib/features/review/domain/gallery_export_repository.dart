import 'package:vidicam/features/library/models/recording_item.dart';

class GalleryExportResult {
  final bool isSuccess;
  final String? errorMessage;

  const GalleryExportResult({
    required this.isSuccess,
    this.errorMessage,
  });
}

/// Abstraction for exporting recordings to the device gallery.
abstract interface class GalleryExportRepository {
  Future<GalleryExportResult> exportToGallery(RecordingItem item);
}
