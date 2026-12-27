import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../../shared/widgets/return_badge.dart';
import '../../../shared/widgets/shelf_location_badge.dart';

/// Unified Final Delivery Bottom Sheet supporting:
///   1. Mandatory 6-digit receiver OTP code + SMS resend cooldown (exempt for 3PL)
///   2. Financial collection when COD > 0:
///      - Cash (records cash custody on employee/courier)
///      - Bank Transfer (bank selector + transfer ref + mandatory receipt photo for finance verification)
///   3. Optional delivery proof photo (camera / gallery)
class FinalDeliverySheet extends StatefulWidget {
  final ShipmentModel shipment;
  final VoidCallback onDelivered;

  const FinalDeliverySheet({
    super.key,
    required this.shipment,
    required this.onDelivered,
  });

  static Future<void> open(
    BuildContext context, {
    required ShipmentModel shipment,
    required VoidCallback onDelivered,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FinalDeliverySheet(
        shipment: shipment,
        onDelivered: onDelivered,
      ),
    );
  }

  @override
  State<FinalDeliverySheet> createState() => _FinalDeliverySheetState();
}

class _FinalDeliverySheetState extends State<FinalDeliverySheet> {
  final _codeCtrl = TextEditingController();
  final _transferRefCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _picker = ImagePicker();

  String _collectionMethod = 'cash'; // 'cash' | 'bank_transfer'
  bool _cashConfirmed = false;
  List<Map<String, dynamic>> _bankAccounts = [];
  int? _selectedBankId;
  bool _loadingBanks = false;

  String? _receiptBase64;
  String? _receiptFilename;
  Uint8List? _receiptBytes;

  String? _deliveryPhotoBase64;
  String? _deliveryPhotoFilename;
  Uint8List? _deliveryPhotoBytes;

  bool _submitting = false;
  bool _resending = false;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;
  String? _errorMessage;

  double get _codAmount =>
      widget.shipment.isReturn ? 0.0 : (widget.shipment.financials?.codAmount ?? 0.0);
  double get _codFee =>
      widget.shipment.isReturn ? 0.0 : (widget.shipment.financials?.codFee ?? 0.0);
  bool get _hasCod => _codAmount > 0;
  String get _currency => widget.shipment.financials?.currency ?? AppStrings.sar;

