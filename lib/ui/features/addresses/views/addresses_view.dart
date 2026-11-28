import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../view_models/addresses_view_model.dart';

class AddressesView extends StatefulWidget {
  const AddressesView({super.key});

  @override
  State<AddressesView> createState() => _AddressesViewState();
}

class _AddressesViewState extends State<AddressesView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AddressesViewModel>().loadAddresses();
    });
  }

  void _showAddAddressDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final streetCtrl = TextEditingController();
    final cityCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        decoration: BoxDecoration(
          color: Theme.of(ctx).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('إضافة عنوان متجر جديد', style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              AppTextField(controller: nameCtrl, label: 'اسم العنوان / الفرع', hint: 'الفرع الرئيسي'),
              const SizedBox(height: 12),
              AppTextField(controller: phoneCtrl, label: 'رقم الهاتف', hint: '0501234567', keyboardType: TextInputType.phone),
              const SizedBox(height: 12),
              AppTextField(controller: cityCtrl, label: 'المدينة', hint: 'الرياض'),
              const SizedBox(height: 12),
              AppTextField(controller: streetCtrl, label: 'تفاصيل الشارع / الحي', hint: 'حي النرجس'),
              const SizedBox(height: 20),
              AppButton(
                text: 'حفظ العنوان',
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  await context.read<AddressesViewModel>().createAddress(
                        name: nameCtrl.text.trim(),
                        phone: phoneCtrl.text.trim(),
                        street: streetCtrl.text.trim(),
                        city: cityCtrl.text.trim(),
                      );
                  if (context.mounted) Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      streetCtrl.dispose();
      cityCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<AddressesViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.addresses, style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: AppColors.primary),
            onPressed: () => _showAddAddressDialog(context),
          ),
        ],
      ),
      body: vm.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: () => vm.loadAddresses(),
              color: AppColors.primary,
              child: vm.addresses.isEmpty
                  ? Center(
                      child: Text('لا توجد عناوين مسجلة', style: GoogleFonts.cairo(color: Colors.grey)),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(18),
                      itemCount: vm.addresses.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final addr = vm.addresses[idx];
                        return AppCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.home_outlined, color: AppColors.primary, size: 20),
                                      const SizedBox(width: 8),
                                      Text(addr.name, style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  if (addr.isDefault)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'العنوان الافتراضي',
                                        style: GoogleFonts.cairo(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primary),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (addr.street != null || addr.city != null) ...[
                                Text(
                                  '${addr.city ?? ''} - ${addr.street ?? ''}',
                                  style: GoogleFonts.cairo(
                                    fontSize: 12,
                                    color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],
                              if (addr.phone != null)
                                Text(
                                  'الهاتف: ${addr.phone}',
                                  style: GoogleFonts.cairo(
                                    fontSize: 11,
                                    color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                  ),
                                ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: () => vm.deleteAddress(addr.id),
                                  icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.error),
                                  label: Text('حذف', style: GoogleFonts.cairo(fontSize: 12, color: AppColors.error)),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
