import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/metric_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../view_models/dashboard_view_model.dart';
import '../../auth/view_models/auth_view_model.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DashboardViewModel>().loadDashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dashboardVm = context.watch<DashboardViewModel>();
    final authVm = context.watch<AuthViewModel>();
    final partner = authVm.user?.partner;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => dashboardVm.loadDashboard(),
        color: AppColors.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Store Hero Banner
              AppCard(
                color: isDark ? AppColors.darkCard : Colors.white,
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.storefront_rounded, color: AppColors.primary, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            partner?.name.isNotEmpty == true
                                ? partner!.name
                                : (authVm.user?.name ?? AppStrings.t('متجر الشحن المعتمد', 'Verified Shipping Store')),
                            style: GoogleFonts.cairo(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: AppColors.success,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                partner?.branchName ?? AppStrings.t('الفرع الرئيسي', 'Main Branch'),
                                style: GoogleFonts.cairo(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(isDark ? 0.2 : 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.success.withOpacity(0.4)),
                      ),
                      child: Text(
                        AppStrings.activeContract,
                        style: GoogleFonts.cairo(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // KPI Metrics 4-Grid
              LayoutBuilder(
                builder: (context, constraints) {
                  return GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: constraints.maxWidth > 400 ? 1.25 : 1.1,
                    children: [
                      MetricCard(
                        title: AppStrings.totalShipments,
                        value: '${dashboardVm.metrics.totalShipments}',
                        icon: Icons.inventory_2_outlined,
                        color: Colors.blue,
                        onTap: () => context.go('/shipments'),
                      ),
                      MetricCard(
                        title: AppStrings.inTransit,
                        value: '${dashboardVm.metrics.inTransitShipments}',
                        icon: Icons.local_shipping_outlined,
                        color: AppColors.warning,
                        onTap: () => context.go('/shipments'),
                      ),
                      MetricCard(
                        title: AppStrings.delivered,
                        value: '${dashboardVm.metrics.deliveredShipments}',
                        icon: Icons.task_alt_rounded,
                        color: AppColors.success,
                        onTap: () => context.go('/shipments'),
                      ),
                      MetricCard(
                        title: AppStrings.codPending,
                        value: '${dashboardVm.metrics.totalCodPending.toStringAsFixed(0)} ${AppStrings.sar}',
                        icon: Icons.account_balance_wallet_outlined,
                        color: AppColors.primary,
                        onTap: () => context.go('/calculator'),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),

              // Quick Actions Row
              Row(
                children: [
                  Expanded(
                    child: _buildQuickActionButton(
                      context,
                      title: AppStrings.newShipment,
                      icon: Icons.add_circle_outline,
                      color: AppColors.primary,
                      onTap: () => _showNewShipmentTypeSheet(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildQuickActionButton(
                      context,
                      title: AppStrings.tracking,
                      icon: Icons.radar_outlined,
                      color: Colors.blue,
                      onTap: () => context.go('/tracking'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildQuickActionButton(
                      context,
                      title: AppStrings.calculator,
                      icon: Icons.calculate_outlined,
                      color: Colors.teal,
                      onTap: () => context.go('/calculator'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Recent Shipments Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppStrings.recentShipments,
                    style: GoogleFonts.cairo(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/shipments'),
                    child: Text(
                      AppStrings.viewAll,
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Recent Shipments List
              if (dashboardVm.isLoading)
                const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: AppColors.primary)))
              else if (dashboardVm.recentShipments.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.inbox_outlined, size: 40, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                        const SizedBox(height: 8),
                        Text(
                          AppStrings.t('لا توجد شحنات حديثة', 'No recent shipments'),
                          style: GoogleFonts.cairo(color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: dashboardVm.recentShipments.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final item = dashboardVm.recentShipments[idx];
                    return AppCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () {
                        final target = item.displayWaybill;
                        context.push('/shipment-details/${Uri.encodeComponent(target)}');
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        item.displayWaybill,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.cairo(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      icon: const Icon(Icons.copy_rounded, size: 14),
                                      color: AppColors.primary,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () {
                                        Clipboard.setData(ClipboardData(text: item.displayWaybill));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text(AppStrings.copySuccess), duration: const Duration(seconds: 1)),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(status: item.status, label: item.statusLabel),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                item.receiver?.name ?? AppStrings.t('مستلم غير محدد', 'Unspecified recipient'),
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                ),
                              ),
                              if (item.branchName != null)
                                Text(
                                  item.branchName!,
                                  style: GoogleFonts.cairo(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNewShipmentTypeSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: BoxDecoration(
          color: Theme.of(ctx).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.t('اختر نوع الشحنة', 'Select Shipment Type'),
              style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0x1A2563EB),
                child: Icon(Icons.local_shipping_outlined, color: AppColors.primary),
              ),
              title: Text(AppStrings.t('شحنة عادية', 'Standard Shipment'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
              subtitle: Text(AppStrings.t('إصدار شحنة توصيل داخلية جديدة', 'Create a new local delivery shipment'), style: GoogleFonts.cairo(fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                context.go('/new-shipment');
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0x1A673AB7),
                child: Icon(Icons.move_to_inbox_outlined, color: Colors.deepPurple),
              ),
              title: Text(AppStrings.t('شحنة استيراد', 'Import Shipment'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
              subtitle: Text(AppStrings.t('إنشاء طلب شحنة استيراد دولية', 'Create an international import shipment request'), style: GoogleFonts.cairo(fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/shipments/import');
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0x1A7C3AED),
                child: Icon(Icons.layers_outlined, color: AppColors.accentPurple),
              ),
              title: Text(AppStrings.t('طلب تجميع شحنات', 'Consolidate Shipments'), style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
              subtitle: Text(AppStrings.t('دمج شحناتك الجاهزة للتجميع في شحنة واحدة', 'Bundle your ready shipments into one package'), style: GoogleFonts.cairo(fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/shipments/consolidate');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionButton(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(isDark ? 0.2 : 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}

