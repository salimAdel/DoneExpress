import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../../data/repositories/operations_repository.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/return_badge.dart';
import '../../../shared/widgets/qr_scanner_screen.dart';
import '../../../shared/widgets/inline_error_banner.dart';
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
        userBranchId: user?.activeBranch?.id ?? user?.partner?.branchId,
        userBranchName: user?.activeBranch?.name ?? user?.partner?.branchName,
      );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showReceiveDialog(BuildContext context, ShipmentModel shipment) {
    if (context.read<AuthViewModel>().user?.canReceiveShipment(shipment) != true) return;
    final vm = context.read<ReceivingViewModel>();
    final opsRepo = context.read<OperationsRepository>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    List<PackageTypeModel> availableTypes = vm.packageTypes;
    bool loadedCustomerTypes = false;
    PackageTypeModel? selectedType;
    if (shipment.package?.packageTypeId != null) {
      final matches = availableTypes.where((t) => t.id == shipment.package!.packageTypeId);
      if (matches.isNotEmpty) selectedType = matches.first;
    }
    if (selectedType == null && availableTypes.isNotEmpty) {
      selectedType = availableTypes.first;
    }

    final weightController = TextEditingController(text: shipment.weight.toString());
    final volumeController = TextEditingController(text: (shipment.package?.volume ?? 0.0).toString());
    final piecesController = TextEditingController(text: shipment.piecesCount.toString());
    final notesController = TextEditingController();
    final selectedAlertIds = <int>{...shipment.handlingAlerts.map((a) => a.id)};
    XFile? pickedPhoto;
    String? photoBase64;
    String? photoFilename;
    bool isSubmitting = false;
    String? modalError;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            if (!loadedCustomerTypes) {
              loadedCustomerTypes = true;
              if (!shipment.isConsolidated) {
                opsRepo
                    .getPackageTypes(
                      shipmentId: shipment.id,
                      branchId: shipment.destinationBranch?.id,
                    )
                    .then((types) {
                  if (!dialogCtx.mounted || types.isEmpty) return;
                  setModalState(() {
                    availableTypes = types;
                    if (selectedType == null || !types.any((t) => t.id == selectedType!.id)) {
                      selectedType = types.first;
                    }
                  });
                });
              }
            }
            return SafeArea(
              bottom: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(dialogCtx).size.height * 0.88,
                ),
                child: Padding(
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
                              AppStrings.t('شحنة استيراد', 'Import Shipment'),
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
                      '${AppStrings.t('رقم الشحنة:', 'Tracking #:')} ${shipment.displayWaybill}',
                      style: GoogleFonts.cairo(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w700),
                    ),
                    const Divider(height: 24),

                    if (shipment.childShipments.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.accentPurpleBgDark : AppColors.accentPurpleBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.accentPurple.withValues(alpha: 0.35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.layers_rounded, color: AppColors.accentPurple, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  AppStrings.t(
                                    'حزمة تجميعية (${shipment.childShipments.length} شحنات) — حدد البكج للتسعير',
                                    'Consolidated Bundle (${shipment.childShipments.length}) — Select Package Type',
                                  ),
                                  style: GoogleFonts.cairo(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.accentPurple,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...shipment.childShipments.map((c) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.check_box_outline_blank_rounded, size: 14, color: AppColors.accentPurple),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '${c.trackingNumber}${c.orderRef != null && c.orderRef!.isNotEmpty ? ' • #${c.orderRef}' : ''} (${c.piecesCount})',
                                          style: GoogleFonts.cairo(fontSize: 11.5, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ),
                                )),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    if (shipment.isConsolidated) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.accentPurpleBgDark : AppColors.accentPurpleBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.accentPurple.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.layers_rounded, color: AppColors.accentPurple, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                AppStrings.t(
                                  'شحنة تجميعية — يكفي التقاط صورة الإثبات وتأكيد الاستلام بدون تحديد الطرد أو السعر.',
                                  'Consolidated shipment — capture pickup photo and confirm receipt without package type or pricing.',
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
                      const SizedBox(height: 14),
                    ] else ...[
                      // Package Type Selection
                      Text(
                        AppStrings.t('نوع البكج / الطرد', 'Package Type'),
                        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: availableTypes.isEmpty
                            ? null
                            : () async {
                                final picked = await _showPackageTypePicker(
                                  dialogCtx,
                                  availableTypes,
                                  selectedType?.id,
                                );
                                if (picked != null && dialogCtx.mounted) {
                                  setModalState(() => selectedType = picked);
                                }
                              },
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            suffixIcon: const Icon(Icons.search, size: 18),
                          ),
                          child: Text(
                            selectedType?.name ?? AppStrings.t('اختر نوع البكج', 'Select Package Type'),
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              color: selectedType != null ? null : Colors.grey,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Pieces
                      AppTextField(
                        label: AppStrings.t('عدد القطع', 'Pieces Count'),
                        controller: piecesController,
                        keyboardType: TextInputType.number,
                        prefixIcon: Icons.inventory_2_outlined,
                      ),
                      const SizedBox(height: 12),
                    ],


                    // Handling Alerts
                    if (!shipment.isConsolidated && vm.handlingAlerts.isNotEmpty) ...[
                      Text(
                        AppStrings.t('تنبيهات المناولة الخاصة', 'Special Handling Alerts'),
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
                            label: Text(
                              alert['name'] ?? '',
                              style: GoogleFonts.cairo(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                color: isSelected
                                    ? AppColors.primary
                                    : (isDark ? AppColors.darkText : AppColors.lightText),
                              ),
                            ),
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
                      AppStrings.t('إثبات استلام الشحنة (صورة البكج)', 'Proof of Pickup (Package Photo)'),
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
                                    AppStrings.t('تم التقاط الصورة بنجاح', 'Photo captured successfully'),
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
                              tooltip: AppStrings.t('حذف الصورة', 'Delete photo'),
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
                              label: Text(AppStrings.t('الكاميرا', 'Camera'), style: GoogleFonts.cairo(fontSize: 12)),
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
                              label: Text(AppStrings.t('المعرض', 'Gallery'), style: GoogleFonts.cairo(fontSize: 12)),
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
                      label: AppStrings.t('ملاحظات الاستلام', 'Receiving Notes'),
                      controller: notesController,
                      maxLines: 2,
                      prefixIcon: Icons.edit_note_outlined,
                    ),
                    const SizedBox(height: 14),

                    if (modalError != null) ...[
                      InlineErrorBanner(
                        message: modalError!,
                        onDismiss: () => setModalState(() => modalError = null),
                      ),
                      const SizedBox(height: 14),
                    ],

                    AppButton(
                      text: AppStrings.t('تأكيد الاستلام وتحويل الحالة', 'Confirm Receipt & Update Status'),
                      icon: Icons.check_circle_outline,
                      isLoading: isSubmitting,
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              if (!shipment.isConsolidated &&
                                  shipment.childShipments.isNotEmpty &&
                                  selectedType == null) {
                                setModalState(() {
                                  modalError = AppStrings.t(
                                    'يرجى تحديد نوع البكج لتسعير الحزمة التجميعية',
                                    'Please select a package type to price the consolidated bundle',
                                  );
                                });
                                return;
                              }
                              setModalState(() {
                                isSubmitting = true;
                                modalError = null;
                              });
                              final isConsolidated = shipment.isConsolidated;
                              final isBundle = shipment.childShipments.isNotEmpty;
                              final weight = (isConsolidated || isBundle) ? null : double.tryParse(weightController.text);
                              final volume = (isConsolidated || isBundle) ? null : double.tryParse(volumeController.text);
                              final pieces = isConsolidated ? null : int.tryParse(piecesController.text);

                              final success = await vm.receiveShipment(
                                shipmentIdOrTracking: shipment.id,
                                trackingNumber: shipment.trackingNumber,
                                packageTypeId: isConsolidated ? null : selectedType?.id,
                                weight: weight,
                                volume: volume,
                                piecesCount: pieces,
                                handlingAlertIds: isConsolidated
                                    ? null
                                    : (selectedAlertIds.isNotEmpty ? selectedAlertIds.toList() : null),
                                notes: notesController.text.trim(),
                                pickupPhotoBase64: photoBase64,
                                pickupPhotoFilename: photoFilename,
                              );

                              if (success) {
                                if (ctx.mounted) {
                                  Navigator.of(ctx).pop();
                                }
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        AppStrings.t('تم استلام الشحنة وتحديث بياناتها بنجاح', 'Shipment received and updated successfully'),
                                        style: GoogleFonts.cairo(),
                                      ),
                                      backgroundColor: AppColors.success,
                                    ),
                                  );
                                }
                              } else if (dialogCtx.mounted) {
                                setModalState(() {
                                  isSubmitting = false;
                                  modalError = vm.errorMessage ?? AppStrings.t('فشل الاستلام', 'Receiving failed');
                                });
                              }
                            },
                    ),
                  ],
                ),
              ),
            ),
            ),
            );
          },
        );
      },
    );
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
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _searchController,
                    builder: (context, value, _) {
                      return AppTextField(
                        hint: AppStrings.t('ابحث أو امسح الباركود...', 'Search or scan barcode...'),
                        controller: _searchController,
                        prefixIcon: Icons.qr_code_scanner,
                        onPrefixIconTap: () async {
                          final scanned = await QrScannerScreen.open(context, title: AppStrings.t('مسح باركود الشحنة', 'Scan Shipment Barcode'));
                          if (scanned != null && scanned.isNotEmpty) {
                            _searchController.text = scanned;
                            vm.setSearchQuery(scanned);
                          }
                        },
                        suffixIcon: value.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  vm.setSearchQuery('');
                                },
                              )
                            : null,
                        onChanged: (val) => vm.setSearchQuery(val),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildFilterChip(context, AppStrings.t('الكل', 'All'), vm.filterIsImport == null, () => vm.setFilterImport(null)),
                      const SizedBox(width: 8),
                      _buildFilterChip(context, AppStrings.t('شحنات استيراد ✈️', 'Import Shipments ✈️'), vm.filterIsImport == true, () => vm.setFilterImport(true)),
                      const SizedBox(width: 8),
                      _buildFilterChip(context, AppStrings.t('شحنات محلية 🚚', 'Local Shipments 🚚'), vm.filterIsImport == false, () => vm.setFilterImport(false)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (vm.canViewAllBranches)
                    InkWell(
                      onTap: () => _showBranchSearchSheet(context, vm),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.store_mall_directory_outlined, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                vm.branches
                                        .where((b) => b.id == vm.selectedBranchId)
                                        .map((b) => b.name)
                                        .firstOrNull ??
                                    AppStrings.t('جميع الفروع', 'All Branches'),
                                style: GoogleFonts.cairo(fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Icon(Icons.search, size: 18, color: Colors.grey),
                          ],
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
                            Flexible(
                              child: Text(
                                vm.lockedBranchName ??
                                    (vm.lockedBranchId != null ? '${AppStrings.t('فرع', 'Branch')} #${vm.lockedBranchId}' : AppStrings.t('الفرع الحالي', 'Current Branch')),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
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
                  : vm.listErrorMessage != null
                      ? LayoutBuilder(
                          builder: (context, constraints) => SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: constraints.maxHeight),
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(vm.listErrorMessage!, style: GoogleFonts.cairo(color: AppColors.error)),
                                    const SizedBox(height: 12),
                                    ElevatedButton(
                                      onPressed: () => vm.loadPendingShipments(),
                                      child: Text(AppStrings.retry, style: GoogleFonts.cairo()),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      : vm.shipments.isEmpty
                          ? LayoutBuilder(
                              builder: (context, constraints) => SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
                                        const SizedBox(height: 12),
                                        Text(
                                          AppStrings.t('لا توجد شحنات قيد الانتظار حالياً', 'No pending shipments currently'),
                                          style: GoogleFonts.cairo(
                                            fontSize: 14,
                                            color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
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

  Future<PackageTypeModel?> _showPackageTypePicker(
    BuildContext context,
    List<PackageTypeModel> types,
    int? selectedId,
  ) {
    return showModalBottomSheet<PackageTypeModel>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = types.where((t) {
              if (query.isEmpty) return true;
              return t.name.toLowerCase().contains(query.toLowerCase());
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
                      AppStrings.t('اختر نوع البكج', 'Select Package Type'),
                      style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: InputDecoration(
                        hintText: AppStrings.t('ابحث عن نوع البكج...', 'Search package type...'),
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
                          final t = filtered[i];
                          return ListTile(
                            leading: const Icon(Icons.inventory_2_outlined, color: AppColors.primary),
                            title: Text(t.name, style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
                            selected: t.id == selectedId,
                            onTap: () => Navigator.pop(ctx, t),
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

  void _showBranchSearchSheet(BuildContext context, ReceivingViewModel vm) {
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
            final filtered = vm.branches.where((b) {
              if (query.isEmpty) return true;
              final q = query.toLowerCase();
              return b.name.toLowerCase().contains(q) ||
                  (b.code?.toLowerCase().contains(q) ?? false);
            }).toList();

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                height: MediaQuery.of(ctx).size.height * 0.65,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  children: [
                    Text(AppStrings.t('اختر الفرع', 'Select Branch'), style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: InputDecoration(
                        hintText: AppStrings.t('ابحث باسم الفرع أو الرمز...', 'Search by branch name or code...'),
                        hintStyle: GoogleFonts.cairo(fontSize: 13),
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      onChanged: (val) => setSheetState(() => query = val.trim()),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.all_inclusive, color: AppColors.primary),
                            title: Text(AppStrings.t('جميع الفروع', 'All Branches'), style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
                            selected: vm.selectedBranchId == null,
                            onTap: () {
                              vm.setSelectedBranch(null);
                              Navigator.pop(ctx);
                            },
                          ),
                          const Divider(height: 1),
                          ...filtered.map((branch) => ListTile(
                                leading: const Icon(Icons.store_outlined),
                                title: Text(branch.name, style: GoogleFonts.cairo()),
                                subtitle: branch.code != null ? Text(branch.code!, style: GoogleFonts.cairo(fontSize: 11)) : null,
                                selected: vm.selectedBranchId == branch.id,
                                onTap: () {
                                  vm.setSelectedBranch(branch.id);
                                  Navigator.pop(ctx);
                                },
                              )),
                        ],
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

  Widget _buildShipmentCard(BuildContext context, ShipmentModel s) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canReceive = context.watch<AuthViewModel>().user?.canReceiveShipment(s) == true;

    return InkWell(
      onTap: canReceive ? () => _showReceiveDialog(context, s) : null,
      borderRadius: BorderRadius.circular(16),
      child: AppCard(
        padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        s.displayWaybill,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  if (s.isReturn) ...[
                    const SizedBox(width: 6),
                    const ReturnBadge(compact: true),
                  ],
                  if (s.childShipments.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.accentPurple.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        AppStrings.t('تجميع (${s.childShipments.length})', 'Bundle (${s.childShipments.length})'),
                        style: GoogleFonts.cairo(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentPurple,
                        ),
                      ),
                    ),
                  ],
                  if (s.isImport) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        AppStrings.t('استيراد', 'Import'),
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
              ),
              const SizedBox(width: 8),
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
                  '${AppStrings.t('العميل:', 'Customer:')} ${s.receiver?.name ?? s.sender?.name ?? AppStrings.t('غير محدد', 'Unspecified')}',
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
              Expanded(
                child: Text(
                  '${AppStrings.t('البكج:', 'Package:')} ${s.package?.packageTypeName.isNotEmpty == true ? s.package!.packageTypeName : AppStrings.t('غير محدد', 'Unspecified')} | ${s.weight} ${AppStrings.t('كجم', 'kg')} | ${s.piecesCount} ${AppStrings.t('قطع', 'pcs')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(fontSize: 11, color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                ),
              ),
            ],
          ),
          if (canReceive) ...[
            const Divider(height: 18),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    text: AppStrings.t('استلام وتصنيف الطرد', 'Receive & Classify Package'),
                    icon: Icons.check_circle_outline,
                    height: 50,
                    onPressed: () => _showReceiveDialog(context, s),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      ),
    );
  }
}
