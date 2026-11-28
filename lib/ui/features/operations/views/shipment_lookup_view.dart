import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../view_models/lookup_view_model.dart';

class ShipmentLookupView extends StatefulWidget {
  final String? initialQuery;
  const ShipmentLookupView({super.key, this.initialQuery});

  @override
  State<ShipmentLookupView> createState() => _ShipmentLookupViewState();
}

class _ShipmentLookupViewState extends State<ShipmentLookupView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _onSearch();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch() {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) {
      context.read<LookupViewModel>().search(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<LookupViewModel>();
    final s = vm.shipment;

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Search Input
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'استعلام ومسح الشحنات',
                    style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    hint: 'أدخل رقم الشحنة، الباركود، أو هاتف المستلم...',
                    controller: _searchController,
                    prefixIcon: Icons.qr_code_scanner,
                    onPrefixIconTap: () async {
                      final scanned = await QrScannerScreen.open(context, title: 'مسح باركود الشحنة للاستعلام');
                      if (scanned != null && scanned.isNotEmpty) {
                        _searchController.text = scanned;
                        _onSearch();
                      }
                    },
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: _onSearch,
                    ),
                    onSubmitted: (_) => _onSearch(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (vm.isLoading)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (vm.errorMessage != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    vm.errorMessage!,
                    style: GoogleFonts.cairo(color: AppColors.error, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else if (s != null) ...[
              // Shipment Details Card
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.trackingNumber,
                          style: GoogleFonts.cairo(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                        StatusBadge(status: s.status, label: s.statusLabel),
                      ],
                    ),
                    if (s.clientOrderRef != null && s.clientOrderRef!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'رقم الطلب في المتجر: ${s.clientOrderRef}',
                        style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                      ),
                    ],
                    const Divider(height: 20),

                    // Route details
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('فرع المصدر', style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(s.originBranch?.name ?? 'غير محدد', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward, color: AppColors.primary, size: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('فرع الوجهة', style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(s.destinationBranch?.name ?? 'غير محدد', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // Customer & Receiver
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('المرسل / المتجر', style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(s.sender?.name ?? 'غير محدد', style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold)),
                              if (s.sender?.phone != null) Text(s.sender!.phone, style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('المستلم', style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                              Text(s.receiver?.name ?? 'غير محدد', style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold)),
                              if (s.receiver?.phone != null) Text(s.receiver!.phone, style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // Package & Financials
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('مواصفات الطرد', style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                            Text('${s.weight} كجم | ${s.piecesCount} قطع', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('المبلغ عند الاستلام (COD)', style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext)),
                            Text(
                              '${(s.financials?.codAmount ?? 0.0).toStringAsFixed(2)} ${AppStrings.sar}',
                              style: GoogleFonts.cairo(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: (s.financials?.codAmount ?? 0) > 0 ? AppColors.primary : AppColors.success,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Tracking Timeline Events
              if (vm.trackingEvents.isNotEmpty) ...[
                Text(
                  'سجل حركة ومسار الشحنة',
                  style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: vm.trackingEvents.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final ev = vm.trackingEvents[idx];
                    return AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.history_toggle_off_rounded, size: 16, color: AppColors.primary),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ev.label.isNotEmpty ? ev.label : ev.state,
                                  style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                if (ev.branchName != null && ev.branchName!.isNotEmpty)
                                  Text(
                                    'الفرع: ${ev.branchName}',
                                    style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                                  ),
                                if (ev.notes != null && ev.notes!.isNotEmpty)
                                  Text(
                                    ev.notes!,
                                    style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey.shade500),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            ev.date.length >= 10 ? ev.date.substring(0, 10) : ev.date,
                            style: GoogleFonts.cairo(fontSize: 10, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
