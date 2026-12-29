import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../data/models/trip_model.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/return_badge.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../view_models/trips_view_model.dart';

class TripDetailsView extends StatefulWidget {
  final int tripId;

  const TripDetailsView({
    super.key,
    required this.tripId,
  });

  @override
  State<TripDetailsView> createState() => _TripDetailsViewState();
}

class _TripDetailsViewState extends State<TripDetailsView> {
  final TextEditingController _barcodeController = TextEditingController();
  final Set<String> _selectedTrackingNumbers = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TripsViewModel>().loadTripDetails(widget.tripId);
    });
  }

  @override
  void dispose() {
    _barcodeController.dispose();
    super.dispose();
  }

  Future<void> _handleScanSubmit(String value) async {
    final code = value.trim();
    if (code.isEmpty) return;

    final vm = context.read<TripsViewModel>();
    final trip = vm.currentTrip;
    if (trip == null) return;

    bool success = false;
    if (trip.isArrived) {
      // Deconsolidation scan
      success = await vm.deconsolidateScan(code);
    } else {
      // Consolidation scan (draft or loaded)
      success = await vm.scanShipmentToTrip(code);
    }

    if (mounted) {
      _barcodeController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? (trip.isArrived
                    ? AppStrings.t('تم تأكيد استلام الشحنة وتفريغها بنجاح', 'Shipment deconsolidated and received')
                    : AppStrings.t('تم إضافة الشحنة للرحلة بنجاح', 'Shipment added to trip'))
                : (vm.errorMessage ?? AppStrings.t('فشلت العملية', 'Operation failed')),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: success ? AppColors.success : AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<TripsViewModel>();
    final permissions = context.watch<AuthViewModel>().user?.permissions;
    final canCreateTrip = permissions?.canCreateTrip == true;
    final canDepartArriveTrip = permissions?.canDepartArriveTrip == true;
    final canDeconsolidate = permissions?.canDeconsolidate == true;
    final canCloseTrip = permissions?.canCloseTrip == true;
    final trip = vm.currentTrip;
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(
          trip?.name ?? AppStrings.t('تفاصيل رحلة النقل', 'Trip Details'),
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => vm.loadTripDetails(widget.tripId),
          ),
        ],
      ),
      bottomNavigationBar: (trip != null && !isKeyboardOpen)
          ? _buildBottomActionBar(
              context,
              trip,
              vm,
              canDepartArriveTrip: canDepartArriveTrip,
              canDeconsolidate: canDeconsolidate,
              canCloseTrip: canCloseTrip,
            )
          : null,
      body: vm.isLoading && trip == null
          ? const Center(child: CircularProgressIndicator())
          : trip == null
              ? Center(
                  child: Text(
                    vm.errorMessage ?? AppStrings.t('لم يتم العثور على الرحلة', 'Trip not found'),
                    style: GoogleFonts.cairo(color: AppColors.error),
                  ),
                )
              : ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    // Trip Summary Header Card
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      trip.name,
                                      style: GoogleFonts.cairo(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${AppStrings.t('المسؤول:', 'Responsible:')} ${trip.responsibleUserName ?? AppStrings.t('غير محدد', 'Unspecified')}',
                                      style: GoogleFonts.cairo(
                                        fontSize: 11,
                                        color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                      ),
                                    ),
                                  ],
                                ),
                                StatusBadge(
                        status: trip.state,
                        label: trip.localizedStateLabel(
                          Localizations.localeOf(context).languageCode == 'ar',
                        ),
                      ),
                              ],
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                Column(
                                  children: [
                                    Text(AppStrings.t('فرع الانطلاق', 'Origin Branch'), style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                                    const SizedBox(height: 4),
                                    Text(trip.originBranchName, style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                const Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
                                Column(
                                  children: [
                                    Text(AppStrings.t('فرع الوجهة', 'Destination Branch'), style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                                    const SizedBox(height: 4),
                                    Text(trip.destinationBranchName, style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            // Counters row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildMetric(AppStrings.t('إجمالي الشحنات', 'Total Shipments'), '${trip.shipmentCount}', Colors.blue),
                                _buildMetric(AppStrings.t('تم الاستلام', 'Received'), '${trip.receivedCount}', AppColors.success),
                                _buildMetric(AppStrings.t('المتبقي', 'Remaining'), '${trip.remainingCount}', Colors.amber.shade800),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Barcode Scanner Field (if active trip & permitted)
                    if ((trip.isArrived && canDeconsolidate) ||
                        ((trip.isDraft || trip.isLoaded) && canCreateTrip))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: AppTextField(
                          hint: trip.isArrived
                              ? AppStrings.t('امسح باركود الشحنة لتأكيد تفريغها واستلامها...', 'Scan shipment barcode to deconsolidate & receive...')
                              : AppStrings.t('امسح باركود الشحنة لإضافتها للرحلة...', 'Scan shipment barcode to add to trip...'),
                          controller: _barcodeController,
                          prefixIcon: Icons.qr_code_scanner,
                          onPrefixIconTap: () async {
                            if (trip.isArrived && canDeconsolidate) {
                              await QrScannerScreen.openContinuous(
                                context,
                                title: AppStrings.t('مسح شحنة للتفريغ', 'Scan Shipment to Unload'),
                                initialRemaining: trip.remainingCount,
                                onScan: (code) async {
                                  final ok = await vm.deconsolidateScan(code);
                                  return (
                                    ok: ok,
                                    message: ok
                                        ? AppStrings.t('تم استلام وتفريغ الشحنة: $code', 'Received & unloaded: $code')
                                        : (vm.errorMessage ?? AppStrings.t('فشل التفريغ', 'Failed to unload')),
                                    remaining: vm.currentTrip?.remainingCount,
                                  );
                                },
                              );
                            } else {
                              final scanned = await QrScannerScreen.open(
                                context,
                                title: AppStrings.t('مسح شحنة لإضافتها للرحلة', 'Scan Shipment to Add to Trip'),
                              );
                              if (scanned != null && scanned.isNotEmpty) {
                                _barcodeController.text = scanned;
                                _handleScanSubmit(scanned);
                              }
                            }
                          },
                          onSubmitted: _handleScanSubmit,
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.send_rounded),
                            onPressed: () => _handleScanSubmit(_barcodeController.text),
                          ),
                        ),
                      ),

                    const SizedBox(height: 12),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '${AppStrings.t('الشحنات في هذه الرحلة', 'Shipments in this trip')} (${trip.lines.length})',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Lines List
                    if (trip.lines.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            AppStrings.t('لا توجد شحنات محملة في هذه الرحلة بعد', 'No shipments loaded in this trip yet'),
                            style: GoogleFonts.cairo(
                              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                            ),
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: trip.lines.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final line = trip.lines[index];
                          return _buildLineCard(
                            context,
                            trip,
                            line,
                            canCreateTrip: canCreateTrip,
                            canDeconsolidate: canDeconsolidate,
                          );
                        },
                      ),
                  ],
                ),
    );
  }

  Widget _buildMetric(String title, String val, Color color) {
    return Column(
      children: [
        Text(
          val,
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          title,
          style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey.shade500),
        ),
      ],
    );
  }

  Widget _buildLineCard(
    BuildContext context,
    TripModel trip,
    TripLineModel line, {
    required bool canCreateTrip,
    required bool canDeconsolidate,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.read<TripsViewModel>();

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          if (trip.isArrived && canDeconsolidate && !line.isUnloaded)
            Checkbox(
              value: _selectedTrackingNumbers.contains(line.trackingNumber),
              onChanged: (checked) {
                setState(() {
                  if (checked == true) {
                    _selectedTrackingNumbers.add(line.trackingNumber);
                  } else {
                    _selectedTrackingNumbers.remove(line.trackingNumber);
                  }
                });
              },
            ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: line.isUnloaded ? AppColors.success.withOpacity(0.12) : AppColors.primary.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              line.isUnloaded ? Icons.check_circle : Icons.inventory_2_outlined,
              size: 18,
              color: line.isUnloaded ? AppColors.success : AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      line.displayWaybill,
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    if (line.isReturn) const ReturnBadge(compact: true),
                  ],
                ),
                if (line.externalTrackingNumber != null)
                  Text(
                    '${AppStrings.t('رقم تتبع المتجر:', 'Merchant Tracking:')} ${line.externalTrackingNumber}',
                    style: GoogleFonts.cairo(
                      fontSize: 10.5,
                      color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                    ),
                  ),
                Text(
                  '${AppStrings.t('المستلم:', 'Receiver:')} ${line.receiverName.isNotEmpty ? line.receiverName : AppStrings.t('غير محدد', 'Unspecified')} | ${line.weight} ${AppStrings.t('كجم', 'kg')}',
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                  ),
                ),
              ],
            ),
          ),
          if (line.isUnloaded)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                AppStrings.t('تم التفريغ', 'Unloaded'),
                style: GoogleFonts.cairo(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.success),
              ),
            )
          else if (trip.isDraft && canCreateTrip)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
              onPressed: () async {
                final ok = await vm.removeShipmentFromTrip(line.shipmentId);
                if (context.mounted && ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppStrings.t('تم حذف الشحنة من الرحلة', 'Shipment removed from trip'), style: GoogleFonts.cairo()),
                    ),
                  );
                }
              },
            ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar(
    BuildContext context,
    TripModel trip,
    TripsViewModel vm, {
    required bool canDepartArriveTrip,
    required bool canDeconsolidate,
    required bool canCloseTrip,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (trip.isClosed || trip.state == 'cancelled') return const SizedBox.shrink();

    final showDepart = (trip.isDraft || trip.isLoaded) && canDepartArriveTrip;
    final showArrive = trip.isInTransit && canDepartArriveTrip;
    final showClose = trip.isArrived && canCloseTrip;

    if (!showDepart && !showArrive && !showClose) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -3)),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            if (showDepart)
              Expanded(
                child: AppButton(
                  text: AppStrings.t('انطلاق الرحلة 🚚', 'Depart Trip 🚚'),
                  icon: Icons.local_shipping_outlined,
                  onPressed: () async {
                    final ok = await vm.departTrip();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? AppStrings.t('انطلقت الرحلة بنجاح', 'Trip departed successfully') : (vm.errorMessage ?? AppStrings.t('فشل انطلاق الرحلة', 'Failed to depart trip')), style: GoogleFonts.cairo()),
                          backgroundColor: ok ? AppColors.success : AppColors.error,
                        ),
                      );
                    }
                  },
                ),
              ),
            if (showArrive)
              Expanded(
                child: AppButton(
                  text: AppStrings.t('تأكيد وصول الرحلة للفرع 🏁', 'Confirm Trip Arrival 🏁'),
                  icon: Icons.check_circle_outline,
                  onPressed: () async {
                    final ok = await vm.arriveTrip();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? AppStrings.t('تم تسجيل وصول الرحلة بنجاح', 'Trip arrival recorded successfully') : (vm.errorMessage ?? AppStrings.t('فشل تأكيد الوصول', 'Failed to confirm arrival')), style: GoogleFonts.cairo()),
                          backgroundColor: ok ? AppColors.success : AppColors.error,
                        ),
                      );
                    }
                  },
                ),
              ),
            if (showClose) ...[
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_selectedTrackingNumbers.isNotEmpty && canDeconsolidate) ...[
                      AppButton(
                        text: '${AppStrings.t('تأكيد استلام المحدد', 'Confirm Selected')} (${_selectedTrackingNumbers.length})',
                        icon: Icons.done_all,
                        onPressed: () async {
                          final selected = _selectedTrackingNumbers.toList();
                          int okCount = 0;
                          for (final code in selected) {
                            final ok = await vm.deconsolidateScan(code);
                            if (ok) okCount++;
                          }
                          if (mounted) {
                            setState(() => _selectedTrackingNumbers.clear());
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppStrings.t('تم تأكيد استلام $okCount من ${selected.length} شحنات', 'Confirmed $okCount of ${selected.length} shipments'),
                                  style: GoogleFonts.cairo(),
                                ),
                                backgroundColor: okCount == selected.length ? AppColors.success : AppColors.warning,
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (trip.remainingCount > 0 && canDeconsolidate) ...[
                      AppButton(
                        text: '${AppStrings.t('مسح للتفكيك', 'Scan to Unload')} (${trip.remainingCount})',
                        icon: Icons.qr_code_scanner,
                        onPressed: () async {
                          await QrScannerScreen.openContinuous(
                            context,
                            title: AppStrings.t('مسح باركود للتفكيك', 'Scan Barcode to Unload'),
                            initialRemaining: trip.remainingCount,
                            onScan: (code) async {
                              final ok = await vm.deconsolidateScan(code);
                              return (
                                ok: ok,
                                message: ok
                                    ? AppStrings.t('تم استلام وتفريغ الشحنة: $code', 'Received & unloaded: $code')
                                    : (vm.errorMessage ?? AppStrings.t('فشل التفريغ', 'Failed to unload')),
                                remaining: vm.currentTrip?.remainingCount,
                              );
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                    AppButton(
                      text: AppStrings.t('إغلاق الرحلة', 'Close Trip'),
                      icon: Icons.task_alt,
                      onPressed: () async {
                        if (trip.remainingCount > 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                AppStrings.t('يرجى مسح جميع الشحنات المتبقية (${trip.remainingCount}) أولاً', 'Please scan all remaining shipments (${trip.remainingCount}) first'),
                                style: GoogleFonts.cairo(),
                              ),
                              backgroundColor: AppColors.warning,
                            ),
                          );
                          return;
                        }
                        final ok = await vm.closeTrip();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(ok ? AppStrings.t('تم إغلاق الرحلة بنجاح', 'Trip closed successfully') : (vm.errorMessage ?? AppStrings.t('فشل إغلاق الرحلة', 'Failed to close trip')), style: GoogleFonts.cairo()),
                              backgroundColor: ok ? AppColors.success : AppColors.error,
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
