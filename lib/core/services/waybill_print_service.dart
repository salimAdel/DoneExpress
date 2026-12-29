import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../localization/app_strings.dart';
import '../network/api_client.dart';
import '../theme/app_colors.dart';

/// Downloads an authenticated waybill PDF from Odoo and opens the native
/// print dialog or share sheet (supports thermal/Bluetooth/Wi-Fi/A4 printers).
class WaybillPrintService {
  static Future<Uint8List> fetchWaybillPdf({
    required ApiClient apiClient,
    required String trackingOrName,
    required bool isEmployee,
  }) async {
    final clean = trackingOrName.trim();
    if (clean.isEmpty) {
      throw ApiException(
        AppStrings.t('رقم الشحنة غير متوفر لطباعة البوليصة', 'Shipment number is missing'),
      );
    }
    final encoded = Uri.encodeComponent(clean);
    final endpoint = isEmployee
        ? '/api/v1/ops/shipments/$encoded/label'
        : '/api/v1/store/shipments/$encoded/label';

    final bytes = await apiClient.getBytes(
      endpoint,
      queryParams: const {'format': 'pdf'},
      accept: 'application/pdf',
    );

    final isPdf = bytes.length >= 4 &&
        bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46; // F
    if (!isPdf) {
      throw ApiException(
        AppStrings.t(
          'تعذر توليد ملف PDF للبوليصة من الخادم حالياً',
          'Server could not generate the PDF waybill right now',
        ),
      );
    }
    return bytes;
  }

  static String _safeFilename(String waybill) {
    final cleaned = waybill.trim().replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
    return 'Waybill_${cleaned.isEmpty ? 'shipment' : cleaned}.pdf';
  }

  static ApiClient _resolveApiClient(BuildContext context) {
    try {
      return context.read<ApiClient>();
    } catch (_) {
      return ApiClient();
    }
  }

  static Future<void> printWaybill(
    BuildContext context, {
    required String trackingOrName,
    required bool isEmployee,
  }) async {
    final apiClient = _resolveApiClient(context);
    final messenger = ScaffoldMessenger.of(context);
    final filename = _safeFilename(trackingOrName);

    _showLoadingDialog(context, AppStrings.t('جاري تجهيز البوليصة للطباعة...', 'Preparing waybill for printing...'));
    try {
      final bytes = await fetchWaybillPdf(
        apiClient: apiClient,
        trackingOrName: trackingOrName,
        isEmployee: isEmployee,
      );
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      await Printing.layoutPdf(
        name: filename,
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      final msg = e.toString().replaceFirst('Exception: ', '');
      messenger.showSnackBar(
        SnackBar(
          content: Text(msg, style: GoogleFonts.cairo(color: Colors.white)),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  static Future<void> shareWaybill(
    BuildContext context, {
    required String trackingOrName,
    required bool isEmployee,
  }) async {
    final apiClient = _resolveApiClient(context);
    final messenger = ScaffoldMessenger.of(context);
    final filename = _safeFilename(trackingOrName);

    _showLoadingDialog(context, AppStrings.t('جاري تحميل ملف البوليصة...', 'Downloading waybill PDF...'));
    try {
      final bytes = await fetchWaybillPdf(
        apiClient: apiClient,
        trackingOrName: trackingOrName,
        isEmployee: isEmployee,
      );
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      await Printing.sharePdf(bytes: bytes, filename: filename);
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      final msg = e.toString().replaceFirst('Exception: ', '');
      messenger.showSnackBar(
        SnackBar(
          content: Text(msg, style: GoogleFonts.cairo(color: Colors.white)),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  static void _showLoadingDialog(BuildContext context, String text) {
    showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
