import '../utils/error_handler.dart';
import 'failure.dart';

/// Maps raw platform/infrastructure exceptions into typed [AppFailure]s.
class ErrorMapper {
  ErrorMapper._();

  static CameraFailure toCameraFailure(Object error) {
    return CameraFailure(ErrorHandler.getReadableErrorMessage(error), cause: error);
  }

  static StorageFailure toStorageFailure(Object error, {String prefix = ''}) {
    final msg = ErrorHandler.getReadableErrorMessage(error);
    return StorageFailure(prefix.isEmpty ? msg : '$prefix: $msg', cause: error);
  }

  static ExportFailure toExportFailure(Object error) {
    return ExportFailure(ErrorHandler.getReadableErrorMessage(error), cause: error);
  }

  static PlaybackFailure toPlaybackFailure(Object error) {
    return PlaybackFailure(ErrorHandler.getReadableErrorMessage(error), cause: error);
  }
}
