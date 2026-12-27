import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';

enum AppButtonVariant { primary, secondary, outlined, ghost, danger }

class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final Color? color;
  final Color? textColor;
  final bool isOutlined;
  final AppButtonVariant? variant;
  final double height;
  final double? width;
  final double borderRadius;

  const AppButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.color,
    this.textColor,
    this.isOutlined = false,
    this.variant,
    this.height = 50,
    this.width,
    this.borderRadius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedVariant = variant ?? (isOutlined ? AppButtonVariant.outlined : AppButtonVariant.primary);

    Color bgColor;
    Color fgColor;
    Color borderColor;

    switch (resolvedVariant) {
      case AppButtonVariant.secondary:
        bgColor = color ?? (isDark ? AppColors.secondaryLight : AppColors.secondary);
        fgColor = textColor ?? Colors.white;
        borderColor = bgColor;
        break;
      case AppButtonVariant.danger:
        bgColor = color ?? AppColors.error;
        fgColor = textColor ?? Colors.white;
        borderColor = bgColor;
        break;
      case AppButtonVariant.outlined:
        bgColor = Colors.transparent;
        fgColor = textColor ?? color ?? AppColors.primary;
        borderColor = color ?? AppColors.primary;
        break;
      case AppButtonVariant.ghost:
        bgColor = (color ?? AppColors.primary).withValues(alpha: isDark ? 0.16 : 0.09);
        fgColor = textColor ?? color ?? AppColors.primary;
        borderColor = Colors.transparent;
        break;
      case AppButtonVariant.primary:
        bgColor = color ?? AppColors.primary;
        fgColor = textColor ?? Colors.white;
        borderColor = bgColor;
        break;
    }

    if (resolvedVariant == AppButtonVariant.outlined) {
      return SizedBox(
        width: width ?? double.infinity,
        height: height,
        child: OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: fgColor,
            side: BorderSide(color: borderColor, width: 1.4),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(borderRadius)),
          ),
          child: _buildContent(fgColor),
        ),
      );
    }

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          disabledBackgroundColor: bgColor.withValues(alpha: 0.55),
          disabledForegroundColor: fgColor.withValues(alpha: 0.8),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(borderRadius)),
        ),
        child: _buildContent(fgColor),
      ),
    );
  }

  Widget _buildContent(Color contentColor) {
    if (isLoading) {
      return SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(contentColor),
        ),
      );
    }

    if (icon != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: contentColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: contentColor,
                height: 1.25,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.cairo(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: contentColor,
        height: 1.25,
      ),
    );
  }
}
