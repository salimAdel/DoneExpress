import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../../auth/cubits/auth_cubit.dart';
import '../view_models/receiving_view_model.dart';

class ReceivingView extends StatefulWidget {
  const ReceivingView({super.key});

  @override
  State<ReceivingView> createState() => _ReceivingViewState();
}

class _ReceivingViewState extends State<ReceivingView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthCubit>().state.user;
      context.read<ReceivingViewModel>().initialize(
        canViewAllBranches: user != null && (user.isHq || user.permissions.canViewAllBranches),
        userBranchId: user?.partner?.branchId,
        userBranchName: user?.partner?.branchName,
      );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showReceiveDialog(BuildContext context, ShipmentModel shipment) {
    final vm = context.read<ReceivingViewModel>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    PackageTypeModel? selectedType;
    if (shipment.package?.packageTypeId != null) {
      final matches = vm.packageTypes.where((t) => t.id == shipment.package!.packageTypeId);
      if (matches.isNotEmpty) selectedType = matches.first;
    }
    if (selectedType == null && vm.packageTypes.isNotEmpty) {
      selectedType = vm.packageTypes.first;
    }

    final weightController = TextEditingController(text: shipment.weight.toString());
    final volumeController = TextEditingController(text: (shipment.package?.volume ?? 0.0).toString());
    final piecesController = TextEditingController(text: shipment.piecesCount.toString());
    final notesController = TextEditingController();
    final selectedAlertIds = <int>{...shipment.handlingAlerts.map((a) => a.id)};
    XFile? pickedPhoto;
    String? photoBase64;
    String? photoFilename;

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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppStrings.receiveShipment,
                          style: GoogleFonts.cairo(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        if (shipment.isImport)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.amber, width: 1),
                            ),
                            child: Text(
                              'شحنة استيراد',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'رقم الشحنة: ${shipment.trackingNumber}',
                      style: GoogleFonts.cairo(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w700),
                    ),
                    const Divider(height: 24),

                    // Package Type Selection
                    Text(
                      'نوع البكج / الطرد',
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
                        child: DropdownButton<PackageTypeModel>(
                          value: selectedType,
                          isExpanded: true,
                          hint: Text('اختر نوع البكج', style: GoogleFonts.cairo(fontSize: 12)),
                          items: vm.packageTypes.map((type) {
                            return DropdownMenuItem(
                              value: type,
                              child: Text(type.name, style: GoogleFonts.cairo(fontSize: 13)),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setModalState(() {
                              selectedType = val;
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Weight and Pieces
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'الوزن (كجم)',
                            controller: weightController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            prefixIcon: Icons.scale_outlined,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            label: 'عدد القطع',
                            controller: piecesController,
                            keyboardType: TextInputType.number,
                            prefixIcon: Icons.inventory_2_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Volume
                    AppTextField(
                      label: 'الحجم (م³ اختياري)',
                      controller: volumeController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      prefixIcon: Icons.aspect_ratio_outlined,
                    ),
                    const SizedBox(height: 14),

                    // Handling Alerts
                    if (vm.handlingAlerts.isNotEmpty) ...[
                      Text(
                        'تنبيهات المناولة الخاصة',
                        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: vm.handlingAlerts.map((alert) {
                          final id = alert['id'] as int? ?? 0;
                          final isSelected = selectedAlertIds.contains(id);
                          return FilterChip(
                            label: Text(alert['name'] ?? '', style: GoogleFonts.cairo(fontSize: 11)),
                            selected: isSelected,
                            selectedColor: AppColors.primary.withOpacity(0.2),
                            checkmarkColor: AppColors.primary,
                            onSelected: (val) {
                              setModalState(() {
                                if (val) {
                                  selectedAlertIds.add(id);
                                } else {
                                  selectedAlertIds.remove(id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Proof of Pickup Photo
                    Text(
                      'إثبات استلام الشحنة (صورة البكج)',
                      style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (pickedPhoto != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primary.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: photoBase64 != null
                                  ? Image.memory(
                                      base64Decode(photoBase64!),
                                      width: 60,
                                      height: 60,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      width: 60,
                                      height: 60,
                                      color: Colors.grey.shade300,
                                      child: const Icon(Icons.photo, color: Colors.grey),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    photoFilename ?? 'pickup_photo.jpg',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.cairo(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    'تم التقاط الصورة بنجاح',
                                    style: GoogleFonts.cairo(
                                      fontSize: 10,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.error),
                              tooltip: 'حذف الصورة',
                              onPressed: () {
                                setModalState(() {
                                  pickedPhoto = null;
                                  photoBase64 = null;
                                  photoFilename = null;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.camera_alt_outlined, size: 18),
                              label: Text('الكاميرا', style: GoogleFonts.cairo(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () async {
                                final picker = ImagePicker();
                                final image = await picker.pickImage(
                                  source: ImageSource.camera,
                                  imageQuality: 80,
                                  maxWidth: 1280,
                                );
                                if (image != null) {
                                  final bytes = await image.readAsBytes();
                                  setModalState(() {
                                    pickedPhoto = image;
                                    photoBase64 = base64Encode(bytes);
                                    photoFilename = image.name;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.photo_library_outlined, size: 18),
                              label: Text('المعرض', style: GoogleFonts.cairo(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () async {
                                final picker = ImagePicker();
                                final image = await picker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 80,
                                  maxWidth: 1280,
                                );
                                if (image != null) {
                                  final bytes = await image.readAsBytes();
                                  setModalState(() {
                                    pickedPhoto = image;
                                    photoBase64 = base64Encode(bytes);
                                    photoFilename = image.name;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),

                    AppTextField(
                      label: 'ملاحظات الاستلام',
                      controller: notesController,
                      maxLines: 2,
                      prefixIcon: Icons.edit_note_outlined,
                    ),
                    const SizedBox(height: 20),

                    AppButton(
                      text: 'تأكيد الاستلام وتحويل الحالة',
                      icon: Icons.check_circle_outline,
                      onPressed: () async {
                        final weight = double.tryParse(weightController.text);
                        final volume = double.tryParse(volumeController.text);
                        final pieces = int.tryParse(piecesController.text);

                        final success = await vm.receiveShipment(
                          shipmentIdOrTracking: shipment.id,
                          trackingNumber: shipment.trackingNumber,
                          packageTypeId: selectedType?.id,
                          weight: weight,
                          volume: volume,
                          piecesCount: pieces,
                          handlingAlertIds: selectedAlertIds.isNotEmpty ? selectedAlertIds.toList() : null,
                          notes: notesController.text.trim(),
                          pickupPhotoBase64: photoBase64,
                          pickupPhotoFilename: photoFilename,
                        );

                        if (context.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                success
                                    ? 'تم استلام الشحنة وتحديث بياناتها بنجاح'
                                    : (vm.errorMessage ?? 'فشل الاستلام'),
                                style: GoogleFonts.cairo(),
                              ),
                              backgroundColor: success ? AppColors.success : AppColors.error,
                            ),
                          );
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
      weightController.dispose();
      volumeController.dispose();
      piecesController.dispose();
      notesController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vm = context.watch<ReceivingViewModel>();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => vm.loadPendingShipments(),
        child: Column(
          children: [
            // Header Search & Filters
            Container(
              padding: const EdgeInsets.all(16),
              color: isDark ? AppColors.darkSurface : Colors.white,
              child: Column(
                children: [
                  AppTextField(
                    hint: 'ابحث أو امسح الباركود...',
                    controller: _searchController,
                    prefixIcon: Icons.qr_code_scanner,
                    onPrefixIconTap: () async {
                      final scanned = await QrScannerScreen.open(context, title: 'مسح باركود الشحنة');
                      if (scanned != null && scanned.isNotEmpty) {
                        _searchController.text = scanned;
                        vm.setSearchQuery(scanned);
                      }
                    },
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              vm.setSearchQuery('');
                            },
                          )
                        : null,
                    onChanged: (val) => vm.setSearchQuery(val),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildFilterChip(context, 'الكل', vm.filterIsImport == null, () => vm.setFilterImport(null)),
                      const SizedBox(width: 8),
                      _buildFilterChip(context, 'شحنات استيراد ✈️', vm.filterIsImport == true, () => vm.setFilterImport(true)),
                      const SizedBox(width: 8),
                      _buildFilterChip(context, 'شحنات محلية 🚚', vm.filterIsImport == false, () => vm.setFilterImport(false)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (vm.canViewAllBranches)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int?>(
                          value: vm.branches.any((b) => b.id == vm.selectedBranchId)
                              ? vm.selectedBranchId
                              : null,
                          isExpanded: true,
                          icon: const Icon(Icons.store_mall_directory_outlined, size: 18),
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text('جميع الفروع', style: GoogleFonts.cairo(fontSize: 13)),
                            ),
                            ...vm.branches.map((branch) => DropdownMenuItem<int?>(
                                  value: branch.id,
                                  child: Text(branch.name, style: GoogleFonts.cairo(fontSize: 13)),
                                )),
                          ],
                          onChanged: (branchId) => vm.setSelectedBranch(branchId),
                        ),
                      ),
                    )
                  else
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.store_outlined, size: 15, color: AppColors.primary),
                            const SizedBox(width: 6),
                            Text(
                              vm.lockedBranchName ??
                                  (vm.lockedBranchId != null ? 'فرع #${vm.lockedBranchId}' : 'الفرع الحالي'),
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Content List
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
                                onPressed: () => vm.loadPendingShipments(),
                                child: Text(AppStrings.retry, style: GoogleFonts.cairo()),
                              ),
                            ],
                          ),
                        )
                      : vm.shipments.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
                                  const SizedBox(height: 12),
                                  Text(
                                    'لا توجد شحنات قيد الانتظار حالياً',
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
                              itemCount: vm.shipments.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final s = vm.shipments[index];
                                return _buildShipmentCard(context, s);
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(BuildContext context, String label, bool isSelected, VoidCallback onTap) {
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

  Widget _buildShipmentCard(BuildContext context, ShipmentModel s) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () => _showReceiveDialog(context, s),
      borderRadius: BorderRadius.circular(16),
      child: AppCard(
        padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    s.trackingNumber,
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  if (s.isImport) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'استيراد',
                        style: GoogleFonts.cairo(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber.shade800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              StatusBadge(status: s.status, label: s.statusLabel),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.person_outline, size: 14, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'العميل: ${s.receiver?.name ?? s.sender?.name ?? 'غير محدد'}',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                  ),
                ),
              ),
              if (s.branchName != null && s.branchName!.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.store_outlined, size: 12, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Text(
                        s.branchName!,
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.inventory_2_outlined, size: 14, color: Colors.grey.shade400),
              const SizedBox(width: 4),
              Text(
                'البكج: ${s.package?.packageTypeName.isNotEmpty == true ? s.package!.packageTypeName : 'غير محدد'} | ${s.weight} كجم | ${s.piecesCount} قطع',
                style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
              ),
            ],
          ),
          const Divider(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                text: 'استلام وتصنيف الطرد',
                icon: Icons.check_circle_outline,
                height: 38,
                onPressed: () => _showReceiveDialog(context, s),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
