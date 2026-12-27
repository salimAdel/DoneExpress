import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/localization/app_strings.dart';
import '../../../data/models/shipment_model.dart';

/// Prominent visual badge / card showing where a shipment is stored (Shelf + Pickup Point)
/// so branch staff and couriers can immediately locate the parcel.
class ShelfLocationBadge extends StatelessWidget {
  final ShelfInfoModel? shelf;
  final String? pickupPointName;
  final bool compact;

  const ShelfLocationBadge({
    super.key,
    this.shelf,
    this.pickupPointName,
    this.compact = false,
  });

  String get _shelfDisplay {
    if (shelf == null) return '';
    final name = shelf!.name.trim();
    final code = shelf!.code.trim();
    final number = shelf!.shelfNumber.trim();
    if (name.isNotEmpty && code.isNotEmpty && !name.contains(code)) {
      return '$name ($code)';
    }
    if (name.isNotEmpty) return name;
    if (number.isNotEmpty) return number;
    return code;
  }

  bool get _hasShelf => _shelfDisplay.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (!_hasShelf) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = Colors.deepOrange.shade700;

    if (compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: isDark ? 0.22 : 0.11),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shelves, size: 13, color: isDark ? Colors.orange.shade300 : accent),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${AppStrings.t('الرف:', 'Shelf:')} $_shelfDisplay',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.orange.shade200 : accent,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.4), width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.28 : 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.shelves,
              color: isDark ? Colors.orange.shade200 : accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.t('موقع الطرد (الرف المسكّن عليه)', 'Parcel Storage Location (Shelf)'),
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.orange.shade200 : Colors.deepOrange.shade800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _shelfDisplay,
                  style: GoogleFonts.cairo(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                if (pickupPointName != null && pickupPointName!.trim().isNotEmpty)
                  Text(
                    '${AppStrings.t('نقطة الاستلام:', 'Pickup Point:')} ${pickupPointName!.trim()}',
                    style: GoogleFonts.cairo(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
