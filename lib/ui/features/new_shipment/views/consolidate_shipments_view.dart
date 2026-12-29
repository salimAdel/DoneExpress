import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/services/waybill_print_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/repositories/shipping_repository.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/inline_error_banner.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../../dashboard/cubits/dashboard_cubit.dart';
import '../../shipments/cubits/shipments_cubit.dart';
import '../cubits/consolidate_shipments_cubit.dart';

class ConsolidateShipmentsView extends StatelessWidget {
  const ConsolidateShipmentsView({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthCubit>().state.user;
    return BlocProvider(
      create: (ctx) => ConsolidateShipmentsCubit(
        shippingRepository: ctx.read<ShippingRepository>(),
        metadataRepository: ctx.read<MetadataRepository>(),
      )..initialize(user: user),
      child: const _ConsolidateShipmentsBody(),
    );
  }
}

class _ConsolidateShipmentsBody extends StatefulWidget {
  const _ConsolidateShipmentsBody();

  @override
  State<_ConsolidateShipmentsBody> createState() =>
      _ConsolidateShipmentsBodyState();
}

class _ConsolidateShipmentsBodyState extends State<_ConsolidateShipmentsBody> {
  int _step = 0; // 0: Select Shipments, 1: Review & Confirm
  final _receiverNameController = TextEditingController();
  final _receiverPhoneController = TextEditingController();
  final _receiverAddressController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _receiverNameController.dispose();
    _receiverPhoneController.dispose();
    _receiverAddressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _goToReview(ConsolidateShipmentsState state) {
    if (state.selectedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t('يرجى اختيار شحنة واحدة على الأقل للتجميع',
                'Please select at least one shipment to consolidate'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    _receiverNameController.text = state.receiverName;
    _receiverPhoneController.text = state.receiverPhone;
    _receiverAddressController.text = state.receiverAddress;
    setState(() => _step = 1);
  }

  Future<void> _submit() async {
    final cubit = context.read<ConsolidateShipmentsCubit>();
    cubit.setReceiverInfo(
      name: _receiverNameController.text,
      phone: _receiverPhoneController.text,
      address: _receiverAddressController.text,
    );
    cubit.setNotes(_notesController.text);

    final ok = await cubit.submitConsolidation();
    if (!mounted) return;
    if (ok) {
      try {
        context.read<ShipmentsCubit>().loadShipments();
        context.read<DashboardCubit>().loadDashboard();
      } catch (_) {}

      final created = cubit.state.createdShipment;
      final tracking = created?.trackingNumber.isNotEmpty == true
          ? created!.trackingNumber
          : (created?.name ?? '');
      _showSuccessDialog(tracking);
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
            const Icon(Icons.layers_rounded, color: AppColors.success, size: 60),
            const SizedBox(height: 14),
            Text(
              AppStrings.t('تم إنشاء طلب التجميع بنجاح!',
                  'Consolidation request created!'),
              style: GoogleFonts.cairo(fontSize: 17, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '${AppStrings.t('رقم الشحنة المجمّعة:', 'Bundle Tracking #:')} $trackingNumber',
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.t(
                'سيقوم موظف فرع التجميع بتغليف الشحنات وتحديد البكج والتسعير وإرسالها إلى وجهتك.',
                'The consolidation hub team will pack, classify, and dispatch your bundle.',
              ),
              style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey),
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
              text: AppStrings.t('عرض تفاصيل الشحنة', 'View Shipment Details'),
              isOutlined: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                context.pushReplacement('/shipment-details/${Uri.encodeComponent(trackingNumber)}');
              },
            ),
            const SizedBox(height: 10),
            AppButton(
              text: AppStrings.t('العودة للرئيسية', 'Back to Home'),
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

  Future<void> _showPickupPointPicker(
    BuildContext context,
    List<PickupPointModel> points,
    int? selectedId,
    ConsolidateShipmentsCubit cubit,
  ) async {
    final picked = await showModalBottomSheet<PickupPointModel>(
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
                  (p.address?.toLowerCase().contains(q) ?? false);
            }).toList();
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                height: MediaQuery.of(ctx).size.height * 0.6,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  children: [
                    Text(
                      AppStrings.t('اختر نقطة الاستلام', 'Select Pickup Point'),
                      style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: InputDecoration(
                        hintText: AppStrings.t('ابحث عن نقطة الاستلام...', 'Search pickup point...'),
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onChanged: (v) => setSheetState(() => query = v.trim()),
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
                            subtitle: p.address != null && p.address!.isNotEmpty
                                ? Text(p.address!, style: GoogleFonts.cairo(fontSize: 11))
                                : null,
                            selected: p.id == selectedId,
                            onTap: () => Navigator.pop(ctx, p),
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
    if (picked != null && mounted) {
      cubit.selectPickupPoint(picked.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cubit = context.read<ConsolidateShipmentsCubit>();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppStrings.t('طلب تجميع شحنات', 'Consolidate Shipments'),
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () {
            if (_step == 1) {
              setState(() => _step = 0);
            } else {
              context.pop();
            }
          },
        ),
      ),
      body: BlocBuilder<ConsolidateShipmentsCubit, ConsolidateShipmentsState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          if (state.availableShipments.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => cubit.initialize(user: context.read<AuthCubit>().state.user),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 60),
                  AppEmptyState(
                    icon: Icons.layers_clear_outlined,
                    title: AppStrings.t(
                      'لا توجد شحنات جاهزة للتجميع حالياً',
                      'No shipments ready for consolidation',
                    ),
                    subtitle: AppStrings.t(
                      'ستظهر هنا شحناتك التجميعية فور وصولها إلى فرع التجميع الرئيسي وجاهزيتها للدمج.',
                      'Your consolidated shipments will appear here once they arrive at the Consolidation Hub.',
                    ),
                    actionLabel: AppStrings.retry,
                    onAction: () => cubit.initialize(user: context.read<AuthCubit>().state.user),
                  ),
                ],
              ),
            );
          }

          return Column(
            children: [
              // Step bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  border: Border(
                    bottom: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    _buildStepChip(0, AppStrings.t('1. اختيار الشحنات', '1. Select Shipments')),
                    const SizedBox(width: 10),
                    _buildStepChip(1, AppStrings.t('2. المراجعة والتأكيد', '2. Review & Confirm')),
                  ],
                ),
              ),

              if (state.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: InlineErrorBanner(
                    message: state.errorMessage!,
                    onDismiss: cubit.clearError,
                  ),
                ),

              Expanded(
                child: _step == 0
                    ? _buildStep1Select(state, cubit, isDark)
                    : _buildStep2Review(state, cubit, isDark),
              ),

              // Footer bar
              Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  MediaQuery.of(context).padding.bottom + 14,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    if (_step == 1) ...[
                      Expanded(
                        flex: 1,
                        child: AppButton(
                          text: AppStrings.t('السابق', 'Back'),
                          isOutlined: true,
                          onPressed: state.isSubmitting ? null : () => setState(() => _step = 0),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      flex: 2,
                      child: _step == 0
                          ? AppButton(
                              text: state.selectedIds.isEmpty
                                  ? AppStrings.t('اختر الشحنات للمتابعة', 'Select shipments to continue')
                                  : AppStrings.t(
                                      'متابعة (${state.selectedIds.length} شحنة)',
                                      'Continue (${state.selectedIds.length})',
                                    ),
                              icon: Icons.arrow_forward_rounded,
                              onPressed: state.selectedIds.isEmpty
                                  ? null
                                  : () => _goToReview(state),
                            )
                          : AppButton(
                              text: AppStrings.t('تأكيد طلب التجميع', 'Confirm Consolidation'),
                              icon: Icons.layers_rounded,
                              isLoading: state.isSubmitting,
                              onPressed: state.isSubmitting ? null : _submit,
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

  Widget _buildStepChip(int idx, String label) {
    final active = _step == idx;
    final done = _step > idx;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: done
              ? AppColors.success.withValues(alpha: 0.12)
              : (active ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: done
                ? AppColors.success
                : (active ? AppColors.primary : Colors.grey.withValues(alpha: 0.3)),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: done
                ? AppColors.success
                : (active ? AppColors.primary : Colors.grey),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1Select(
    ConsolidateShipmentsState state,
    ConsolidateShipmentsCubit cubit,
    bool isDark,
  ) {
    return RefreshIndicator(
      onRefresh: () => cubit.initialize(user: context.read<AuthCubit>().state.user),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  AppStrings.t(
                    'الشحنات الجاهزة للتجميع (${state.availableShipments.length})',
                    'Ready for Consolidation (${state.availableShipments.length})',
                  ),
                  style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              TextButton(
                onPressed: state.selectedIds.isNotEmpty
                    ? cubit.clearSelection
                    : cubit.selectAllCompatible,
                child: Text(
                  state.selectedIds.isNotEmpty
                      ? AppStrings.t('إلغاء التحديد', 'Clear')
                      : AppStrings.t('تحديد الكل لنفس المسار', 'Select All'),
                  style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          Text(
            AppStrings.t(
              'اختر شحنة واحدة أو أكثر بنفس فرع المصدر والوجهة ليتم دمجها في شحنة واحدة، وسيقوم موظف فرع التجميع بتصنيف البكج وتسعيرها.',
              'Select one or more shipments with the same origin and destination to bundle them into one shipment.',
            ),
            style: GoogleFonts.cairo(
              fontSize: 12,
              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
            ),
          ),
          const SizedBox(height: 14),
          ...state.availableShipments.map((s) {
            final isSelected = state.selectedIds.contains(s.id);
            final compatible = state.isCompatibleWithSelection(s);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Opacity(
                opacity: compatible ? 1.0 : 0.48,
                child: AppCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => cubit.toggleShipment(s),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: isSelected,
                        activeColor: AppColors.primary,
                        onChanged: (_) => cubit.toggleShipment(s),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    s.trackingNumber.isNotEmpty ? s.trackingNumber : s.name,
                                    style: GoogleFonts.cairo(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                StatusBadge(status: s.status, label: s.statusLabel),
                              ],
                            ),
                            if (s.clientOrderRef != null && s.clientOrderRef!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                '${AppStrings.t('مرجع الطلب:', 'Order Ref:')} ${s.clientOrderRef}',
                                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                _metaTag(
                                  Icons.route_outlined,
                                  '${s.originBranch?.name ?? '-'} ← ${s.destinationBranch?.name ?? '-'}',
                                  isDark,
                                ),
                                if (s.currentBranch != null)
                                  _metaTag(
                                    Icons.warehouse_outlined,
                                    '${AppStrings.t('في:', 'At:')} ${s.currentBranch!.name}',
                                    isDark,
                                  ),
                                _metaTag(
                                  Icons.inventory_2_outlined,
                                  '${s.piecesCount} ${AppStrings.t('قطعة', 'pcs')}',
                                  isDark,
                                ),
                              ],
                            ),
                            if (!compatible) ...[
                              const SizedBox(height: 6),
                              Text(
                                AppStrings.t(
                                  'مسار مختلف عن الشحنات المختارة',
                                  'Different route from selected shipments',
                                ),
                                style: GoogleFonts.cairo(
                                  fontSize: 11,
                                  color: AppColors.warning,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildStep2Review(
    ConsolidateShipmentsState state,
    ConsolidateShipmentsCubit cubit,
    bool isDark,
  ) {
    final anchor = state.anchorShipment;
    final destPoints = state.destinationPickupPoints;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Auto-derived route card (read-only)
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.route_outlined, color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    AppStrings.t('المسار الموحّد (مشتق تلقائياً)', 'Unified Route (Auto-Derived)'),
                    style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const Divider(height: 20),
              _kvRow(AppStrings.t('فرع المصدر:', 'Origin Branch:'), anchor?.originBranch?.name ?? '-', isDark),
              _kvRow(AppStrings.t('فرع التجميع الحالي:', 'Consolidation Hub:'), anchor?.currentBranch?.name ?? '-', isDark),
              _kvRow(AppStrings.t('فرع الوجهة:', 'Destination Branch:'), anchor?.destinationBranch?.name ?? '-', isDark),
              _kvRow(AppStrings.t('عدد الشحنات المختارة:', 'Selected Shipments:'), '${state.selectedShipments.length}', isDark),
              _kvRow(AppStrings.t('إجمالي القطع:', 'Total Pieces:'), '${state.totalPieces}', isDark),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Delivery Method & Pickup Point
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.t('طريقة التسليم ونقطة الاستلام', 'Delivery & Pickup Point'),
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          AppStrings.t('نقطة استلام', 'Pickup Point'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: state.deliveryMethod == 'pickup_point'
                                ? Colors.white
                                : (isDark ? AppColors.darkText : AppColors.lightText),
                          ),
                        ),
                      ),
                      selected: state.deliveryMethod == 'pickup_point',
                      selectedColor: AppColors.primary,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => cubit.setDeliveryMethod('pickup_point'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          AppStrings.t('توصيل للمنزل', 'Home Delivery'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: state.deliveryMethod == 'home_delivery'
                                ? Colors.white
                                : (isDark ? AppColors.darkText : AppColors.lightText),
                          ),
                        ),
                      ),
                      selected: state.deliveryMethod == 'home_delivery',
                      selectedColor: AppColors.primary,
                      checkmarkColor: Colors.white,
                      onSelected: (_) => cubit.setDeliveryMethod('home_delivery'),
                    ),
                  ),
                ],
              ),
              if (state.deliveryMethod == 'pickup_point' && destPoints.isNotEmpty) ...[
                const SizedBox(height: 14),
                InkWell(
                  onTap: () => _showPickupPointPicker(
                    context,
                    destPoints,
                    state.selectedPickupPointId,
                    cubit,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: AppStrings.t('نقطة الاستلام *', 'Pickup Point *'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      suffixIcon: const Icon(Icons.search),
                    ),
                    child: Text(
                      destPoints
                              .where((p) => p.id == state.selectedPickupPointId)
                              .map((p) => p.name)
                              .firstOrNull ??
                          AppStrings.t('اختر نقطة الاستلام', 'Select Pickup Point'),
                      style: GoogleFonts.cairo(fontSize: 13),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Receiver Details & Notes
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.t('بيانات المستلم والملاحظات', 'Receiver Details & Notes'),
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _receiverNameController,
                label: AppStrings.t('اسم المستلم *', 'Receiver Name *'),
                prefixIcon: Icons.person_outline,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _receiverPhoneController,
                label: AppStrings.t('رقم هاتف المستلم *', 'Receiver Phone *'),
                keyboardType: TextInputType.phone,
                prefixIcon: Icons.phone_outlined,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _receiverAddressController,
                label: state.deliveryMethod == 'home_delivery'
                    ? AppStrings.t('عنوان التوصيل *', 'Delivery Address *')
                    : AppStrings.t('العنوان (اختياري)', 'Address (Optional)'),
                prefixIcon: Icons.location_on_outlined,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _notesController,
                label: AppStrings.t('ملاحظات التجميع (اختياري)', 'Consolidation Notes (Optional)'),
                maxLines: 2,
                prefixIcon: Icons.edit_note_outlined,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Pricing info note
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.accentPurpleBgDark : AppColors.accentPurpleBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.accentPurple.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.accentPurple, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.t(
                    'سيتم تحديد نوع البكج وحساب تكلفة الشحن النهائية بواسطة موظف فرع التجميع بعد تغليف الشحنات معاً.',
                    'Package type and final shipping fee will be calculated by the hub staff once packed.',
                  ),
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentPurple,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _metaTag(IconData icon, String text, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            text,
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : const Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kvRow(String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 12,
              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
