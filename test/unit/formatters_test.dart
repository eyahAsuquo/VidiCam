import 'package:flutter_test/flutter_test.dart';
import 'package:vidicam/core/utils/formatters.dart';

void main() {
  group('Formatters Utility Tests', () {
    test('formatDuration formats mm:ss correctly', () {
      expect(Formatters.formatDuration(0), '00:00');
      expect(Formatters.formatDuration(5000), '00:05');
      expect(Formatters.formatDuration(65000), '01:05');
      expect(Formatters.formatDuration(599000), '09:59');
    });

    test('formatDuration formats hh:mm:ss for extended recordings', () {
      expect(Formatters.formatDuration(3600000), '01:00:00');
      expect(Formatters.formatDuration(3665000), '01:01:05');
    });

    test('formatFileSize formats byte units accurately', () {
      expect(Formatters.formatFileSize(0), '0 B');
      expect(Formatters.formatFileSize(512), '512.0 B');
      expect(Formatters.formatFileSize(1024), '1.0 KB');
      expect(Formatters.formatFileSize(1048576 * 15), '15.0 MB');
      expect(Formatters.formatFileSize(1073741824 * 2), '2.0 GB');
    });

    test('formatDateTime formats readable timestamp', () {
      final now = DateTime.now();
      final formatted = Formatters.formatDateTime(now);
      expect(formatted, contains('Today'));
    });
  });
}
