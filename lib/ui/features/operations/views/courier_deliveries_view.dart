import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/repositories/operations_repository.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../../../shared/widgets/return_badge.dart';
import '../../../shared/widgets/shelf_location_badge.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../widgets/failed_delivery_sheet.dart';
import '../widgets/final_delivery_sheet.dart';

/// Courier Tab 1: "My Deliveries" (شحناتي للتوصيل)
/// Displays home_delivery shipments assigned to the logged-in courier or hybrid employee-courier.
class CourierDeliveriesView extends StatefulWidget {
  final bool assignedToMe;
  final bool showAppBar;

  const CourierDeliveriesView({
    super.key,
    this.assignedToMe = true,
    this.showAppBar = false,
  });

  @override
  State<CourierDeliveriesView> createState() => _CourierDeliveriesViewState();
}

class _CourierDeliveriesViewState extends State<CourierDeliveriesView> {
  final _searchCtrl = TextEditingController();
  List<ShipmentModel> _shipments = [];
  bool _loading = true;
  String? _error;

  final Map<String, bool> _resendingMap = {};
  final Map<String, int> _cooldownMap = {};
  Timer? _tickTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final list = await context.read<OperationsRepository>().getReadyForDelivery(
            assignedToMe: widget.assignedToMe,
            search: _searchCtrl.text.trim().isNotEmpty ? _searchCtrl.text.trim() : null,
          );
      if (!mounted) return;
      setState(() {
        _shipments = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _startCooldown(String tracking, [int seconds = 60]) {
    _cooldownMap[tracking] = seconds;
    _tickTimer ??= Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      bool anyActive = false;
      final keys = List<String>.from(_cooldownMap.keys);
      for (final k in keys) {
        final v = (_cooldownMap[k] ?? 0) - 1;
        if (v <= 0) {
          _cooldownMap.remove(k);
        } else {
          _cooldownMap[k] = v;
          anyActive = true;
        }
      }
      if (!anyActive) {
        t.cancel();
        _tickTimer = null;
      }
      setState(() {});
    });
    setState(() {});
  }

