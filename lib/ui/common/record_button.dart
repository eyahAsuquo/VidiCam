import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';

class RecordButton extends StatelessWidget {
  final bool isRecording;
  final VoidCallback onTap;
  final double size;

  const RecordButton({
    super.key,
    required this.isRecording,
    required this.onTap,
    this.size = 80.0,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Outer white ring
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isRecording ? AppColors.recordingRed : Colors.white,
                  width: 4.0,
                ),
                boxShadow: isRecording
                    ? [
                        BoxShadow(
                          color: AppColors.recordingRedGlow,
                          blurRadius: 16,
                          spreadRadius: 2,
                        )
                      ]
                    : [],
              ),
            ),
            // Inner red button (Circle when idle, Rounded square when recording)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              width: isRecording ? size * 0.42 : size * 0.76,
              height: isRecording ? size * 0.42 : size * 0.76,
              decoration: BoxDecoration(
                color: AppColors.recordingRed,
                borderRadius: BorderRadius.circular(
                  isRecording ? 8.0 : size * 0.38,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
