import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/services/waybill_print_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/branch_search_picker.dart';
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
  final _orderRefController = TextEditingController();
  final _trackingNumberController = TextEditingController();
  final _contentDescController = TextEditingController();
  final _piecesCountController = TextEditingController(text: '1');
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final cubit = context.read<ImportShipmentCubit>();
      final user = context.read<AuthCubit>().state.user;
      await cubit.initialize();
      if (!mounted) return;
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
    _orderRefController.dispose();
    _trackingNumberController.dispose();
    _contentDescController.dispose();
    _piecesCountController.dispose();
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
            AppStrings.t(
              'فشل في إنشاء شحنة الاستيراد، يرجى التأكد من البيانات',
              'Failed to create import shipment, please check your details',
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
              text: 'عرض تفاصيل الشحنة',
              isOutlined: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                context.pushReplacement('/shipment-details/${Uri.encodeComponent(trackingNumber)}');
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
                child: SafeArea(
                  top: false,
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
                            if (state.selectedDestinationBranchId == null) {
                              _showError('يرجى اختيار فرع الوجهة');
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
                            final orderRef = _orderRefController.text.trim();
                            if (name.isEmpty) {
                              _showError('يرجى إدخال اسم المستلم');
                              return;
                            }
                            if (phone.isEmpty) {
                              _showError('يرجى إدخال رقم هاتف المستلم');
                              return;
                            }
                            if (orderRef.isEmpty) {
                              _showError('يرجى إدخال رقم مرجع الطلب');
                              return;
                            }
                            final pieces = int.tryParse(
                                    _piecesCountController.text.trim()) ??
                                1;
                            cubit.setPiecesCount(pieces < 1 ? 1 : pieces);
                            cubit.setReceiverInfo(
                              name: name,
                              phone: phone,
                              address: addr,
                            );
                            cubit.setOrderRef(orderRef);
                            cubit.setTrackingNumber(
                                _trackingNumberController.text.trim());
                            cubit.setContentDesc(
                                _contentDescController.text.trim());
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
        return _buildStep2Receiver(state, isDark);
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
              BranchSearchField(
                label: 'فرع الوجهة *',
                branches: state.destinationBranches,
                selectedBranchId: state.selectedDestinationBranchId,
                onSelected: (b) => cubit.selectDestinationBranch(b?.id),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: validPoints.isEmpty
                    ? null
                    : () => _showPickupPointPicker(context, validPoints, state.selectedPickupPointId, cubit),
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'نقطة الاستلام *',
                    labelStyle: GoogleFonts.cairo(fontSize: 13),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    suffixIcon: const Icon(Icons.place_outlined, size: 18),
                  ),
                  child: Text(
                    validPoints
                            .where((p) => p.id == state.selectedPickupPointId)
                            .map((p) => p.branchName != null && p.branchName!.isNotEmpty
                                ? '${p.name} (${p.branchName})'
                                : p.name)
                            .firstOrNull ??
                        (validPoints.isEmpty ? 'لا توجد نقاط استلام متاحة' : 'اختر نقطة الاستلام'),
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      color: state.selectedPickupPointId != null ? null : Colors.grey,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Receiver(ImportShipmentState state, bool isDark) {
    final cubit = context.read<ImportShipmentCubit>();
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
        const SizedBox(height: 20),
        Text(
          'تفاصيل شحنة الاستيراد',
          style: GoogleFonts.cairo(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (state.internationalCompanies.isNotEmpty) ...[
                Text(
                  'شركة الشحن الدولية (اختياري)',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  value: state.internationalCompanies.any((c) =>
                          (c['id'] as num?)?.toInt() ==
                          state.selectedInternationalCompanyId)
                      ? state.selectedInternationalCompanyId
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
                    'اختر شركة الشحن الدولية',
                    style: GoogleFonts.cairo(fontSize: 13),
                  ),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(
                        'غير محدد',
                        style: GoogleFonts.cairo(fontSize: 13),
                      ),
                    ),
                    ...state.internationalCompanies.map((c) {
                      final id = (c['id'] as num?)?.toInt();
                      final name = (c['name'] ?? '').toString();
                      return DropdownMenuItem<int?>(
                        value: id,
                        child: Text(
                          name,
                          style: GoogleFonts.cairo(fontSize: 13),
                        ),
                      );
                    }),
                  ],
                  onChanged: (val) => cubit.selectInternationalCompany(val),
                ),
                const SizedBox(height: 14),
              ],
              AppTextField(
                controller: _orderRefController,
                label: 'رقم مرجع الطلب',
                hint: 'مثال: ORD-12345',
                prefixIcon: Icons.receipt_long_outlined,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _trackingNumberController,
                label: 'رقم التتبع الدولي (اختياري)',
                hint: 'أدخل رقم التتبع لدى الشركة الدولية',
                prefixIcon: Icons.qr_code_outlined,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _contentDescController,
                label: 'وصف المحتوى (اختياري)',
                hint: 'مثال: إلكترونيات، ملابس...',
                prefixIcon: Icons.inventory_2_outlined,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _piecesCountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'عدد القطع',
                  hintText: '1',
                  prefixIcon: const Icon(Icons.numbers_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (val) {
                  final parsed = int.tryParse(val.trim());
                  if (parsed != null && parsed >= 1) {
                    cubit.setPiecesCount(parsed);
                  }
                },
              ),
              if (state.handlingAlerts.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'تنبيهات المناولة (اختياري)',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: state.handlingAlerts.map((alert) {
                    final id = (alert['id'] as num?)?.toInt();
                    final name = (alert['name'] ?? '').toString();
                    if (id == null) return const SizedBox.shrink();
                    final isSelected =
                        state.selectedHandlingAlertIds.contains(id);
                    return FilterChip(
                      label: Text(
                        name,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected
                              ? AppColors.primary
                              : (isDark ? AppColors.darkText : AppColors.lightText),
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: AppColors.primary.withValues(alpha: 0.18),
                      checkmarkColor: AppColors.primary,
                      onSelected: (_) => cubit.toggleHandlingAlert(id),
                    );
                  }).toList(),
                ),
              ],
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
              _summaryRow('فرع الانطلاق', originBranch?.name ?? '-'),
              const Divider(height: 20),
              _summaryRow(
                'فرع الاستلام',
                state.destinationBranches
                        .where((b) => b.id == state.selectedDestinationBranchId)
                        .firstOrNull
                        ?.name ??
                    pickupPoint?.branchName ??
                    '-',
              ),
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
              _summaryRow('عدد القطع', '${state.piecesCount}'),
              if (state.selectedInternationalCompanyId != null) ...[
                const Divider(height: 20),
                _summaryRow(
                  'شركة الشحن الدولية',
                  (state.internationalCompanies
                              .cast<Map<String, dynamic>?>()
                              .firstWhere(
                                (c) =>
                                    (c?['id'] as num?)?.toInt() ==
                                    state.selectedInternationalCompanyId,
                                orElse: () => null,
                              )?['name'] ??
                          '-')
                      .toString(),
                ),
              ],
              if (state.orderRef.isNotEmpty) ...[
                const Divider(height: 20),
                _summaryRow('مرجع الطلب', state.orderRef),
              ],
              if (state.trackingNumber.isNotEmpty) ...[
                const Divider(height: 20),
                _summaryRow('رقم التتبع الدولي', state.trackingNumber),
              ],
              if (state.contentDesc.isNotEmpty) ...[
                const Divider(height: 20),
                _summaryRow('وصف المحتوى', state.contentDesc),
              ],
              if (state.selectedHandlingAlertIds.isNotEmpty) ...[
                const Divider(height: 20),
                _summaryRow(
                  'تنبيهات المناولة',
                  state.handlingAlerts
                      .where((a) => state.selectedHandlingAlertIds
                          .contains((a['id'] as num?)?.toInt()))
                      .map((a) => (a['name'] ?? '').toString())
                      .where((s) => s.isNotEmpty)
                      .join('، '),
                ),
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

  void _showPickupPointPicker(
    BuildContext context,
    List<PickupPointModel> points,
    int? selectedId,
    ImportShipmentCubit cubit,
  ) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = points.where((p) {
              if (query.isEmpty) return true;
              final q = query.toLowerCase();
              return p.name.toLowerCase().contains(q) ||
                  (p.branchName?.toLowerCase().contains(q) ?? false);
            }).toList();

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                height: MediaQuery.of(ctx).size.height * 0.65,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  children: [
                    Text('اختر نقطة الاستلام', style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'ابحث باسم نقطة الاستلام...',
                        hintStyle: GoogleFonts.cairo(fontSize: 13),
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      onChanged: (val) => setSheetState(() => query = val.trim()),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (ctx, i) {
                          final p = filtered[i];
                          return ListTile(
                            leading: const Icon(Icons.place_outlined, color: AppColors.primary),
                            title: Text(p.name, style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
                            subtitle: p.branchName != null && p.branchName!.isNotEmpty
                                ? Text(p.branchName!, style: GoogleFonts.cairo(fontSize: 12))
                                : null,
                            selected: p.id == selectedId,
                            onTap: () {
                              cubit.selectPickupPoint(p.id);
                              Navigator.pop(ctx);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
