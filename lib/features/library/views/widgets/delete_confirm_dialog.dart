import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/features/library/models/recording_item.dart';

class DeleteConfirmDialog extends StatelessWidget {
  final RecordingItem item;

  const DeleteConfirmDialog({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: AppColors.recordingRed, size: 24),
          SizedBox(width: 10),
          Text('Delete Recording?', style: AppTypography.titleLarge),
        ],
      ),
      content: Text(
        'Are you sure you want to permanently delete "${item.fileName}"? This action cannot be undone.',
        style: AppTypography.bodyMedium,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.recordingRed,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Delete Permanently'),
        ),
      ],
    );
  }
}
