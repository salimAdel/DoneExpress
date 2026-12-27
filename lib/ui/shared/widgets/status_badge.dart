import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final String label;

  const StatusBadge({
    super.key,
    required this.status,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final normalized = status.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');

    Color textColor;
    Color bgColor;

    switch (normalized) {
      case 'delivered':
      case 'closed':
        textColor = AppColors.success;
        bgColor = isDark ? AppColors.successBgDark : AppColors.successBg;
        break;
      case 'in_transit':
      case 'departed':
      case 'received':
      case 'received_branch':
      case 'warehouse':
      case 'warehouse_received':
      case 'arrived':
      case 'ready_for_pickup':
      case 'ready':
      case 'loaded':
        textColor = AppColors.info;
        bgColor = isDark ? AppColors.infoBgDark : AppColors.infoBg;
        break;
      case 'consolidated':
      case 'ready_for_consolidation':
        textColor = AppColors.accentPurple;
        bgColor = isDark ? AppColors.accentPurpleBgDark : AppColors.accentPurpleBg;
        break;
      case 'created':
      case 'order_created':
      case 'draft':
      case 'pending':
        textColor = AppColors.warning;
        bgColor = isDark ? AppColors.warningBgDark : AppColors.warningBg;
        break;
      case 'cancelled':
      case 'returned':
      case 'failed':
        textColor = AppColors.error;
        bgColor = isDark ? AppColors.errorBgDark : AppColors.errorBg;
        break;
      default:
        textColor = isDark ? AppColors.darkSubtext : AppColors.lightSubtext;
        bgColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: textColor.withValues(alpha: 0.25), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: textColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
