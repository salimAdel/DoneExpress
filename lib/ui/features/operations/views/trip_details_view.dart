import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/trip_model.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/status_badge.dart';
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
                ? (trip.isArrived ? 'تم تأكيد استلام الشحنة وتفريغها بنجاح' : 'تم إضافة الشحنة للرحلة بنجاح')
                : (vm.errorMessage ?? 'فشلت العملية'),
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
    final canCreateTrip = permissions?.canCreateTrip ?? true;
    final canDepartArriveTrip = permissions?.canDepartArriveTrip ?? true;
    final canDeconsolidate = permissions?.canDeconsolidate ?? true;
    final canCloseTrip = permissions?.canCloseTrip ?? true;
    final trip = vm.currentTrip;
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(
          trip?.name ?? 'تفاصيل رحلة النقل',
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
              canCloseTrip: canCloseTrip,
            )
          : null,
      body: vm.isLoading && trip == null
          ? const Center(child: CircularProgressIndicator())
          : trip == null
              ? Center(
                  child: Text(
                    vm.errorMessage ?? 'لم يتم العثور على الرحلة',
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
                                      'المسؤول: ${trip.responsibleUserName ?? 'غير محدد'}',
                                      style: GoogleFonts.cairo(
                                        fontSize: 11,
                                        color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                      ),
                                    ),
                                  ],
                                ),
                                StatusBadge(status: trip.state, label: trip.stateLabel),
                              ],
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                Column(
                                  children: [
                                    Text('فرع الانطلاق', style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                                    const SizedBox(height: 4),
                                    Text(trip.originBranchName, style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                const Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
                                Column(
                                  children: [
                                    Text('فرع الوجهة', style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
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
                                _buildMetric('إجمالي الشحنات', '${trip.shipmentCount}', Colors.blue),
                                _buildMetric('تم الاستلام', '${trip.receivedCount}', AppColors.success),
                                _buildMetric('المتبقي', '${trip.remainingCount}', Colors.amber.shade800),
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
                              ? 'امسح باركود الشحنة لتأكيد تفريغها واستلامها...'
                              : 'امسح باركود الشحنة لإضافتها للرحلة...',
                          controller: _barcodeController,
                          prefixIcon: Icons.qr_code_scanner,
                          onPrefixIconTap: () async {
                            final scanned = await QrScannerScreen.open(
                              context,
                              title: trip.isArrived ? 'مسح شحنة للتفريغ' : 'مسح شحنة لإضافتها للرحلة',
                            );
                            if (scanned != null && scanned.isNotEmpty) {
                              _barcodeController.text = scanned;
                              _handleScanSubmit(scanned);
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
                        'الشحنات في هذه الرحلة (${trip.lines.length})',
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
                            'لا توجد شحنات محملة في هذه الرحلة بعد',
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
                          return _buildLineCard(context, trip, line, canCreateTrip: canCreateTrip);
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
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.read<TripsViewModel>();

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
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
                Text(
                  line.trackingNumber,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  'المستلم: ${line.receiverName.isNotEmpty ? line.receiverName : 'غير محدد'} | ${line.weight} كجم',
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
                'تم التفريغ',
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
                      content: Text('تم حذف الشحنة من الرحلة', style: GoogleFonts.cairo()),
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
                  text: 'انطلاق الرحلة 🚚',
                  icon: Icons.local_shipping_outlined,
                  onPressed: () async {
                    final ok = await vm.departTrip();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? 'انطلقت الرحلة بنجاح' : (vm.errorMessage ?? 'فشل انطلاق الرحلة'), style: GoogleFonts.cairo()),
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
                  text: 'تأكيد وصول الرحلة للفرع 🏁',
                  icon: Icons.check_circle_outline,
                  onPressed: () async {
                    final ok = await vm.arriveTrip();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? 'تم تسجيل وصول الرحلة بنجاح' : (vm.errorMessage ?? 'فشل تأكيد الوصول'), style: GoogleFonts.cairo()),
                          backgroundColor: ok ? AppColors.success : AppColors.error,
                        ),
                      );
                    }
                  },
                ),
              ),
            if (showClose) ...[
              Expanded(
                child: AppButton(
                  text: 'إغلاق الرحلة بالكامل ✔️',
                  icon: Icons.task_alt,
                  onPressed: () async {
                    final ok = await vm.closeTrip();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? 'تم إغلاق الرحلة بنجاح' : (vm.errorMessage ?? 'فشل إغلاق الرحلة'), style: GoogleFonts.cairo()),
                          backgroundColor: ok ? AppColors.success : AppColors.error,
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
