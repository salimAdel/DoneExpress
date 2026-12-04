import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../../dashboard/cubits/dashboard_cubit.dart';
import '../../shipments/cubits/shipments_cubit.dart';
import '../cubits/import_shipment_cubit.dart';

class ImportShipmentWizardView extends StatefulWidget {
  const ImportShipmentWizardView({super.key});

  @override
  State<ImportShipmentWizardView> createState() =>
      _ImportShipmentWizardViewState();
}

class _ImportShipmentWizardViewState extends State<ImportShipmentWizardView> {
  int _currentStep = 0;
  final _receiverNameController = TextEditingController();
  final _receiverPhoneController = TextEditingController();
  final _receiverAddressController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cubit = context.read<ImportShipmentCubit>();
      final user = context.read<AuthCubit>().state.user;
      cubit.initialize();
      cubit.prefillReceiverFromUser(user);
      final state = cubit.state;
      _receiverNameController.text = state.receiverName;
      _receiverPhoneController.text = state.receiverPhone;
      _receiverAddressController.text = state.receiverAddress;
    });
  }

  @override
  void dispose() {
    _receiverNameController.dispose();
    _receiverPhoneController.dispose();
    _receiverAddressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                msg,
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _submit() async {
    final cubit = context.read<ImportShipmentCubit>();
    cubit.setNotes(_notesController.text.trim());

    final success = await cubit.submitImportShipment();
    if (!mounted) return;

    if (success) {
      try {
        context.read<ShipmentsCubit>().loadShipments();
        context.read<DashboardCubit>().loadDashboard();
      } catch (_) {}

      final shipment = cubit.state.createdShipment;
      final trackingNum = shipment?.trackingNumber.isNotEmpty == true
          ? shipment!.trackingNumber
          : (shipment?.name ?? 'DN-IMPORT');
      _showSuccessDialog(trackingNum);
    } else {
      _showError(
        cubit.state.errorMessage ??
            'فشل في إنشاء شحنة الاستيراد، يرجى التأكد من البيانات',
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
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.success,
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              'تم إنشاء شحنة الاستيراد بنجاح!',
              style: GoogleFonts.cairo(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'رقم التتبع: $trackingNumber',
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            AppButton(
              text: 'عرض تفاصيل الشحنة',
              onPressed: () {
                Navigator.of(ctx).pop();
                context.go('/shipments/${Uri.encodeComponent(trackingNumber)}');
              },
            ),
            const SizedBox(height: 10),
            AppButton(
              text: 'العودة للرئيسية',
              isOutlined: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                context.go('/dashboard');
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

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'شحنة استيراد',
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => context.pop(),
        ),
      ),
      body: BlocBuilder<ImportShipmentCubit, ImportShipmentState>(
        builder: (context, state) {
          if (state.isLoading && state.branches.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          return Column(
            children: [
              // Stepper Header
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  border: Border(
                    bottom: BorderSide(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildStepIndicator(0, 'المسار', _currentStep),
                    _buildStepDivider(),
                    _buildStepIndicator(1, 'المستلم', _currentStep),
                    _buildStepDivider(),
                    _buildStepIndicator(2, 'المراجعة', _currentStep),
                  ],
                ),
              ),

              // Step Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: _buildCurrentStep(state, isDark),
                  ),
                ),
              ),

              // Bottom Action Buttons
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    if (_currentStep > 0) ...[
                      Expanded(
                        flex: 1,
                        child: AppButton(
                          text: AppStrings.previous,
                          isOutlined: true,
                          onPressed: () {
                            setState(() => _currentStep--);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        text: _currentStep == 2
                            ? 'إصدار شحنة الاستيراد'
                            : AppStrings.next,
                        isLoading: state.isSubmitting,
                        onPressed: () {
                          final cubit = context.read<ImportShipmentCubit>();
                          if (_currentStep == 0) {
                            if (state.selectedOriginBranchId == null) {
                              _showError('يرجى اختيار فرع الاستلام');
                              return;
                            }
                            if (state.selectedPickupPointId == null) {
                              _showError('يرجى اختيار نقطة الاستلام');
                              return;
                            }
                            setState(() => _currentStep = 1);
                          } else if (_currentStep == 1) {
                            final name = _receiverNameController.text.trim();
                            final phone = _receiverPhoneController.text.trim();
                            final addr = _receiverAddressController.text.trim();
                            if (name.isEmpty) {
                              _showError('يرجى إدخال اسم المستلم');
                              return;
                            }
                            if (phone.isEmpty) {
                              _showError('يرجى إدخال رقم هاتف المستلم');
                              return;
                            }
                            cubit.setReceiverInfo(
                              name: name,
                              phone: phone,
                              address: addr,
                            );
                            setState(() => _currentStep = 2);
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
          );
        },
      ),
    );
  }

  Widget _buildStepIndicator(int stepIndex, String title, int currentStep) {
    final isDone = currentStep > stepIndex;
    final isActive = currentStep == stepIndex;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: isDone
                ? AppColors.success
                : (isActive ? AppColors.primary : Colors.grey.withOpacity(0.2)),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: isDone
                ? const Icon(Icons.check, color: Colors.white, size: 16)
                : Text(
                    '${stepIndex + 1}',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isActive ? Colors.white : Colors.grey,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: GoogleFonts.cairo(
            fontSize: 11,
            fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
            color: isActive ? AppColors.primary : Colors.grey,
          ),
        ),
      ],
    );
  }

  Widget _buildStepDivider() {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 16, left: 6, right: 6),
        color: Colors.grey.withOpacity(0.25),
      ),
    );
  }

  Widget _buildCurrentStep(ImportShipmentState state, bool isDark) {
    switch (_currentStep) {
      case 0:
        return _buildStep1Route(state, isDark);
      case 1:
        return _buildStep2Receiver(isDark);
      case 2:
      default:
        return _buildStep3Summary(state, isDark);
    }
  }

  Widget _buildStep1Route(ImportShipmentState state, bool isDark) {
    final cubit = context.read<ImportShipmentCubit>();
    final validPoints = state.validPickupPoints;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'اختر فرع الاستلام ونقطة الاستلام',
          style: GoogleFonts.cairo(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'يتم استيراد الشحنة من نقطة استلام في فرع آخر إلى فرعك',
          style: GoogleFonts.cairo(
            fontSize: 12,
            color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'فرع الاستلام (الأصل)',
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: state.branches.any(
                        (b) => b.id == state.selectedOriginBranchId)
                    ? state.selectedOriginBranchId
                    : null,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                hint: Text(
                  'اختر فرع الاستلام',
                  style: GoogleFonts.cairo(fontSize: 13),
                ),
                items: state.branches
                    .map(
                      (BranchModel b) => DropdownMenuItem<int>(
                        value: b.id,
                        child: Text(
                          b.name,
                          style: GoogleFonts.cairo(fontSize: 13),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) => cubit.selectOriginBranch(val),
              ),
              const SizedBox(height: 16),
              Text(
                'نقطة الاستلام (في فرع آخر)',
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: validPoints.any(
                        (p) => p.id == state.selectedPickupPointId)
                    ? state.selectedPickupPointId
                    : null,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                hint: Text(
                  validPoints.isEmpty
                      ? 'لا توجد نقاط استلام متاحة'
                      : 'اختر نقطة الاستلام',
                  style: GoogleFonts.cairo(fontSize: 13),
                ),
                items: validPoints
                    .map(
                      (PickupPointModel p) => DropdownMenuItem<int>(
                        value: p.id,
                        child: Text(
                          p.branchName != null && p.branchName!.isNotEmpty
                              ? '${p.name} (${p.branchName})'
                              : p.name,
                          style: GoogleFonts.cairo(fontSize: 13),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: validPoints.isEmpty
                    ? null
                    : (val) => cubit.selectPickupPoint(val),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Receiver(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'بيانات المستلم',
          style: GoogleFonts.cairo(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'تمت تعبئة البيانات تلقائياً من حسابك ويمكنك تعديلها',
          style: GoogleFonts.cairo(
            fontSize: 12,
            color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              AppTextField(
                controller: _receiverNameController,
                label: 'اسم المستلم',
                hint: 'أدخل اسم المستلم',
                prefixIcon: Icons.person_outline,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _receiverPhoneController,
                label: 'رقم هاتف المستلم',
                hint: '05xxxxxxxx',
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _receiverAddressController,
                label: 'عنوان المستلم (اختياري)',
                hint: 'الحي، الشارع، رقم المبنى',
                prefixIcon: Icons.location_on_outlined,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Summary(ImportShipmentState state, bool isDark) {
    final originBranch = state.branches.cast<BranchModel?>().firstWhere(
          (b) => b?.id == state.selectedOriginBranchId,
          orElse: () => null,
        );
    final pickupPoint = state.pickupPoints.cast<PickupPointModel?>().firstWhere(
          (p) => p?.id == state.selectedPickupPointId,
          orElse: () => null,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'مراجعة شحنة الاستيراد',
          style: GoogleFonts.cairo(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _summaryRow('فرع الاستلام', originBranch?.name ?? '-'),
              const Divider(height: 20),
              _summaryRow('نقطة الاستلام', pickupPoint?.name ?? '-'),
              const Divider(height: 20),
              _summaryRow('اسم المستلم', state.receiverName),
              const Divider(height: 20),
              _summaryRow('هاتف المستلم', state.receiverPhone),
              if (state.receiverAddress.isNotEmpty) ...[
                const Divider(height: 20),
                _summaryRow('عنوان المستلم', state.receiverAddress),
              ],
              const Divider(height: 20),
              _summaryRow('دافع تكلفة الشحن', 'المستلم'),
              const Divider(height: 20),
              _summaryRow('شحنة تجميعية', state.isConsolidated ? 'نعم' : 'لا'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'شحنة تجميعية',
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              'تفعيل هذا الخيار يتيح تجميع هذه الشحنة مع شحنات أخرى لاحقاً',
              style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey),
            ),
            value: state.isConsolidated,
            activeColor: AppColors.primary,
            onChanged: (value) {
              context.read<ImportShipmentCubit>().setIsConsolidated(value);
            },
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: AppTextField(
            controller: _notesController,
            label: 'ملاحظات (اختياري)',
            hint: 'أضف أي ملاحظات إضافية للشحنة...',
            prefixIcon: Icons.note_alt_outlined,
            maxLines: 3,
          ),
        ),
      ],
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: 13,
            color: Colors.grey,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
