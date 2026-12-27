import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/app_update_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../auth/cubits/auth_cubit.dart';

class ForceUpdateView extends StatefulWidget {
  final UpdateConfig? config;
  final String? currentVersion;

  const ForceUpdateView({
    super.key,
    this.config,
    this.currentVersion,
  });

  @override
  State<ForceUpdateView> createState() => _ForceUpdateViewState();
}

class _ForceUpdateViewState extends State<ForceUpdateView> {
  bool _rechecking = false;

  String _getStoreUrl() {
    if (widget.config != null) {
      return AppUpdateService.getStoreUrl(widget.config!);
    }
    return Platform.isIOS
        ? 'https://apps.apple.com/app/id0000000000'
        : 'https://play.google.com/store/apps/details?id=com.doneexpress.app';
  }

  Future<void> _openStore() async {
    final url = _getStoreUrl();
    final opened = await AppUpdateService.openStore(url);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تعذر فتح رابط المتجر تلقائياً: $url',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _recheck() async {
    if (_rechecking) return;
    setState(() => _rechecking = true);
    try {
      final result = await AppUpdateService().checkUpdate();
      if (!mounted) return;
      if (!result.isForceUpdate) {
        final authCubit = context.read<AuthCubit>();
        context.go(authCubit.state.isAuthenticated ? authCubit.state.homeRoute : '/login');
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'التحديث ما زال مطلوباً (الإصدار المطلوب: ${result.config.minRequiredVersion})',
            style: GoogleFonts.cairo(),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _rechecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notes = widget.config?.releaseNotes.trim();
    final targetVer = widget.config?.latestVersion.isNotEmpty == true
        ? widget.config!.latestVersion
        : (widget.config?.minRequiredVersion ?? '');

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                // Icon / Logo
                Center(
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.system_update_rounded,
                        color: AppColors.primary,
                        size: 48,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Title
                Text(
                  'تحديث رئيسي إلزامي',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 10),

                // Subtitle
                Text(
                  'يتطلب هذا الإصدار التحديث لمتابعة استخدام التطبيق والاستفادة من أحدث الميزات الأمنية والتشغيلية.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    height: 1.5,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 20),

                // Version badge
                if (widget.config != null)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        widget.currentVersion != null && widget.currentVersion!.isNotEmpty
                            ? 'إصدارك الحالي: ${widget.currentVersion}  •  الإصدار المطلوب: $targetVer'
                            : 'الإصدار الجديد: $targetVer',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),

                // Release notes
                if (notes != null && notes.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.new_releases_outlined, size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(
                              'أبرز ما في هذا التحديث:',
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          notes,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            height: 1.6,
                            color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const Spacer(),

                // Update Button
                AppButton(
                  text: 'تحديث التطبيق الآن',
                  icon: Icons.download_rounded,
                  onPressed: _openStore,
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _rechecking ? null : _recheck,
                  icon: _rechecking
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(
                    'التحقق مرة أخرى',
                    style: GoogleFonts.cairo(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
