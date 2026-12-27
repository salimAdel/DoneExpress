import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/localization/app_strings.dart';

/// Prominent badge displayed next to Return Shipments (`RET-...` / `is_return == true`).
class ReturnBadge extends StatelessWidget {
  final bool compact;

  const ReturnBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.orange.shade300 : Colors.deepOrange.shade800;
    final bg = isDark
        ? Colors.deepOrange.withValues(alpha: 0.22)
        : Colors.deepOrange.shade50;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.assignment_return_rounded, size: compact ? 11 : 13, color: fg),
          const SizedBox(width: 4),
          Text(
            AppStrings.t('مرتجع (RETURN)', 'RETURN'),
            style: GoogleFonts.cairo(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w800,
              color: fg,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
