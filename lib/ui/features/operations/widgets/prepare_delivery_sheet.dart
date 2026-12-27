import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/repositories/operations_repository.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/inline_error_banner.dart';
import '../../auth/cubits/auth_cubit.dart';

/// Unified bottom sheet for preparing a warehouse shipment for delivery via
/// any of the 3 backend delivery methods:
///   1. `pickup_point`  (requires pickup_point_id + shelf_id)
///   2. `home_delivery` (assigns courier_id, no shelf required)
///   3. `third_party`   (assigns third_party_partner_id + external tracking number)
class PrepareDeliverySheet extends StatefulWidget {
  final ShipmentModel shipment;
  final int branchId;
  final VoidCallback onSuccess;

  const PrepareDeliverySheet({
    super.key,
    required this.shipment,
    required this.branchId,
    required this.onSuccess,
  });

  static Future<void> open(
    BuildContext context, {
    required ShipmentModel shipment,
    required VoidCallback onSuccess,
  }) {
    final authUser = context.read<AuthViewModel>().user;
    final branchId = shipment.currentBranch?.id ??
        shipment.destinationBranch?.id ??
        authUser?.activeBranch?.id ??
        authUser?.partner?.branchId ??
        0;
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PrepareDeliverySheet(
        shipment: shipment,
        branchId: branchId,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  State<PrepareDeliverySheet> createState() => _PrepareDeliverySheetState();
}

class _PrepareDeliverySheetState extends State<PrepareDeliverySheet> {
  late String _method;

  // Pickup point & shelf state
  List<Map<String, dynamic>> _pickupPoints = [];
  List<Map<String, dynamic>> _shelves = [];
  int? _selectedPickupPointId;
  int? _selectedShelfId;
  bool _loadingPoints = false;
  bool _loadingShelves = false;

  // Courier state
  List<Map<String, dynamic>> _couriers = [];
  int? _selectedCourierId;
  bool _loadingCouriers = false;

  // 3PL carrier state
  List<Map<String, dynamic>> _carriers = [];
  int? _selectedCarrierId;
  bool _loadingCarriers = false;
  final _externalTrackingCtrl = TextEditingController();

  final _notesCtrl = TextEditingController();
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final canShelves = context.read<AuthViewModel>().user?.permissions.canManageShelves == true;
    final dm = widget.shipment.deliveryMethod;
    if (dm == 'home_delivery') {
      _method = 'home_delivery';
    } else if (dm == 'third_party') {
      _method = 'third_party';
    } else if (canShelves) {
      _method = 'pickup_point';
    } else {
      _method = 'home_delivery';
    }
    _selectedPickupPointId = widget.shipment.pickupPoint?.id;
    _selectedShelfId = widget.shipment.shelf?.id;
    _selectedCourierId = widget.shipment.couriers?.deliveryCourier?.id;
    _selectedCarrierId = widget.shipment.thirdPartyPartner?.id;
    if (widget.shipment.thirdPartyTrackingNumber != null &&
        widget.shipment.thirdPartyTrackingNumber!.isNotEmpty) {
      _externalTrackingCtrl.text = widget.shipment.thirdPartyTrackingNumber!;
    }
    _loadDataForMethod(_method);
  }

  @override
  void dispose() {
    _externalTrackingCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDataForMethod(String method) async {
    final repo = context.read<OperationsRepository>();
    if (method == 'pickup_point' && _pickupPoints.isEmpty) {
      setState(() => _loadingPoints = true);
      final pts = await repo.getOpsPickupPoints(branchId: widget.branchId);
      if (!mounted) return;
      setState(() {
        _pickupPoints = pts;
        _loadingPoints = false;
        if (_selectedPickupPointId != null &&
            !pts.any((p) => p['id'] == _selectedPickupPointId)) {
          _selectedPickupPointId = null;
          _selectedShelfId = null;
        }
      });
      if (_selectedPickupPointId != null) {
        _loadShelves(_selectedPickupPointId!);
      }
    } else if (method == 'home_delivery' && _couriers.isEmpty) {
      setState(() => _loadingCouriers = true);
      final list = await repo.getOpsCouriers(branchId: widget.branchId);
      if (!mounted) return;
      setState(() {
        _couriers = list;
        _loadingCouriers = false;
        if (_selectedCourierId != null &&
            !list.any((c) => c['id'] == _selectedCourierId)) {
          _selectedCourierId = null;
        }
      });
    } else if (method == 'third_party' && _carriers.isEmpty) {
      setState(() => _loadingCarriers = true);
      final list = await repo.getThirdPartyCarriers();
      if (!mounted) return;
      setState(() {
        _carriers = list;
        _loadingCarriers = false;
        if (_selectedCarrierId != null &&
            !list.any((c) => c['id'] == _selectedCarrierId)) {
          _selectedCarrierId = null;
        }
      });
    }
  }

  Future<void> _loadShelves(int ppId) async {
    setState(() {
      _loadingShelves = true;
      _shelves = [];
    });
    final repo = context.read<OperationsRepository>();
    final shelves = await repo.getOpsShelves(pickupPointId: ppId);
    if (!mounted) return;
    setState(() {
      _shelves = shelves;
      _loadingShelves = false;
      if (_selectedShelfId != null &&
          !shelves.any((s) => s['id'] == _selectedShelfId)) {
        _selectedShelfId = null;
      }
    });
  }

  Future<void> _submit() async {
    final repo = context.read<OperationsRepository>();
    final ref = widget.shipment.trackingNumber.isNotEmpty
        ? widget.shipment.trackingNumber
        : widget.shipment.name;

    if (_method == 'pickup_point') {
      if (_selectedPickupPointId == null || _selectedShelfId == null) {
        setState(() {
          _errorMessage = AppStrings.t(
            'يرجى اختيار نقطة الاستلام والرف التابع لها',
            'Please select a pickup point and its shelf',
          );
        });
        return;
      }
    } else if (_method == 'home_delivery') {
      if (_selectedCourierId == null) {
        setState(() {
          _errorMessage = AppStrings.t(
            'يرجى اختيار مندوب التوصيل',
            'Please select a delivery courier',
          );
        });
        return;
      }
    } else if (_method == 'third_party') {
      if (_selectedCarrierId == null) {
        setState(() {
          _errorMessage = AppStrings.t(
            'يرجى اختيار شركة الشحن الخارجية',
            'Please select a third-party carrier',
          );
        });
        return;
      }
      if (_externalTrackingCtrl.text.trim().isEmpty) {
        setState(() {
          _errorMessage = AppStrings.t(
            'يرجى إدخال رقم التتبع الخارجي لدى شركة الشحن',
            'Please enter the external tracking number',
          );
        });
        return;
      }
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      String successMsg;
      if (_method == 'pickup_point') {
        await repo.assignPickupPointAndShelf(
          shipmentIdOrTracking: ref,
          pickupPointId: _selectedPickupPointId!,
          shelfId: _selectedShelfId!,
          notes: _notesCtrl.text,
        );
        successMsg = AppStrings.t(
          'تم إسناد الشحنة لنقطة الاستلام والرف وتحويلها إلى جاهزة للاستلام',
          'Shipment assigned to pickup point & shelf and marked ready for pickup',
        );
      } else if (_method == 'home_delivery') {
        await repo.assignCourier(
          shipmentIdOrTracking: ref,
          courierId: _selectedCourierId!,
          notes: _notesCtrl.text,
        );
        successMsg = AppStrings.t(
          'تم تعيين المندوب وتجهيز الشحنة للتوصيل بنجاح',
          'Courier assigned and shipment ready for delivery',
        );
      } else {
        await repo.handoverThirdParty(
          shipmentIdOrTracking: ref,
          thirdPartyPartnerId: _selectedCarrierId!,
          thirdPartyTrackingNumber: _externalTrackingCtrl.text.trim(),
          notes: _notesCtrl.text,
        );
        successMsg = AppStrings.t(
          'تم تسليم الشحنة لشركة الشحن الخارجية بنجاح',
          'Shipment handed over to third-party carrier',
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onSuccess();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMsg, style: GoogleFonts.cairo()),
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
    final canShelves = context.watch<AuthViewModel>().user?.permissions.canManageShelves == true;

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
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
            Text(
              AppStrings.t('تجهيز الشحنة للتسليم', 'Prepare Shipment for Delivery'),
              style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              '${AppStrings.t('الشحنة:', 'Shipment:')} ${widget.shipment.trackingNumber}',
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),

            // 3 Delivery Method Selector Chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canShelves)
                  _buildMethodChip(
                    value: 'pickup_point',
                    label: AppStrings.t('نقطة استلام ورف', 'Pickup & Shelf'),
                    icon: Icons.store_mall_directory_outlined,
                    isDark: isDark,
                  ),
                _buildMethodChip(
                  value: 'home_delivery',
                  label: AppStrings.t('مندوب توصيل', 'Courier'),
                  icon: Icons.delivery_dining_outlined,
                  isDark: isDark,
                ),
                _buildMethodChip(
                  value: 'third_party',
                  label: AppStrings.t('شركة شحن أخرى', '3PL Carrier'),
                  icon: Icons.local_shipping_outlined,
                  isDark: isDark,
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_method == 'pickup_point') ..._buildPickupPointFields(),
            if (_method == 'home_delivery') ..._buildCourierFields(),
            if (_method == 'third_party') ..._buildThirdPartyFields(),

            const SizedBox(height: 12),
            AppTextField(
              controller: _notesCtrl,
              label: AppStrings.t('ملاحظات (اختياري)', 'Notes (Optional)'),
              hint: AppStrings.t('ملاحظة إضافية...', 'Additional note...'),
            ),
            const SizedBox(height: 14),

            if (_errorMessage != null) ...[
              InlineErrorBanner(
                message: _errorMessage!,
                onDismiss: () => setState(() => _errorMessage = null),
              ),
              const SizedBox(height: 14),
            ],

            AppButton(
              text: _method == 'pickup_point'
                  ? AppStrings.t('تأكيد التسكين وجاهزية الاستلام', 'Confirm Shelf & Ready for Pickup')
                  : _method == 'home_delivery'
                      ? AppStrings.t('تعيين المندوب وتجهيز التوصيل', 'Assign Courier & Ready')
                      : AppStrings.t('تأكيد التسليم لشركة الشحن', 'Confirm Handover to 3PL'),
              isLoading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodChip({
    required String value,
    required String label,
    required IconData icon,
    required bool isDark,
  }) {
    final selected = _method == value;
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? Colors.white : AppColors.primary,
      ),
      label: Text(
        label,
        style: GoogleFonts.cairo(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : (isDark ? Colors.white : const Color(0xFF0F172A)),
        ),
      ),
      selectedColor: AppColors.primary,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightBackground,
      onSelected: (_) {
        if (_method == value) return;
        setState(() {
          _method = value;
          _errorMessage = null;
        });
        _loadDataForMethod(value);
      },
    );
  }

  List<Widget> _buildPickupPointFields() {
    return [
      if (_loadingPoints)
        const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
      else
        DropdownButtonFormField<int>(
          isExpanded: true,
          value: _selectedPickupPointId,
          decoration: InputDecoration(
            labelText: AppStrings.t('نقطة الاستلام *', 'Pickup Point *'),
            labelStyle: GoogleFonts.cairo(fontSize: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items: _pickupPoints
              .map((p) => DropdownMenuItem<int>(
                    value: p['id'] as int?,
                    child: Text(p['name']?.toString() ?? '', style: GoogleFonts.cairo(fontSize: 14)),
                  ))
              .toList(),
          onChanged: (val) {
            setState(() {
              _selectedPickupPointId = val;
              _selectedShelfId = null;
            });
            if (val != null) _loadShelves(val);
          },
        ),
      const SizedBox(height: 12),
      if (_loadingShelves)
        const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
      else if (_selectedPickupPointId != null)
        DropdownButtonFormField<int>(
          isExpanded: true,
          value: _selectedShelfId,
          decoration: InputDecoration(
            labelText: AppStrings.t('الرف (إلزامي) *', 'Shelf (Required) *'),
            labelStyle: GoogleFonts.cairo(fontSize: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items: _shelves
              .map((s) => DropdownMenuItem<int>(
                    value: s['id'] as int?,
                    child: Text(
                      '${s['name'] ?? s['code'] ?? s['shelf_number'] ?? ''}',
                      style: GoogleFonts.cairo(fontSize: 14),
                    ),
                  ))
              .toList(),
          onChanged: (val) => setState(() => _selectedShelfId = val),
        ),
    ];
  }

  List<Widget> _buildCourierFields() {
    final user = context.read<AuthViewModel>().user;
    final myPartnerId = user?.partner?.id;
    final canSelfAssign =
        user?.canActAsCourier == true && myPartnerId != null && myPartnerId > 0;
    final isAssignedToMe = canSelfAssign && _selectedCourierId == myPartnerId;

    // Ensure the current hybrid employee-courier exists in the dropdown list if selected
    final dropdownCouriers = List<Map<String, dynamic>>.from(_couriers);
    if (canSelfAssign && !dropdownCouriers.any((c) => c['id'] == myPartnerId)) {
      dropdownCouriers.insert(0, {
        'id': myPartnerId,
        'name': user!.partner?.name.isNotEmpty == true ? user.partner!.name : user.name,
        'phone': user.partner?.phone ?? user.phone ?? '',
        'is_employee_courier': true,
      });
    }

    return [
      if (canSelfAssign) ...[
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _selectedCourierId = myPartnerId),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isAssignedToMe
                  ? Colors.green.withValues(alpha: 0.14)
                  : AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isAssignedToMe
                    ? Colors.green.shade600
                    : AppColors.primary.withValues(alpha: 0.4),
                width: isAssignedToMe ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isAssignedToMe ? Icons.check_circle_rounded : Icons.person_pin_circle_outlined,
                  color: isAssignedToMe ? Colors.green.shade700 : AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAssignedToMe
                        ? AppStrings.t('تم اختيارك كمندوب التوصيل لهذه الشحنة ✓', 'Selected: Assign to myself ✓')
                        : AppStrings.t('إسناد الشحنة لي (أنا المندوب)', 'Assign Shipment to Myself (Me as Courier)'),
                    style: GoogleFonts.cairo(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: isAssignedToMe ? Colors.green.shade800 : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
      if (_loadingCouriers)
        const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
      else if (dropdownCouriers.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            AppStrings.t('لا يوجد مناديب متاحون في هذا الفرع حالياً', 'No couriers available in this branch'),
            style: GoogleFonts.cairo(fontSize: 13, color: Colors.orange.shade800),
          ),
        )
      else
        DropdownButtonFormField<int>(
          isExpanded: true,
          value: dropdownCouriers.any((c) => c['id'] == _selectedCourierId)
              ? _selectedCourierId
              : null,
          decoration: InputDecoration(
            labelText: AppStrings.t('مندوب التوصيل *', 'Delivery Courier *'),
            labelStyle: GoogleFonts.cairo(fontSize: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items: dropdownCouriers
              .map((c) {
                final isMe = canSelfAssign && c['id'] == myPartnerId;
                final baseName = '${c['name'] ?? ''}${isMe ? ' (${AppStrings.t('أنا', 'Me')})' : ''}';
                final phone = c['phone']?.toString() ?? '';
                return DropdownMenuItem<int>(
                  value: c['id'] as int?,
                  child: Text(
                    phone.isNotEmpty ? '$baseName ($phone)' : baseName,
                    style: GoogleFonts.cairo(fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              })
              .toList(),
          onChanged: (val) => setState(() => _selectedCourierId = val),
        ),
    ];
  }

  List<Widget> _buildThirdPartyFields() {
    return [
      if (_loadingCarriers)
        const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
      else if (_carriers.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            AppStrings.t('لا توجد شركات شحن خارجية مفعّلة في النظام', 'No active third-party carriers found'),
            style: GoogleFonts.cairo(fontSize: 13, color: Colors.orange.shade800),
          ),
        )
      else
        DropdownButtonFormField<int>(
          isExpanded: true,
          value: _selectedCarrierId,
          decoration: InputDecoration(
            labelText: AppStrings.t('شركة الشحن الخارجية (3PL) *', 'Third-Party Carrier (3PL) *'),
            labelStyle: GoogleFonts.cairo(fontSize: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items: _carriers
              .map((c) => DropdownMenuItem<int>(
                    value: c['id'] as int?,
                    child: Text('${c['name'] ?? ''}', style: GoogleFonts.cairo(fontSize: 14)),
                  ))
              .toList(),
          onChanged: (val) => setState(() => _selectedCarrierId = val),
        ),
      const SizedBox(height: 12),
      AppTextField(
        controller: _externalTrackingCtrl,
        label: AppStrings.t('رقم التتبع الخارجي *', 'External Tracking Number *'),
        hint: AppStrings.t('مثال: EXT-998877', 'e.g. EXT-998877'),
        prefixIcon: Icons.confirmation_number_outlined,
      ),
    ];
  }
}
