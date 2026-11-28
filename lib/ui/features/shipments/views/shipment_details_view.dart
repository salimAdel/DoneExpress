import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../view_models/shipments_view_model.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/tracking_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../../data/repositories/operations_repository.dart';
import '../../operations/cubits/receiving_cubit.dart';

class ShipmentDetailsView extends StatefulWidget {
  final String trackingOrName;
  const ShipmentDetailsView({super.key, required this.trackingOrName});

  @override
  State<ShipmentDetailsView> createState() => _ShipmentDetailsViewState();
}

class _ShipmentDetailsViewState extends State<ShipmentDetailsView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ShipmentsViewModel>().loadShipmentDetails(widget.trackingOrName);
    });
  }

  void _confirmCancel(ShipmentModel shipment) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('إلغاء الشحنة', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'هل أنت متأكد من رغبتك في إلغاء هذه الشحنة؟ لا يمكن التراجع عن هذا الإجراء.',
                style: GoogleFonts.cairo(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                decoration: InputDecoration(
                  hintText: 'سبب الإلغاء (اختياري)',
                  hintStyle: GoogleFonts.cairo(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('رجوع', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await context.read<ShipmentsViewModel>().cancelShipment(
                    shipment.name,
                    reasonController.text.trim().isNotEmpty
                        ? reasonController.text.trim()
                        : 'طلب العميل إلغاء الشحنة',
                  );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      success ? 'تم إلغاء الشحنة بنجاح' : 'تعذر إلغاء الشحنة',
                      style: GoogleFonts.cairo(),
                    ),
                    backgroundColor: success ? AppColors.success : AppColors.error,
                  ),
                );
              }
            },
            child: Text('تأكيد الإلغاء', style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    ).whenComplete(() => reasonController.dispose());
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<ShipmentsViewModel>();
    final shipment = vm.currentShipment;
    final timeline = vm.currentTimeline;

    return Scaffold(
      appBar: AppBar(
        title: Text('تفاصيل الشحنة', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث البيانات',
            onPressed: () => vm.loadShipmentDetails(widget.trackingOrName),
          ),
          if (shipment != null)
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'مشاركة رقم التتبع',
              onPressed: () {
                final summary = 'تفاصيل شحنة دَن إكسبرس:\n'
                    'رقم البوليصة: ${shipment.trackingNumber}\n'
                    'الحالة: ${shipment.statusLabel}\n'
                    'المستلم: ${shipment.receiver?.name ?? "-"}\n'
                    'الوجهة: ${shipment.branchName ?? "-"}';
                _copyToClipboard(summary, 'تم نسخ ملخص الشحنة');
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => vm.loadShipmentDetails(widget.trackingOrName),
        color: AppColors.primary,
        child: vm.isLoadingDetails && shipment == null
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
                            vm.errorMessage ?? 'لم يتم العثور على بيانات الشحنة',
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
                            onPressed: () => vm.loadShipmentDetails(widget.trackingOrName),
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
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            shipment.trackingNumber,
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
                          onPressed: () => _copyToClipboard(shipment.trackingNumber, AppStrings.copySuccess),
                        ),
                      ],
                    ),
                    if (shipment.name != shipment.trackingNumber && shipment.name.isNotEmpty)
                      Text(
                        'كود الشحنة: ${shipment.name}',
                        style: GoogleFonts.cairo(
                          fontSize: 11,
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

    Widget imageWidget;
    if (photoUrl != null && photoUrl.isNotEmpty) {
      if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
        imageWidget = Image.network(
          photoUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Center(
            child: Icon(Icons.broken_image_outlined, color: Colors.grey, size: 36),
          ),
          loadingBuilder: (_, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const Center(child: CircularProgressIndicator(strokeWidth: 2));
          },
        );
      } else {
        try {
          String cleanBase64 = photoUrl;
          if (cleanBase64.contains(',')) {
            cleanBase64 = cleanBase64.split(',').last;
          }
          final decoded = base64Decode(cleanBase64.trim());
          imageWidget = Image.memory(
            decoded,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Center(
              child: Icon(Icons.broken_image_outlined, color: Colors.grey, size: 36),
            ),
          );
        } catch (_) {
          imageWidget = const Center(
            child: Icon(Icons.image_not_supported_outlined, color: Colors.grey, size: 36),
          );
        }
      }
    } else {
      imageWidget = Container(
        color: isDark ? AppColors.darkBackground : const Color(0xFFF1F5F9),
        child: const Center(
          child: Icon(Icons.photo_outlined, color: Colors.grey, size: 40),
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.camera_alt_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'إثبات استلام الشحنة (صورة البكج)',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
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
          GestureDetector(
            onTap: (photoUrl != null && photoUrl.isNotEmpty)
                ? () {
                    showDialog(
                      context: context,
                      builder: (ctx) => Dialog(
                        backgroundColor: Colors.transparent,
                        insetPadding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Align(
                              alignment: Alignment.topRight,
                              child: IconButton(
                                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                                onPressed: () => Navigator.pop(ctx),
                              ),
                            ),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: imageWidget,
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: double.infinity,
                height: 180,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    imageWidget,
                    if (photoUrl != null && photoUrl.isNotEmpty)
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.zoom_in, color: Colors.white, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                'اضغط للتكبير',
                                style: GoogleFonts.cairo(color: Colors.white, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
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

  // 6. Financials Card
  Widget _buildFinancialsCard(ShipmentModel shipment, bool isDark) {
    final fin = shipment.financials;
    final currency = fin?.currency ?? AppStrings.sar;
    final isCod = fin?.paymentMethod == 'cod' || (fin?.codAmount ?? 0) > 0;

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
                'البيانات والتفاصيل المالية',
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 20),
          _buildDetailRow(
            'طريقة الدفع:',
            isCod ? 'الدفع عند الاستلام (COD)' : 'مدفوع مسبقاً (Prepaid)',
            isDark,
          ),
          _buildDetailRow(
            'دافع تكلفة الشحن:',
            fin?.shippingCostPayer == 'receiver' ? 'المستلم' : 'المرسل (المتجر)',
            isDark,
          ),
          if (fin != null && fin.packageValue > 0)
            _buildDetailRow('قيمة الطرد المعلنة:', '${fin.packageValue.toStringAsFixed(2)} $currency', isDark),
          _buildDetailRow('أجرة الشحن:', '${fin?.shippingFee.toStringAsFixed(2) ?? 0} $currency', isDark),
          const Divider(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'المبلغ المطلوب تحصيله (COD):',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${fin?.codAmount.toStringAsFixed(2) ?? 0} $currency',
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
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
    final isEmployee = authVm.user?.isEmployee == true;
    final canCancel = shipment.status == 'created' || shipment.status == 'draft';
    final canReceive = isEmployee && (shipment.status == 'created' || shipment.status == 'draft');
    final canDeliver = isEmployee && (shipment.status == 'ready_for_pickup' || shipment.status == 'in_transit' || shipment.status == 'warehouse');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        if (canDeliver) ...[
          AppButton(
            text: 'تسليم مباشر للعميل وتحصيل COD',
            color: Colors.green.shade700,
            icon: Icons.handshake_outlined,
            onPressed: () {
              _showDeliverToCustomerSheet(shipment);
            },
          ),
          const SizedBox(height: 10),
        ],
        // Track button
        AppButton(
          text: 'تتبع الشحنة بالتفصيل',
          isOutlined: true,
          icon: Icons.search_rounded,
          onPressed: () {
            if (isEmployee) {
              context.push('/ops/lookup?q=${Uri.encodeComponent(shipment.trackingNumber)}');
            } else {
              context.push('/shipment-details/${Uri.encodeComponent(shipment.trackingNumber)}');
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
          Text(
            value,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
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
    final opsRepo = context.read<OperationsRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Load package types & alerts if not yet loaded
    List<PackageTypeModel> types = context.read<ReceivingCubit>().packageTypes;
    List<Map<String, dynamic>> alerts = context.read<ReceivingCubit>().handlingAlerts;

    if (types.isEmpty) {
      try {
        types = await opsRepo.getPackageTypes();
      } catch (_) {}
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
    final volumeController = TextEditingController(text: (shipment.package?.volume ?? 0.0).toString());
    final piecesController = TextEditingController(text: shipment.piecesCount > 0 ? shipment.piecesCount.toString() : '1');
    final notesController = TextEditingController();
    final selectedAlertIds = <int>{...shipment.handlingAlerts.map((a) => a.id)};
    bool isSubmitting = false;
    XFile? pickedPhoto;
    String? photoBase64;
    String? photoFilename;

    showModalBottomSheet(
      context: context,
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

                    // Weight and Pieces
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
                    const SizedBox(height: 12),

                    // Volume
                    AppTextField(
                      label: 'الحجم (م³ اختياري)',
                      controller: volumeController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      prefixIcon: Icons.aspect_ratio_outlined,
                    ),
                    const SizedBox(height: 14),

                    // Handling Alerts
                    if (alerts.isNotEmpty) ...[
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
                            label: Text(alert['name'] ?? '', style: GoogleFonts.cairo(fontSize: 11)),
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
                    const SizedBox(height: 20),

                    AppButton(
                      text: isSubmitting ? 'جاري الاستلام...' : 'تأكيد الاستلام وتصنيف البكج',
                      icon: Icons.check_circle_outline,
                      isLoading: isSubmitting,
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              setModalState(() => isSubmitting = true);
                              try {
                                final weight = double.tryParse(weightController.text);
                                final volume = double.tryParse(volumeController.text);
                                final pieces = int.tryParse(piecesController.text);

                                await opsRepo.receiveShipment(
                                  shipmentIdOrTracking: shipment.id,
                                  trackingNumber: shipment.trackingNumber,
                                  packageTypeId: selectedType?.id,
                                  weight: weight,
                                  volume: volume,
                                  piecesCount: pieces,
                                  handlingAlertIds: selectedAlertIds.isNotEmpty ? selectedAlertIds.toList() : null,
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
                                context.read<ShipmentsViewModel>().loadShipmentDetails(widget.trackingOrName);
                                context.read<ReceivingCubit>().loadPendingShipments();
                              } catch (e) {
                                setModalState(() => isSubmitting = false);
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('فشل الاستلام: $e', style: GoogleFonts.cairo()),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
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
    ).whenComplete(() {
      weightController.dispose();
      volumeController.dispose();
      piecesController.dispose();
      notesController.dispose();
    });
  }

  void _showDeliverToCustomerSheet(ShipmentModel shipment) {
    final opsRepo = context.read<OperationsRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cod = shipment.financials?.codAmount ?? 0.0;
    final currency = shipment.financials?.currency ?? 'SAR';
    bool codCollected = cod <= 0;
    final notesController = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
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
                                  Text('مبلغ التحصيل (COD)', style: GoogleFonts.cairo(fontSize: 11, color: Colors.amber.shade900)),
                                  Text('$cod $currency', style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.amber.shade900)),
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
                    ],

                    AppTextField(
                      label: 'ملاحظات التسليم',
                      controller: notesController,
                      maxLines: 2,
                      prefixIcon: Icons.edit_note_outlined,
                    ),
                    const SizedBox(height: 20),

                    AppButton(
                      text: isSubmitting ? 'جاري التسليم...' : 'تأكيد التسليم للعميل',
                      color: Colors.green.shade700,
                      icon: Icons.check_circle_outline,
                      isLoading: isSubmitting,
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              if (cod > 0 && !codCollected) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('يرجى تأكيد استلام مبلغ COD أولاً', style: GoogleFonts.cairo()),
                                    backgroundColor: Colors.amber.shade800,
                                  ),
                                );
                                return;
                              }
                              setModalState(() => isSubmitting = true);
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
                                context.read<ShipmentsViewModel>().loadShipmentDetails(widget.trackingOrName);
                              } catch (e) {
                                setModalState(() => isSubmitting = false);
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('فشل التسليم: $e', style: GoogleFonts.cairo()),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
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
    ).whenComplete(() {
      notesController.dispose();
    });
  }
}
