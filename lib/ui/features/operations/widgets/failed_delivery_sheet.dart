import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/repositories/operations_repository.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/inline_error_banner.dart';

/// Bottom sheet for reporting a failed delivery attempt, returning the shipment
/// to the branch warehouse, or marking it returned (RTO).
class FailedDeliverySheet extends StatefulWidget {
  final ShipmentModel shipment;
  final VoidCallback onReported;

  const FailedDeliverySheet({
    super.key,
    required this.shipment,
    required this.onReported,
  });

  static Future<void> open(
    BuildContext context, {
    required ShipmentModel shipment,
    required VoidCallback onReported,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FailedDeliverySheet(
        shipment: shipment,
        onReported: onReported,
      ),
    );
  }

  @override
  State<FailedDeliverySheet> createState() => _FailedDeliverySheetState();
}

class _FailedDeliverySheetState extends State<FailedDeliverySheet> {
  final _notesCtrl = TextEditingController();
  final _picker = ImagePicker();

  String _selectedReason = 'unreachable';
  String _selectedAction = 'attempt';
  String? _photoBase64;
  String? _photoFilename;
  Uint8List? _photoBytes;
  bool _submitting = false;
  String? _errorMessage;

  static const _reasons = <Map<String, dynamic>>[
    {
      'key': 'unreachable',
      'ar': 'العميل لا يرد / يتعذر الوصول',
      'en': 'Customer Unreachable / No Answer',
      'icon': Icons.phone_missed_rounded,
    },
    {
      'key': 'customer_refused',
      'ar': 'رفض العميل الاستلام',
      'en': 'Customer Refused Delivery',
      'icon': Icons.block_rounded,
    },
    {
      'key': 'wrong_address',
      'ar': 'عنوان خاطئ أو ناقص',
      'en': 'Wrong or Incomplete Address',
      'icon': Icons.wrong_location_outlined,
    },
    {
      'key': 'postponed',
      'ar': 'طلب العميل التأجيل',
      'en': 'Customer Requested Postponement',
      'icon': Icons.schedule_rounded,
    },
    {
      'key': 'damaged',
      'ar': 'الطرد تالف',
      'en': 'Package Damaged',
      'icon': Icons.broken_image_outlined,
    },
    {
      'key': 'other',
      'ar': 'سبب آخر',
      'en': 'Other Reason',
      'icon': Icons.more_horiz_rounded,
    },
  ];

  static const _actions = <Map<String, dynamic>>[
    {
      'key': 'attempt',
      'ar': 'تسجيل محاولة فاشلة (تبقى الشحنة معي لإعادة المحاولة)',
      'en': 'Log Failed Attempt (Keep shipment for retry)',
      'icon': Icons.replay_rounded,
    },
    {
      'key': 'return_to_warehouse',
      'ar': 'إرجاع الشحنة إلى مستودع الفرع',
      'en': 'Return Shipment to Branch Warehouse',
      'icon': Icons.warehouse_outlined,
    },
    {
      'key': 'mark_returned',
      'ar': 'تحويل الشحنة مباشرة إلى مرتجع فشل تسليم',
      'en': 'Mark as Returned (Failed Delivery RTO)',
      'icon': Icons.assignment_return_outlined,
    },
  ];

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1400,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoBase64 = base64Encode(bytes);
        _photoFilename = picked.name;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppStrings.t('تعذر اختيار الصورة: $e', 'Failed to pick photo: $e');
      });
    }
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await context.read<OperationsRepository>().reportFailedDelivery(
            trackingNumber: widget.shipment.trackingNumber,
            reason: _selectedReason,
            action: _selectedAction,
            notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
            photoBase64: _photoBase64,
            photoFilename: _photoFilename,
          );
      if (!mounted) return;
      Navigator.pop(context);
      widget.onReported();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _selectedAction == 'return_to_warehouse'
                ? AppStrings.t('تم تسجيل تعذر التسليم وإرجاع الشحنة للمستودع', 'Failed delivery logged and shipment returned to warehouse')
                : _selectedAction == 'mark_returned'
                    ? AppStrings.t('تم تحويل الشحنة إلى مرتجع فشل تسليم', 'Shipment marked as returned')
                    : AppStrings.t('تم تسجيل محاولة التوصيل الفاشلة بنجاح', 'Failed delivery attempt recorded'),
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          ),
          backgroundColor: AppColors.warning,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.report_problem_outlined, color: AppColors.error, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.t('تسجيل تعذر التسليم', 'Report Failed Delivery'),
                        style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${widget.shipment.trackingNumber} • ${widget.shipment.receiver?.name ?? ""}',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (_errorMessage != null) ...[
              InlineErrorBanner(
                message: _errorMessage!,
                onDismiss: () => setState(() => _errorMessage = null),
              ),
              const SizedBox(height: 12),
            ],

            Text(
              AppStrings.t('سبب تعذر التسليم', 'Failure Reason'),
              style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _reasons.map((r) {
                final key = r['key'] as String;
                final selected = _selectedReason == key;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  avatar: Icon(
                    r['icon'] as IconData,
                    size: 16,
                    color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black54),
                  ),
                  label: Text(
                    AppStrings.t(r['ar'] as String, r['en'] as String),
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : (isDark ? Colors.white : Colors.black87),
                    ),
                  ),
                  selectedColor: AppColors.error,
                  backgroundColor: isDark ? AppColors.darkCard : AppColors.lightBackground,
                  side: BorderSide(
                    color: selected
                        ? AppColors.error
                        : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                  onSelected: (_) => setState(() => _selectedReason = key),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            Text(
              AppStrings.t('الإجراء المطلوب على الشحنة', 'Action to Take'),
              style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ..._actions.map((a) {
              final key = a['key'] as String;
              final selected = _selectedAction == key;
              final accent = key == 'mark_returned'
                  ? AppColors.error
                  : (key == 'return_to_warehouse' ? Colors.amber.shade800 : AppColors.primary);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _selectedAction = key),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withValues(alpha: isDark ? 0.18 : 0.08)
                          : (isDark ? AppColors.darkCard : AppColors.lightBackground),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? accent
                            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(a['icon'] as IconData, size: 18, color: selected ? accent : Colors.grey),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            AppStrings.t(a['ar'] as String, a['en'] as String),
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          selected ? Icons.radio_button_checked : Icons.radio_button_off,
                          size: 18,
                          color: selected ? accent : Colors.grey,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            const SizedBox(height: 8),
            AppTextField(
              label: AppStrings.t('ملاحظات إضافية', 'Additional Notes'),
              hint: AppStrings.t('مثلاً: تم الاتصال 3 مرات ولا يوجد رد...', 'e.g., Called 3 times with no answer...'),
              controller: _notesCtrl,
              maxLines: 2,
            ),
            const SizedBox(height: 12),

            // Optional evidence photo
            Text(
              AppStrings.t('صورة إثبات (اختياري)', 'Evidence Photo (Optional)'),
              style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (_photoBytes != null) ...[
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _photoBytes!,
                      height: 130,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _photoBytes = null;
                        _photoBase64 = null;
                        _photoFilename = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                        child: const Icon(Icons.close, color: Colors.white, size: 16),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: Text(AppStrings.t('الكاميرا', 'Camera'), style: GoogleFonts.cairo(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(AppStrings.t('المعرض', 'Gallery'), style: GoogleFonts.cairo(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],

            AppButton(
              text: AppStrings.t('تأكيد تسجيل تعذر التسليم', 'Confirm Failed Delivery'),
              color: AppColors.error,
              icon: Icons.check_circle_outline,
              isLoading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
