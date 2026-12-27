import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/branch_search_picker.dart';
import '../../../shared/widgets/return_badge.dart';
import '../../../shared/widgets/shelf_location_badge.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../view_models/delivery_view_model.dart';
import '../widgets/final_delivery_sheet.dart';
import 'courier_deliveries_view.dart';

class BranchDeliveryView extends StatefulWidget {
  const BranchDeliveryView({super.key});

  @override
  State<BranchDeliveryView> createState() => _BranchDeliveryViewState();
}

class _BranchDeliveryViewState extends State<BranchDeliveryView> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  int _deliveryModeTab = 0; // 0 = Branch Handover, 1 = My Assigned Deliveries (Hybrid Employee-Courier)

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthViewModel>().user;
      final canSelectBranch = (user?.isHq ?? false) ||
          (user?.permissions.canViewAllBranches ?? false) ||
          ((user?.allowedBranches.length ?? 0) > 1);
      final defaultBranchId = user?.activeBranch?.id ?? user?.partner?.branchId;
      context.read<DeliveryViewModel>().initializeReadyList(
            canSelectBranch: canSelectBranch,
            defaultBranchId: defaultBranchId,
            allowedBranches: user?.allowedBranches ?? const [],
          );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onSearch() {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) {
      context.read<DeliveryViewModel>().findShipmentForDelivery(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<DeliveryViewModel>();
    final user = context.watch<AuthViewModel>().user;
    final isHybridCourier = user?.isBranchEmployee == true && user?.canActAsCourier == true;
    final s = vm.shipment;
    final canDeliver = s != null && (user?.canDeliverShipment(s) == true);
    final codAmount = (s?.isReturn == true) ? 0.0 : (s?.financials?.codAmount ?? 0.0);
    final codFee = (s?.isReturn == true) ? 0.0 : (s?.financials?.codFee ?? 0.0);
    final hasCod = codAmount > 0;

    return Scaffold(
      body: Column(
        children: [
          if (isHybridCourier)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _deliveryModeTab = 0),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: _deliveryModeTab == 0 ? AppColors.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            AppStrings.t('تسليم شحنات الفرع', 'Branch Handover'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: _deliveryModeTab == 0 ? FontWeight.w800 : FontWeight.w600,
                              color: _deliveryModeTab == 0
                                  ? Colors.white
                                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _deliveryModeTab = 1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: _deliveryModeTab == 1 ? AppColors.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            AppStrings.t('شحناتي للتوصيل (كمندوب)', 'My Deliveries'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: _deliveryModeTab == 1 ? FontWeight.w800 : FontWeight.w600,
                              color: _deliveryModeTab == 1
                                  ? Colors.white
                                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: (isHybridCourier && _deliveryModeTab == 1)
                ? const CourierDeliveriesView(assignedToMe: true)
                : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Search Input
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.deliverHandover,
                    style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    hint: AppStrings.t('امسح أو أدخل رقم الشحنة لتسليمها...', 'Scan or enter tracking number to deliver...'),
                    controller: _searchController,
                    prefixIcon: Icons.qr_code_scanner,
                    onPrefixIconTap: () async {
                      final scanned = await QrScannerScreen.open(context, title: AppStrings.t('مسح باركود الشحنة للتسليم', 'Scan Shipment Barcode for Delivery'));
                      if (scanned != null && scanned.isNotEmpty) {
                        _searchController.text = scanned;
                        _onSearch();
                      }
                    },
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: _onSearch,
                    ),
                    onSubmitted: (_) => _onSearch(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (vm.state.canSelectBranch && vm.state.branches.isNotEmpty) ...[
              BranchSearchField(
                label: AppStrings.t('الفرع', 'Branch'),
                branches: vm.state.branches,
                selectedBranchId: vm.state.selectedBranchId,
                hint: AppStrings.t('اختر الفرع', 'Select Branch'),
                onSelected: (b) => vm.setBranchFilter(b?.id),
              ),
              const SizedBox(height: 10),
            ],
            if (vm.state.pickupPoints.isNotEmpty) ...[
              DropdownButtonFormField<int?>(
                value: vm.state.pickupPoints.any((p) => p['id'] == vm.state.selectedPickupPointId)
                    ? vm.state.selectedPickupPointId
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppStrings.t('تصفية حسب نقطة الاستلام', 'Filter by Pickup Point'),
                  labelStyle: GoogleFonts.cairo(fontSize: 13),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(AppStrings.t('كل نقاط الاستلام', 'All Pickup Points'), style: GoogleFonts.cairo(fontSize: 13)),
                  ),
                  ...vm.state.pickupPoints.map((p) => DropdownMenuItem<int?>(
                        value: p['id'] as int?,
                        child: Text(p['name']?.toString() ?? '', style: GoogleFonts.cairo(fontSize: 13)),
                      )),
                ],
                onChanged: (val) => vm.setPickupPointFilter(val),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 4),

            if (vm.isLoading)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (vm.errorMessage != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    vm.errorMessage!,
                    style: GoogleFonts.cairo(color: AppColors.error, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else if (s != null) ...[
              // Shipment Handover Card
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                s.trackingNumber,
                                style: GoogleFonts.cairo(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primary,
                                ),
                              ),
                              if (s.isReturn) const ReturnBadge(compact: true),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(status: s.status, label: s.statusLabel),
                      ],
                    ),
                    if (s.shelf != null && s.shelf!.name.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ShelfLocationBadge(
                        shelf: s.shelf,
                        pickupPointName: s.pickupPoint?.name ?? s.pickupPointName,
                      ),
                    ],
                    const Divider(height: 20),

                    // Receiver Info
                    Text(
                      AppStrings.t('بيانات المستلم', 'Receiver Details'),
                      style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.person, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(s.receiver?.name ?? AppStrings.t('غير محدد', 'Unspecified'), style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    if (s.receiver?.phone != null && s.receiver!.phone.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.phone, size: 16, color: Colors.grey),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(s.receiver!.phone, style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey)),
                          ),
                        ],
                      ),
                    ],

                    const Divider(height: 20),

                    // COD Collection Section
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: hasCod
                            ? (isDark ? const Color(0xFF3B1E1E) : const Color(0xFFFEF2F2))
                            : (isDark ? const Color(0xFF1E3A2F) : const Color(0xFFF0FDF4)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasCod ? Colors.red.shade300 : Colors.green.shade300,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  hasCod
                                      ? AppStrings.t('المبلغ الإجمالي المطلوب تحصيله (COD)', 'Total Amount to Collect (COD)')
                                      : AppStrings.t('حالة الدفع', 'Payment Status'),
                                  style: GoogleFonts.cairo(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: hasCod ? Colors.red.shade700 : Colors.green.shade700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  hasCod
                                      ? '${codAmount.toStringAsFixed(2)} ${s.financials?.currency ?? AppStrings.sar}'
                                      : AppStrings.t('مدفوعة بالكامل — لا يوجد تحصيل', 'Fully Paid — No Collection'),
                                  textAlign: TextAlign.end,
                                  style: GoogleFonts.cairo(
                                    fontSize: hasCod ? 15 : 12,
                                    fontWeight: FontWeight.w900,
                                    color: hasCod ? Colors.red.shade700 : Colors.green.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (hasCod && codFee > 0) ...[
                            const SizedBox(height: 6),
                            Text(
                              '${AppStrings.t('شاملة رسوم خدمة الدفع عند الاستلام (COD Fee):', 'Includes COD service fee:')} ${codFee.toStringAsFixed(2)} ${s.financials?.currency ?? AppStrings.sar}',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                color: isDark ? Colors.red.shade200 : Colors.red.shade800,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    if (!canDeliver && user?.permissions.canDeliver == true) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.amber.withValues(alpha: 0.14) : Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.lock_outline_rounded, size: 18, color: Colors.amber.shade800),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppStrings.t(
                                  'لا يمكن تسليم هذه الشحنة من فرعك الحالي أو في حالتها الحالية.',
                                  'This shipment cannot be delivered from your branch or in its current status.',
                                ),
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.amber.shade200 : Colors.amber.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (canDeliver)
                      AppButton(
                        text: AppStrings.t(
                          'إتمام التسليم النهائي (الكود + التحصيل)',
                          'Complete Final Delivery (OTP + Collection)',
                        ),
                        color: Colors.green.shade700,
                        icon: Icons.verified_user_outlined,
                        onPressed: () {
                          FinalDeliverySheet.open(
                            context,
                            shipment: s,
                            onDelivered: () {
                              _searchController.clear();
                              _notesController.clear();
                              vm.clear();
                              final canSelectBranch = (user?.isHq ?? false) ||
                                  (user?.permissions.canViewAllBranches ?? false) ||
                                  ((user?.allowedBranches.length ?? 0) > 1);
                              final defaultBranchId =
                                  user?.activeBranch?.id ?? user?.partner?.branchId;
                              vm.initializeReadyList(
                                canSelectBranch: canSelectBranch,
                                defaultBranchId: defaultBranchId,
                                allowedBranches: user?.allowedBranches ?? const [],
                              );
                            },
                          );
                        },
                      ),
                  ],
                ),
              ),
            ] else if (vm.state.readyShipments.isNotEmpty) ...[
              Text(
                '${AppStrings.t('الشحنات الجاهزة للاستلام', 'Ready for Pickup Shipments')} (${vm.state.readyShipments.length})',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ...vm.state.readyShipments.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () => vm.selectShipmentFromList(item),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      item.trackingNumber,
                                      style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primary),
                                    ),
                                    if (item.isReturn) const ReturnBadge(compact: true),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.receiver?.name ?? '-',
                                  style: GoogleFonts.cairo(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (item.pickupPointName != null && item.pickupPointName!.isNotEmpty)
                                  Text(
                                    item.pickupPointName!,
                                    style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey),
                                  ),
                                if (item.shelf != null && item.shelf!.name.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  ShelfLocationBadge(shelf: item.shelf, compact: true),
                                ],
                              ],
                            ),
                          ),
                          StatusBadge(status: item.status, label: item.statusLabel),
                        ],
                      ),
                    ),
                  )),
            ],
          ],
        ),
      ),
          ),
        ],
      ),
    );
  }
}