  Future<void> _resendOtp(ShipmentModel shipment) async {
    final tracking = shipment.trackingNumber;
    if (_resendingMap[tracking] == true || (_cooldownMap[tracking] ?? 0) > 0) return;

    setState(() => _resendingMap[tracking] = true);
    try {
      await context.read<OperationsRepository>().resendDeliveryCode(tracking);
      if (!mounted) return;
      _startCooldown(tracking, 60);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t(
              'تم إرسال كود الاستلام (OTP) للعميل بنجاح ✅',
              'Delivery OTP code resent to receiver ✅',
            ),
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _resendingMap.remove(tracking));
    }
  }

  String _cleanPhone(String raw) {
    return raw.replaceAll(RegExp(r'[^\d+]'), '');
  }

  Future<void> _callPhone(String phone) async {
    final clean = _cleanPhone(phone);
    if (clean.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: clean);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _openWhatsApp(String phone, String tracking) async {
    var clean = _cleanPhone(phone).replaceAll('+', '');
    if (clean.isEmpty) return;
    if (clean.startsWith('00')) {
      clean = clean.substring(2);
    }
    final msg = Uri.encodeComponent(
      AppStrings.t(
        'مرحباً، أنا مندوب التوصيل من دَن إكسبرس بخصوص شحنتك رقم $tracking',
        'Hello, I am your DoneExpress delivery courier for shipment $tracking',
      ),
    );
    final uri = Uri.parse('https://wa.me/$clean?text=$msg');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = context.watch<AuthViewModel>().user;
    final canReportFailed =
        user?.permissions.canReportFailedDelivery == true || user?.isCourier == true;

    final totalCod = _shipments.fold<double>(
      0.0,
      (sum, s) => sum + (s.isReturn ? 0.0 : (s.financials?.codAmount ?? 0.0)),
    );
    final currency = _shipments.isNotEmpty
        ? (_shipments.first.financials?.currency ?? AppStrings.sar)
        : AppStrings.sar;

    final content = RefreshIndicator(
      onRefresh: _load,
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          // Top Summary Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.25),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.t('شحناتي للتوصيل اليوم', 'My Assigned Deliveries'),
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_shipments.length} ${AppStrings.t('شحنة جاهزة للتسليم', 'shipments ready')}',
                        style: GoogleFonts.cairo(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppStrings.t('إجمالي التحصيل', 'Total COD'),
                        style: GoogleFonts.cairo(fontSize: 10, color: Colors.white70),
                      ),
                      Text(
                        '${totalCod.toStringAsFixed(2)} $currency',
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Search + QR bar
          AppTextField(
            hint: AppStrings.t('ابحث برقم الشحنة أو اسم/جوال المستلم...', 'Search by waybill, receiver name or phone...'),
            controller: _searchCtrl,
            prefixIcon: Icons.qr_code_scanner,
            onPrefixIconTap: () async {
              final scanned = await QrScannerScreen.open(
                context,
                title: AppStrings.t('مسح باركود الشحنة', 'Scan Shipment Barcode'),
              );
              if (scanned != null && scanned.isNotEmpty) {
                _searchCtrl.text = scanned;
                _load();
              }
            },
            suffixIcon: IconButton(
              icon: Icon(_searchCtrl.text.isNotEmpty ? Icons.close : Icons.search),
              onPressed: () {
                if (_searchCtrl.text.isNotEmpty) {
                  _searchCtrl.clear();
                }
                _load();
              },
            ),
            onSubmitted: (_) => _load(),
          ),
          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (_error != null)
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.error, size: 36),
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: GoogleFonts.cairo(color: AppColors.error, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: Text(AppStrings.t('إعادة المحاولة', 'Retry'), style: GoogleFonts.cairo()),
                  ),
                ],
              ),
            )
          else if (_shipments.isEmpty)
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
              child: Column(
                children: [
                  Icon(
                    Icons.delivery_dining_rounded,
                    size: 56,
                    color: isDark ? AppColors.darkSubtext : Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.t('لا توجد شحنات معيّنة لك للتوصيل حالياً', 'No assigned deliveries right now'),
                    style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppStrings.t(
                      'اسحب للأسفل لتحديث القائمة عند إسناد شحنات جديدة من الفرع',
                      'Pull down to refresh when new shipments are assigned to you',
                    ),
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ..._shipments.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildDeliveryCard(context, s, isDark, canReportFailed),
              ),
            ),
        ],
      ),
    );

    if (!widget.showAppBar) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppStrings.t('شحناتي للتوصيل (كمندوب)', 'My Assigned Deliveries'),
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: content,
    );
  }

  Widget _buildDeliveryCard(
    BuildContext context,
    ShipmentModel s,
    bool isDark,
    bool canReportFailed,
  ) {
    final fin = s.financials;
    final codAmount = s.isReturn ? 0.0 : (fin?.codAmount ?? 0.0);
    final packageValue = s.isReturn ? 0.0 : (fin?.packageValue ?? 0.0);
    final shippingFee = s.isReturn ? 0.0 : (fin?.shippingFee ?? 0.0);
    final codFee = s.isReturn ? 0.0 : (fin?.codFee ?? 0.0);
    final hasCod = codAmount > 0;
    final curr = fin?.currency ?? AppStrings.sar;
    final phone = s.receiver?.phone ?? '';
    final address = s.receiver?.address ?? '';
    final isResending = _resendingMap[s.trackingNumber] == true;
    final cooldown = _cooldownMap[s.trackingNumber] ?? 0;

    return AppCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Tracking Number + Badges
          InkWell(
            onTap: () => context.push(
              '/shipment-details/${Uri.encodeComponent(s.trackingNumber)}',
            ),
            child: Row(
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
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                      if (s.isReturn) const ReturnBadge(compact: true),
                      if (s.shelf != null && s.shelf!.name.isNotEmpty)
                        ShelfLocationBadge(shelf: s.shelf, compact: true),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(status: s.status, label: s.statusLabel),
              ],
            ),
          ),
          const Divider(height: 18),

          // Receiver Info + Direct Call & WhatsApp buttons
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person_outline_rounded, size: 16, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            s.receiver?.name ?? AppStrings.t('غير محدد', 'Unspecified'),
                            style: GoogleFonts.cairo(fontSize: 13.5, fontWeight: FontWeight.w800),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined, size: 15, color: Colors.grey),
                          const SizedBox(width: 6),
                          Text(
                            phone,
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (address.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.location_on_outlined, size: 15, color: Colors.grey),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              address,
                              style: GoogleFonts.cairo(
                                fontSize: 11.5,
                                color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (phone.isNotEmpty) ...[
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _QuickContactButton(
                      icon: Icons.call_rounded,
                      color: Colors.green.shade700,
                      tooltip: AppStrings.t('اتصال', 'Call'),
                      onTap: () => _callPhone(phone),
                    ),
                    const SizedBox(width: 6),
                    _QuickContactButton(
                      icon: Icons.chat_rounded,
                      color: const Color(0xFF25D366),
                      tooltip: AppStrings.t('واتساب', 'WhatsApp'),
                      onTap: () => _openWhatsApp(phone, s.trackingNumber),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          // Financial COD Breakdown Box
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: hasCod
                  ? (isDark ? const Color(0xFF3B1E1E) : const Color(0xFFFEF2F2))
                  : (isDark ? const Color(0xFF1E3A2F) : const Color(0xFFF0FDF4)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasCod
                    ? Colors.red.withValues(alpha: 0.35)
                    : Colors.green.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      hasCod
                          ? AppStrings.t('المطلوب تحصيله عند التسليم', 'Amount to Collect')
                          : AppStrings.t('حالة الدفع', 'Payment Status'),
                      style: GoogleFonts.cairo(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: hasCod ? Colors.red.shade700 : Colors.green.shade700,
                      ),
                    ),
                    Text(
                      hasCod
                          ? '${codAmount.toStringAsFixed(2)} $curr'
                          : AppStrings.t('مدفوعة بالكامل — لا تحصيل', 'Prepaid — No Collection'),
                      style: GoogleFonts.cairo(
                        fontSize: hasCod ? 14 : 11.5,
                        fontWeight: FontWeight.w900,
                        color: hasCod ? Colors.red.shade700 : Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
                if (hasCod) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    children: [
                      if (packageValue > 0)
                        Text(
                          '${AppStrings.t('البضاعة:', 'Goods:')} ${packageValue.toStringAsFixed(2)}',
                          style: GoogleFonts.cairo(fontSize: 10.5, color: Colors.grey.shade700),
                        ),
                      if (fin?.shippingCostPayer == 'receiver' && shippingFee > 0)
                        Text(
                          '${AppStrings.t('الشحن:', 'Shipping:')} ${shippingFee.toStringAsFixed(2)}',
                          style: GoogleFonts.cairo(fontSize: 10.5, color: Colors.grey.shade700),
                        ),
                      if (codFee > 0)
                        Text(
                          '${AppStrings.t('رسوم COD:', 'COD Fee:')} ${codFee.toStringAsFixed(2)}',
                          style: GoogleFonts.cairo(fontSize: 10.5, color: Colors.grey.shade700),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Card Action Buttons: Deliver | Resend OTP | Failed Delivery
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: () {
                    FinalDeliverySheet.open(
                      context,
                      shipment: s,
                      onDelivered: _load,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.verified_user_outlined, size: 17),
                  label: Text(
                    AppStrings.t('تسليم الشحنة', 'Deliver'),
                    style: GoogleFonts.cairo(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Resend OTP
              Tooltip(
                message: AppStrings.t('إعادة إرسال كود الاستلام OTP', 'Resend Delivery OTP'),
                child: OutlinedButton(
                  onPressed: (isResending || cooldown > 0) ? null : () => _resendOtp(s),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    side: BorderSide(color: AppColors.primary.withValues(alpha: 0.45)),
                  ),
                  child: isResending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.sms_outlined, size: 16, color: AppColors.primary),
                            if (cooldown > 0) ...[
                              const SizedBox(width: 4),
                              Text(
                                '${cooldown}s',
                                style: GoogleFonts.cairo(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ),
              if (canReportFailed) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: AppStrings.t('تعذر التسليم', 'Failed Delivery'),
                  child: OutlinedButton(
                    onPressed: () {
                      FailedDeliverySheet.open(
                        context,
                        shipment: s,
                        onReported: _load,
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
                    ),
                    child: const Icon(Icons.report_problem_outlined, size: 17, color: AppColors.error),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickContactButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _QuickContactButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}
