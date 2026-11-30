import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  /// Formats seconds or milliseconds into mm:ss or hh:mm:ss
  static String formatDuration(int durationMs) {
    final totalSeconds = (durationMs / 1000).round();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Formats byte count into human readable string (e.g. 15.4 MB)
  static String formatFileSize(int bytes) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
    var i = 0;
    double size = bytes.toDouble();
    while (size >= 1024 && i < suffixes.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(1)} ${suffixes[i]}';
  }

  /// Formats DateTime into a concise display date
  static String formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays == 0 && dateTime.day == now.day) {
      return 'Today, ${DateFormat('h:mm a').format(dateTime)}';
    } else if (difference.inDays <= 1 && dateTime.day == now.day - 1) {
      return 'Yesterday, ${DateFormat('h:mm a').format(dateTime)}';
    } else if (dateTime.year == now.year) {
      return DateFormat('MMM d, h:mm a').format(dateTime);
    }
    return DateFormat('MMM d, yyyy • h:mm a').format(dateTime);
  }
}
