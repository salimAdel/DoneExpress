import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../shared/widgets/branch_search_picker.dart';
import '../../../shared/widgets/inline_error_banner.dart';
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
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AddAddressSheet(parentContext: context),
    );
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
              child: vm.listErrorMessage != null && vm.addresses.isEmpty
                  ? LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    vm.listErrorMessage!,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.cairo(color: AppColors.error, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    onPressed: () => vm.loadAddresses(),
                                    child: Text(AppStrings.retry, style: GoogleFonts.cairo()),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  : vm.addresses.isEmpty
                  ? LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight),
                          child: Center(
                            child: Text(
                              AppStrings.t('لا توجد عناوين مسجلة', 'No saved addresses'),
                              style: GoogleFonts.cairo(color: Colors.grey),
                            ),
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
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
                                        AppStrings.defaultAddress,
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
                                  '${AppStrings.t('الهاتف:', 'Phone:')} ${addr.phone}',
                                  style: GoogleFonts.cairo(
                                    fontSize: 11,
                                    color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                  ),
                                ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: vm.isSubmitting
                                      ? null
                                      : () async {
                                          final ok = await vm.deleteAddress(addr.id);
                                          if (!ok && context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  vm.errorMessage ?? AppStrings.t('تعذر حذف العنوان', 'Failed to delete address'),
                                                  style: GoogleFonts.cairo(),
                                                ),
                                                backgroundColor: AppColors.error,
                                              ),
                                            );
                                          }
                                        },
                                  icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.error),
                                  label: Text(AppStrings.t('حذف', 'Delete'), style: GoogleFonts.cairo(fontSize: 12, color: AppColors.error)),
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

class _AddAddressSheet extends StatefulWidget {
  final BuildContext parentContext;
  const _AddAddressSheet({required this.parentContext});

  @override
  State<_AddAddressSheet> createState() => _AddAddressSheetState();
}

class _AddAddressSheetState extends State<_AddAddressSheet> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  int? _selectedBranchId;
  int? _selectedPickupPointId;
  List<PickupPointModel> _pickupPoints = [];
  bool _loadingPickupPoints = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _streetCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _onBranchChanged(int? branchId) async {
    setState(() {
      _selectedBranchId = branchId;
      _selectedPickupPointId = null;
      _pickupPoints = [];
      _loadingPickupPoints = branchId != null;
    });
    if (branchId != null) {
      final vm = context.read<AddressesViewModel>();
      final points = await vm.getPickupPoints(branchId);
      if (mounted) {
        setState(() {
          _pickupPoints = points;
          _loadingPickupPoints = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AddressesViewModel>();
    final List<BranchModel> branchList = (vm.branches?.allowedOrigins.isNotEmpty == true)
        ? vm.branches!.allowedOrigins
        : (vm.branches?.allowedDestinations ?? []);

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(AppStrings.t('إضافة عنوان متجر جديد', 'Add New Store Address'), style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            AppTextField(controller: _nameCtrl, label: AppStrings.t('اسم العنوان / الفرع', 'Address / Branch Name'), hint: AppStrings.t('الفرع الرئيسي', 'Main Branch')),
            const SizedBox(height: 12),
            AppTextField(controller: _phoneCtrl, label: AppStrings.t('رقم الهاتف', 'Phone Number'), hint: '0501234567', keyboardType: TextInputType.phone),
            const SizedBox(height: 12),
            AppTextField(controller: _cityCtrl, label: AppStrings.t('المدينة', 'City'), hint: AppStrings.t('الرياض', 'Riyadh')),
            const SizedBox(height: 12),
            AppTextField(controller: _streetCtrl, label: AppStrings.t('تفاصيل الشارع / الحي', 'Street / District'), hint: AppStrings.t('حي النرجس', 'Al Narjis')),
            const SizedBox(height: 12),
            BranchSearchField(
              label: AppStrings.t('الفرع *', 'Branch *'),
              branches: branchList,
              selectedBranchId: _selectedBranchId,
              onSelected: (b) => _onBranchChanged(b?.id),
            ),
            if (_selectedBranchId != null) ...[
              const SizedBox(height: 12),
              if (_loadingPickupPoints)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                )
              else if (_pickupPoints.isNotEmpty)
                DropdownButtonFormField<int?>(
                  value: _selectedPickupPointId,
                  decoration: InputDecoration(
                    labelText: AppStrings.t('نقطة الاستلام (اختياري)', 'Pickup Point (Optional)'),
                    labelStyle: GoogleFonts.cairo(fontSize: 13),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(AppStrings.t('بدون نقطة استلام', 'No Pickup Point'), style: GoogleFonts.cairo(fontSize: 14, color: Colors.grey)),
                    ),
                    ..._pickupPoints.map((p) => DropdownMenuItem<int?>(
                          value: p.id,
                          child: Text(p.name, style: GoogleFonts.cairo(fontSize: 14)),
                        )),
                  ],
                  onChanged: (val) => setState(() => _selectedPickupPointId = val),
                ),
            ],
            const SizedBox(height: 16),
            if (_errorMessage != null) ...[
              InlineErrorBanner(
                message: _errorMessage!,
                onDismiss: () => setState(() => _errorMessage = null),
              ),
              const SizedBox(height: 14),
            ],
            AppButton(
              text: AppStrings.t('حفظ العنوان', 'Save Address'),
              isLoading: _isSubmitting,
              onPressed: _isSubmitting
                  ? null
                  : () async {
                      if (_nameCtrl.text.trim().isEmpty) {
                        setState(() {
                          _errorMessage = AppStrings.t('يرجى إدخال اسم العنوان', 'Please enter address name');
                        });
                        return;
                      }
                      if (_selectedBranchId == null) {
                        setState(() {
                          _errorMessage = AppStrings.t('يرجى اختيار الفرع', 'Please select a branch');
                        });
                        return;
                      }
                      setState(() {
                        _isSubmitting = true;
                        _errorMessage = null;
                      });
                      final vm = context.read<AddressesViewModel>();
                      final success = await vm.createAddress(
                        name: _nameCtrl.text.trim(),
                        phone: _phoneCtrl.text.trim(),
                        street: _streetCtrl.text.trim(),
                        city: _cityCtrl.text.trim(),
                        branchId: _selectedBranchId,
                        pickupPointId: _selectedPickupPointId,
                      );
                      if (!mounted) return;
                      if (success) {
                        Navigator.pop(context);
                        if (widget.parentContext.mounted) {
                          ScaffoldMessenger.of(widget.parentContext).showSnackBar(
                            SnackBar(
                              content: Text(AppStrings.t('تمت إضافة العنوان بنجاح', 'Address added successfully'), style: GoogleFonts.cairo()),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      } else {
                        setState(() {
                          _isSubmitting = false;
                          _errorMessage = vm.errorMessage ??
                              AppStrings.t('تعذر إضافة العنوان، يرجى المحاولة مرة أخرى', 'Failed to add address, please try again');
                        });
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}
