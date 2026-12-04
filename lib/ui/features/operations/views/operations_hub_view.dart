import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../../../shared/widgets/app_card.dart';

class OperationsHubView extends StatelessWidget {
  const OperationsHubView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authVm = context.watch<AuthViewModel>();
    final user = authVm.user;
    final partner = user?.partner;

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Welcome & Branch Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, Color(0xFF1E3A8A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'مرحباً بك، ${user?.name ?? 'الموظف'}',
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'بوابة الموظف والفرع',
                          style: GoogleFonts.cairo(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.location_on, size: 14, color: Colors.white70),
                      const SizedBox(width: 4),
                      Text(
                        'الفرع الحالي: ${partner?.branchName ?? 'الفرع الرئيسي'}',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            Text(
              'العمليات وإدارة الشحنات الميدانية',
              style: GoogleFonts.cairo(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 12),

            // Operations Cards Grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
              children: [
                _buildActionCard(
                  context,
                  title: 'استعراض الشحنات',
                  subtitle: 'عرض وبحث وتصفية كل الشحنات',
                  icon: Icons.all_inbox_rounded,
                  color: Colors.deepPurple.shade600,
                  onTap: () => context.push('/ops/shipments'),
                ),
                if (user?.permissions.canReceive ?? true)
                  _buildActionCard(
                    context,
                    title: 'استلام الشحنات والبكجات',
                    subtitle: 'استلام قيد الانتظار وتصنيف الطرود',
                    icon: Icons.inventory_2_outlined,
                    color: Colors.blue.shade700,
                    onTap: () => context.go('/ops/receive'),
                  ),
                _buildActionCard(
                  context,
                  title: 'رحلات النقل والتجميع',
                  subtitle: 'إنشاء رحلات، تجميع، وتفكيك',
                  icon: Icons.local_shipping_outlined,
                  color: Colors.indigo.shade600,
                  onTap: () => context.go('/ops/trips'),
                ),
                _buildActionCard(
                  context,
                  title: 'استعلام سريع ومسح',
                  subtitle: 'تتبع باركود ومسار الشحنات',
                  icon: Icons.qr_code_scanner_rounded,
                  color: Colors.teal.shade700,
                  onTap: () => context.push('/ops/lookup'),
                ),
                if (user?.permissions.canDeliver ?? true)
                  _buildActionCard(
                    context,
                    title: 'تسليم مباشر للعميل',
                    subtitle: 'تسليم يدوي وتحصيل المبالغ COD',
                    icon: Icons.handshake_outlined,
                    color: Colors.green.shade700,
                    onTap: () => context.go('/ops/deliver'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(isDark ? 0.2 : 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.cairo(
                  fontSize: 10,
                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
