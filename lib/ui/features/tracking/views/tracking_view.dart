import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../view_models/tracking_view_model.dart';

class TrackingView extends StatefulWidget {
  final String? initialTracking;
  const TrackingView({super.key, this.initialTracking});

  @override
  State<TrackingView> createState() => _TrackingViewState();
}

class _TrackingViewState extends State<TrackingView> {
  final _inputController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialTracking != null && widget.initialTracking!.isNotEmpty) {
      _inputController.text = widget.initialTracking!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.read<TrackingViewModel>().track(widget.initialTracking!);
      });
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _search() {
    final query = _inputController.text.trim();
    if (query.isNotEmpty) {
      context.read<TrackingViewModel>().track(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<TrackingViewModel>();
    final timeline = vm.timeline;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.tracking, style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Search Bar Input
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  AppTextField(
                    controller: _inputController,
                    hint: AppStrings.t('أدخل رقم الشحنة أو البوليصة (مثل DN000008)', 'Enter shipment or waybill number (e.g. DN000008)'),
                    prefixIcon: Icons.qr_code_scanner_rounded,
                    onPrefixIconTap: () async {
                      final scanned = await QrScannerScreen.open(
                        context,
                        title: AppStrings.t('مسح باركود التتبع', 'Scan Tracking Barcode'),
                      );
                      if (!mounted) return;
                      if (scanned != null && scanned.isNotEmpty) {
                        _inputController.text = scanned;
                        _search();
                      }
                    },
                    onSubmitted: (_) => _search(),
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    text: AppStrings.t('تتبع الشحنة الآن', 'Track Shipment Now'),
                    isLoading: vm.isLoading,
                    icon: Icons.search_rounded,
                    onPressed: _search,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Error Banner
            if (vm.errorMessage != null) ...[
              AppCard(
                color: AppColors.error.withOpacity(0.1),
                border: Border.all(color: AppColors.error.withOpacity(0.3)),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: AppColors.error, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AppStrings.t(
                          'تعذر العثور على بوليصة الشحن برقم "${vm.trackingInput}". يرجى التأكد من الرقم.',
                          'Could not find waybill "${vm.trackingInput}". Please check the number.',
                        ),
                        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],

            // Results Timeline
            if (timeline != null) ...[
              // Route Summary Card
              AppCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            timeline.trackingNumber,
                            style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.primary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(status: timeline.currentState, label: timeline.currentStateLabel),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: _buildRoutePoint(
                            AppStrings.t('فرع الانطلاق', 'Origin Branch'),
                            timeline.originBranch.isNotEmpty ? timeline.originBranch : AppStrings.t('المركز الرئيسي', 'Main Hub'),
                            isDark,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.arrow_back_rounded, color: AppColors.primary, size: 20),
                        ),
                        Expanded(
                          child: _buildRoutePoint(
                            AppStrings.t('فرع الوجهة', 'Destination Branch'),
                            timeline.destinationBranch.isNotEmpty ? timeline.destinationBranch : AppStrings.t('فرع الاستلام', 'Pickup Branch'),
                            isDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Timeline Events
              AppCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppStrings.t('سجل حركة الطرد ومحطات التوصيل', 'Shipment Movement & Milestones'), style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    if (timeline.events.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(AppStrings.t('تم إنشاء البوليصة وجاري استلامها في الفرع', 'Waybill created and pending receipt at branch'), style: GoogleFonts.cairo(color: Colors.grey)),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: timeline.events.length,
                        itemBuilder: (context, idx) {
                          final event = timeline.events[idx];
                          final isFirst = idx == 0;
                          final isLast = idx == timeline.events.length - 1;

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Column(
                                children: [
                                  Container(
                                    width: 16,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: isFirst ? AppColors.primary : Colors.grey,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: Icon(Icons.check, size: 10, color: Colors.white),
                                    ),
                                  ),
                                  if (!isLast)
                                    Container(
                                      width: 2,
                                      height: 48,
                                      color: isFirst ? AppColors.primary.withOpacity(0.5) : Colors.grey.withOpacity(0.3),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 24),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        event.label,
                                        style: GoogleFonts.cairo(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                                        ),
                                      ),
                                      if (event.branchName != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          event.branchName!,
                                          style: GoogleFonts.cairo(
                                            fontSize: 11,
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 2),
                                      Text(
                                        event.date,
                                        style: GoogleFonts.cairo(
                                          fontSize: 10,
                                          color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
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
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRoutePoint(String title, String name, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: GoogleFonts.cairo(fontSize: 10, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
        Text(name, style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

