import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../view_models/shipments_view_model.dart';

class ShipmentsListView extends StatefulWidget {
  const ShipmentsListView({super.key});

  @override
  State<ShipmentsListView> createState() => _ShipmentsListViewState();
}

class _ShipmentsListViewState extends State<ShipmentsListView> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ShipmentsViewModel>().loadShipments();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shipmentsVm = context.watch<ShipmentsViewModel>();
    final authVm = context.watch<AuthViewModel>();
    final isEmployee = authVm.user?.isEmployee == true;

    final filterTabs = isEmployee
        ? [
            {'label': 'كافة الشحنات', 'state': ''},
            {'label': 'بانتظار الاستلام', 'state': 'created'},
            {'label': 'في المستودع', 'state': 'warehouse'},
            {'label': 'في الطريق', 'state': 'in_transit'},
            {'label': 'جاهز للتسليم', 'state': 'ready_for_pickup'},
            {'label': 'تم التسليم', 'state': 'delivered'},
            {'label': 'ملغية', 'state': 'cancelled'},
          ]
        : [
            {'label': AppStrings.tabAll, 'state': ''},
            {'label': AppStrings.tabInTransit, 'state': 'in_transit'},
            {'label': AppStrings.tabDelivered, 'state': 'delivered'},
            {'label': AppStrings.tabCreated, 'state': 'created'},
            {'label': AppStrings.tabCancelled, 'state': 'cancelled'},
          ];

    return Scaffold(
      floatingActionButton: isEmployee
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/new-shipment'),
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.add_rounded, color: Colors.white),
              label: Text(
                AppStrings.newShipment,
                style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Input Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: AppTextField(
                controller: _searchController,
                hint: AppStrings.searchPlaceholder,
                prefixIcon: Icons.search_rounded,
                onSubmitted: (val) => shipmentsVm.setSearch(val),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          shipmentsVm.setSearch('');
                        },
                      )
                    : null,
              ),
            ),

            // Horizontal Filter Chips
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: filterTabs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final tab = filterTabs[idx];
                  final isSelected = shipmentsVm.selectedState == tab['state'];

                  return ChoiceChip(
                    label: Text(
                      tab['label']!,
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : (isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                      ),
                    ),
                    selected: isSelected,
                    onSelected: (_) => shipmentsVm.setFilter(tab['state']!),
                    selectedColor: AppColors.primary,
                    backgroundColor: isDark ? const Color(0xFF131A2B) : const Color(0xFFF1F5F9),
                    side: BorderSide(
                      color: isSelected
                          ? AppColors.primary
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // Shipments List
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => shipmentsVm.loadShipments(),
                color: AppColors.primary,
                child: shipmentsVm.isLoading
                    ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                    : shipmentsVm.errorMessage != null
                        ? Center(
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.cloud_off_rounded, size: 56, color: AppColors.error),
                                  const SizedBox(height: 12),
                                  Text(
                                    shipmentsVm.errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.cairo(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.error,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  ElevatedButton.icon(
                                    onPressed: () => shipmentsVm.loadShipments(),
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    label: const Text('إعادة المحاولة'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : shipmentsVm.shipments.isEmpty
                            ? Center(
                                child: SingleChildScrollView(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.all(32),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.inventory_2_outlined,
                                          size: 56,
                                          color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                                      const SizedBox(height: 12),
                                      Text(
                                        AppStrings.noData,
                                        style: GoogleFonts.cairo(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                            itemCount: shipmentsVm.shipments.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final item = shipmentsVm.shipments[idx];
                              return AppCard(
                                padding: const EdgeInsets.all(14),
                                onTap: () {
                                  final target = item.trackingNumber.isNotEmpty ? item.trackingNumber : item.name;
                                  context.push('/shipment-details/${Uri.encodeComponent(target)}');
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              item.trackingNumber,
                                              style: GoogleFonts.cairo(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w900,
                                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.copy_rounded, size: 14),
                                              color: AppColors.primary,
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(),
                                              onPressed: () {
                                                Clipboard.setData(ClipboardData(text: item.trackingNumber));
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(
                                                    content: Text(AppStrings.copySuccess),
                                                    duration: Duration(seconds: 1),
                                                  ),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                        StatusBadge(status: item.status, label: item.statusLabel),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.receiver?.name ?? 'مستلم غير محدد',
                                              style: GoogleFonts.cairo(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                                              ),
                                            ),
                                            if (item.receiver?.phone != null)
                                              Text(
                                                item.receiver!.phone,
                                                style: GoogleFonts.cairo(
                                                  fontSize: 11,
                                                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                                ),
                                              ),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '${item.financials?.shippingFee.toStringAsFixed(0) ?? 0} ${AppStrings.sar}',
                                              style: GoogleFonts.cairo(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w900,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            if (item.branchName != null)
                                              Text(
                                                item.branchName!,
                                                style: GoogleFonts.cairo(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: isDark ? Colors.white70 : const Color(0xFF334155),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 18),
                                    if (isEmployee) ...[
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          if (item.status == 'created' || item.status == 'draft')
                                            InkWell(
                                              onTap: () => context.go('/ops/receive'),
                                              borderRadius: BorderRadius.circular(8),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.blue.withOpacity(0.12),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.inventory_2_outlined, size: 14, color: Colors.blue),
                                                    const SizedBox(width: 4),
                                                    Text('استلام الطرد', style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue)),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          if (item.status == 'ready_for_pickup' || item.status == 'in_transit' || item.status == 'warehouse')
                                            InkWell(
                                              onTap: () => context.go('/ops/deliver'),
                                              borderRadius: BorderRadius.circular(8),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.green.withOpacity(0.12),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: Colors.green.withOpacity(0.3)),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.handshake_outlined, size: 14, color: Colors.green),
                                                    const SizedBox(width: 4),
                                                    Text('تسليم للعميل', style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green)),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          InkWell(
                                            onTap: () => context.push(isEmployee ? '/ops/lookup?q=${Uri.encodeComponent(item.trackingNumber)}' : '/shipment-details/${Uri.encodeComponent(item.trackingNumber)}'),
                                            borderRadius: BorderRadius.circular(8),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.radar_rounded, size: 14, color: AppColors.primary),
                                                  const SizedBox(width: 4),
                                                  Text('تتبع المسار', style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary)),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                    ],
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'عرض كافة بيانات الشحنة',
                                          style: GoogleFonts.cairo(
                                            fontSize: 11,
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppColors.primary),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

