/// Typed domain-level failures surfaced by repositories and controllers.
sealed class AppFailure {
  final String message;
  final Object? cause;

  const AppFailure(this.message, {this.cause});

  @override
  String toString() => message;
}

class CameraFailure extends AppFailure {
  const CameraFailure(super.message, {super.cause});
}

class PermissionFailure extends AppFailure {
  const PermissionFailure(super.message, {super.cause});
}

class StorageFailure extends AppFailure {
  const StorageFailure(super.message, {super.cause});
}

class ExportFailure extends AppFailure {
  const ExportFailure(super.message, {super.cause});
}

class PlaybackFailure extends AppFailure {
  const PlaybackFailure(super.message, {super.cause});
}
