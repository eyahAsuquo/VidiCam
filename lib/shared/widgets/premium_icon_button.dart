import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';

class PremiumIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? backgroundColor;
  final Color? iconColor;
  final bool isSelected;

  const PremiumIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.size = 48.0,
    this.iconSize = 22.0,
    this.backgroundColor,
    this.iconColor,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBg = backgroundColor ??
        (isSelected
            ? AppColors.surfaceElevated
            : AppColors.surfaceGlass);

    final effectiveColor = iconColor ??
        (isSelected ? AppColors.accentCyan : AppColors.iconLight);

    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(size / 2),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: effectiveBg,
            border: Border.all(
              color: isSelected
                  ? AppColors.accentCyan.withValues(alpha: 0.4)
                  : AppColors.cardBorder,
              width: 1.0,
            ),
          ),
          child: Icon(
            icon,
            size: iconSize,
            color: onTap == null ? AppColors.textMuted : effectiveColor,
          ),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}
