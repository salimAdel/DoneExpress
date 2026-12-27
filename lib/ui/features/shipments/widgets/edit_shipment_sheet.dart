import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/repositories/shipping_repository.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/branch_search_picker.dart';
import '../../../shared/widgets/inline_error_banner.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';

/// Quick 1-step modal for adding or updating the external merchant/carrier
/// tracking number while the shipment is still in `created` state.
class QuickTrackingSheet extends StatefulWidget {
  final ShipmentModel shipment;
  final void Function(ShipmentModel updated) onUpdated;

  const QuickTrackingSheet({
    super.key,
    required this.shipment,
    required this.onUpdated,
  });

  static Future<void> open(
    BuildContext context, {
    required ShipmentModel shipment,
    required void Function(ShipmentModel updated) onUpdated,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickTrackingSheet(
        shipment: shipment,
        onUpdated: onUpdated,
      ),
    );
  }

  @override
  State<QuickTrackingSheet> createState() => _QuickTrackingSheetState();
}

class _QuickTrackingSheetState extends State<QuickTrackingSheet> {
  late final TextEditingController _trackingCtrl;
  List<Map<String, dynamic>> _companies = [];
  int? _selectedCompanyId;
  bool _loadingCompanies = false;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _trackingCtrl = TextEditingController(
      text: widget.shipment.merchantTrackingNumber ?? '',
    );
    _selectedCompanyId = widget.shipment.internationalCompanyId;
    if (widget.shipment.isImport) {
      _loadCompanies();
    }
  }

  @override
  void dispose() {
    _trackingCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCompanies() async {
    setState(() => _loadingCompanies = true);
    try {
      final list = await context.read<MetadataRepository>().getInternationalCompanies();
      if (!mounted) return;
      setState(() {
        _companies = list;
        _loadingCompanies = false;
        if (_selectedCompanyId != null && !list.any((c) => c['id'] == _selectedCompanyId)) {
          _selectedCompanyId = null;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCompanies = false);
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) {
      setState(() => _trackingCtrl.text = text);
    }
  }

  Future<void> _scanBarcode() async {
    final scanned = await QrScannerScreen.open(
      context,
      title: AppStrings.t('مسح رقم التتبع', 'Scan Tracking Number'),
    );
    if (scanned != null && scanned.trim().isNotEmpty && mounted) {
      setState(() => _trackingCtrl.text = scanned.trim());
    }
  }

  Future<void> _submit() async {
    final tn = _trackingCtrl.text.trim();
    if (tn.isEmpty) {
      setState(() {
        _errorMessage = AppStrings.t(
          'يرجى إدخال رقم التتبع أولاً',
          'Please enter the tracking number first',
        );
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final payload = <String, dynamic>{
        'tracking_number': tn,
        if (widget.shipment.isImport && _selectedCompanyId != null)
          'international_company_id': _selectedCompanyId,
      };
      final ref = widget.shipment.name.isNotEmpty
          ? widget.shipment.name
          : widget.shipment.trackingNumber;
      final updated = await context.read<ShippingRepository>().updateShipment(ref, payload);
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onUpdated(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t('تم حفظ رقم التتبع بنجاح', 'Tracking number saved successfully'),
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
    return Container(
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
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
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.qr_code_2_rounded, color: AppColors.primary, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.shipment.hasMerchantTracking
                            ? AppStrings.t('تعديل رقم التتبع', 'Edit Tracking Number')
                            : AppStrings.t('إضافة رقم التتبع', 'Add Tracking Number'),
                        style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${AppStrings.t('البوليصة:', 'Waybill:')} ${widget.shipment.name}',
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
            const SizedBox(height: 16),
            AppTextField(
              controller: _trackingCtrl,
              label: AppStrings.t('رقم التتبع من المتجر / شركة الشحن *', 'Merchant / Carrier Tracking Number *'),
              hint: AppStrings.t('مثال: SF123456789', 'e.g. SF123456789'),
              prefixIcon: Icons.local_shipping_outlined,
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.paste_rounded, size: 18),
                    tooltip: AppStrings.t('لصق', 'Paste'),
                    onPressed: _pasteFromClipboard,
                  ),
                  IconButton(
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 18, color: AppColors.primary),
                    tooltip: AppStrings.t('مسح باركود', 'Scan Barcode'),
                    onPressed: _scanBarcode,
                  ),
                ],
              ),
            ),
            if (widget.shipment.isImport && (_loadingCompanies || _companies.isNotEmpty)) ...[
              const SizedBox(height: 12),
              if (_loadingCompanies)
                const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
              else
                DropdownButtonFormField<int?>(
                  isExpanded: true,
                  value: _selectedCompanyId,
                  decoration: InputDecoration(
                    labelText: AppStrings.t('شركة الشحن / المتجر الدولي (اختياري)', 'International Store / Carrier (Optional)'),
                    labelStyle: GoogleFonts.cairo(fontSize: 13),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(AppStrings.t('غير محدد', 'Unspecified'), style: GoogleFonts.cairo(fontSize: 13)),
                    ),
                    ..._companies.map((c) => DropdownMenuItem<int?>(
                          value: c['id'] as int?,
                          child: Text(c['name']?.toString() ?? '', style: GoogleFonts.cairo(fontSize: 13)),
                        )),
                  ],
                  onChanged: (val) => setState(() => _selectedCompanyId = val),
                ),
            ],
            const SizedBox(height: 14),
            if (_errorMessage != null) ...[
              InlineErrorBanner(
                message: _errorMessage!,
                onDismiss: () => setState(() => _errorMessage = null),
              ),
              const SizedBox(height: 14),
            ],
            AppButton(
              text: AppStrings.t('حفظ رقم التتبع', 'Save Tracking Number'),
              icon: Icons.check_circle_outline_rounded,
              isLoading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Full edit modal for updating all allowed shipment fields while the shipment
/// is still in `created` state (before receipt).
class EditShipmentSheet extends StatefulWidget {
  final ShipmentModel shipment;
  final void Function(ShipmentModel updated) onUpdated;

  const EditShipmentSheet({
    super.key,
    required this.shipment,
    required this.onUpdated,
  });

  static Future<void> open(
    BuildContext context, {
    required ShipmentModel shipment,
    required void Function(ShipmentModel updated) onUpdated,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditShipmentSheet(
        shipment: shipment,
        onUpdated: onUpdated,
      ),
    );
  }

  @override
  State<EditShipmentSheet> createState() => _EditShipmentSheetState();
}

class _EditShipmentSheetState extends State<EditShipmentSheet> {
  late final TextEditingController _trackingCtrl;
  late final TextEditingController _orderRefCtrl;
  late final TextEditingController _receiverNameCtrl;
  late final TextEditingController _receiverPhoneCtrl;
  late final TextEditingController _receiverAddressCtrl;
  late final TextEditingController _piecesCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _contentDescCtrl;
  late final TextEditingController _packageValueCtrl;
  late final TextEditingController _notesCtrl;

  List<BranchModel> _branches = [];
  List<PickupPointModel> _pickupPoints = [];
  List<PackageTypeModel> _packageTypes = [];
  List<Map<String, dynamic>> _companies = [];
  List<Map<String, dynamic>> _handlingAlerts = [];

  int? _selectedDestBranchId;
  int? _selectedPickupPointId;
  int? _selectedPackageTypeId;
  int? _selectedCompanyId;
  late Set<int> _selectedAlertIds;
  late bool _isConsolidated;
  late String _paymentMethod;
  late String _shippingCostPayer;

  bool _loadingMeta = true;
  bool _loadingPoints = false;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final s = widget.shipment;
    _trackingCtrl = TextEditingController(text: s.merchantTrackingNumber ?? '');
    _orderRefCtrl = TextEditingController(text: s.clientOrderRef ?? '');
    _receiverNameCtrl = TextEditingController(text: s.receiver?.name ?? '');
    _receiverPhoneCtrl = TextEditingController(text: s.receiver?.phone ?? '');
    _receiverAddressCtrl = TextEditingController(text: s.receiver?.address ?? '');
    _piecesCtrl = TextEditingController(text: '${s.piecesCount > 0 ? s.piecesCount : 1}');
    _weightCtrl = TextEditingController(text: '${s.weight > 0 ? s.weight : 1.0}');
    _contentDescCtrl = TextEditingController(text: s.contentDescription ?? '');
    _packageValueCtrl = TextEditingController(text: '${s.financials?.packageValue ?? 0.0}');
    _notesCtrl = TextEditingController(text: s.notes ?? '');

    _selectedDestBranchId = s.destinationBranch?.id;
    _selectedPickupPointId = s.pickupPoint?.id;
    _selectedPackageTypeId = s.package?.packageTypeId;
    _selectedCompanyId = s.internationalCompanyId;
    _selectedAlertIds = s.handlingAlerts.map((a) => a.id).where((id) => id > 0).toSet();
    _isConsolidated = s.isConsolidated;
    _paymentMethod = s.financials?.paymentMethod ?? 'prepaid';
    _shippingCostPayer = s.financials?.shippingCostPayer ?? 'receiver';

    _loadMetadata();
  }

  @override
  void dispose() {
    _trackingCtrl.dispose();
    _orderRefCtrl.dispose();
    _receiverNameCtrl.dispose();
    _receiverPhoneCtrl.dispose();
    _receiverAddressCtrl.dispose();
    _piecesCtrl.dispose();
    _weightCtrl.dispose();
    _contentDescCtrl.dispose();
    _packageValueCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMetadata() async {
    final meta = context.read<MetadataRepository>();
    try {
      final results = await Future.wait([
        meta.getBranches(),
        if (widget.shipment.isImport)
          meta.getInternationalCompanies()
        else
          Future.value(<Map<String, dynamic>>[]),
        meta.getHandlingAlerts(),
        if (!widget.shipment.isImport && !widget.shipment.isConsolidated)
          meta.getPackageTypes()
        else
          Future.value(<PackageTypeModel>[]),
      ]);
      if (!mounted) return;
      final allowedBranches = results[0] as AllowedBranchesModel;
      final originId = widget.shipment.originBranch?.id;
      final destBranches = allowedBranches.allowedDestinations
          .where((b) => originId == null || b.id != originId)
          .toList();
      final companies = results[1] as List<Map<String, dynamic>>;
      final alerts = results[2] as List<Map<String, dynamic>>;
      final pkgTypes = results[3] as List<PackageTypeModel>;

      setState(() {
        _branches = destBranches;
        _companies = companies;
        _handlingAlerts = alerts;
        _packageTypes = pkgTypes;
        if (_selectedDestBranchId != null &&
            !destBranches.any((b) => b.id == _selectedDestBranchId)) {
          _selectedDestBranchId = destBranches.isNotEmpty ? destBranches.first.id : null;
        }
        if (_selectedCompanyId != null &&
            !companies.any((c) => c['id'] == _selectedCompanyId)) {
          _selectedCompanyId = null;
        }
        if (_selectedPackageTypeId != null &&
            !pkgTypes.any((p) => p.id == _selectedPackageTypeId)) {
          _selectedPackageTypeId = null;
        }
        _loadingMeta = false;
      });

      if (_selectedDestBranchId != null) {
        await _loadPickupPoints(_selectedDestBranchId!);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMeta = false);
    }
  }

  Future<void> _loadPickupPoints(int branchId) async {
    setState(() => _loadingPoints = true);
    try {
      final pts = await context.read<MetadataRepository>().getPickupPoints(branchId: branchId);
      if (!mounted) return;
      setState(() {
        _pickupPoints = pts;
        if (_selectedPickupPointId != null &&
            !pts.any((p) => p.id == _selectedPickupPointId)) {
          _selectedPickupPointId = pts.isNotEmpty ? pts.first.id : null;
        }
        _loadingPoints = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPoints = false);
    }
  }

  Future<void> _submit() async {
    final s = widget.shipment;
    final rName = _receiverNameCtrl.text.trim();
    final rPhone = _receiverPhoneCtrl.text.trim();
    final orderRef = _orderRefCtrl.text.trim();
    final pieces = int.tryParse(_piecesCtrl.text.trim()) ?? 0;

    if (s.isImport && orderRef.isEmpty) {
      setState(() => _errorMessage = AppStrings.t('مرجع الطلب مطلوب لشحنات الاستيراد', 'Order reference is required for import shipments'));
      return;
    }
    if (rName.isEmpty || rPhone.isEmpty) {
      setState(() => _errorMessage = AppStrings.t('يرجى إدخال اسم ورقم هاتف المستلم', 'Please enter receiver name and phone'));
      return;
    }
    if (pieces < 1) {
      setState(() => _errorMessage = AppStrings.t('عدد القطع يجب أن يكون 1 على الأقل', 'Pieces count must be at least 1'));
      return;
    }
    if (!s.isImport && !s.isConsolidated) {
      final weight = double.tryParse(_weightCtrl.text.trim()) ?? 0.0;
      if (weight <= 0) {
        setState(() => _errorMessage = AppStrings.t('الوزن يجب أن يكون أكبر من الصفر', 'Weight must be greater than 0'));
        return;
      }
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final payload = <String, dynamic>{
        'tracking_number': _trackingCtrl.text.trim(),
        if (orderRef.isNotEmpty || s.isImport) 'order_ref': orderRef,
        if (_selectedDestBranchId != null) 'destination_branch_id': _selectedDestBranchId,
        'pickup_point_id': _selectedPickupPointId,
        'delivery_method': _selectedPickupPointId != null ? 'pickup_point' : 'home_delivery',
        'receiver': {
          'name': rName,
          'phone': rPhone,
          'address': _receiverAddressCtrl.text.trim(),
        },
        'pieces_count': pieces,
        'content_description': _contentDescCtrl.text.trim(),
        'notes': _notesCtrl.text.trim(),
        'handling_alert_ids': _selectedAlertIds.toList(),
      };

      if (s.isImport) {
        payload['international_company_id'] = _selectedCompanyId;
        if (s.consolidatedShipmentId == null) {
          payload['is_consolidated'] = _isConsolidated;
        }
      } else if (!s.isConsolidated) {
        if (_selectedPackageTypeId != null) {
          payload['package_type_id'] = _selectedPackageTypeId;
        }
        payload['weight'] = double.tryParse(_weightCtrl.text.trim()) ?? s.weight;
        payload['payment_method'] = _paymentMethod;
        payload['shipping_cost_payer'] = _shippingCostPayer;
        payload['package_value'] = double.tryParse(_packageValueCtrl.text.trim()) ?? 0.0;
      }

      final ref = s.name.isNotEmpty ? s.name : s.trackingNumber;
      final updated = await context.read<ShippingRepository>().updateShipment(ref, payload);
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onUpdated(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t('تم تحديث بيانات الشحنة بنجاح', 'Shipment updated successfully'),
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
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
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
              const Icon(Icons.edit_note_rounded, color: AppColors.primary, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.t('تعديل بيانات الشحنة', 'Edit Shipment Details'),
                      style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${s.name}${s.isImport ? ' • ${AppStrings.t('استيراد', 'Import')}' : ''}',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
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
            child: _loadingMeta
                ? const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Tracking number & Order Ref
                        AppTextField(
                          controller: _trackingCtrl,
                          label: AppStrings.t('رقم التتبع (من المتجر / الناقل)', 'Tracking Number (Merchant / Carrier)'),
                          hint: AppStrings.t('أدخل رقم التتبع...', 'Enter tracking number...'),
                          prefixIcon: Icons.qr_code_2_rounded,
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18, color: AppColors.primary),
                            onPressed: () async {
                              final scanned = await QrScannerScreen.open(
                                context,
                                title: AppStrings.t('مسح رقم التتبع', 'Scan Tracking Number'),
                              );
                              if (scanned != null && scanned.trim().isNotEmpty && mounted) {
                                setState(() => _trackingCtrl.text = scanned.trim());
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _orderRefCtrl,
                          label: s.isImport
                              ? AppStrings.t('رقم مرجع الطلب *', 'Order Reference *')
                              : AppStrings.t('مرجع الطلب (اختياري)', 'Order Reference (Optional)'),
                          prefixIcon: Icons.tag_rounded,
                        ),

                        if (s.isImport && _companies.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int?>(
                            isExpanded: true,
                            value: _selectedCompanyId,
                            decoration: InputDecoration(
                              labelText: AppStrings.t('شركة الشحن / المتجر الدولي', 'International Store / Carrier'),
                              labelStyle: GoogleFonts.cairo(fontSize: 13),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            items: [
                              DropdownMenuItem<int?>(
                                value: null,
                                child: Text(AppStrings.t('غير محدد', 'Unspecified'), style: GoogleFonts.cairo(fontSize: 13)),
                              ),
                              ..._companies.map((c) => DropdownMenuItem<int?>(
                                    value: c['id'] as int?,
                                    child: Text(c['name']?.toString() ?? '', style: GoogleFonts.cairo(fontSize: 13)),
                                  )),
                            ],
                            onChanged: (val) => setState(() => _selectedCompanyId = val),
                          ),
                        ],

                        if (s.isImport && s.consolidatedShipmentId == null) ...[
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              AppStrings.t('شحنة تجميعية', 'Consolidated Shipment'),
                              style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                            value: _isConsolidated,
                            activeColor: AppColors.primary,
                            onChanged: (val) => setState(() => _isConsolidated = val),
                          ),
                        ],

                        const Divider(height: 24),

                        // Destination branch & pickup point
                        if (_branches.isNotEmpty) ...[
                          BranchSearchField(
                            label: AppStrings.t('فرع الوجهة', 'Destination Branch'),
                            branches: _branches,
                            selectedBranchId: _selectedDestBranchId,
                            hint: AppStrings.t('اختر فرع الوجهة', 'Select Destination Branch'),
                            onSelected: (b) {
                              if (b == null) return;
                              setState(() {
                                _selectedDestBranchId = b.id;
                                _selectedPickupPointId = null;
                              });
                              _loadPickupPoints(b.id);
                            },
                          ),
                          const SizedBox(height: 12),
                        ],

                        if (_loadingPoints)
                          const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
                        else if (_pickupPoints.isNotEmpty) ...[
                          DropdownButtonFormField<int?>(
                            isExpanded: true,
                            value: _pickupPoints.any((p) => p.id == _selectedPickupPointId)
                                ? _selectedPickupPointId
                                : null,
                            decoration: InputDecoration(
                              labelText: AppStrings.t('نقطة الاستلام', 'Pickup Point'),
                              labelStyle: GoogleFonts.cairo(fontSize: 13),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            items: [
                              if (!s.isImport)
                                DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text(AppStrings.t('توصيل للعنوان (بدون نقطة استلام)', 'Home Delivery'), style: GoogleFonts.cairo(fontSize: 13)),
                                ),
                              ..._pickupPoints.map((p) => DropdownMenuItem<int?>(
                                    value: p.id,
                                    child: Text(p.name, style: GoogleFonts.cairo(fontSize: 13)),
                                  )),
                            ],
                            onChanged: (val) => setState(() => _selectedPickupPointId = val),
                          ),
                          const SizedBox(height: 12),
                        ],

                        const Divider(height: 24),

                        // Receiver Info
                        AppTextField(
                          controller: _receiverNameCtrl,
                          label: AppStrings.t('اسم المستلم *', 'Receiver Name *'),
                          prefixIcon: Icons.person_outline_rounded,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _receiverPhoneCtrl,
                          label: AppStrings.t('رقم هاتف المستلم *', 'Receiver Phone *'),
                          keyboardType: TextInputType.phone,
                          prefixIcon: Icons.phone_outlined,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _receiverAddressCtrl,
                          label: AppStrings.t('عنوان المستلم', 'Receiver Address'),
                          prefixIcon: Icons.location_on_outlined,
                        ),

                        const Divider(height: 24),

                        // Package specs
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: _piecesCtrl,
                                label: AppStrings.t('عدد القطع *', 'Pieces *'),
                                keyboardType: TextInputType.number,
                                prefixIcon: Icons.inventory_2_outlined,
                              ),
                            ),
                            if (!s.isImport && !s.isConsolidated) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: AppTextField(
                                  controller: _weightCtrl,
                                  label: AppStrings.t('الوزن (كجم) *', 'Weight (kg) *'),
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  prefixIcon: Icons.scale_outlined,
                                ),
                              ),
                            ],
                          ],
                        ),

                        if (!s.isImport && !s.isConsolidated) ...[
                          if (_packageTypes.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int?>(
                              isExpanded: true,
                              value: _selectedPackageTypeId,
                              decoration: InputDecoration(
                                labelText: AppStrings.t('نوع البكج / الطرد', 'Package Type'),
                                labelStyle: GoogleFonts.cairo(fontSize: 13),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              items: _packageTypes
                                  .map((pt) => DropdownMenuItem<int?>(
                                        value: pt.id,
                                        child: Text(pt.name, style: GoogleFonts.cairo(fontSize: 13)),
                                      ))
                                  .toList(),
                              onChanged: (val) => setState(() => _selectedPackageTypeId = val),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Text(
                            AppStrings.t('طريقة دفع قيمة البضاعة', 'Goods Payment Method'),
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
                                      AppStrings.t('مدفوعة مسبقاً', 'Prepaid'),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _paymentMethod == 'prepaid'
                                            ? Colors.white
                                            : (isDark ? AppColors.darkText : AppColors.lightText),
                                      ),
                                    ),
                                  ),
                                  selected: _paymentMethod == 'prepaid',
                                  selectedColor: AppColors.primary,
                                  checkmarkColor: Colors.white,
                                  onSelected: (_) => setState(() => _paymentMethod = 'prepaid'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ChoiceChip(
                                  label: SizedBox(
                                    width: double.infinity,
                                    child: Text(
                                      AppStrings.t('دفع عند الاستلام (COD)', 'COD'),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _paymentMethod == 'cod'
                                            ? Colors.white
                                            : (isDark ? AppColors.darkText : AppColors.lightText),
                                      ),
                                    ),
                                  ),
                                  selected: _paymentMethod == 'cod',
                                  selectedColor: AppColors.primary,
                                  checkmarkColor: Colors.white,
                                  onSelected: (_) => setState(() => _paymentMethod = 'cod'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppStrings.t('دافع تكلفة الشحن', 'Shipping Cost Payer'),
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
                                      AppStrings.t('على المستلم', 'Receiver'),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _shippingCostPayer == 'receiver'
                                            ? Colors.white
                                            : (isDark ? AppColors.darkText : AppColors.lightText),
                                      ),
                                    ),
                                  ),
                                  selected: _shippingCostPayer == 'receiver',
                                  selectedColor: AppColors.primary,
                                  checkmarkColor: Colors.white,
                                  onSelected: (_) => setState(() => _shippingCostPayer = 'receiver'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ChoiceChip(
                                  label: SizedBox(
                                    width: double.infinity,
                                    child: Text(
                                      AppStrings.t('على المتجر (المرسل)', 'Sender'),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _shippingCostPayer == 'sender'
                                            ? Colors.white
                                            : (isDark ? AppColors.darkText : AppColors.lightText),
                                      ),
                                    ),
                                  ),
                                  selected: _shippingCostPayer == 'sender',
                                  selectedColor: AppColors.primary,
                                  checkmarkColor: Colors.white,
                                  onSelected: (_) => setState(() => _shippingCostPayer = 'sender'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _packageValueCtrl,
                            label: AppStrings.t('قيمة البضاعة (SAR)', 'Goods Value (SAR)'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            prefixIcon: Icons.attach_money_rounded,
                          ),
                        ],

                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _contentDescCtrl,
                          label: AppStrings.t('وصف المحتوى', 'Content Description'),
                          prefixIcon: Icons.description_outlined,
                        ),

                        if (_handlingAlerts.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            AppStrings.t('تنبيهات المناولة الخاصة', 'Special Handling Alerts'),
                            style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: _handlingAlerts.map((a) {
                              final id = a['id'] as int? ?? 0;
                              final label = a['name']?.toString() ?? '';
                              final selected = _selectedAlertIds.contains(id);
                              return FilterChip(
                                label: Text(
                                  label,
                                  style: GoogleFonts.cairo(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? Colors.white
                                        : (isDark ? AppColors.darkText : AppColors.lightText),
                                  ),
                                ),
                                selected: selected,
                                selectedColor: AppColors.primary,
                                checkmarkColor: Colors.white,
                                onSelected: (val) {
                                  setState(() {
                                    if (val) {
                                      _selectedAlertIds.add(id);
                                    } else {
                                      _selectedAlertIds.remove(id);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],

                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _notesCtrl,
                          label: AppStrings.t('ملاحظات (اختياري)', 'Notes (Optional)'),
                          maxLines: 2,
                          prefixIcon: Icons.notes_rounded,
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
            text: AppStrings.t('حفظ التعديلات', 'Save Changes'),
            icon: Icons.save_rounded,
            isLoading: _submitting,
            onPressed: (_submitting || _loadingMeta) ? null : _submit,
          ),
        ],
      ),
    );
  }
}
