import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';

/// Shared helper to confirm exiting the app cleanly when pressing Back on root screens.
class AppExitConfirmation {
  static bool _isDialogOpen = false;

  static Future<bool> show(BuildContext context) async {
    if (_isDialogOpen) return false;
    _isDialogOpen = true;
    try {
      final result = await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.exit_to_app_rounded,
                  color: AppColors.error,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppStrings.t('تأكيد الخروج', 'Confirm Exit'),
                  style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Text(
            AppStrings.t(
              'هل أنت متأكد أنك تريد الخروج من التطبيق؟',
              'Are you sure you want to exit the app?',
            ),
            style: GoogleFonts.cairo(fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                AppStrings.t('البقاء في التطبيق', 'Stay'),
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                AppStrings.t('خروج', 'Exit'),
                style: GoogleFonts.cairo(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
      return result == true;
    } finally {
      _isDialogOpen = false;
    }
  }

  /// Shows the confirmation dialog and exits the app only if confirmed.
  static Future<void> confirmAndExit(BuildContext context) async {
    final confirmed = await show(context);
    if (confirmed) {
      await SystemNavigator.pop();
    }
  }
}
