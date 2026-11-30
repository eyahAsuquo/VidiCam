import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';

class CameraModeSwitch extends StatelessWidget {
  final RecordingMode selectedMode;
  final ValueChanged<RecordingMode> onModeChanged;
  final bool isRecording;
  final bool isDualSupported;

  const CameraModeSwitch({
    super.key,
    required this.selectedMode,
    required this.onModeChanged,
    required this.isRecording,
    required this.isDualSupported,
  });

  @override
  Widget build(BuildContext context) {
    if (isRecording) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceGlass,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Text(
          selectedMode == RecordingMode.dual ? 'DUAL CAMERA' : 'SINGLE CAMERA',
          style: AppTypography.badge.copyWith(
            color: AppColors.textPrimary,
            letterSpacing: 1.0,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surfaceGlass,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildItem(
            mode: RecordingMode.single,
            label: 'Single',
            icon: Icons.videocam_outlined,
          ),
          _buildItem(
            mode: RecordingMode.dual,
            label: 'Dual',
            icon: Icons.filter_none,
            isWarning: !isDualSupported,
          ),
        ],
      ),
    );
  }

  Widget _buildItem({
    required RecordingMode mode,
    required String label,
    required IconData icon,
    bool isWarning = false,
  }) {
    final isSelected = selectedMode == mode;

    return GestureDetector(
      onTap: () => onModeChanged(mode),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: isSelected
              ? Border.all(
                  color: isWarning
                      ? AppColors.accentAmber.withValues(alpha: 0.5)
                      : AppColors.cardBorder,
                  width: 1.0,
                )
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected
                  ? (isWarning ? AppColors.accentAmber : AppColors.textPrimary)
                  : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: isSelected
                    ? (isWarning ? AppColors.accentAmber : AppColors.textPrimary)
                    : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (isWarning) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.info_outline,
                size: 12,
                color: AppColors.accentAmber,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
