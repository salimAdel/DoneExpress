import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/repositories/operations_repository.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/inline_error_banner.dart';

/// Bottom sheet allowing a courier or employee to resubmit a bank transfer receipt
/// after Finance rejected a previous receipt and converted the collection to custody.
class ResubmitReceiptSheet extends StatefulWidget {
  final int? collectionId;
  final String? trackingNumber;
  final double? amount;
  final String? currency;
  final String? rejectionReason;
  final String? initialTransferRef;
  final VoidCallback onResubmitted;

  const ResubmitReceiptSheet({
    super.key,
    this.collectionId,
    this.trackingNumber,
    this.amount,
    this.currency,
    this.rejectionReason,
    this.initialTransferRef,
    required this.onResubmitted,
  });

  static Future<void> open(
    BuildContext context, {
    int? collectionId,
    String? trackingNumber,
    double? amount,
    String? currency,
    String? rejectionReason,
    String? initialTransferRef,
    required VoidCallback onResubmitted,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ResubmitReceiptSheet(
        collectionId: collectionId,
        trackingNumber: trackingNumber,
        amount: amount,
        currency: currency,
        rejectionReason: rejectionReason,
        initialTransferRef: initialTransferRef,
        onResubmitted: onResubmitted,
      ),
    );
  }

  @override
  State<ResubmitReceiptSheet> createState() => _ResubmitReceiptSheetState();
}

class _ResubmitReceiptSheetState extends State<ResubmitReceiptSheet> {
  final _transferRefCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _picker = ImagePicker();

  List<Map<String, dynamic>> _bankAccounts = [];
  int? _selectedBankId;
  bool _loadingBanks = true;

  String? _receiptBase64;
  String? _receiptFilename;
  Uint8List? _receiptBytes;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.initialTransferRef != null && widget.initialTransferRef!.isNotEmpty) {
      _transferRefCtrl.text = widget.initialTransferRef!;
    }
    _loadBanks();
  }

  @override
  void dispose() {
    _transferRefCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBanks() async {
    setState(() => _loadingBanks = true);
    final banks = await context.read<OperationsRepository>().getOpsBankAccounts();
    if (!mounted) return;
    setState(() {
      _bankAccounts = banks;
      _loadingBanks = false;
      if (banks.isNotEmpty && _selectedBankId == null) {
        _selectedBankId = banks.first['id'] as int?;
      }
    });
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _receiptBytes = bytes;
        _receiptBase64 = base64Encode(bytes);
        _receiptFilename = picked.name;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppStrings.t('تعذر اختيار صورة السند: $e', 'Failed to pick receipt: $e');
      });
    }
  }

  Future<void> _submit() async {
    if (_selectedBankId == null || _selectedBankId! <= 0) {
      setState(() {
        _errorMessage = AppStrings.t('يرجى اختيار الحساب البنكي', 'Please select a bank account');
      });
      return;
    }
    if (_receiptBase64 == null || _receiptBase64!.isEmpty) {
      setState(() {
        _errorMessage = AppStrings.t('يرجى إرفاق صورة إيصال التحويل البنكي الجديدة', 'Please attach the new bank transfer receipt photo');
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await context.read<OperationsRepository>().resubmitBankReceipt(
            collectionId: widget.collectionId,
            trackingNumber: widget.trackingNumber,
            bankJournalId: _selectedBankId!,
            bankTransferReference: _transferRefCtrl.text.trim().isNotEmpty
                ? _transferRefCtrl.text.trim()
                : null,
            bankTransferReceiptBase64: _receiptBase64!,
            bankTransferReceiptFilename: _receiptFilename ?? 'receipt.jpg',
            notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
          );
      if (!mounted) return;
      Navigator.pop(context);
      widget.onResubmitted();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t(
              'تم إعادة رفع الإيصال البنكي وإرساله للمراجعة المالية بنجاح ✅',
              'Bank receipt resubmitted for finance verification ✅',
            ),
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          ),
          backgroundColor: AppColors.success,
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
    final curr = widget.currency ?? AppStrings.sar;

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
                    color: Colors.blue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.upload_file_rounded, color: Colors.blue.shade700, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.t('إعادة رفع إيصال التحويل البنكي', 'Resubmit Bank Transfer Receipt'),
                        style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      if ((widget.trackingNumber ?? '').isNotEmpty || widget.amount != null)
                        Text(
                          '${widget.trackingNumber ?? ''}${widget.amount != null ? ' • ${widget.amount!.toStringAsFixed(2)} $curr' : ''}',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (widget.rejectionReason != null && widget.rejectionReason!.trim().isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${AppStrings.t('سبب رفض السند السابق:', 'Previous Rejection Reason:')} ${widget.rejectionReason}',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (_errorMessage != null) ...[
              InlineErrorBanner(
                message: _errorMessage!,
                onDismiss: () => setState(() => _errorMessage = null),
              ),
              const SizedBox(height: 12),
            ],

            // Bank Account Dropdown
            if (_loadingBanks)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (_bankAccounts.isEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  AppStrings.t('لا توجد حسابات بنكية متاحة حالياً', 'No bank accounts available'),
                  style: GoogleFonts.cairo(fontSize: 12, color: Colors.amber.shade900),
                ),
              )
            else
              DropdownButtonFormField<int>(
                value: _bankAccounts.any((b) => b['id'] == _selectedBankId) ? _selectedBankId : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppStrings.t('الحساب البنكي *', 'Bank Account *'),
                  labelStyle: GoogleFonts.cairo(fontSize: 13),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                items: _bankAccounts.map((b) {
                  final name = b['name']?.toString() ?? '';
                  final acc = b['account_number']?.toString() ?? '';
                  return DropdownMenuItem<int>(
                    value: b['id'] as int?,
                    child: Text(
                      acc.isNotEmpty ? '$name ($acc)' : name,
                      style: GoogleFonts.cairo(fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _selectedBankId = v),
              ),
            const SizedBox(height: 12),

            AppTextField(
              label: AppStrings.t('رقم الحوالة / المرجع البنكي', 'Transfer Reference Number'),
              hint: AppStrings.t('مثال: TRX-NEW-12345', 'e.g., TRX-NEW-12345'),
              controller: _transferRefCtrl,
              prefixIcon: Icons.tag_rounded,
            ),
            const SizedBox(height: 12),

            Text(
              AppStrings.t('صورة إيصال التحويل الجديد (إلزامي) *', 'New Transfer Receipt Photo (Required) *'),
              style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (_receiptBytes != null) ...[
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _receiptBytes!,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _receiptBytes = null;
                        _receiptBase64 = null;
                        _receiptFilename = null;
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
                      onPressed: () => _pickReceipt(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: Text(AppStrings.t('تصوير السند', 'Take Photo'), style: GoogleFonts.cairo(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickReceipt(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(AppStrings.t('من المعرض', 'From Gallery'), style: GoogleFonts.cairo(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],

            AppTextField(
              label: AppStrings.t('ملاحظات للمالية (اختياري)', 'Notes for Finance (Optional)'),
              hint: AppStrings.t('تم رفع صورة واضحة للإيصال الصحيح...', 'Uploaded clear image of the receipt...'),
              controller: _notesCtrl,
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            AppButton(
              text: AppStrings.t('إرسال الإيصال للمراجعة المالية', 'Submit Receipt for Verification'),
              color: Colors.blue.shade700,
              icon: Icons.cloud_upload_outlined,
              isLoading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