  @override
  void initState() {
    super.initState();
    if (_hasCod) {
      _loadBankAccounts();
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeCtrl.dispose();
    _transferRefCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBankAccounts() async {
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

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        t.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  Future<void> _resendCode() async {
    if (_resending || _resendCooldown > 0) return;
    setState(() {
      _resending = true;
      _errorMessage = null;
    });
    try {
      final ref = widget.shipment.name.isNotEmpty
          ? widget.shipment.name
          : widget.shipment.trackingNumber;
      await context.read<OperationsRepository>().resendDeliveryCode(ref);
      if (!mounted) return;
      setState(() => _resending = false);
      _startCooldown(60);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t('تم إرسال كود الاستلام برسالة SMS للمستلم', 'Delivery code resent via SMS to receiver'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resending = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _pickImage({required ImageSource source, required bool isReceipt}) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1600,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        if (isReceipt) {
          _receiptBytes = bytes;
          _receiptBase64 = base64Encode(bytes);
          _receiptFilename = picked.name;
        } else {
          _deliveryPhotoBytes = bytes;
          _deliveryPhotoBase64 = base64Encode(bytes);
          _deliveryPhotoFilename = picked.name;
        }
        _errorMessage = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    }
  }

  Future<void> _submit() async {
    final s = widget.shipment;

    // 1. Validate 6-digit OTP when required
    final code = _codeCtrl.text.trim();
    if (s.deliveryCodeRequired) {
      if (code.length != 6) {
        setState(() {
          _errorMessage = AppStrings.t(
            'يرجى إدخال كود الاستلام المكوّن من 6 أرقام من المستلم',
            'Please enter the 6-digit pickup code from the receiver',
          );
        });
        return;
      }
    }

    // 2. Validate Financial Collection when COD > 0
    if (_hasCod) {
      if (_collectionMethod == 'cash') {
        if (!_cashConfirmed) {
          setState(() {
            _errorMessage = AppStrings.t(
              'يرجى تأكيد استلام المبلغ نقداً وتسجيله كعهدة بذمتك',
              'Please confirm receiving the cash amount into your custody',
            );
          });
          return;
        }
      } else {
        if (_selectedBankId == null) {
          setState(() {
            _errorMessage = AppStrings.t(
              'يرجى اختيار الحساب البنكي المحوَّل إليه',
              'Please select the destination bank account',
            );
          });
          return;
        }
        if (_receiptBase64 == null || _receiptBase64!.isEmpty) {
          setState(() {
            _errorMessage = AppStrings.t(
              'إرفاق صورة سند التحويل البنكي إلزامي للمراجعة والتشييك',
              'Uploading the bank transfer receipt photo is required for verification',
            );
          });
          return;
        }
      }
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final ref = s.name.isNotEmpty ? s.name : s.trackingNumber;
      await context.read<OperationsRepository>().deliverToCustomer(
            trackingNumber: ref,
            deliveryCode: s.deliveryCodeRequired ? code : null,
            codCollected: !_hasCod || _collectionMethod == 'cash',
            collectionMethod: _hasCod ? _collectionMethod : null,
            bankJournalId: (_hasCod && _collectionMethod == 'bank_transfer') ? _selectedBankId : null,
            bankTransferReference: (_hasCod && _collectionMethod == 'bank_transfer')
                ? _transferRefCtrl.text.trim()
                : null,
            bankTransferReceiptBase64: (_hasCod && _collectionMethod == 'bank_transfer')
                ? _receiptBase64
                : null,
            bankTransferReceiptFilename: (_hasCod && _collectionMethod == 'bank_transfer')
                ? _receiptFilename
                : null,
            deliveryPhotoBase64: _deliveryPhotoBase64,
            deliveryPhotoFilename: _deliveryPhotoFilename,
            notes: _notesCtrl.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onDelivered();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t('تم تأكيد التسليم النهائي للشحنة بنجاح', 'Final shipment delivery completed successfully'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = widget.shipment;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.handshake_outlined, color: Colors.green.shade700, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.t('التسليم النهائي للعميل', 'Final Delivery Handover'),
                      style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          s.trackingNumber,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (s.isReturn) const ReturnBadge(compact: true),
                        if (s.shelf != null && s.shelf!.name.isNotEmpty)
                          ShelfLocationBadge(shelf: s.shelf, compact: true),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const Divider(height: 18),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Receiver Info Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${AppStrings.t('المستلم:', 'Receiver:')} ${s.receiver?.name ?? AppStrings.t('غير محدد', 'Unspecified')}',
                          style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        if (s.receiver?.phone.isNotEmpty == true)
                          Text(
                            '${AppStrings.t('الجوال:', 'Phone:')} ${s.receiver!.phone}',
                            style: GoogleFonts.cairo(fontSize: 12, color: AppColors.primary),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 1. 6-Digit Delivery OTP Section
                  if (s.deliveryCodeRequired) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.primary.withValues(alpha: 0.1)
                            : const Color(0xFFFFF5F5),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.pin_outlined, color: AppColors.primary, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppStrings.t('كود الاستلام من المستلم (6 أرقام) *', 'Receiver Pickup Code (6 Digits) *'),
                                  style: GoogleFonts.cairo(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _codeCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 6,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            style: GoogleFonts.cairo(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 8,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: '••••••',
                              filled: true,
                              fillColor: isDark ? AppColors.darkSurface : Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              onPressed: (_resending || _resendCooldown > 0) ? null : _resendCode,
                              icon: _resending
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.sms_outlined, size: 16),
                              label: Text(
                                _resendCooldown > 0
                                    ? AppStrings.t(
                                        'إعادة الإرسال بعد $_resendCooldown ث',
                                        'Resend in ${_resendCooldown}s',
                                      )
                                    : AppStrings.t(
                                        'إعادة إرسال كود الاستلام (SMS)',
                                        'Resend Pickup Code (SMS)',
                                      ),
                                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 2. Financial Collection Section
                  if (!_hasCod) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E3A2F) : const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.success.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_outlined, color: AppColors.success, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppStrings.t('مدفوعة بالكامل — لا يوجد تحصيل', 'Fully Paid — No Collection'),
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF2B1D1D) : const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.red.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppStrings.t('المبلغ المطلوب تحصيله:', 'Amount to Collect:'),
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.red.shade200 : Colors.red.shade800,
                                ),
                              ),
                              Text(
                                '${_codAmount.toStringAsFixed(2)} $_currency',
                                style: GoogleFonts.cairo(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? Colors.red.shade200 : Colors.red.shade800,
                                ),
                              ),
                            ],
                          ),
                          if (_codFee > 0)
                            Text(
                              '${AppStrings.t('تشمل رسوم خدمة الـ COD:', 'Includes COD service fee:')} ${_codFee.toStringAsFixed(2)} $_currency',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                color: isDark ? Colors.red.shade200 : Colors.red.shade700,
                              ),
                            ),
                          const SizedBox(height: 12),
                          Text(
                            AppStrings.t('طريقة استلام المبلغ *', 'Payment Collection Method *'),
                            style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  label: SizedBox(
                                    width: double.infinity,
                                    child: Text(
                                      AppStrings.t('نقدي (عهدة)', 'Cash (Custody)'),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _collectionMethod == 'cash'
                                            ? Colors.white
                                            : (isDark ? AppColors.darkText : AppColors.lightText),
                                      ),
                                    ),
                                  ),
                                  selected: _collectionMethod == 'cash',
                                  selectedColor: AppColors.primary,
                                  checkmarkColor: Colors.white,
                                  onSelected: (_) => setState(() {
                                    _collectionMethod = 'cash';
                                    _errorMessage = null;
                                  }),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ChoiceChip(
                                  label: SizedBox(
                                    width: double.infinity,
                                    child: Text(
                                      AppStrings.t('تحويل بنكي', 'Bank Transfer'),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _collectionMethod == 'bank_transfer'
                                            ? Colors.white
                                            : (isDark ? AppColors.darkText : AppColors.lightText),
                                      ),
                                    ),
                                  ),
                                  selected: _collectionMethod == 'bank_transfer',
                                  selectedColor: AppColors.primary,
                                  checkmarkColor: Colors.white,
                                  onSelected: (_) {
                                    setState(() {
                                      _collectionMethod = 'bank_transfer';
                                      _errorMessage = null;
                                    });
                                    if (_bankAccounts.isEmpty) _loadBankAccounts();
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          if (_collectionMethod == 'cash') ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.amber.withValues(alpha: 0.14) : Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.account_balance_wallet_outlined, size: 18, color: Colors.amber.shade800),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      AppStrings.t(
                                        'سيتم تسجيل هذا المبلغ كعهدة نقدية بذمتك حتى يتم توريده للصندوق.',
                                        'This amount will be recorded as cash custody on your account until settled.',
                                      ),
                                      style: GoogleFonts.cairo(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? Colors.amber.shade200 : Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: AppColors.primary,
                              value: _cashConfirmed,
                              onChanged: (v) => setState(() => _cashConfirmed = v ?? false),
                              title: Text(
                                AppStrings.t(
                                  'أؤكد استلام المبلغ نقداً بالكامل من المستلم',
                                  'I confirm collecting the full cash amount from the receiver',
                                ),
                                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ] else ...[
                            if (_loadingBanks)
                              const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
                            else
                              DropdownButtonFormField<int>(
                                isExpanded: true,
                                value: _bankAccounts.any((b) => b['id'] == _selectedBankId)
                                    ? _selectedBankId
                                    : null,
                                decoration: InputDecoration(
                                  labelText: AppStrings.t('الحساب البنكي المحوَّل إليه *', 'Destination Bank Account *'),
                                  labelStyle: GoogleFonts.cairo(fontSize: 13),
                                  filled: true,
                                  fillColor: isDark ? AppColors.darkSurface : Colors.white,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                items: _bankAccounts
                                    .map((b) => DropdownMenuItem<int>(
                                          value: b['id'] as int?,
                                          child: Text(
                                            b['account_number'] != null && b['account_number'].toString().isNotEmpty
                                                ? '${b['name']} (${b['account_number']})'
                                                : '${b['name'] ?? ''}',
                                            style: GoogleFonts.cairo(fontSize: 13),
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (val) => setState(() => _selectedBankId = val),
                              ),
                            const SizedBox(height: 10),
                            AppTextField(
                              controller: _transferRefCtrl,
                              label: AppStrings.t('رقم الحوالة / المرجع البنكي', 'Transfer Reference #'),
                              hint: AppStrings.t('مثال: TXN-889911', 'e.g. TXN-889911'),
                              prefixIcon: Icons.receipt_outlined,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              AppStrings.t('صورة سند التحويل البنكي (إلزامي) *', 'Bank Transfer Receipt Photo (Required) *'),
                              style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            _buildPhotoPickerRow(
                              bytes: _receiptBytes,
                              onCamera: () => _pickImage(source: ImageSource.camera, isReceipt: true),
                              onGallery: () => _pickImage(source: ImageSource.gallery, isReceipt: true),
                              onClear: () => setState(() {
                                _receiptBytes = null;
                                _receiptBase64 = null;
                                _receiptFilename = null;
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 3. Optional Delivery Proof Photo
                  Text(
                    AppStrings.t('صورة إثبات التسليم (اختياري)', 'Delivery Proof Photo (Optional)'),
                    style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildPhotoPickerRow(
                    bytes: _deliveryPhotoBytes,
                    onCamera: () => _pickImage(source: ImageSource.camera, isReceipt: false),
                    onGallery: () => _pickImage(source: ImageSource.gallery, isReceipt: false),
                    onClear: () => setState(() {
                      _deliveryPhotoBytes = null;
                      _deliveryPhotoBase64 = null;
                      _deliveryPhotoFilename = null;
                    }),
                  ),
                  const SizedBox(height: 14),

                  // 4. Notes
                  AppTextField(
                    controller: _notesCtrl,
                    label: AppStrings.t('ملاحظات التسليم (اختياري)', 'Delivery Notes (Optional)'),
                    maxLines: 2,
                    prefixIcon: Icons.edit_note_outlined,
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            InlineErrorBanner(
              message: _errorMessage!,
              onDismiss: () => setState(() => _errorMessage = null),
            ),
            const SizedBox(height: 10),
          ],
          AppButton(
            text: AppStrings.t('تأكيد التسليم النهائي', 'Confirm Final Delivery'),
            color: Colors.green.shade700,
            icon: Icons.check_circle_rounded,
            isLoading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoPickerRow({
    required Uint8List? bytes,
    required VoidCallback onCamera,
    required VoidCallback onGallery,
    required VoidCallback onClear,
  }) {
    if (bytes != null) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              height: 140,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.black54,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.close, size: 16, color: Colors.white),
                onPressed: onClear,
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.camera_alt_outlined, size: 18, color: AppColors.primary),
            label: Text(
              AppStrings.t('الكاميرا', 'Camera'),
              style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
            onPressed: onCamera,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.photo_library_outlined, size: 18, color: AppColors.primary),
            label: Text(
              AppStrings.t('المعرض', 'Gallery'),
              style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
            onPressed: onGallery,
          ),
        ),
      ],
    );
  }
}
