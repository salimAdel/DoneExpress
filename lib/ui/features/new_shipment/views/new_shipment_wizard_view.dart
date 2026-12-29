import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/services/waybill_print_service.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/branch_search_picker.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../view_models/new_shipment_view_model.dart';
import '../../shipments/cubits/shipments_cubit.dart';
import '../../dashboard/cubits/dashboard_cubit.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../../data/models/package_type_model.dart';

class NewShipmentWizardView extends StatefulWidget {
  const NewShipmentWizardView({super.key});

  @override
  State<NewShipmentWizardView> createState() => _NewShipmentWizardViewState();
}

class _NewShipmentWizardViewState extends State<NewShipmentWizardView> {
  final _receiverNameController = TextEditingController();
  final _receiverPhoneController = TextEditingController();
  final _receiverAddressController = TextEditingController();
  final _descController = TextEditingController();
  final _packageValueController = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = context.read<NewShipmentViewModel>();
      vm.initialize();
    });
  }

  @override
  void dispose() {
    _receiverNameController.dispose();
    _receiverPhoneController.dispose();
    _receiverAddressController.dispose();
    _descController.dispose();
    _packageValueController.dispose();
    super.dispose();
  }

  void _submit() async {
    final vm = context.read<NewShipmentViewModel>();
    final parsedValue = double.tryParse(_packageValueController.text.trim()) ?? 0.0;
    vm.setFinancials(val: parsedValue);

    final success = await vm.submitShipment();
    if (!mounted) return;

    if (success) {
      try {
        context.read<ShipmentsCubit>().loadShipments();
        context.read<DashboardCubit>().loadDashboard();
      } catch (_) {}
      final trackingNum = vm.createdShipment?.trackingNumber.isNotEmpty == true
          ? vm.createdShipment!.trackingNumber
          : (vm.createdShipment?.name ?? 'DN-NEW');
      _showSuccessDialog(trackingNum);
    } else {
      final msg = vm.errorMessage ?? AppStrings.t('فشل في إنشاء الشحنة، يرجى التأكد من صحة البيانات', 'Failed to create shipment, please check your details');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  msg,
                  style: GoogleFonts.cairo(fontSize: 13, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _showSuccessDialog(String trackingNumber) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 64),
            const SizedBox(height: 16),
            Text(
              AppStrings.t('تم إنشاء الشحنة بنجاح!', 'Shipment Created Successfully!'),
              style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '${AppStrings.t('رقم البوليصة:', 'Waybill:')} $trackingNumber',
              style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            AppButton(
              text: AppStrings.t('طباعة البوليصة', 'Print Waybill'),
              icon: Icons.print_rounded,
              onPressed: () {
                WaybillPrintService.printWaybill(
                  context,
                  trackingOrName: trackingNumber,
                  isEmployee: false,
                );
              },
            ),
            const SizedBox(height: 10),
            AppButton(
              text: AppStrings.t('العودة لسجل الشحنات', 'Back to Shipments'),
              isOutlined: true,
              onPressed: () {
                Navigator.pop(ctx);
                context.read<NewShipmentViewModel>().reset();
                context.go('/shipments');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<NewShipmentViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: Text('إصدار شحنة جديدة', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
      ),
      body: vm.isLoading && vm.allowedBranches == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(
              children: [
                // Step Indicator Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
                  child: Row(
                    children: [
                      _buildStepIndicator(0, 'المسار', vm.currentStep),
                      _buildStepDivider(),
                      _buildStepIndicator(1, 'المستلم', vm.currentStep),
                      _buildStepDivider(),
                      _buildStepIndicator(2, 'الطرد', vm.currentStep),
                      _buildStepDivider(),
                      _buildStepIndicator(3, 'المراجعة', vm.currentStep),
                    ],
                  ),
                ),

                // Wizard Step Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 500),
                      child: _buildCurrentStep(vm, isDark),
                    ),
                  ),
                ),

                // Bottom Action Buttons
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    border: Border(
                      top: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (vm.currentStep > 0) ...[
                        Expanded(
                          flex: 1,
                          child: AppButton(
                            text: AppStrings.previous,
                            isOutlined: true,
                            onPressed: () => vm.previousStep(),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 2,
                        child: AppButton(
                          text: vm.currentStep == 3 ? 'إصدار الشحنة الآن' : AppStrings.next,
                          isLoading: vm.isLoading,
                          onPressed: () {
                            if (vm.currentStep == 0) {
                              if (vm.selectedDestination == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('يرجى اختيار فرع الوجهة للمتابعة'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                                return;
                              }
                            } else if (vm.currentStep == 1) {
                              final name = _receiverNameController.text.trim();
                              final phone = _receiverPhoneController.text.trim();
                              final addr = _receiverAddressController.text.trim();
                              if (name.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('يرجى إدخال اسم المستلم الثلاثي'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                                return;
                              }
                              if (phone.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('يرجى إدخال رقم هاتف المستلم'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                                return;
                              }
                              vm.setReceiverInfo(name, phone, addr);
                            } else if (vm.currentStep == 2) {
                              vm.setPackageSpecs(description: _descController.text.trim());
                            }

                            if (vm.currentStep < 3) {
                              vm.nextStep();
                            } else {
                              _submit();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStepIndicator(int stepIndex, String title, int currentStep) {
    final isDone = currentStep > stepIndex;
    final isActive = currentStep == stepIndex;

    Color color;
    if (isActive) {
      color = AppColors.primary;
    } else if (isDone) {
      color = AppColors.success;
    } else {
      color = Colors.grey;
    }

    return Expanded(
      child: Column(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: isActive || isDone ? color : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ),
            child: Center(
              child: isDone
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : Text(
                      '${stepIndex + 1}',
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isActive ? Colors.white : color,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 1,
            style: GoogleFonts.cairo(
              fontSize: 10,
              fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepDivider() {
    return Container(
      width: 16,
      height: 1.5,
      color: Colors.grey.withOpacity(0.3),
      margin: const EdgeInsets.symmetric(horizontal: 2),
    );
  }

  Widget _buildCurrentStep(NewShipmentViewModel vm, bool isDark) {
    switch (vm.currentStep) {
      case 0:
        return _buildStep1Route(vm, isDark);
      case 1:
        return _buildStep2Receiver(vm, isDark);
      case 2:
        return _buildStep3Package(vm, isDark);
      case 3:
      default:
        return _buildStep4Review(vm, isDark);
    }
  }

  // Step 1: Route Selection
  Widget _buildStep1Route(NewShipmentViewModel vm, bool isDark) {
    final destinations = vm.allowedBranches?.allowedDestinations ?? [];
    final currentDest = destinations.any((b) => b.id == vm.selectedDestination?.id)
        ? destinations.firstWhere((b) => b.id == vm.selectedDestination?.id)
        : null;

    final currentPoint = vm.pickupPoints.any((p) => p.id == vm.selectedPickupPoint?.id)
        ? vm.pickupPoints.firstWhere((p) => p.id == vm.selectedPickupPoint?.id)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('مسار الشحن والوجهة', style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        if (vm.errorMessage != null && destinations.isEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.error.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    vm.errorMessage!,
                    style: GoogleFonts.cairo(fontSize: 12, color: AppColors.error),
                  ),
                ),
                TextButton(
                  onPressed: () => vm.initialize(),
                  child: Text(
                    'إعادة المحاولة',
                    style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),
        ],
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('فرع الوجهة (المحافظة / المدينة)', style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              BranchSearchField(
                label: 'فرع الوجهة',
                branches: destinations,
                selectedBranchId: currentDest?.id,
                hint: vm.isLoading ? 'جاري التحميل...' : 'اختر فرع الوجهة',
                onSelected: (val) {
                  if (val != null) vm.setDestination(val);
                },
              ),
              const SizedBox(height: 18),
              Text('نقطة أو خزانة الاستلام', style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              DropdownButtonFormField<PickupPointModel>(
                value: currentPoint,
                isExpanded: true,
                hint: Text(
                  vm.pickupPoints.isEmpty ? 'لا توجد نقاط استلام متاحة' : 'اختر نقطة الاستلام',
                  style: GoogleFonts.cairo(fontSize: 13, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                ),
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
                items: vm.pickupPoints
                    .map((p) => DropdownMenuItem(
                          value: p,
                          child: Text(p.name, style: GoogleFonts.cairo(fontSize: 13)),
                        ))
                    .toList(),
                onChanged: (val) {
                  if (val != null) vm.setPickupPoint(val);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Step 2: Receiver Info
  Widget _buildStep2Receiver(NewShipmentViewModel vm, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('بيانات العميل المستلم', style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              AppTextField(
                controller: _receiverNameController,
                label: 'اسم المستلم الثلاثي *',
                hint: 'أحمد محمد العتيبي',
                prefixIcon: Icons.person_outline,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _receiverPhoneController,
                label: 'رقم الهاتف / الجوال *',
                hint: '0501234567',
                keyboardType: TextInputType.phone,
                prefixIcon: Icons.phone_outlined,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _receiverAddressController,
                label: 'عنوان التسليم بالتفصيل',
                hint: 'الرياض، حي النرجس، شارع أنس بن مالك',
                maxLines: 2,
                prefixIcon: Icons.location_on_outlined,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Step 3: Package Specs
  Widget _buildStep3Package(NewShipmentViewModel vm, bool isDark) {
    final currentPkgType = vm.packageTypes.any((t) => t.id == vm.selectedPackageType?.id)
        ? vm.packageTypes.firstWhere((t) => t.id == vm.selectedPackageType?.id)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('مواصفات الطرد والشحنة', style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('نوع الطرد', style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              DropdownButtonFormField<PackageTypeModel>(
                value: currentPkgType,
                isExpanded: true,
                hint: Text(
                  'اختر نوع الطرد',
                  style: GoogleFonts.cairo(fontSize: 13, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                ),
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
                items: vm.packageTypes
                    .map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(t.name, style: GoogleFonts.cairo(fontSize: 13)),
                        ))
                    .toList(),
                onChanged: (val) {
                  if (val != null) vm.setPackageSpecs(type: val);
                },
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('الوزن التقديري:', style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold)),
                  Text('${vm.weight.toStringAsFixed(1)} ${AppStrings.kg}',
                      style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary)),
                ],
              ),
              Slider(
                value: vm.weight,
                min: 0.5,
                max: 30.0,
                divisions: 59,
                activeColor: AppColors.primary,
                onChanged: (w) => vm.setPackageSpecs(weight: w),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _descController,
                label: 'وصف المحتويات',
                hint: 'ملابس، أجهزة إلكترونية، وثائق...',
                prefixIcon: Icons.description_outlined,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Step 4: Financials & Review
  Widget _buildStep4Review(NewShipmentViewModel vm, bool isDark) {
    final quote = vm.pricingQuote;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('البيانات المالية والمراجعة', style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        if (vm.errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.error.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    vm.errorMessage!,
                    style: GoogleFonts.cairo(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
        // Shipment Summary Preview
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ملخص بيانات الشحنة', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              _buildPriceRow('فرع الوجهة:', vm.selectedDestination?.name ?? 'غير محدد', isDark),
              const SizedBox(height: 6),
              if (vm.selectedPickupPoint != null) ...[
                _buildPriceRow('نقطة الاستلام:', vm.selectedPickupPoint!.name, isDark),
                const SizedBox(height: 6),
              ],
              _buildPriceRow('المستلم:', vm.receiverName.isNotEmpty ? vm.receiverName : 'غير محدد', isDark),
              const SizedBox(height: 6),
              _buildPriceRow('هاتف المستلم:', vm.receiverPhone.isNotEmpty ? vm.receiverPhone : 'غير محدد', isDark),
              const SizedBox(height: 6),
              _buildPriceRow('الوزن:', '${vm.weight.toStringAsFixed(1)} ${AppStrings.kg}', isDark),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.t('طريقة دفع قيمة البضاعة', 'Goods Payment Method'),
                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          AppStrings.t('مدفوعة مسبقاً (Prepaid)', 'Prepaid'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: vm.paymentMethod == 'prepaid'
                                ? Colors.white
                                : (isDark ? AppColors.darkText : AppColors.lightText),
                          ),
                        ),
                      ),
                      selected: vm.paymentMethod == 'prepaid',
                      selectedColor: AppColors.primary,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => vm.setFinancials(paymentMethod: 'prepaid'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          AppStrings.t('دفع عند الاستلام (COD)', 'Cash on Delivery (COD)'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: vm.paymentMethod == 'cod'
                                ? Colors.white
                                : (isDark ? AppColors.darkText : AppColors.lightText),
                          ),
                        ),
                      ),
                      selected: vm.paymentMethod == 'cod',
                      selectedColor: AppColors.primary,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => vm.setFinancials(paymentMethod: 'cod'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                AppStrings.t('طريقة سداد تكلفة الشحن', 'Shipping Cost Payer'),
                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          AppStrings.t('على المستلم', 'Receiver'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: vm.shippingCostPayer == 'receiver'
                                ? Colors.white
                                : (isDark ? AppColors.darkText : AppColors.lightText),
                          ),
                        ),
                      ),
                      selected: vm.shippingCostPayer == 'receiver',
                      selectedColor: AppColors.primary,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => vm.setFinancials(payer: 'receiver'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          AppStrings.t('على المتجر (المرسل)', 'Sender / Store'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: vm.shippingCostPayer == 'sender'
                                ? Colors.white
                                : (isDark ? AppColors.darkText : AppColors.lightText),
                          ),
                        ),
                      ),
                      selected: vm.shippingCostPayer == 'sender',
                      selectedColor: AppColors.primary,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => vm.setFinancials(payer: 'sender'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _packageValueController,
                label: vm.paymentMethod == 'cod'
                    ? AppStrings.t('قيمة البضاعة المطلوب تحصيلها (COD) (SAR)', 'Goods Value to Collect (COD) (SAR)')
                    : AppStrings.t('قيمة البضاعة المصرح بها (لن تُحصّل كـ COD) (SAR)', 'Declared Goods Value (Not Collected) (SAR)'),
                keyboardType: TextInputType.number,
                prefixIcon: Icons.attach_money_rounded,
                onChanged: (val) {
                  final parsed = double.tryParse(val) ?? 0.0;
                  vm.setFinancials(val: parsed);
                },
              ),
              const Divider(height: 28),

              // Quote Breakdown Card
              Text(AppStrings.t('ملخص التكلفة المعتمد:', 'Approved Cost Summary:'), style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              _buildPriceRow(AppStrings.t('أجرة الشحن الأساسية:', 'Base Shipping Fee:'), '${quote?.basePrice ?? 49} ${AppStrings.sar}', isDark),
              const SizedBox(height: 6),
              if ((quote?.extraWeightFee ?? 0) > 0) ...[
                _buildPriceRow(AppStrings.t('رسوم الوزن الإضافي:', 'Extra Weight Fee:'), '${quote!.extraWeightFee} ${AppStrings.sar}', isDark),
                const SizedBox(height: 6),
              ],
              if ((quote?.codFee ?? 0) > 0) ...[
                _buildPriceRow(AppStrings.t('رسوم خدمة الـ COD:', 'COD Service Fee:'), '${quote!.codFee.toStringAsFixed(2)} ${AppStrings.sar}', isDark),
                const SizedBox(height: 6),
              ],
              _buildPriceRow(AppStrings.t('المبلغ الإجمالي للشحن:', 'Total Shipping Cost:'), '${quote?.totalPrice ?? 49} ${AppStrings.sar}', isDark, isBold: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(String label, String value, bool isDark, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: isBold ? 13 : 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.cairo(
            fontSize: isBold ? 15 : 13,
            fontWeight: FontWeight.w900,
            color: isBold ? AppColors.primary : (isDark ? Colors.white : const Color(0xFF0F172A)),
          ),
        ),
      ],
    );
  }
}

