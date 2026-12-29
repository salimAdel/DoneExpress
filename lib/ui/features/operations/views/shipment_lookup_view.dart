import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/services/waybill_print_service.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/return_badge.dart';
import '../../../../data/models/shipment_model.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../view_models/lookup_view_model.dart';
import '../widgets/prepare_delivery_sheet.dart';

class ShipmentLookupView extends StatefulWidget {
  final String? initialQuery;
  const ShipmentLookupView({super.key, this.initialQuery});

  @override
  State<ShipmentLookupView> createState() => _ShipmentLookupViewState();
}

class _ShipmentLookupViewState extends State<ShipmentLookupView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _onSearch();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch() {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) {
      context.read<LookupViewModel>().search(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<LookupViewModel>();
    final s = vm.shipment;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppStrings.t('استعلام ومسح الشحنات', 'Shipment Lookup & Scan'),
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                    AppStrings.t('استعلام ومسح الشحنات', 'Shipment Lookup & Scan'),
                    style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    hint: AppStrings.t('أدخل رقم الشحنة، الباركود، أو هاتف المستلم...', 'Enter tracking number, barcode, or receiver phone...'),
                    controller: _searchController,
                    prefixIcon: Icons.qr_code_scanner,
                    onPrefixIconTap: () async {
                      final scanned = await QrScannerScreen.open(context, title: AppStrings.t('مسح باركود الشحنة للاستعلام', 'Scan Shipment Barcode for Lookup'));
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
            const SizedBox(height: 16),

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
              // Shipment Details Card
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
                                s.displayWaybill,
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
                    if (s.isReturn) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.deepOrange.withValues(alpha: 0.14) : Colors.deepOrange.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (s.returnReason != null && s.returnReason!.isNotEmpty)
                              Text(
                                '${AppStrings.t('سبب الإرجاع:', 'Return Reason:')} ${s.returnReasonLabel}',
                                style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            if (s.originalShipmentName != null && s.originalShipmentName!.isNotEmpty)
                              Text(
                                '${AppStrings.t('الشحنة الأصلية:', 'Original Shipment:')} ${s.originalShipmentName}',
                                style: GoogleFonts.cairo(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w700),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (s.clientOrderRef != null && s.clientOrderRef!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${AppStrings.t('رقم الطلب في المتجر:', 'Store Order Ref:')} ${s.clientOrderRef}',
                        style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                      ),
                    ],
                    const Divider(height: 20),

                    // Route details
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(AppStrings.t('فرع المصدر', 'Origin Branch'), style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(s.originBranch?.name ?? AppStrings.t('غير محدد', 'Unspecified'), style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward, color: AppColors.primary, size: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(AppStrings.t('فرع الوجهة', 'Destination Branch'), style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(s.destinationBranch?.name ?? AppStrings.t('غير محدد', 'Unspecified'), style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // Customer & Receiver
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(AppStrings.t('المرسل / المتجر', 'Sender / Store'), style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(s.sender?.name ?? AppStrings.t('غير محدد', 'Unspecified'), style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold)),
                              if (s.sender?.phone != null) Text(s.sender!.phone, style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(AppStrings.t('المستلم', 'Receiver'), style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(s.receiver?.name ?? AppStrings.t('غير محدد', 'Unspecified'), style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold)),
                              if (s.receiver?.phone != null) Text(s.receiver!.phone, style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // Delivery method, shelf, courier, or 3PL details
                    if (s.deliveryMethodLabel != null ||
                        s.shelf != null ||
                        s.couriers?.deliveryCourier != null ||
                        s.thirdPartyPartner != null ||
                        (s.thirdPartyTrackingNumber?.isNotEmpty ?? false)) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (s.deliveryMethodLabel != null && s.deliveryMethodLabel!.isNotEmpty)
                            Chip(
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              avatar: const Icon(Icons.local_shipping_outlined, size: 14),
                              label: Text(s.deliveryMethodLabel!, style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          if (s.shelf != null && s.shelf!.name.isNotEmpty)
                            Chip(
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              avatar: const Icon(Icons.shelves, size: 14),
                              label: Text('${AppStrings.t('الرف:', 'Shelf:')} ${s.shelf!.name}', style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          if (s.couriers?.deliveryCourier != null)
                            Chip(
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              avatar: const Icon(Icons.delivery_dining_outlined, size: 14),
                              label: Text(s.couriers!.deliveryCourier!.name, style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          if (s.thirdPartyPartner != null)
                            Chip(
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              avatar: const Icon(Icons.business_outlined, size: 14),
                              label: Text(
                                s.thirdPartyTrackingNumber != null && s.thirdPartyTrackingNumber!.isNotEmpty
                                    ? '${s.thirdPartyPartner!.name} • ${s.thirdPartyTrackingNumber}'
                                    : s.thirdPartyPartner!.name,
                                style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                        ],
                      ),
                      const Divider(height: 20),
                    ],

                    // Package & Financials
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(AppStrings.t('مواصفات الطرد', 'Package Specs'), style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text('${s.weight} ${AppStrings.t('كجم', 'kg')} | ${s.piecesCount} ${AppStrings.t('قطع', 'pcs')}', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(AppStrings.t('المبلغ عند الاستلام (COD)', 'COD Amount'), style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(
                                (s.financials?.codAmount ?? 0) > 0
                                    ? '${(s.financials?.codAmount ?? 0.0).toStringAsFixed(2)} ${s.financials?.currency ?? AppStrings.sar}'
                                    : AppStrings.t('مدفوعة بالكامل — لا يوجد تحصيل', 'Fully Paid — No Collection'),
                                style: GoogleFonts.cairo(
                                  fontSize: (s.financials?.codAmount ?? 0) > 0 ? 14 : 11,
                                  fontWeight: FontWeight.bold,
                                  color: (s.financials?.codAmount ?? 0) > 0 ? AppColors.primary : AppColors.success,
                                ),
                              ),
                              if ((s.financials?.codFee ?? 0) > 0)
                                Text(
                                  '${AppStrings.t('تشمل رسوم COD:', 'Incl. COD fee:')} ${s.financials!.codFee.toStringAsFixed(2)}',
                                  style: GoogleFonts.cairo(fontSize: 10, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (context.watch<AuthViewModel>().user?.canPrepareDeliveryForShipment(s) == true) ...[
                const SizedBox(height: 12),
                AppButton(
                  text: AppStrings.t('تجهيز للتسليم (نقطة استلام / مندوب / ناقل)', 'Prepare Delivery (Pickup / Courier / 3PL)'),
                  icon: Icons.local_shipping_outlined,
                  onPressed: () => PrepareDeliverySheet.open(
                    context,
                    shipment: s,
                    onSuccess: _onSearch,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: AppButton(
                      text: AppStrings.t('طباعة البوليصة', 'Print Waybill'),
                      icon: Icons.print_rounded,
                      onPressed: () {
                        final waybill = s.name.isNotEmpty ? s.name : s.trackingNumber;
                        WaybillPrintService.printWaybill(
                          context,
                          trackingOrName: waybill,
                          isEmployee: true,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      text: AppStrings.t('مشاركة PDF', 'Share PDF'),
                      isOutlined: true,
                      icon: Icons.picture_as_pdf_outlined,
                      onPressed: () {
                        final waybill = s.name.isNotEmpty ? s.name : s.trackingNumber;
                        WaybillPrintService.shareWaybill(
                          context,
                          trackingOrName: waybill,
                          isEmployee: true,
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Tracking Timeline Events
              if (vm.trackingEvents.isNotEmpty) ...[
                Text(
                  AppStrings.t('سجل حركة ومسار الشحنة', 'Shipment Tracking History'),
                  style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: vm.trackingEvents.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final ev = vm.trackingEvents[idx];
                    return AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.history_toggle_off_rounded, size: 16, color: AppColors.primary),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ev.label.isNotEmpty ? ev.label : ev.state,
                                  style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                if (ev.branchName != null && ev.branchName!.isNotEmpty)
                                  Text(
                                    '${AppStrings.t('الفرع:', 'Branch:')} ${ev.branchName}',
                                    style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                                  ),
                                if (ev.notes != null && ev.notes!.isNotEmpty)
                                  Text(
                                    ev.notes!,
                                    style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey.shade500),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            ev.date.length >= 10 ? ev.date.substring(0, 10) : ev.date,
                            style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      ),
      ),
    );
  }
}
