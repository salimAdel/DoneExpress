import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../data/models/trip_model.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../view_models/trips_view_model.dart';

class TripsListView extends StatefulWidget {
  const TripsListView({super.key});

  @override
  State<TripsListView> createState() => _TripsListViewState();
}

class _TripsListViewState extends State<TripsListView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TripsViewModel>().initialize();
    });
  }

  void _showCreateTripDialog(BuildContext context) async {
    final vm = context.read<TripsViewModel>();
    final authVm = context.read<AuthViewModel>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (vm.branches.isEmpty) {
      await vm.loadBranches();
    }

    if (!context.mounted) return;

    final userBranchId = authVm.user?.partner?.branchId;
    int? selectedOriginBranchId = userBranchId;
    int? selectedDestBranchId;

    if (vm.branches.isNotEmpty) {
      if (selectedOriginBranchId == null || !vm.branches.any((b) => b.id == selectedOriginBranchId)) {
        selectedOriginBranchId = vm.branches.first.id;
      }
      if (vm.branches.length > 1) {
        selectedDestBranchId = vm.branches.firstWhere(
          (b) => b.id != selectedOriginBranchId,
          orElse: () => vm.branches.last,
        ).id;
      } else {
        selectedDestBranchId = vm.branches.first.id;
      }
    }

    final notesController = TextEditingController();
    DateTime? selectedArrivalDate;
    TimeOfDay? selectedArrivalTime;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            final branches = vm.branches;

            if (selectedOriginBranchId == null && branches.isNotEmpty) {
              selectedOriginBranchId = branches.first.id;
            }
            if (selectedDestBranchId == null && branches.isNotEmpty) {
              selectedDestBranchId = branches.length > 1
                  ? branches.firstWhere((b) => b.id != selectedOriginBranchId, orElse: () => branches.last).id
                  : branches.first.id;
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(dialogCtx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.local_shipping_outlined, color: AppColors.primary, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.newTrip,
                                style: GoogleFonts.cairo(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'تحديد خط سير الرحلة والتجميع بين الفروع',
                                style: GoogleFonts.cairo(
                                  fontSize: 11,
                                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    if (branches.isEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Column(
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 10),
                            Text('جاري تحميل قائمة الفروع...', style: GoogleFonts.cairo(fontSize: 12)),
                            const SizedBox(height: 6),
                            TextButton.icon(
                              onPressed: () async {
                                await vm.loadBranches();
                                setModalState(() {});
                              },
                              icon: const Icon(Icons.refresh),
                              label: Text('تحديث الفروع', style: GoogleFonts.cairo(fontSize: 12)),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      // Origin Branch
                      Text(
                        'فرع الانطلاق (المصدر)',
                        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: branches.any((b) => b.id == selectedOriginBranchId)
                                ? selectedOriginBranchId
                                : branches.first.id,
                            isExpanded: true,
                            hint: Text('اختر فرع الانطلاق', style: GoogleFonts.cairo(fontSize: 12)),
                            items: branches.map((b) {
                              return DropdownMenuItem<int>(
                                value: b.id,
                                child: Text(b.name, style: GoogleFonts.cairo(fontSize: 13)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setModalState(() {
                                selectedOriginBranchId = val;
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Destination Branch
                      Text(
                        'فرع الوصول (الوجهة)',
                        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: branches.any((b) => b.id == selectedDestBranchId)
                                ? selectedDestBranchId
                                : (branches.length > 1
                                    ? branches.firstWhere((b) => b.id != selectedOriginBranchId, orElse: () => branches.last).id
                                    : branches.first.id),
                            isExpanded: true,
                            hint: Text('اختر فرع الوجهة', style: GoogleFonts.cairo(fontSize: 12)),
                            items: branches.map((b) {
                              return DropdownMenuItem<int>(
                                value: b.id,
                                child: Text(b.name, style: GoogleFonts.cairo(fontSize: 13)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setModalState(() {
                                selectedDestBranchId = val;
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Expected Arrival Date & Time
                    Text(
                      'موعد الوصول المتوقع (اختياري)',
                      style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final date = await showDatePicker(
                          context: dialogCtx,
                          initialDate: DateTime.now().add(const Duration(days: 1)),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 30)),
                        );
                        if (date != null && dialogCtx.mounted) {
                          final time = await showTimePicker(
                            context: dialogCtx,
                            initialTime: const TimeOfDay(hour: 18, minute: 0),
                          );
                          setModalState(() {
                            selectedArrivalDate = date;
                            selectedArrivalTime = time;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.access_time_rounded, size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(
                              selectedArrivalDate == null
                                  ? 'تحديد تاريخ ووقت الوصول المتوقع'
                                  : '${selectedArrivalDate!.year}-${selectedArrivalDate!.month.toString().padLeft(2, '0')}-${selectedArrivalDate!.day.toString().padLeft(2, '0')} ${selectedArrivalTime?.format(dialogCtx) ?? ''}',
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                color: selectedArrivalDate == null ? Colors.grey : (isDark ? Colors.white : Colors.black87),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Notes
                    AppTextField(
                      label: 'ملاحظات الرحلة (بيانات السائق، السيارة، تفاصيل المسار)',
                      controller: notesController,
                      maxLines: 2,
                      prefixIcon: Icons.edit_note_outlined,
                    ),
                    const SizedBox(height: 20),

                    // Submit Button
                    AppButton(
                      text: 'إنشاء الرحلة والبدء بالتجميع',
                      icon: Icons.add_circle_outline,
                      onPressed: () async {
                        if (selectedDestBranchId == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('الرجاء اختيار فرع الوجهة', style: GoogleFonts.cairo()), backgroundColor: AppColors.error),
                          );
                          return;
                        }
                        if (selectedOriginBranchId != null && selectedOriginBranchId == selectedDestBranchId) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('لا يمكن أن يكون فرع الانطلاق وفرع الوجهة متطابقين', style: GoogleFonts.cairo()), backgroundColor: AppColors.error),
                          );
                          return;
                        }

                        String? expectedStr;
                        if (selectedArrivalDate != null) {
                          final h = selectedArrivalTime?.hour ?? 18;
                          final m = selectedArrivalTime?.minute ?? 0;
                          final dt = DateTime(
                            selectedArrivalDate!.year,
                            selectedArrivalDate!.month,
                            selectedArrivalDate!.day,
                            h,
                            m,
                          );
                          expectedStr = dt.toIso8601String();
                        }

                        final trip = await vm.createTrip(
                          destinationBranchId: selectedDestBranchId!,
                          originBranchId: selectedOriginBranchId,
                          expectedArrivalDatetime: expectedStr,
                          notes: notesController.text.trim(),
                        );
                        if (context.mounted) {
                          Navigator.pop(ctx);
                          if (trip != null) {
                            context.push('/ops/trips/${trip.id}');
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(vm.errorMessage ?? 'فشل إنشاء الرحلة', style: GoogleFonts.cairo()),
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
            );
          },
        );
      },
    ).whenComplete(() {
      notesController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<TripsViewModel>();
    final canCreateTrip = context.watch<AuthViewModel>().user?.permissions.canCreateTrip ?? true;

    return Scaffold(
      floatingActionButton: canCreateTrip
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.add, color: Colors.white),
              label: Text('رحلة جديدة', style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold)),
              onPressed: () => _showCreateTripDialog(context),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => vm.loadTrips(),
        child: Column(
          children: [
            // Filter Tabs
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: isDark ? AppColors.darkSurface : Colors.white,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('كافة الرحلات', vm.filterState == null, () => vm.setFilterState(null)),
                    const SizedBox(width: 8),
                    _buildFilterChip('قيد التحميل 📦', vm.filterState == 'draft', () => vm.setFilterState('draft')),
                    const SizedBox(width: 8),
                    _buildFilterChip('في الطريق 🚚', vm.filterState == 'in_transit', () => vm.setFilterState('in_transit')),
                    const SizedBox(width: 8),
                    _buildFilterChip('وصلت / للتفكيك 🏁', vm.filterState == 'arrived', () => vm.setFilterState('arrived')),
                    const SizedBox(width: 8),
                    _buildFilterChip('مغلقة ✔️', vm.filterState == 'closed', () => vm.setFilterState('closed')),
                  ],
                ),
              ),
            ),

            // Trips List
            Expanded(
              child: vm.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : vm.errorMessage != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(vm.errorMessage!, style: GoogleFonts.cairo(color: AppColors.error)),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () => vm.loadTrips(),
                                child: Text(AppStrings.retry, style: GoogleFonts.cairo()),
                              ),
                            ],
                          ),
                        )
                      : vm.trips.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.local_shipping_outlined, size: 48, color: Colors.grey.shade400),
                                  const SizedBox(height: 12),
                                  Text(
                                    'لا توجد رحلات نقل مسجلة',
                                    style: GoogleFonts.cairo(
                                      fontSize: 14,
                                      color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: vm.trips.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final trip = vm.trips[index];
                                return _buildTripCard(context, trip);
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.lightBorder,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : AppColors.lightSubtext,
          ),
        ),
      ),
    );
  }

  Widget _buildTripCard(BuildContext context, TripModel trip) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppCard(
      onTap: () => context.push('/ops/trips/${trip.id}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                trip.name,
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              StatusBadge(status: trip.state, label: trip.stateLabel),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.trip_origin, size: 14, color: Colors.blue.shade700),
              const SizedBox(width: 4),
              Text(
                trip.originBranchName,
                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward, size: 14, color: Colors.grey.shade400),
              const SizedBox(width: 8),
              Icon(Icons.location_on, size: 14, color: Colors.green.shade700),
              const SizedBox(width: 4),
              Text(
                trip.destinationBranchName,
                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 14, color: Colors.grey.shade400),
                  const SizedBox(width: 4),
                  Text(
                    'الشحنات: ${trip.shipmentCount}',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                    ),
                  ),
                  if (trip.isArrived || trip.isClosed) ...[
                    const SizedBox(width: 12),
                    Text(
                      'المستلمة: ${trip.receivedCount}',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ],
              ),
              Icon(Icons.chevron_left, size: 18, color: Colors.grey.shade400),
            ],
          ),
        ],
      ),
    );
  }
}
