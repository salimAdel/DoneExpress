import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../view_models/contract_view_model.dart';

class ContractView extends StatefulWidget {
  const ContractView({super.key});

  @override
  State<ContractView> createState() => _ContractViewState();
}

class _ContractViewState extends State<ContractView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ContractViewModel>().loadContract();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<ContractViewModel>();
    final contract = vm.contract;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.contract, style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
      ),
      body: vm.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: () => vm.loadContract(),
              color: AppColors.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Contract Header Card
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                contract?.title ?? 'عقد شحن تجاري معتمد',
                                style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  contract?.status ?? 'ساري',
                                  style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.success),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'الرقم المرجعي: ${contract?.reference ?? 'CON-2026-00001'}',
                            style: GoogleFonts.cairo(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w700),
                          ),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildDateItem('تاريخ السريان', contract?.dateStart ?? '2026-01-01', isDark),
                              _buildDateItem('تاريخ الانتهاء', contract?.dateEnd ?? '2026-12-31', isDark),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Pricing Rules List
                    Text(
                      'قائمة الأسعار المعتمدة (تعرفة الشحن الرسمية)',
                      style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),

                    if (contract?.pricingRules.isEmpty ?? true)
                      AppCard(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text('لا توجد قواعد تسعير مسجلة', style: GoogleFonts.cairo(color: Colors.grey)),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: contract!.pricingRules.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final rule = contract.pricingRules[idx];
                          return AppCard(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rule.destinationBranch,
                                      style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      rule.packageType,
                                      style: GoogleFonts.cairo(
                                        fontSize: 11,
                                        color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                      ),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${rule.basePrice.toStringAsFixed(0)} ${AppStrings.sar}',
                                      style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.primary),
                                    ),
                                    Text(
                                      'التوصيل خلال ${rule.estimatedDays} يوم',
                                      style: GoogleFonts.cairo(fontSize: 10, color: AppColors.success, fontWeight: FontWeight.bold),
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

  Widget _buildDateItem(String label, String date, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
        Text(date, style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

