import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/features/camera/models/camera_capability.dart';

class CapabilityNoticeBanner extends StatelessWidget {
  final CameraCapability capability;
  final VoidCallback onFallbackToSingle;
  final VoidCallback onViewDiagnostics;

  const CapabilityNoticeBanner({
    super.key,
    required this.capability,
    required this.onFallbackToSingle,
    required this.onViewDiagnostics,
  });

  @override
  Widget build(BuildContext context) {
    if (capability.isDualCameraSupported) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.accentAmber.withValues(alpha: 0.4),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.accentAmber,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Dual-Camera Hardware Unavailable',
                style: AppTypography.titleMedium.copyWith(
                  color: AppColors.accentAmber,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            capability.reason,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              fontSize: 12,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onViewDiagnostics,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppColors.textSecondary,
                ),
                child: const Text('Diagnostics', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: onFallbackToSingle,
                icon: const Icon(Icons.videocam, size: 14),
                label: const Text('Use Single Camera', style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentCyan.withValues(alpha: 0.2),
                  foregroundColor: AppColors.accentCyan,
                  visualDensity: VisualDensity.compact,
                  elevation: 0,
                  side: BorderSide(
                    color: AppColors.accentCyan.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
