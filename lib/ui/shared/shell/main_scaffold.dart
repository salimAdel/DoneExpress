import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_strings.dart';
import '../../../data/models/branch_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/operations_repository.dart';
import '../widgets/qr_scanner_screen.dart';
import '../widgets/exit_confirmation_dialog.dart';
import '../../features/auth/view_models/auth_view_model.dart';
import '../../features/operations/cubits/receiving_cubit.dart';
import '../../features/operations/cubits/trips_cubit.dart';
import '../../features/settings/view_models/settings_view_model.dart';

class MainScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  final bool isEmployee;

  const MainScaffold({
    super.key,
    required this.navigationShell,
    this.isEmployee = false,
  });

  void _onTap(BuildContext context, int index) {
    if (!isEmployee && index == 2) {
      _showNewShipmentTypeSheet(context);
      return;
    }
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _showNewShipmentTypeSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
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
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Text(
              AppStrings.t('اختر نوع الشحنة', 'Choose Shipment Type'),
              style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            _buildSheetOption(
              ctx,
              isDark: isDark,
              icon: Icons.local_shipping_rounded,
              accent: AppColors.primary,
              title: AppStrings.t('شحنة عادية', 'Regular Shipment'),
              subtitle: AppStrings.t('إصدار شحنة توصيل داخلية جديدة', 'Create a new domestic delivery shipment'),
              onTap: () {
                Navigator.pop(ctx);
                navigationShell.goBranch(2, initialLocation: navigationShell.currentIndex == 2);
              },
            ),
            const SizedBox(height: 10),
            _buildSheetOption(
              ctx,
              isDark: isDark,
              icon: Icons.move_to_inbox_rounded,
              accent: AppColors.accentPurple,
              title: AppStrings.t('شحنة استيراد', 'Import Shipment'),
              subtitle: AppStrings.t('إنشاء طلب شحنة استيراد دولية', 'Create an international import shipment'),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/shipments/import');
              },
            ),
            const SizedBox(height: 10),
            _buildSheetOption(
              ctx,
              isDark: isDark,
              icon: Icons.layers_rounded,
              accent: Colors.teal,
              title: AppStrings.t('طلب تجميع شحنات', 'Consolidate Shipments'),
              subtitle: AppStrings.t('تجميع عدة شحنات جاهزة في شحنة واحدة', 'Combine ready shipments into one bundle'),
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

  Widget _buildSheetOption(
    BuildContext context, {
    required bool isDark,
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isDark ? AppColors.darkCard : AppColors.lightBackground,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showBranchSwitcher(BuildContext context, AuthViewModel authVm) async {
    final user = authVm.user;
    if (user == null || !user.isEmployee) return;
    List<BranchModel> branches = List<BranchModel>.from(user.allowedBranches);
    if (user.hasAllBranchesAccess && branches.length <= 1) {
      try {
        final opsRepo = context.read<OperationsRepository>();
        final all = await opsRepo.getBranches();
        if (all.isNotEmpty) branches = all;
      } catch (_) {}
    }
    if (!context.mounted || branches.isEmpty) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeId = user.activeBranch?.id ?? user.partner?.branchId;
    final selected = await showModalBottomSheet<BranchModel>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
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
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Text(
              AppStrings.t('تبديل الفرع النشط', 'Switch Active Branch'),
              style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: branches.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, idx) {
                  final b = branches[idx];
                  final isCurrent = b.id == activeId;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: isCurrent
                            ? AppColors.primary
                            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      ),
                    ),
                    tileColor: isCurrent
                        ? AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.08)
                        : (isDark ? AppColors.darkCard : AppColors.lightBackground),
                    leading: Icon(
                      Icons.location_on_rounded,
                      color: isCurrent ? AppColors.primary : Colors.grey,
                    ),
                    title: Text(
                      b.name,
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    subtitle: (b.code != null && b.code!.isNotEmpty)
                        ? Text(b.code!, style: GoogleFonts.cairo(fontSize: 11))
                        : null,
                    trailing: isCurrent
                        ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
                        : null,
                    onTap: () => Navigator.pop(ctx, b),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (selected != null && context.mounted) {
      final switched = await authVm.switchActiveBranch(selected);
      if (switched && context.mounted) {
        try {
          context.read<ReceivingCubit>().loadPendingShipments();
          context.read<TripsCubit>().loadTrips();
        } catch (_) {}
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.t('تم التبديل إلى فرع ${selected.name}', 'Switched to branch ${selected.name}'),
              style: GoogleFonts.cairo(),
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  void _confirmLogout(BuildContext context, AuthViewModel authVm) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppStrings.logout, style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
        content: Text(
          AppStrings.t(
            'هل أنت متأكد من رغبتك في تسجيل الخروج من الحساب؟',
            'Are you sure you want to log out?',
          ),
          style: GoogleFonts.cairo(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppStrings.cancel, style: GoogleFonts.cairo(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppStrings.logout,
              style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      await authVm.logout();
      if (context.mounted) {
        context.go('/login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authVm = context.watch<AuthViewModel>();
    final settingsVm = context.watch<SettingsViewModel>();
    final partner = authVm.user?.partner;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (navigationShell.currentIndex != 0) {
          navigationShell.goBranch(0);
          return;
        }
        await AppExitConfirmation.confirmAndExit(context);
      },
      child: Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        titleSpacing: 14,
        elevation: 0,
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Image.asset(
                isDark ? 'assets/images/logo-white.png' : 'assets/images/logo.png',
                height: 28,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Text(
                  'DoneExpress',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
            if (isEmployee) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  AppStrings.t('العمليات', 'Ops'),
                  style: GoogleFonts.cairo(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          // Store / Employee Branch Pill (tappable for employees with multiple allowed branches)
          if ((authVm.user?.activeBranch?.name ?? partner?.branchName) != null)
            Builder(builder: (ctx) {
              final u = authVm.user;
              final canSwitch = isEmployee &&
                  u != null &&
                  (u.allowedBranches.length > 1 || u.hasAllBranchesAccess);
              return GestureDetector(
                onTap: canSwitch ? () => _showBranchSwitcher(context, authVm) : null,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: canSwitch
                          ? AppColors.primary.withValues(alpha: 0.45)
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on, size: 11, color: AppColors.primary),
                      const SizedBox(width: 3),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 80),
                        child: Text(
                          u?.activeBranch?.name ?? partner?.branchName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.cairo(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white70 : const Color(0xFF334155),
                          ),
                        ),
                      ),
                      if (canSwitch) ...[
                        const SizedBox(width: 2),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 13, color: AppColors.primary),
                      ],
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(width: 4),

          // Quick Lookup button for employee
          if (isEmployee) ...[
            IconButton(
              icon: const Icon(Icons.qr_code_scanner, size: 20, color: AppColors.primary),
              tooltip: AppStrings.opsLookup,
              onPressed: () async {
                final scanned = await QrScannerScreen.open(
                  context,
                  title: AppStrings.t('مسح باركود الشحنة', 'Scan Shipment Barcode'),
                );
                if (context.mounted) {
                  if (scanned != null && scanned.isNotEmpty) {
                    context.push('/ops/lookup?q=$scanned');
                  } else {
                    context.push('/ops/lookup');
                  }
                }
              },
            ),
          ],

          // Theme Toggle Icon
          IconButton(
            icon: Icon(
              settingsVm.isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 20,
              color: settingsVm.isDarkMode ? Colors.amber : const Color(0xFF64748B),
            ),
            onPressed: () => settingsVm.toggleTheme(),
          ),
          // Logout Icon
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 20, color: AppColors.error),
            tooltip: AppStrings.logout,
            onPressed: () => _confirmLogout(context, authVm),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: _buildCustomBottomBar(context, isDark),
      ),
    );
  }

  Widget _buildCustomBottomBar(BuildContext context, bool isDark) {
    final user = context.watch<AuthViewModel>().user;
    final items = isEmployee ? _employeeItemsFor(user) : _customerItems;
    final currentIndex = navigationShell.currentIndex;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.35)
                : const Color(0xFF0F172A).withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (i) {
              final item = items[i];
              final branchIndex = item.branchIndex;
              final isSelected = currentIndex == branchIndex;

              if (item.isSpecial) {
                // Elevated Center Action Button (for Customer: Create Shipment)
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _onTap(context, branchIndex);
                  },
                  child: AnimatedScale(
                    scale: isSelected ? 1.08 : 1.0,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryDark],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.38),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                );
              }

              return Expanded(
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _onTap(context, branchIndex);
                  },
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark
                              ? AppColors.primary.withValues(alpha: 0.18)
                              : AppColors.primary.withValues(alpha: 0.1))
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          scale: isSelected ? 1.15 : 1.0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutBack,
                          child: Icon(
                            isSelected ? item.selectedIcon : item.icon,
                            color: isSelected
                                ? AppColors.primary
                                : (isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF64748B)),
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 3),
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: GoogleFonts.cairo(
                            fontSize: isSelected ? 11 : 10,
                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected
                                ? AppColors.primary
                                : (isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF64748B)),
                          ),
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(height: 3),
                        // Indicator pill
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          width: isSelected ? 16 : 0,
                          height: 3,
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  List<_NavItem> get _customerItems => [
    _NavItem(
      branchIndex: 0,
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard_rounded,
      label: AppStrings.t('الرئيسية', 'Home'),
    ),
    _NavItem(
      branchIndex: 1,
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2_rounded,
      label: AppStrings.t('الشحنات', 'Shipments'),
    ),
    _NavItem(
      branchIndex: 2,
      icon: Icons.add_circle_outline_rounded,
      selectedIcon: Icons.add_circle_rounded,
      label: AppStrings.t('جديدة', 'New'),
      isSpecial: true,
    ),
    _NavItem(
      branchIndex: 3,
      icon: Icons.radar_outlined,
      selectedIcon: Icons.radar_rounded,
      label: AppStrings.t('التتبع', 'Tracking'),
    ),
    _NavItem(
      branchIndex: 4,
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
      label: AppStrings.settings,
    ),
  ];

  List<_NavItem> _employeeItemsFor(UserModel? user) {
    final perms = user?.permissions;
    final items = <_NavItem>[
      _NavItem(
        branchIndex: 0,
        icon: Icons.space_dashboard_outlined,
        selectedIcon: Icons.space_dashboard_rounded,
        label: AppStrings.t('الرئيسية', 'Home'),
      ),
    ];
    if (perms?.canReceive == true) {
      items.add(_NavItem(
        branchIndex: 1,
        icon: Icons.inventory_2_outlined,
        selectedIcon: Icons.inventory_2_rounded,
        label: AppStrings.t('الاستلام', 'Receive'),
      ));
    }
    if (user?.canAccessTrips == true) {
      items.add(_NavItem(
        branchIndex: 2,
        icon: Icons.local_shipping_outlined,
        selectedIcon: Icons.local_shipping_rounded,
        label: AppStrings.opsTrips,
      ));
    }
    if (perms?.canDeliver == true) {
      items.add(_NavItem(
        branchIndex: 3,
        icon: Icons.handshake_outlined,
        selectedIcon: Icons.handshake_rounded,
        label: AppStrings.t('التسليم', 'Delivery'),
      ));
    }
    items.add(_NavItem(
      branchIndex: 4,
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
      label: AppStrings.settings,
    ));
    return items;
  }
}

class _NavItem {
  final int branchIndex;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool isSpecial;

  const _NavItem({
    required this.branchIndex,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.isSpecial = false,
  });
}
