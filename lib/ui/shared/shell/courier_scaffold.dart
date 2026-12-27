import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../widgets/exit_confirmation_dialog.dart';
import '../../features/auth/view_models/auth_view_model.dart';
import '../../features/settings/view_models/settings_view_model.dart';

/// Dedicated 3-tab shell for Courier Mode (وضع المندوب):
///   Tab 0: شحناتي للتوصيل (My Deliveries)
///   Tab 1: استلام من التجار (First-Mile Pickup — visible only when `can_receive == true`)
///   Tab 2: عهدتي وعمولاتي (Custody & Commissions)
class CourierScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const CourierScaffold({
    super.key,
    required this.navigationShell,
  });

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
    final user = authVm.user;
    final branchName = user?.activeBranch?.name ?? user?.partner?.branchName;

    final tabs = <_CourierTab>[
      _CourierTab(
        branchIndex: 0,
        icon: Icons.delivery_dining_outlined,
        selectedIcon: Icons.delivery_dining_rounded,
        label: AppStrings.t('شحناتي للتوصيل', 'My Deliveries'),
      ),
      if (user?.permissions.canReceive == true)
        _CourierTab(
          branchIndex: 1,
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
          label: AppStrings.t('استلام من التجار', 'Pickup'),
        ),
      _CourierTab(
        branchIndex: 2,
        icon: Icons.account_balance_wallet_outlined,
        selectedIcon: Icons.account_balance_wallet_rounded,
        label: AppStrings.t('عهدتي وعمولاتي', 'Custody & Pay'),
      ),
    ];

    final currentIndex = navigationShell.currentIndex;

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
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.teal.withValues(alpha: isDark ? 0.25 : 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                AppStrings.t('مندوب', 'Courier'),
                style: GoogleFonts.cairo(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.teal.shade600,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (branchName != null && branchName.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 16),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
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
                      branchName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white70 : const Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          IconButton(
            icon: Icon(
              settingsVm.isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 20,
              color: settingsVm.isDarkMode ? Colors.amber : const Color(0xFF64748B),
            ),
            onPressed: () => settingsVm.toggleTheme(),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 20, color: AppColors.error),
            tooltip: AppStrings.logout,
            onPressed: () => _confirmLogout(context, authVm),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: Container(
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
              children: tabs.map((tab) {
                final isSelected = currentIndex == tab.branchIndex;
                return Expanded(
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      navigationShell.goBranch(
                        tab.branchIndex,
                        initialLocation: tab.branchIndex == currentIndex,
                      );
                    },
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.1)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isSelected ? tab.selectedIcon : tab.icon,
                            color: isSelected
                                ? AppColors.primary
                                : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                            size: 22,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tab.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cairo(
                              fontSize: isSelected ? 11 : 10,
                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              color: isSelected
                                  ? AppColors.primary
                                  : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                            ),
                          ),
                          const SizedBox(height: 3),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: isSelected ? 18 : 0,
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
              }).toList(),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _CourierTab {
  final int branchIndex;
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const _CourierTab({
    required this.branchIndex,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}
