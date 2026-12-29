import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/services/waybill_print_service.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/return_badge.dart';
import '../../../shared/widgets/shelf_location_badge.dart';
import '../../../shared/widgets/authenticated_image.dart';
import '../../../shared/widgets/inline_error_banner.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../view_models/shipments_view_model.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/tracking_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../../data/repositories/operations_repository.dart';
import '../../../../data/repositories/shipping_repository.dart';
import '../../operations/cubits/receiving_cubit.dart';
import '../../operations/widgets/prepare_delivery_sheet.dart';
import '../../operations/widgets/final_delivery_sheet.dart';
import '../../operations/widgets/failed_delivery_sheet.dart';
import '../../operations/widgets/resubmit_receipt_sheet.dart';
import '../widgets/edit_shipment_sheet.dart';

class ShipmentDetailsView extends StatefulWidget {
  final String trackingOrName;
  const ShipmentDetailsView({super.key, required this.trackingOrName});

  @override
  State<ShipmentDetailsView> createState() => _ShipmentDetailsViewState();
}

class _ShipmentDetailsViewState extends State<ShipmentDetailsView> {
  ShipmentModel? _shipment;
  TrackingTimelineModel? _timeline;
  bool _isLoading = true;
  String? _errorMessage;
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadDetails();
    });
  }

  @override
  void didUpdateWidget(covariant ShipmentDetailsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackingOrName != widget.trackingOrName) {
      setState(() {
        _shipment = null;
        _timeline = null;
        _errorMessage = null;
        _isLoading = true;
      });
      _loadDetails();
    }
  }

  Future<void> _loadDetails() async {
    final seq = ++_loadSeq;
    final isEmployee = context.read<AuthViewModel>().user?.isEmployee == true;
    final repo = context.read<ShippingRepository>();
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      if (isEmployee) {
        final res = await repo.getOpsShipmentWithTimeline(widget.trackingOrName);
        if (!mounted || seq != _loadSeq) return;
        setState(() {
          _shipment = res.shipment;
          _timeline = res.timeline;
          _isLoading = false;
          _errorMessage = null;
        });
        return;
      }

      final item = await repo.getShipment(widget.trackingOrName, isEmployee: false);
      if (!mounted || seq != _loadSeq) return;
      TrackingTimelineModel? timeline;
      try {
        final tNum = item.trackingNumber.isNotEmpty ? item.trackingNumber : widget.trackingOrName;
        timeline = await repo.trackShipment(tNum, isEmployee: false);
      } catch (_) {}
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _shipment = item;
        _timeline = timeline;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  void _confirmCancel(ShipmentModel shipment) {
    if (context.read<AuthViewModel>().user?.isEmployee == true) return;
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.t('إلغاء الشحنة', 'Cancel Shipment'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.t(
                  'هل أنت متأكد من رغبتك في إلغاء هذه الشحنة؟ لا يمكن التراجع عن هذا الإجراء.',
                  'Are you sure you want to cancel this shipment? This action cannot be undone.',
                ),
                style: GoogleFonts.cairo(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                decoration: InputDecoration(
                  hintText: AppStrings.t('سبب الإلغاء (اختياري)', 'Cancellation reason (optional)'),
                  hintStyle: GoogleFonts.cairo(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.t('رجوع', 'Back'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await context.read<ShipmentsViewModel>().cancelShipment(
                    shipment.name,
                    reasonController.text.trim().isNotEmpty
                        ? reasonController.text.trim()
                        : AppStrings.t('طلب العميل إلغاء الشحنة', 'Customer requested cancellation'),
                  );
              if (mounted) {
                final errMsg = context.read<ShipmentsViewModel>().errorMessage;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? AppStrings.t('تم إلغاء الشحنة بنجاح', 'Shipment cancelled successfully')
                          : (errMsg ?? AppStrings.t('تعذر إلغاء الشحنة', 'Failed to cancel shipment')),
                      style: GoogleFonts.cairo(),
                    ),
                    backgroundColor: success ? AppColors.success : AppColors.error,
                  ),
                );
                if (success) {
                  _loadDetails();
                }
              }
            },
            child: Text(AppStrings.t('تأكيد الإلغاء', 'Confirm Cancellation'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _copyToClipboard(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.cairo()),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _handleShipmentUpdated(ShipmentModel updated) {
    if (!mounted) return;
    setState(() => _shipment = updated);
    context.read<ShipmentsViewModel>().loadShipments(isEmployee: false);
    _loadDetails();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEmployee = context.watch<AuthViewModel>().user?.isEmployee == true;
    final shipment = _shipment;
    final timeline = _timeline;
    final canCustomerEdit = !isEmployee && shipment != null && shipment.canEdit;

    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final home = context.read<AuthViewModel>().homeRoute;
        context.go(home);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: !context.canPop()
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                  onPressed: () => context.go(context.read<AuthViewModel>().homeRoute),
                )
              : null,
          title: Text(AppStrings.t('تفاصيل الشحنة', 'Shipment Details'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
        actions: [
          if (canCustomerEdit)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: AppStrings.t('تعديل الشحنة', 'Edit Shipment'),
              onPressed: () => EditShipmentSheet.open(
                context,
                shipment: shipment,
                onUpdated: _handleShipmentUpdated,
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: AppStrings.t('تحديث البيانات', 'Refresh Data'),
            onPressed: _loadDetails,
          ),
          if (shipment != null) ...[
            IconButton(
              icon: const Icon(Icons.print_outlined),
              tooltip: AppStrings.t('طباعة البوليصة', 'Print Waybill'),
              onPressed: () {
                final waybill = shipment.name.isNotEmpty ? shipment.name : shipment.trackingNumber;
                WaybillPrintService.printWaybill(
                  context,
                  trackingOrName: waybill,
                  isEmployee: isEmployee,
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: AppStrings.t('مشاركة رقم التتبع', 'Share Tracking Number'),
              onPressed: () {
                final summary = '${AppStrings.t('تفاصيل شحنة دَن إكسبرس:', 'DoneExpress Shipment Details:')}\n'
                    '${AppStrings.t('رقم البوليصة:', 'Waybill:')} ${shipment.displayWaybill}\n'
                    '${AppStrings.t('الحالة:', 'Status:')} ${shipment.statusLabel}\n'
                    '${AppStrings.t('المستلم:', 'Recipient:')} ${shipment.receiver?.name ?? "-"}\n'
                    '${AppStrings.t('الوجهة:', 'Destination:')} ${shipment.branchName ?? "-"}';
                _copyToClipboard(summary, AppStrings.t('تم نسخ ملخص الشحنة', 'Shipment summary copied'));
              },
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDetails,
        color: AppColors.primary,
        child: _isLoading && shipment == null
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : shipment == null
                ? Center(
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inventory_2_outlined,
                              size: 64, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                          const SizedBox(height: 16),
                          Text(
                            _errorMessage ?? 'لم يتم العثور على بيانات الشحنة',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.cairo(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                            ),
                          ),
                          const SizedBox(height: 16),
                          AppButton(
                            text: 'إعادة المحاولة',
                            onPressed: _loadDetails,
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Hero Header Card (Waybill, Status, Order Ref)
                        _buildHeroHeader(shipment, isDark),
                        const SizedBox(height: 14),

                        if (isEmployee && shipment.shelf != null && shipment.shelf!.name.isNotEmpty) ...[
                          ShelfLocationBadge(
                            shelf: shipment.shelf,
                            pickupPointName: shipment.pickupPoint?.name ?? shipment.pickupPointName,
                          ),
                          const SizedBox(height: 14),
                        ],

                        if (canCustomerEdit && shipment.isImport && !shipment.hasMerchantTracking) ...[
                          _buildMissingTrackingBanner(shipment, isDark),
                          const SizedBox(height: 14),
                        ],

                        if (shipment.isReturn) ...[
                          _buildReturnDetailsCard(shipment, isDark),
                          const SizedBox(height: 14),
                        ],

                        if (shipment.consolidatedShipmentId != null) ...[
                          _buildParentConsolidatedBanner(shipment, isDark),
                          const SizedBox(height: 14),
                        ],

                        if (shipment.childShipments.isNotEmpty) ...[
                          _buildChildShipmentsCard(shipment, isDark),
                          const SizedBox(height: 14),
                        ],

                        // 2. Route & Location Card
                        _buildRouteCard(shipment, isDark),
                        const SizedBox(height: 14),

                        // 3. Receiver & Sender Card
                        _buildContactsCard(shipment, isDark),
                        const SizedBox(height: 14),

                        // 4. Couriers (if assigned)
                        if (shipment.couriers != null &&
                            (shipment.couriers!.pickupCourier != null ||
                                shipment.couriers!.deliveryCourier != null)) ...[
                          _buildCouriersCard(shipment.couriers!, isDark),
                          const SizedBox(height: 14),
                        ],

                        // 5. Package Specifications Card
                        _buildPackageSpecsCard(shipment, isDark),
                        const SizedBox(height: 14),

                        // Proof of Pickup Card (if available)
                        if (shipment.hasPickupPhoto || (shipment.pickupProof != null && (shipment.pickupProof!.photoUrl != null || shipment.pickupProof!.hasPhoto))) ...[
                          _buildPickupProofCard(shipment, isDark),
                          const SizedBox(height: 14),
                        ],

                        // Proof of Final Delivery & Collection Card (if delivered / has delivery photo / has collection)
                        if (shipment.status == 'delivered' ||
                            shipment.hasDeliveryPhoto ||
                            shipment.deliveryCollection != null) ...[
                          _buildDeliveryProofCard(shipment, isDark),
                          const SizedBox(height: 14),
                        ],

                        // 6. Financial Breakdown Card
                        _buildFinancialsCard(shipment, isDark),
                        const SizedBox(height: 14),

                        // 7. Notes Card (if present)
                        if (shipment.notes != null && shipment.notes!.trim().isNotEmpty) ...[
                          _buildNotesCard(shipment.notes!, isDark),
                          const SizedBox(height: 14),
                        ],

                        // 8. Tracking Events Timeline (if available)
                        if (timeline != null && timeline.events.isNotEmpty) ...[
                          _buildTimelineCard(timeline, isDark),
                          const SizedBox(height: 14),
                        ],

                        // 9. Action Buttons
                        _buildActionButtons(shipment),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
      ),
      ),
    );
  }

  Widget _buildMissingTrackingBanner(ShipmentModel shipment, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.amber.withValues(alpha: 0.14)
            : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.shade600.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.qr_code_2_rounded, color: Colors.amber.shade800, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.t(
                    'بانتظار إضافة رقم التتبع',
                    'Waiting for Tracking Number',
                  ),
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.amber.shade200 : Colors.amber.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            AppStrings.t(
              'أضف رقم التتبع الصادر من المتجر أو شركة الشحن لتسريع استلام ومعالجة شحنتك قبل وصولها للفرع.',
              'Add the tracking number from your merchant/carrier to speed up receiving before it arrives.',
            ),
            style: GoogleFonts.cairo(
              fontSize: 11,
              color: isDark ? Colors.amber.shade100 : Colors.amber.shade900,
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber.shade800,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            ),
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: Text(
              AppStrings.t('إضافة رقم التتبع الآن', 'Add Tracking Number Now'),
              style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            onPressed: () => QuickTrackingSheet.open(
              context,
              shipment: shipment,
              onUpdated: _handleShipmentUpdated,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReturnDetailsCard(ShipmentModel shipment, bool isDark) {
    final originalRef = shipment.originalShipmentName;
    final pickupLabel = shipment.returnPickupMethod == 'courier_pickup'
        ? AppStrings.t('استلام عبر مندوب', 'Courier Pickup')
        : shipment.returnPickupMethod == 'drop_off'
            ? AppStrings.t('تسليم في الفرع', 'Branch Drop-Off')
            : null;
    final typeLabel = shipment.returnType == 'rto_failed_delivery'
        ? AppStrings.t('مرتجع تعذر التسليم (RTO)', 'Failed Delivery Return (RTO)')
        : AppStrings.t('مرتجع من العميل', 'Customer Return');

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ReturnBadge(),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  typeLabel,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.orange.shade200 : Colors.deepOrange.shade900,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 18),
          if (shipment.returnReason != null && shipment.returnReason!.isNotEmpty)
            _buildDetailRow(
              AppStrings.t('سبب الإرجاع:', 'Return Reason:'),
              shipment.returnReasonLabel,
              isDark,
            ),
          if (pickupLabel != null)
            _buildDetailRow(
              AppStrings.t('طريقة استلام المرتجع:', 'Return Pickup Method:'),
              pickupLabel,
              isDark,
            ),
          if (originalRef != null && originalRef.isNotEmpty) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () => context.push('/shipment-details/${Uri.encodeComponent(originalRef)}'),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.link_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${AppStrings.t('الشحنة الأصلية:', 'Original Shipment:')} $originalRef',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: AppColors.primary),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildParentConsolidatedBanner(ShipmentModel shipment, bool isDark) {
    final parentRef = shipment.consolidatedShipmentTracking ??
        shipment.consolidatedShipmentName ??
        '#${shipment.consolidatedShipmentId}';
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: (shipment.consolidatedShipmentTracking != null ||
              shipment.consolidatedShipmentName != null)
          ? () => context.push('/shipment-details/${Uri.encodeComponent(parentRef)}')
          : null,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.accentPurpleBgDark : AppColors.accentPurpleBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.layers_rounded, size: 18, color: AppColors.accentPurple),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.t('مدمجة ضمن الشحنة التجميعية', 'Consolidated into Bundle Shipment'),
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                  ),
                ),
                Text(
                  parentRef,
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accentPurple,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.accentPurple),
        ],
      ),
    );
  }

  Widget _buildChildShipmentsCard(ShipmentModel shipment, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.layers_outlined, size: 18, color: AppColors.accentPurple),
              const SizedBox(width: 8),
              Text(
                '${AppStrings.t('الشحنات المجمعة', 'Consolidated Shipments')} (${shipment.childShipments.length})',
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          ...shipment.childShipments.map((child) {
            final target = child.trackingNumber.isNotEmpty ? child.trackingNumber : child.name;
            return InkWell(
              onTap: target.isNotEmpty
                  ? () => context.push('/shipment-details/${Uri.encodeComponent(target)}')
                  : null,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            target,
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          if (child.orderRef != null && child.orderRef!.isNotEmpty)
                            Text(
                              '${AppStrings.t('مرجع الطلب:', 'Order Ref:')} ${child.orderRef} • ${child.piecesCount} ${AppStrings.t('قطعة', 'pcs')}',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Colors.grey),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // 1. Hero Header
  Widget _buildHeroHeader(ShipmentModel shipment, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'رقم البوليصة والتتبع',
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (shipment.isReturn) ...[
                      const SizedBox(height: 6),
                      const ReturnBadge(compact: true),
                    ],
                    if (shipment.isConsolidated) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'شحنة تجميعية',
                          style: GoogleFonts.cairo(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            shipment.displayWaybill,
                            style: GoogleFonts.cairo(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          color: AppColors.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          constraints: const BoxConstraints(),
                          onPressed: () => _copyToClipboard(shipment.displayWaybill, AppStrings.copySuccess),
                        ),
                      ],
                    ),
                    if (shipment.externalTrackingNumber != null)
                      Text(
                        '${AppStrings.t('رقم تتبع المتجر:', 'Merchant Tracking:')} ${shipment.externalTrackingNumber}',
                        style: GoogleFonts.cairo(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                        ),
                      ),
                  ],
                ),
              ),
              StatusBadge(status: shipment.status, label: shipment.statusLabel),
            ],
          ),

          const Divider(height: 20),

          // Metadata Chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (shipment.clientOrderRef != null && shipment.clientOrderRef!.isNotEmpty)
                _buildInfoChip(
                  icon: Icons.tag_rounded,
                  label: 'طلب: ${shipment.clientOrderRef}',
                  color: Colors.blue,
                  isDark: isDark,
                ),
              if (shipment.isImport)
                _buildInfoChip(
                  icon: Icons.flight_takeoff_rounded,
                  label: 'استيراد دولي',
                  color: Colors.purple,
                  isDark: isDark,
                ),
              if (shipment.deliveryMethodLabel != null)
                _buildInfoChip(
                  icon: Icons.local_shipping_outlined,
                  label: shipment.deliveryMethodLabel!,
                  color: Colors.teal,
                  isDark: isDark,
                ),
              if (shipment.createdAt != null)
                _buildInfoChip(
                  icon: Icons.calendar_today_outlined,
                  label: shipment.createdAt!.split('T').first,
                  color: Colors.grey,
                  isDark: isDark,
                ),
            ],
          ),
        ],
      ),
    );
  }

  // 2. Route Card
  Widget _buildRouteCard(ShipmentModel shipment, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.route_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'مسار الشحنة ومواقع الاستلام',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildLocationColumn(
                  title: 'فرع الانطلاق (المصدر)',
                  name: shipment.originBranch?.name ?? 'الفرع الرئيسي',
                  code: shipment.originBranch?.code,
                  icon: Icons.storefront_outlined,
                  color: Colors.orange,
                  isDark: isDark,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward_rounded, color: AppColors.primary, size: 22),
              ),
              Expanded(
                child: _buildLocationColumn(
                  title: 'فرع الوجهة (المستلم)',
                  name: shipment.destinationBranch?.name ?? shipment.branchName ?? 'غير محدد',
                  code: shipment.destinationBranch?.code,
                  icon: Icons.location_on_outlined,
                  color: AppColors.primary,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          if (shipment.currentBranch != null) ...[
            const SizedBox(height: 12),
            _buildDetailRow(AppStrings.t('الفرع الحالي:', 'Current Branch:'), shipment.currentBranch!.name, isDark),
          ],
          if (shipment.shelf != null && shipment.shelf!.name.isNotEmpty) ...[
            const SizedBox(height: 6),
            _buildDetailRow(
              AppStrings.t('الرف المسكّن عليه:', 'Assigned Shelf:'),
              shipment.shelf!.code.isNotEmpty
                  ? '${shipment.shelf!.name} (${shipment.shelf!.code})'
                  : shipment.shelf!.name,
              isDark,
            ),
          ],
          if (shipment.thirdPartyPartner != null ||
              (shipment.thirdPartyTrackingNumber != null && shipment.thirdPartyTrackingNumber!.isNotEmpty)) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131A2B) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_shipping_outlined, color: Colors.indigo, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.t('شركة الشحن الخارجية (3PL)', 'Third-Party Carrier (3PL)'),
                          style: GoogleFonts.cairo(
                            fontSize: 10,
                            color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                          ),
                        ),
                        if (shipment.thirdPartyPartner != null)
                          Text(
                            shipment.thirdPartyPartner!.name,
                            style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        if (shipment.thirdPartyTrackingNumber != null &&
                            shipment.thirdPartyTrackingNumber!.isNotEmpty)
                          Text(
                            '${AppStrings.t('رقم التتبع الخارجي:', 'External Tracking:')} ${shipment.thirdPartyTrackingNumber}',
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (shipment.thirdPartyTrackingNumber != null &&
                      shipment.thirdPartyTrackingNumber!.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 16, color: AppColors.primary),
                      onPressed: () => _copyToClipboard(
                        shipment.thirdPartyTrackingNumber!,
                        AppStrings.t('تم نسخ رقم التتبع الخارجي', 'External tracking number copied'),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (shipment.pickupPoint != null || shipment.pickupPointName != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131A2B) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.place_outlined, color: Colors.blue, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'نقطة الاستلام المعتمدة:',
                          style: GoogleFonts.cairo(
                            fontSize: 11,
                            color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                          ),
                        ),
                        Text(
                          shipment.pickupPoint?.name ?? shipment.pickupPointName ?? '',
                          style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        if (shipment.pickupPoint?.address != null &&
                            shipment.pickupPoint!.address!.isNotEmpty)
                          Text(
                            shipment.pickupPoint!.address!,
                            style: GoogleFonts.cairo(
                              fontSize: 11,
                              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 3. Contacts Card (Receiver & Sender)
  Widget _buildContactsCard(ShipmentModel shipment, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.people_outline_rounded, color: Colors.teal, size: 20),
              const SizedBox(width: 8),
              Text(
                'أطراف الشحنة (المستلم والمرسل)',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 20),

          // Receiver Section
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131A2B) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'بيانات المستلم (العميل)',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    if (shipment.receiver?.phone != null)
                      InkWell(
                        onTap: () => _copyToClipboard(shipment.receiver!.phone, 'تم نسخ رقم المستلم'),
                        child: Row(
                          children: [
                            const Icon(Icons.copy_rounded, size: 13, color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text('نسخ الرقم', style: GoogleFonts.cairo(fontSize: 11, color: AppColors.primary)),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                _buildKeyValueRow('الاسم:', shipment.receiver?.name ?? 'غير محدد', isDark),
                _buildKeyValueRow('رقم الجوال:', shipment.receiver?.phone ?? 'غير محدد', isDark),
                if (shipment.receiver?.address != null && shipment.receiver!.address!.isNotEmpty)
                  _buildKeyValueRow('العنوان:', shipment.receiver!.address!, isDark),
              ],
            ),
          ),

          if (shipment.sender != null && shipment.sender!.name.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131A2B) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'بيانات المرسل (المتجر)',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white70 : const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildKeyValueRow('اسم المتجر / المرسل:', shipment.sender!.name, isDark),
                  if (shipment.sender!.phone.isNotEmpty)
                    _buildKeyValueRow('رقم الهاتف:', shipment.sender!.phone, isDark),
                  if (shipment.sender!.address != null && shipment.sender!.address!.isNotEmpty)
                    _buildKeyValueRow('عنوان المرسل:', shipment.sender!.address!, isDark),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 4. Couriers Card
  Widget _buildCouriersCard(CouriersInfoModel couriers, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.two_wheeler_outlined, color: Colors.indigo, size: 20),
              const SizedBox(width: 8),
              Text(
                'المناديب المسؤولون',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 20),
          if (couriers.pickupCourier != null)
            _buildCourierRow(
              role: 'مندوب الاستلام (Pickup)',
              name: couriers.pickupCourier!.name,
              phone: couriers.pickupCourier!.phone,
              isDark: isDark,
            ),
          if (couriers.pickupCourier != null && couriers.deliveryCourier != null)
            const SizedBox(height: 10),
          if (couriers.deliveryCourier != null)
            _buildCourierRow(
              role: 'مندوب التوصيل (Delivery)',
              name: couriers.deliveryCourier!.name,
              phone: couriers.deliveryCourier!.phone,
              isDark: isDark,
            ),
        ],
      ),
    );
  }

  // 5. Package Specs Card
  Widget _buildPackageSpecsCard(ShipmentModel shipment, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined, color: Colors.blue, size: 20),
              const SizedBox(width: 8),
              Text(
                'مواصفات الطرد والشحنة',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 20),
          if (shipment.package?.packageTypeName != null &&
              shipment.package!.packageTypeName.isNotEmpty)
            _buildDetailRow('نوع الطرد:', shipment.package!.packageTypeName, isDark),
          _buildDetailRow('الوزن الفعلي:', '${shipment.weight} ${AppStrings.kg}', isDark),
          if (shipment.package != null && shipment.package!.volumetricWeight > 0)
            _buildDetailRow(
                'الوزن الحجمي:', '${shipment.package!.volumetricWeight} ${AppStrings.kg}', isDark),
          _buildDetailRow('عدد القطع:', '${shipment.piecesCount}', isDark),
          if (shipment.contentDescription != null && shipment.contentDescription!.isNotEmpty)
            _buildDetailRow('وصف المحتويات:', shipment.contentDescription!, isDark),
          if (shipment.handlingAlerts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'تنبيهات المناولة:',
              style: GoogleFonts.cairo(
                fontSize: 12,
                color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: shipment.handlingAlerts.map((a) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.amber),
                      const SizedBox(width: 4),
                      Text(
                        a.name,
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber[800],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  // Proof of Pickup Card
  Widget _buildPickupProofCard(ShipmentModel shipment, bool isDark) {
    final proof = shipment.pickupProof;
    final photoUrl = proof?.photoUrl;
    final courierName = proof?.pickupCourier ?? shipment.couriers?.pickupCourier?.name;
    final pickupDatetime = proof?.pickupDatetime;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.camera_alt_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'إثبات استلام الشحنة (صورة البكج)',
                  style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'تم التحقق',
                  style: GoogleFonts.cairo(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          SizedBox(
            width: double.infinity,
            height: 200,
            child: AuthenticatedImageWidget(
              urlOrBase64: photoUrl,
              borderRadius: BorderRadius.circular(12),
              title: 'إثبات استلام الشحنة (${shipment.trackingNumber.isNotEmpty ? shipment.trackingNumber : shipment.name})',
              enableZoomOnTap: true,
            ),
          ),
          const SizedBox(height: 12),
          if (courierName != null && courierName.isNotEmpty)
            _buildDetailRow('المندوب المستلم:', courierName, isDark),
          if (pickupDatetime != null && pickupDatetime.isNotEmpty)
            _buildDetailRow('وقت الاستلام:', pickupDatetime, isDark),
        ],
      ),
    );
  }

  Widget _buildDeliveryProofCard(ShipmentModel shipment, bool isDark) {
    final proof = shipment.deliveryProof;
    final col = shipment.deliveryCollection;
    final photoUrl = proof?.photoUrl;

    String? collectionStateLabel;
    Color collectionColor = AppColors.info;
    if (col != null) {
      switch (col.state) {
        case 'in_custody':
          collectionStateLabel = AppStrings.t('عهدة نقدية مفتوحة على الموظف/المندوب', 'Open Cash Custody');
          collectionColor = Colors.amber.shade800;
          break;
        case 'pending_verification':
          collectionStateLabel = AppStrings.t('بانتظار تشييك السند البنكي من المالية', 'Pending Bank Receipt Verification');
          collectionColor = Colors.blue.shade700;
          break;
        case 'verified':
          collectionStateLabel = AppStrings.t('تم تشييك التحويل البنكي وترحيله ✔️', 'Bank Transfer Verified & Posted ✔️');
          collectionColor = AppColors.success;
          break;
        case 'settled':
          collectionStateLabel = AppStrings.t('تم توريد العهدة النقدية للصندوق ✔️', 'Cash Custody Settled ✔️');
          collectionColor = AppColors.success;
          break;
        default:
          collectionStateLabel = col.state;
      }
    }

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_outlined, color: AppColors.success, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.t('إثبات التسليم النهائي والتحصيل', 'Final Delivery Proof & Collection'),
                  style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
              if (proof?.codeVerified == true)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    AppStrings.t('تم التحقق بالكود ✔️', 'OTP Verified ✔️'),
                    style: GoogleFonts.cairo(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.success),
                  ),
                ),
            ],
          ),
          const Divider(height: 18),
          if (proof?.deliveredBy != null && proof!.deliveredBy!.isNotEmpty)
            _buildDetailRow(AppStrings.t('المُسلِّم:', 'Delivered By:'), proof.deliveredBy!, isDark),
          if (proof?.deliveredAt != null && proof!.deliveredAt!.isNotEmpty)
            _buildDetailRow(AppStrings.t('وقت التسليم:', 'Delivered At:'), proof.deliveredAt!, isDark),
          if (col != null) ...[
            _buildDetailRow(
              AppStrings.t('طريقة التحصيل:', 'Collection Method:'),
              col.method == 'bank_transfer'
                  ? AppStrings.t('تحويل بنكي', 'Bank Transfer')
                  : AppStrings.t('نقدي (عهدة)', 'Cash (Custody)'),
              isDark,
            ),
            _buildDetailRow(
              AppStrings.t('المبلغ المُحصَّل:', 'Collected Amount:'),
              '${col.amount.toStringAsFixed(2)} ${col.currency}',
              isDark,
            ),
            if (col.goodsCodAmount > 0)
              _buildDetailRow(
                AppStrings.t('قيمة البضاعة:', 'Goods Value:'),
                '${col.goodsCodAmount.toStringAsFixed(2)} ${col.currency}',
                isDark,
              ),
            if (col.receiverFeeAmount > 0)
              _buildDetailRow(
                AppStrings.t('رسوم الشحن على المستلم:', 'Receiver Fee:'),
                '${col.receiverFeeAmount.toStringAsFixed(2)} ${col.currency}',
                isDark,
              ),
            if (col.bankName.isNotEmpty)
              _buildDetailRow(AppStrings.t('الحساب البنكي:', 'Bank Account:'), col.bankName, isDark),
            if (col.transferReference.isNotEmpty)
              _buildDetailRow(AppStrings.t('رقم الحوالة:', 'Transfer Ref:'), col.transferReference, isDark),
            if (collectionStateLabel != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: collectionColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: collectionColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  collectionStateLabel,
                  style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.w800, color: collectionColor),
                ),
              ),
            ],
            if (col.wasBankRejected && col.rejectionReason.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '${AppStrings.t('ملاحظة رفض السند البنكي:', 'Bank Receipt Rejected:')} ${col.rejectionReason}',
                style: GoogleFonts.cairo(fontSize: 11, color: AppColors.error, fontWeight: FontWeight.w700),
              ),
            ],
            if (context.read<AuthViewModel>().user?.isEmployee == true && col.canResubmitReceipt) ...[
              const SizedBox(height: 10),
              AppButton(
                text: AppStrings.t('إعادة رفع إيصال بنكي', 'Resubmit Bank Receipt'),
                color: Colors.blue.shade700,
                icon: Icons.upload_file_rounded,
                onPressed: () {
                  ResubmitReceiptSheet.open(
                    context,
                    collectionId: col.id,
                    trackingNumber: shipment.trackingNumber,
                    amount: col.amount,
                    currency: col.currency,
                    rejectionReason: col.rejectionReason,
                    initialTransferRef: col.transferReference,
                    onResubmitted: _loadDetails,
                  );
                },
              ),
            ],
          ],
          if (photoUrl != null && photoUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 200,
              child: AuthenticatedImageWidget(
                urlOrBase64: photoUrl,
                borderRadius: BorderRadius.circular(12),
                title: AppStrings.t('صورة إثبات التسليم (${shipment.name})', 'Delivery Proof Photo (${shipment.name})'),
                enableZoomOnTap: true,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 6. Financials Card
  Widget _buildFinancialsCard(ShipmentModel shipment, bool isDark) {
    final fin = shipment.financials;
    final currency = fin?.currency ?? AppStrings.sar;
    final codAmount = shipment.isReturn ? 0.0 : (fin?.codAmount ?? 0.0);
    final codFee = shipment.isReturn ? 0.0 : (fin?.codFee ?? 0.0);
    final isCod = !shipment.isReturn && (fin?.paymentMethod == 'cod' || codAmount > 0);
    final hasCodCollection = codAmount > 0;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, color: Colors.teal, size: 20),
              const SizedBox(width: 8),
              Text(
                AppStrings.t('البيانات والتفاصيل المالية', 'Financial Details'),
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 20),
          _buildDetailRow(
            AppStrings.t('طريقة الدفع:', 'Payment Method:'),
            isCod
                ? AppStrings.t('الدفع عند الاستلام (COD)', 'Cash on Delivery (COD)')
                : AppStrings.t('مدفوع مسبقاً (Prepaid)', 'Prepaid'),
            isDark,
          ),
          _buildDetailRow(
            AppStrings.t('دافع تكلفة الشحن:', 'Shipping Cost Payer:'),
            fin?.shippingCostPayer == 'receiver'
                ? AppStrings.t('المستلم', 'Receiver')
                : AppStrings.t('المرسل (المتجر)', 'Sender (Store)'),
            isDark,
          ),
          if (fin != null && fin.packageValue > 0)
            _buildDetailRow(
              AppStrings.t('قيمة البضاعة:', 'Goods Value:'),
              '${fin.packageValue.toStringAsFixed(2)} $currency',
              isDark,
            ),
          _buildDetailRow(
            AppStrings.t('أجرة الشحن:', 'Shipping Fee:'),
            '${fin?.shippingFee.toStringAsFixed(2) ?? '0.00'} $currency',
            isDark,
          ),
          if (codFee > 0)
            _buildDetailRow(
              AppStrings.t('رسوم خدمة الـ COD:', 'COD Service Fee:'),
              '${codFee.toStringAsFixed(2)} $currency',
              isDark,
            ),
          const Divider(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: hasCodCollection
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : (isDark ? const Color(0xFF1E3A2F) : const Color(0xFFF0FDF4)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasCodCollection
                    ? AppColors.primary.withValues(alpha: 0.3)
                    : AppColors.success.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    hasCodCollection
                        ? AppStrings.t('المبلغ الإجمالي المطلوب تحصيله (COD):', 'Total COD to Collect:')
                        : AppStrings.t('حالة التحصيل:', 'Collection Status:'),
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: hasCodCollection ? AppColors.primary : AppColors.success,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    hasCodCollection
                        ? '${codAmount.toStringAsFixed(2)} $currency'
                        : AppStrings.t('مدفوعة بالكامل — لا يوجد تحصيل', 'Fully Paid — No Collection'),
                    textAlign: TextAlign.end,
                    style: GoogleFonts.cairo(
                      fontSize: hasCodCollection ? 15 : 12,
                      fontWeight: FontWeight.w900,
                      color: hasCodCollection ? AppColors.primary : AppColors.success,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 7. Notes Card
  Widget _buildNotesCard(String notes, bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.note_alt_outlined, color: Colors.orange, size: 20),
              const SizedBox(width: 8),
              Text(
                'الملاحظات والتعليمات',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 16),
          Text(
            notes,
            style: GoogleFonts.cairo(
              fontSize: 13,
              color: isDark ? Colors.white70 : const Color(0xFF334155),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // 8. Timeline Card
  Widget _buildTimelineCard(dynamic timeline, bool isDark) {
    final List events = (timeline != null && timeline.events is List) ? timeline.events : [];
    if (events.isEmpty) return const SizedBox.shrink();

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_outlined, color: Colors.purple, size: 20),
              const SizedBox(width: 8),
              Text(
                'سجل حركة وتتبع الشحنة',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 20),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: events.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, idx) {
              final ev = events[idx];
              final eventLabel = (ev is TrackingEventModel)
                  ? (ev.statusLabel.isNotEmpty ? ev.statusLabel : ev.label)
                  : ((ev?.statusLabel ?? ev?.label ?? ev?.state ?? '').toString());
              final eventLocation = (ev is TrackingEventModel) ? ev.location : ev?.location?.toString();
              final eventNotes = (ev is TrackingEventModel) ? ev.notes : ev?.notes?.toString();
              final eventTimestamp = (ev is TrackingEventModel) ? ev.timestamp : (ev?.timestamp ?? ev?.date ?? '').toString();

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: idx == 0 ? AppColors.primary : Colors.grey.withValues(alpha: 0.3),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      idx == 0 ? Icons.check : Icons.circle,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          eventLabel.isNotEmpty ? eventLabel : 'تحديث مسار',
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        if (eventLocation != null && eventLocation.isNotEmpty)
                          Text(
                            eventLocation,
                            style: GoogleFonts.cairo(
                              fontSize: 11,
                              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                            ),
                          ),
                        if (eventNotes != null && eventNotes.isNotEmpty)
                          Text(
                            eventNotes,
                            style: GoogleFonts.cairo(
                              fontSize: 11,
                              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                            ),
                          ),
                        if (eventTimestamp.isNotEmpty)
                          Text(
                            eventTimestamp,
                            style: GoogleFonts.cairo(
                              fontSize: 10,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // 9. Action Buttons
  Widget _buildActionButtons(ShipmentModel shipment) {
    final authVm = context.watch<AuthViewModel>();
    final user = authVm.user;
    final isEmployee = user?.isEmployee == true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canCancel = !isEmployee && (shipment.status == 'created' || shipment.status == 'draft');
    final canCreateReturn = !isEmployee && shipment.status == 'delivered' && !shipment.isReturn;
    final canReceive = user?.canReceiveShipment(shipment) == true;
    final canPrepareDelivery = user?.canPrepareDeliveryForShipment(shipment) == true;
    final canDeliver = user?.canDeliverShipment(shipment) == true;
    final canReportFailed = user?.canReportFailedDeliveryForShipment(shipment) == true;
    final isPendingInOtherBranch = isEmployee &&
        (shipment.status == 'created' || shipment.status == 'draft') &&
        (user?.permissions.canReceive == true) &&
        !canReceive;
    final holdingBranchName = shipment.currentBranch?.name.isNotEmpty == true
        ? shipment.currentBranch!.name
        : (shipment.originBranch?.name ?? '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isPendingInOtherBranch) ...[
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
                    holdingBranchName.isNotEmpty
                        ? AppStrings.t(
                            'هذه الشحنة حالياً في فرع ($holdingBranchName) ولا يمكن استلامها إلا من موظفي ذلك الفرع.',
                            'This shipment is currently at ($holdingBranchName) branch and can only be received by its staff.',
                          )
                        : AppStrings.t(
                            'هذه الشحنة ليست ضمن الفروع المسموح لك باستلامها.',
                            'This shipment is outside your authorized branches for receiving.',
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
          const SizedBox(height: 10),
        ],
        if (canReceive) ...[
          AppButton(
            text: 'استلام الطرد وتصنيف البكج',
            color: Colors.blue.shade700,
            icon: Icons.inventory_2_outlined,
            onPressed: () {
              _showReceivePackageSheet(shipment);
            },
          ),
          const SizedBox(height: 10),
        ],
        if (canPrepareDelivery) ...[
          AppButton(
            text: AppStrings.t('تجهيز للتسليم (نقطة استلام / مندوب / ناقل)', 'Prepare Delivery (Pickup / Courier / 3PL)'),
            color: Colors.orange.shade700,
            icon: Icons.local_shipping_outlined,
            onPressed: () {
              PrepareDeliverySheet.open(
                context,
                shipment: shipment,
                onSuccess: _loadDetails,
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        if (canDeliver) ...[
          AppButton(
            text: AppStrings.t('إتمام التسليم النهائي (الكود + التحصيل)', 'Complete Final Delivery (OTP + Collection)'),
            color: Colors.green.shade700,
            icon: Icons.verified_user_outlined,
            onPressed: () {
              FinalDeliverySheet.open(
                context,
                shipment: shipment,
                onDelivered: _loadDetails,
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        if (canReportFailed) ...[
          AppButton(
            text: AppStrings.t('تسجيل تعذر التسليم', 'Report Failed Delivery'),
            color: AppColors.error,
            isOutlined: true,
            icon: Icons.report_problem_outlined,
            onPressed: () {
              FailedDeliverySheet.open(
                context,
                shipment: shipment,
                onReported: _loadDetails,
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        if (!isEmployee && shipment.canEdit) ...[
          AppButton(
            text: shipment.isImport && !shipment.hasMerchantTracking
                ? AppStrings.t('إضافة رقم التتبع', 'Add Tracking Number')
                : AppStrings.t('تعديل رقم التتبع', 'Edit Tracking Number'),
            color: Colors.amber.shade800,
            icon: Icons.qr_code_2_rounded,
            onPressed: () => QuickTrackingSheet.open(
              context,
              shipment: shipment,
              onUpdated: _handleShipmentUpdated,
            ),
          ),
          const SizedBox(height: 10),
          AppButton(
            text: AppStrings.t('تعديل بيانات الشحنة', 'Edit Shipment Details'),
            color: Colors.blue.shade700,
            icon: Icons.edit_outlined,
            onPressed: () => EditShipmentSheet.open(
              context,
              shipment: shipment,
              onUpdated: _handleShipmentUpdated,
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (canCreateReturn) ...[
          AppButton(
            text: AppStrings.t('إنشاء طلب مرتجع', 'Create Return Request'),
            color: Colors.deepOrange.shade700,
            icon: Icons.assignment_return_rounded,
            onPressed: () => _showCreateReturnSheet(shipment),
          ),
          const SizedBox(height: 10),
        ],
        // Print & Share Waybill PDF row (available for every shipment)
        Row(
          children: [
            Expanded(
              flex: 3,
              child: AppButton(
                text: AppStrings.t('طباعة البوليصة', 'Print Waybill'),
                icon: Icons.print_rounded,
                onPressed: () {
                  final waybill = shipment.name.isNotEmpty ? shipment.name : shipment.trackingNumber;
                  WaybillPrintService.printWaybill(
                    context,
                    trackingOrName: waybill,
                    isEmployee: isEmployee,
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
                  final waybill = shipment.name.isNotEmpty ? shipment.name : shipment.trackingNumber;
                  WaybillPrintService.shareWaybill(
                    context,
                    trackingOrName: waybill,
                    isEmployee: isEmployee,
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Track button
        AppButton(
          text: 'تتبع الشحنة بالتفصيل',
          isOutlined: true,
          icon: Icons.search_rounded,
          onPressed: () {
            if (isEmployee) {
              context.push('/ops/lookup?q=${Uri.encodeComponent(shipment.trackingNumber)}');
            } else {
              context.push('/tracking');
            }
          },
        ),
        if (canCancel) ...[
          const SizedBox(height: 10),
          AppButton(
            text: 'إلغاء الشحنة',
            color: AppColors.error,
            icon: Icons.cancel_outlined,
            onPressed: () => _confirmCancel(shipment),
          ),
        ],
      ],
    );
  }

  // Helpers
  Widget _buildLocationColumn({
    required String title,
    required String name,
    String? code,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 4),
            Text(
              title,
              style: GoogleFonts.cairo(
                fontSize: 10,
                color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          name,
          style: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        if (code != null && code.isNotEmpty)
          Text(
            code,
            style: GoogleFonts.cairo(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.bold),
          ),
      ],
    );
  }

  Widget _buildCourierRow({
    required String role,
    required String name,
    required String phone,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131A2B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                role,
                style: GoogleFonts.cairo(
                  fontSize: 10,
                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                name.isNotEmpty ? name : 'اسم المندوب غير متاح',
                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              if (phone.isNotEmpty)
                Text(
                  phone,
                  style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                ),
            ],
          ),
          if (phone.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.copy_rounded, size: 16, color: AppColors.primary),
              onPressed: () => _copyToClipboard(phone, 'تم نسخ رقم المندوب'),
            ),
        ],
      ),
    );
  }

  Widget _buildKeyValueRow(String key, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              key,
              style: GoogleFonts.cairo(
                fontSize: 11,
                color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 12,
              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String label,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : color,
            ),
          ),
        ],
      ),
    );
  }

  void _showReceivePackageSheet(ShipmentModel shipment) async {
    if (context.read<AuthViewModel>().user?.canReceiveShipment(shipment) != true) {
      return;
    }
    final opsRepo = context.read<OperationsRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Load customer-specific package types & alerts
    List<PackageTypeModel> types = const [];
    List<Map<String, dynamic>> alerts = context.read<ReceivingCubit>().handlingAlerts;

    if (!shipment.isConsolidated) {
      try {
        types = await opsRepo.getPackageTypes(
          shipmentId: shipment.id,
          branchId: shipment.destinationBranch?.id,
        );
      } catch (_) {}
      if (types.isEmpty && mounted) {
        types = context.read<ReceivingCubit>().packageTypes;
      }
    }
    if (alerts.isEmpty) {
      try {
        alerts = await opsRepo.getHandlingAlerts();
      } catch (_) {}
    }

    if (!mounted) return;

    PackageTypeModel? selectedType;
    if (shipment.package?.packageTypeId != null) {
      final matches = types.where((t) => t.id == shipment.package!.packageTypeId);
      if (matches.isNotEmpty) selectedType = matches.first;
    }
    if (selectedType == null && types.isNotEmpty) {
      selectedType = types.first;
    }

    final weightController = TextEditingController(text: shipment.weight > 0 ? shipment.weight.toString() : '1.0');
    final piecesController = TextEditingController(text: shipment.piecesCount > 0 ? shipment.piecesCount.toString() : '1');
    final notesController = TextEditingController();
    final selectedAlertIds = <int>{...shipment.handlingAlerts.map((a) => a.id)};
    bool isSubmitting = false;
    String? modalError;
    XFile? pickedPhoto;
    String? photoBase64;
    String? photoFilename;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(dialogCtx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'استلام الطرد وتصنيف البكج',
                          style: GoogleFonts.cairo(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        if (shipment.isImport)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.amber, width: 1),
                            ),
                            child: Text(
                              'شحنة استيراد',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'رقم الشحنة: ${shipment.trackingNumber}',
                      style: GoogleFonts.cairo(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w700),
                    ),
                    const Divider(height: 24),

                    if (shipment.childShipments.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.accentPurpleBgDark : AppColors.accentPurpleBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.accentPurple.withValues(alpha: 0.35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.t(
                                'حزمة تجميعية (${shipment.childShipments.length} شحنات) — حدد البكج للتسعير',
                                'Consolidated Bundle (${shipment.childShipments.length}) — Select Package Type',
                              ),
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.accentPurple,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...shipment.childShipments.map((c) => Text(
                                  '• ${c.trackingNumber}${c.orderRef != null && c.orderRef!.isNotEmpty ? ' (#${c.orderRef})' : ''}',
                                  style: GoogleFonts.cairo(fontSize: 11.5, fontWeight: FontWeight.w600),
                                )),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    if (shipment.isReturn) ...[
                      const SizedBox(height: 6),
                      const ReturnBadge(compact: true),
                    ],
                    if (shipment.isConsolidated) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.accentPurpleBgDark : AppColors.accentPurpleBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.accentPurple.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.layers_rounded, color: AppColors.accentPurple, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                AppStrings.t(
                                  'شحنة تجميعية — يكفي التقاط صورة الإثبات وتأكيد الاستلام بدون تحديد الطرد أو السعر.',
                                  'Consolidated shipment — capture pickup photo and confirm receipt without package type or pricing.',
                                ),
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentPurple,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ] else ...[
                      // Package Type Selection
                      Text(
                        'نوع البكج / الطرد',
                        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: selectedType?.id,
                            isExpanded: true,
                            hint: Text('اختر نوع البكج', style: GoogleFonts.cairo(fontSize: 12)),
                            items: types.map((type) {
                              return DropdownMenuItem<int>(
                                value: type.id,
                                child: Text(type.name, style: GoogleFonts.cairo(fontSize: 13)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setModalState(() {
                                final matches = types.where((t) => t.id == val);
                                if (matches.isNotEmpty) selectedType = matches.first;
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Weight and Pieces (hide weight for consolidated parent bundles)
                      if (shipment.childShipments.isNotEmpty)
                        AppTextField(
                          label: 'عدد القطع',
                          controller: piecesController,
                          keyboardType: TextInputType.number,
                          prefixIcon: Icons.inventory_2_outlined,
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                label: 'الوزن (كجم)',
                                controller: weightController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                prefixIcon: Icons.scale_outlined,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                label: 'عدد القطع',
                                controller: piecesController,
                                keyboardType: TextInputType.number,
                                prefixIcon: Icons.inventory_2_outlined,
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 14),
                    ],

                    // Handling Alerts
                    if (!shipment.isConsolidated && alerts.isNotEmpty) ...[
                      Text(
                        'تنبيهات المناولة الخاصة',
                        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: alerts.map((alert) {
                          final id = alert['id'] as int? ?? 0;
                          final isSelected = selectedAlertIds.contains(id);
                          return FilterChip(
                            label: Text(
                              alert['name'] ?? '',
                              style: GoogleFonts.cairo(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                color: isSelected
                                    ? AppColors.primary
                                    : (isDark ? AppColors.darkText : AppColors.lightText),
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: AppColors.primary.withValues(alpha: 0.2),
                            checkmarkColor: AppColors.primary,
                            onSelected: (val) {
                              setModalState(() {
                                if (val) {
                                  selectedAlertIds.add(id);
                                } else {
                                  selectedAlertIds.remove(id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Proof of Pickup Photo
                    Text(
                      'إثبات استلام الشحنة (صورة البكج)',
                      style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (pickedPhoto != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: photoBase64 != null
                                  ? Image.memory(
                                      base64Decode(photoBase64!),
                                      width: 60,
                                      height: 60,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      width: 60,
                                      height: 60,
                                      color: Colors.grey.shade300,
                                      child: const Icon(Icons.photo, color: Colors.grey),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    photoFilename ?? 'pickup_photo.jpg',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.cairo(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    'تم التقاط الصورة بنجاح',
                                    style: GoogleFonts.cairo(
                                      fontSize: 10,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.error),
                              tooltip: 'حذف الصورة',
                              onPressed: () {
                                setModalState(() {
                                  pickedPhoto = null;
                                  photoBase64 = null;
                                  photoFilename = null;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.camera_alt_outlined, size: 18),
                              label: Text('الكاميرا', style: GoogleFonts.cairo(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () async {
                                final picker = ImagePicker();
                                final image = await picker.pickImage(
                                  source: ImageSource.camera,
                                  imageQuality: 80,
                                  maxWidth: 1280,
                                );
                                if (image != null) {
                                  final bytes = await image.readAsBytes();
                                  if (!dialogCtx.mounted) return;
                                  setModalState(() {
                                    pickedPhoto = image;
                                    photoBase64 = base64Encode(bytes);
                                    photoFilename = image.name;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.photo_library_outlined, size: 18),
                              label: Text('المعرض', style: GoogleFonts.cairo(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () async {
                                final picker = ImagePicker();
                                final image = await picker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 80,
                                  maxWidth: 1280,
                                );
                                if (image != null) {
                                  final bytes = await image.readAsBytes();
                                  if (!dialogCtx.mounted) return;
                                  setModalState(() {
                                    pickedPhoto = image;
                                    photoBase64 = base64Encode(bytes);
                                    photoFilename = image.name;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),

                    AppTextField(
                      label: 'ملاحظات الاستلام',
                      controller: notesController,
                      maxLines: 2,
                      prefixIcon: Icons.edit_note_outlined,
                    ),
                    const SizedBox(height: 14),

                    if (modalError != null) ...[
                      InlineErrorBanner(
                        message: modalError!,
                        onDismiss: () => setModalState(() => modalError = null),
                      ),
                      const SizedBox(height: 14),
                    ],

                    AppButton(
                      text: isSubmitting ? 'جاري الاستلام...' : 'تأكيد الاستلام وتصنيف البكج',
                      icon: Icons.check_circle_outline,
                      isLoading: isSubmitting,
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              if (!shipment.isConsolidated &&
                                  shipment.childShipments.isNotEmpty &&
                                  selectedType == null) {
                                setModalState(() {
                                  modalError = 'يرجى تحديد نوع البكج لتسعير الحزمة التجميعية';
                                });
                                return;
                              }
                              setModalState(() {
                                isSubmitting = true;
                                modalError = null;
                              });
                              try {
                                final isConsolidated = shipment.isConsolidated;
                                final isBundle = shipment.childShipments.isNotEmpty;
                                final weight = (isConsolidated || isBundle) ? null : double.tryParse(weightController.text);
                                final pieces = isConsolidated ? null : int.tryParse(piecesController.text);

                                await opsRepo.receiveShipment(
                                  shipmentIdOrTracking: shipment.id,
                                  trackingNumber: shipment.trackingNumber,
                                  packageTypeId: isConsolidated ? null : selectedType?.id,
                                  weight: weight,
                                  volume: null,
                                  piecesCount: pieces,
                                  handlingAlertIds: isConsolidated
                                      ? null
                                      : (selectedAlertIds.isNotEmpty ? selectedAlertIds.toList() : null),
                                  notes: notesController.text.trim(),
                                  pickupPhotoBase64: photoBase64,
                                  pickupPhotoFilename: photoFilename,
                                );

                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                }
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('تم استلام الشحنة وتحديث بياناتها بنجاح', style: GoogleFonts.cairo()),
                                    backgroundColor: AppColors.success,
                                  ),
                                );
                                _loadDetails();
                                context.read<ReceivingCubit>().loadPendingShipments();
                              } catch (e) {
                                if (dialogCtx.mounted) {
                                  setModalState(() {
                                    isSubmitting = false;
                                    modalError = 'فشل الاستلام: $e';
                                  });
                                }
                              }
                            },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showDeliverToCustomerSheet(ShipmentModel shipment) {
    if (context.read<AuthViewModel>().user?.canDeliverShipment(shipment) != true) {
      return;
    }
    final opsRepo = context.read<OperationsRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cod = shipment.isReturn ? 0.0 : (shipment.financials?.codAmount ?? 0.0);
    final codFee = shipment.isReturn ? 0.0 : (shipment.financials?.codFee ?? 0.0);
    final currency = shipment.financials?.currency ?? 'SAR';
    bool codCollected = cod <= 0;
    final notesController = TextEditingController();
    bool isSubmitting = false;
    String? modalError;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(dialogCtx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'تسليم مباشر للعميل',
                      style: GoogleFonts.cairo(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'رقم الشحنة: ${shipment.trackingNumber}',
                      style: GoogleFonts.cairo(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w700),
                    ),
                    const Divider(height: 24),

                    // Receiver info
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('المستلم: ${shipment.receiver?.name ?? "غير محدد"}', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                          if (shipment.receiver?.phone.isNotEmpty == true)
                            Text('الهاتف: ${shipment.receiver?.phone}', style: GoogleFonts.cairo(fontSize: 12, color: AppColors.primary)),
                          if (shipment.receiver?.address?.isNotEmpty == true)
                            Text('العنوان: ${shipment.receiver?.address}', style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // COD info
                    if (cod > 0) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.payments_outlined, color: Colors.amber, size: 28),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(AppStrings.t('المبلغ المطلوب تحصيله (COD)', 'COD Amount to Collect'), style: GoogleFonts.cairo(fontSize: 11, color: Colors.amber.shade900)),
                                  Text('${cod.toStringAsFixed(2)} $currency', style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.amber.shade900)),
                                  if (codFee > 0)
                                    Text(
                                      '${AppStrings.t('يشمل رسوم COD:', 'Incl. COD fee:')} ${codFee.toStringAsFixed(2)} $currency',
                                      style: GoogleFonts.cairo(fontSize: 10, color: Colors.amber.shade900),
                                    ),
                                ],
                              ),
                            ),
                            Checkbox(
                              value: codCollected,
                              onChanged: (val) => setModalState(() => codCollected = val ?? false),
                              activeColor: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ] else ...[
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
                    ],

                    AppTextField(
                      label: 'ملاحظات التسليم',
                      controller: notesController,
                      maxLines: 2,
                      prefixIcon: Icons.edit_note_outlined,
                    ),
                    const SizedBox(height: 14),

                    if (modalError != null) ...[
                      InlineErrorBanner(
                        message: modalError!,
                        onDismiss: () => setModalState(() => modalError = null),
                      ),
                      const SizedBox(height: 14),
                    ],

                    AppButton(
                      text: isSubmitting ? 'جاري التسليم...' : 'تأكيد التسليم للعميل',
                      color: Colors.green.shade700,
                      icon: Icons.check_circle_outline,
                      isLoading: isSubmitting,
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              if (cod > 0 && !codCollected) {
                                setModalState(() {
                                  modalError = 'يرجى تأكيد استلام مبلغ COD أولاً';
                                });
                                return;
                              }
                              setModalState(() {
                                isSubmitting = true;
                                modalError = null;
                              });
                              try {
                                await opsRepo.deliverToCustomer(
                                  trackingNumber: shipment.trackingNumber,
                                  codCollected: codCollected,
                                  notes: notesController.text.trim(),
                                );
                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                }
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('تم تسليم الشحنة للعميل بنجاح', style: GoogleFonts.cairo()),
                                    backgroundColor: AppColors.success,
                                  ),
                                );
                                _loadDetails();
                              } catch (e) {
                                if (dialogCtx.mounted) {
                                  setModalState(() {
                                    isSubmitting = false;
                                    modalError = 'فشل التسليم: $e';
                                  });
                                }
                              }
                            },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showCreateReturnSheet(ShipmentModel shipment) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final repo = context.read<ShippingRepository>();
    String selectedReason = 'wrong_size';
    String selectedPickupMethod = 'drop_off';
    final notesCtrl = TextEditingController();
    bool isSubmitting = false;
    String? modalError;

    final reasons = <Map<String, String>>[
      {'code': 'damaged', 'label': AppStrings.t('تالف / مكسور', 'Damaged')},
      {'code': 'wrong_item', 'label': AppStrings.t('منتج خاطئ', 'Wrong Item')},
      {'code': 'wrong_size', 'label': AppStrings.t('مقاس غير مناسب', 'Wrong Size')},
      {'code': 'no_longer_needed', 'label': AppStrings.t('لم يعد مطلوباً', 'No Longer Needed')},
      {'code': 'customer_refused', 'label': AppStrings.t('رفض العميل الاستلام', 'Customer Refused')},
      {'code': 'unreachable', 'label': AppStrings.t('تعذر الوصول للعميل', 'Customer Unreachable')},
      {'code': 'other', 'label': AppStrings.t('سبب آخر', 'Other')},
    ];

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(dialogCtx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.deepOrange.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.assignment_return_rounded, color: Colors.deepOrange, size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.t('إنشاء طلب مرتجع', 'Create Return Request'),
                                style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                '${AppStrings.t('الشحنة الأصلية:', 'Original Shipment:')} ${shipment.trackingNumber}',
                                style: GoogleFonts.cairo(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: selectedReason,
                      decoration: InputDecoration(
                        labelText: AppStrings.t('سبب الإرجاع *', 'Return Reason *'),
                        labelStyle: GoogleFonts.cairo(fontSize: 13),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: reasons
                          .map((r) => DropdownMenuItem<String>(
                                value: r['code']!,
                                child: Text(r['label']!, style: GoogleFonts.cairo(fontSize: 14)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setModalState(() => selectedReason = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppStrings.t('طريقة استلام المرتجع', 'Return Pickup Method'),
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
                                AppStrings.t('تسليم في الفرع', 'Drop-off'),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selectedPickupMethod == 'drop_off'
                                      ? Colors.white
                                      : (isDark ? AppColors.darkText : AppColors.lightText),
                                ),
                              ),
                            ),
                            selected: selectedPickupMethod == 'drop_off',
                            selectedColor: AppColors.primary,
                            checkmarkColor: Colors.white,
                            onSelected: (_) => setModalState(() => selectedPickupMethod = 'drop_off'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: SizedBox(
                              width: double.infinity,
                              child: Text(
                                AppStrings.t('استلام عبر مندوب', 'Courier Pickup'),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selectedPickupMethod == 'courier_pickup'
                                      ? Colors.white
                                      : (isDark ? AppColors.darkText : AppColors.lightText),
                                ),
                              ),
                            ),
                            selected: selectedPickupMethod == 'courier_pickup',
                            selectedColor: AppColors.primary,
                            checkmarkColor: Colors.white,
                            onSelected: (_) => setModalState(() => selectedPickupMethod = 'courier_pickup'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: notesCtrl,
                      label: AppStrings.t('ملاحظات (اختياري)', 'Notes (Optional)'),
                      maxLines: 2,
                      prefixIcon: Icons.edit_note_outlined,
                    ),
                    const SizedBox(height: 14),
                    if (modalError != null) ...[
                      InlineErrorBanner(
                        message: modalError!,
                        onDismiss: () => setModalState(() => modalError = null),
                      ),
                      const SizedBox(height: 14),
                    ],
                    AppButton(
                      text: AppStrings.t('تأكيد إنشاء بوليصة المرتجع', 'Confirm Return Waybill'),
                      color: Colors.deepOrange.shade700,
                      isLoading: isSubmitting,
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              setModalState(() {
                                isSubmitting = true;
                                modalError = null;
                              });
                              try {
                                final ref = shipment.trackingNumber.isNotEmpty
                                    ? shipment.trackingNumber
                                    : shipment.name;
                                final created = await repo.createReturnShipment(
                                  trackingNumber: ref,
                                  returnReason: selectedReason,
                                  returnPickupMethod: selectedPickupMethod,
                                  notes: notesCtrl.text,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (!mounted) return;
                                context.read<ShipmentsViewModel>().loadShipments(isEmployee: false);
                                _showReturnCreatedDialog(created);
                              } catch (e) {
                                if (dialogCtx.mounted) {
                                  setModalState(() {
                                    isSubmitting = false;
                                    modalError = e.toString();
                                  });
                                }
                              }
                            },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showReturnCreatedDialog(ShipmentModel returnShipment) {
    final retWaybill = returnShipment.trackingNumber.isNotEmpty
        ? returnShipment.trackingNumber
        : returnShipment.name;
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.success),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppStrings.t('تم إنشاء بوليصة المرتجع', 'Return Waybill Created'),
                style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.t(
                'تم إصدار شحنة المرتجع بنجاح ويمكنك نسخ رقم البوليصة ومشاركتها مع العميل:',
                'The return shipment was created. Copy or share the waybill number with the customer:',
              ),
              style: GoogleFonts.cairo(fontSize: 12),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.deepOrange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.deepOrange.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      retWaybill,
                      style: GoogleFonts.cairo(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.deepOrange.shade800,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, size: 18, color: Colors.deepOrange),
                    onPressed: () => _copyToClipboard(
                      retWaybill,
                      AppStrings.t('تم نسخ رقم بوليصة المرتجع', 'Return waybill copied'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(AppStrings.t('إغلاق', 'Close'), style: GoogleFonts.cairo()),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.print_rounded, size: 16),
            label: Text(AppStrings.t('طباعة البوليصة', 'Print Waybill'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
            onPressed: () {
              WaybillPrintService.printWaybill(
                context,
                trackingOrName: retWaybill,
                isEmployee: false,
              );
            },
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              context.push('/shipment-details/${Uri.encodeComponent(retWaybill)}');
            },
            child: Text(
              AppStrings.t('عرض شحنة المرتجع', 'View Return Shipment'),
              style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
