import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../view_models/calculator_view_model.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/package_type_model.dart';

class CalculatorView extends StatefulWidget {
  const CalculatorView({super.key});

  @override
  State<CalculatorView> createState() => _CalculatorViewState();
}

class _CalculatorViewState extends State<CalculatorView> {
  final _codController = TextEditingController(text: '150');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CalculatorViewModel>().initialize();
    });
  }

  @override
  void dispose() {
    _codController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<CalculatorViewModel>();
    final result = vm.result;
    final destinations = vm.branches?.allowedDestinations ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.calculator, style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
      ),
      body: vm.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Calculation Form Card
                  AppCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('مسار الشحنة والوجهة', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<BranchModel>(
                          value: vm.selectedDestination,
                          decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
                          items: destinations.map((b) => DropdownMenuItem(value: b, child: Text(b.name))).toList(),
                          onChanged: (val) {
                            if (val != null) vm.setDestination(val);
                          },
                        ),
                        const SizedBox(height: 18),

                        Text('نوع الصندوق / الطرد', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<PackageTypeModel>(
                          value: vm.selectedPackageType,
                          decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
                          items: vm.packageTypes.map((t) => DropdownMenuItem(value: t, child: Text(t.name))).toList(),
                          onChanged: (val) {
                            if (val != null) vm.setPackageType(val);
                          },
                        ),
                        const SizedBox(height: 18),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('الوزن التقديري:', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                            Text('${vm.weight.toStringAsFixed(1)} ${AppStrings.kg}',
                                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary)),
                          ],
                        ),
                        Slider(
                          value: vm.weight,
                          min: 1.0,
                          max: 30.0,
                          divisions: 29,
                          activeColor: AppColors.primary,
                          onChanged: (w) => vm.setWeight(w),
                        ),
                        const SizedBox(height: 14),

                        Text('طريقة الدفع', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Text('الدفع عند الاستلام (COD)'),
                                selected: vm.paymentMethod == 'cod',
                                selectedColor: AppColors.primary,
                                onSelected: (_) => vm.setPaymentMethod('cod'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: const Text('مدفوع مسبقاً'),
                                selected: vm.paymentMethod == 'prepaid',
                                selectedColor: AppColors.primary,
                                onSelected: (_) => vm.setPaymentMethod('prepaid'),
                              ),
                            ),
                          ],
                        ),
                        if (vm.paymentMethod == 'cod') ...[
                          const SizedBox(height: 14),
                          AppTextField(
                            controller: _codController,
                            label: 'قيمة السلعة المراد تحصيلها (SAR)',
                            keyboardType: TextInputType.number,
                            onChanged: (val) => vm.setCodAmount(double.tryParse(val) ?? 0.0),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Calculated Quote Result Card
                  AppCard(
                    color: isDark ? const Color(0xFF131A2B) : const Color(0xFFFFF1F1),
                    border: Border.all(color: AppColors.primary.withOpacity(0.3), width: 1.5),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'فاتورة التسعير المقدرة',
                              style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            if (vm.isCalculating)
                              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text('تسعير معتمد وفق العقد', style: GoogleFonts.cairo(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.success)),
                              ),
                          ],
                        ),
                        const Divider(height: 24),
                        _buildRow('أجرة الشحن الأساسية:', '${result?.basePrice ?? 49} ${AppStrings.sar}', isDark),
                        const SizedBox(height: 8),
                        if ((result?.extraWeightFee ?? 0) > 0) ...[
                          _buildRow('رسوم الوزن الإضافي:', '${result!.extraWeightFee} ${AppStrings.sar}', isDark),
                          const SizedBox(height: 8),
                        ],
                        _buildRow('المدة المتوقعة للتوصيل:', '${result?.estimatedDays ?? 1} يوم', isDark),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('إجمالي التكلفة المتوقعة:', style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold)),
                            Text(
                              '${result?.totalPrice ?? 49} ${AppStrings.sar}',
                              style: GoogleFonts.cairo(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildRow(String label, String value, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: GoogleFonts.cairo(fontSize: 12, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
        Text(value, style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

