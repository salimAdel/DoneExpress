import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_button.dart';
import '../view_models/settings_view_model.dart';
import '../../auth/view_models/auth_view_model.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settingsVm = context.watch<SettingsViewModel>();
    final authVm = context.watch<AuthViewModel>();
    final user = authVm.user;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.settings, style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // User Profile Card
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, Color(0xFFFB7185)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'U',
                        style: GoogleFonts.cairo(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'المتجر الإلكتروني',
                          style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          user?.login ?? 'store@doneexpress.com',
                          style: GoogleFonts.cairo(fontSize: 12, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                        ),
                        if (user?.isEmployee == true && user?.activeBranch != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.store_mall_directory_outlined, size: 14, color: AppColors.primary),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  user!.activeBranch!.name,
                                  style: GoogleFonts.cairo(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Preferences Card
            AppCard(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  // Dark Mode Switch
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.dark_mode_outlined, color: Colors.amber, size: 20),
                    ),
                    title: Text(AppStrings.darkMode, style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                    trailing: Switch(
                      value: settingsVm.isDarkMode,
                      activeColor: AppColors.primary,
                      onChanged: (_) => settingsVm.toggleTheme(),
                    ),
                  ),
                  const Divider(height: 1),

                  // Language Setting
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.language_rounded, color: Colors.blue, size: 20),
                    ),
                    title: Text(AppStrings.appLanguage, style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () => settingsVm.setLanguage('ar'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: settingsVm.locale.languageCode == 'ar'
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.primary),
                            ),
                            child: Text(
                              AppStrings.arabicLabel,
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: settingsVm.locale.languageCode == 'ar' ? Colors.white : AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => settingsVm.setLanguage('en'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: settingsVm.locale.languageCode == 'en'
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.primary),
                            ),
                            child: Text(
                              AppStrings.englishLabel,
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: settingsVm.locale.languageCode == 'en' ? Colors.white : AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (kDebugMode) ...[
                    const Divider(height: 1),

                    // Backend Server URL
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.teal.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.dns_outlined, color: Colors.teal, size: 20),
                      ),
                      title: Text('عنوان خادم الربط', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        settingsVm.baseUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                      ),
                      trailing: const Icon(Icons.edit_outlined, size: 18),
                      onTap: () => _showEditUrlDialog(context, settingsVm),
                    ),
                  ],
                ],
              ),
            ),
            if (user?.isCustomer == true) ...[
              const SizedBox(height: 18),
              // Navigation Links Card
              AppCard(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.description_outlined, color: AppColors.primary, size: 20),
                      title: Text('العقد التجاري والأسعار', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                      onTap: () => context.push('/contract'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.contact_mail_outlined, color: Colors.blue, size: 20),
                      title: Text('دفتر العناوين المحفوظة', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                      onTap: () => context.push('/addresses'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 28),

            // Logout Button
            AppButton(
              text: AppStrings.logout,
              color: AppColors.error,
              isOutlined: true,
              icon: Icons.logout_rounded,
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    title: Text('تسجيل الخروج', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                    content: Text(
                      'هل أنت متأكد من رغبتك في تسجيل الخروج من الحساب؟',
                      style: GoogleFonts.cairo(fontSize: 13),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text('إلغاء', style: GoogleFonts.cairo(color: Colors.grey)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(
                          'تسجيل الخروج',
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
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showEditUrlDialog(BuildContext context, SettingsViewModel settingsVm) {
    final controller = TextEditingController(text: settingsVm.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تحديث رابط الخادم', style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: TextField(controller: controller),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              settingsVm.updateBaseUrl(controller.text);
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}

