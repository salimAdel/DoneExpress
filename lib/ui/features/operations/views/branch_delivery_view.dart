import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../view_models/delivery_view_model.dart';

class BranchDeliveryView extends StatefulWidget {
  const BranchDeliveryView({super.key});

  @override
  State<BranchDeliveryView> createState() => _BranchDeliveryViewState();
}

class _BranchDeliveryViewState extends State<BranchDeliveryView> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onSearch() {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) {
      context.read<DeliveryViewModel>().findShipmentForDelivery(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<DeliveryViewModel>();
    final canDeliver = context.watch<AuthViewModel>().user?.permissions.canDeliver ?? true;
    final s = vm.shipment;
    final codAmount = s?.financials?.codAmount ?? 0.0;
    final hasCod = codAmount > 0;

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
                    AppStrings.deliverHandover,
                    style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    hint: 'امسح أو أدخل رقم الشحنة لتسليمها...',
                    controller: _searchController,
                    prefixIcon: Icons.qr_code_scanner,
                    onPrefixIconTap: () async {
                      final scanned = await QrScannerScreen.open(context, title: 'مسح باركود الشحنة للتسليم');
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
              // Shipment Handover Card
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
                    const Divider(height: 20),

                    // Receiver Info
                    Text(
                      'بيانات المستلم',
                      style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.person, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(s.receiver?.name ?? 'غير محدد', style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    if (s.receiver?.phone != null && s.receiver!.phone.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.phone, size: 16, color: Colors.grey),
                          const SizedBox(width: 8),
                          Text(s.receiver!.phone, style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ],

                    const Divider(height: 20),

                    // COD Collection Section
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: hasCod
                            ? (isDark ? const Color(0xFF3B1E1E) : const Color(0xFFFEF2F2))
                            : (isDark ? const Color(0xFF1E3A2F) : const Color(0xFFF0FDF4)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasCod ? Colors.red.shade300 : Colors.green.shade300,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                hasCod ? 'مبلغ الدفع عند الاستلام المطلوب' : 'حالة الدفع',
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: hasCod ? Colors.red.shade700 : Colors.green.shade700,
                                ),
                              ),
                              Text(
                                hasCod ? '${codAmount.toStringAsFixed(2)} ${AppStrings.sar}' : 'مدفوعة مسبقاً ✔️',
                                style: GoogleFonts.cairo(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: hasCod ? Colors.red.shade700 : Colors.green.shade700,
                                ),
                              ),
                            ],
                          ),
                          if (hasCod) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Checkbox(
                                  value: vm.codCollected,
                                  activeColor: AppColors.primary,
                                  onChanged: (val) => vm.toggleCodCollected(val ?? false),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => vm.toggleCodCollected(!vm.codCollected),
                                    child: Text(
                                      'أؤكد استلام المبلغ نقداً / شبكة من العميل',
                                      style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'ملاحظات التسليم (اختياري)',
                      controller: _notesController,
                      maxLines: 2,
                      prefixIcon: Icons.edit_note_outlined,
                    ),
                    const SizedBox(height: 20),

                    if (canDeliver)
                      AppButton(
                        text: 'تأكيد تسليم الشحنة للعميل',
                        icon: Icons.check_circle,
                        onPressed: () async {
                          final ok = await vm.deliverShipment(notes: _notesController.text.trim());
                          if (context.mounted) {
                            if (ok) {
                              _searchController.clear();
                              _notesController.clear();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('تم تسليم الشحنة للعميل بنجاح وتسجيل العملية', style: GoogleFonts.cairo()),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(vm.errorMessage ?? 'فشل تسليم الشحنة', style: GoogleFonts.cairo()),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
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
