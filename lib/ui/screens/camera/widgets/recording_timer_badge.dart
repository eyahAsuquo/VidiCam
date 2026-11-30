import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/core/utils/formatters.dart';

class RecordingTimerBadge extends StatefulWidget {
  final int durationMs;
  final bool isRecording;

  const RecordingTimerBadge({
    super.key,
    required this.durationMs,
    required this.isRecording,
  });

  @override
  State<RecordingTimerBadge> createState() => _RecordingTimerBadgeState();
}

class _RecordingTimerBadgeState extends State<RecordingTimerBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isRecording) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceGlass,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.recordingRed.withValues(alpha: 0.6),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: _animController,
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.recordingRed,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            Formatters.formatDuration(widget.durationMs),
            style: AppTypography.timer.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
