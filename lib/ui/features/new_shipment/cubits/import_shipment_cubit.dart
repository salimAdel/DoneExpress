import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/user_model.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/repositories/shipping_repository.dart';

class ImportShipmentState {
  final List<BranchModel> branches;
  final List<PickupPointModel> pickupPoints;
  final List<Map<String, dynamic>> internationalCompanies;
  final List<Map<String, dynamic>> handlingAlerts;
  final int? selectedOriginBranchId;
  final int? selectedDestinationBranchId;
  final int? selectedPickupPointId;
  final int? selectedInternationalCompanyId;
  final String orderRef;
  final String trackingNumber;
  final String contentDesc;
  final int piecesCount;
  final List<int> selectedHandlingAlertIds;
  final String receiverName;
  final String receiverPhone;
  final String receiverAddress;
  final String notes;
  final bool isConsolidated;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final ShipmentModel? createdShipment;

  const ImportShipmentState({
    this.branches = const [],
    this.pickupPoints = const [],
    this.internationalCompanies = const [],
    this.handlingAlerts = const [],
    this.selectedOriginBranchId,
    this.selectedDestinationBranchId,
    this.selectedPickupPointId,
    this.selectedInternationalCompanyId,
    this.orderRef = '',
    this.trackingNumber = '',
    this.contentDesc = '',
    this.piecesCount = 1,
    this.selectedHandlingAlertIds = const [],
    this.receiverName = '',
    this.receiverPhone = '',
    this.receiverAddress = '',
    this.notes = '',
    this.isConsolidated = false,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.createdShipment,
  });

  /// Branches available as destination filter (excluding [selectedOriginBranchId]).
  List<BranchModel> get destinationBranches {
    if (selectedOriginBranchId == null) return branches;
    return branches.where((b) => b.id != selectedOriginBranchId).toList();
  }

  /// Pickup points belonging to branches other than [selectedOriginBranchId],
  /// optionally filtered by [selectedDestinationBranchId].
  List<PickupPointModel> get validPickupPoints {
    return pickupPoints.where((point) {
      if (selectedOriginBranchId != null &&
          point.branchId == selectedOriginBranchId) {
        return false;
      }
      if (selectedDestinationBranchId != null &&
          point.branchId != selectedDestinationBranchId) {
        return false;
      }
      return true;
    }).toList();
  }

  ImportShipmentState copyWith({
    List<BranchModel>? branches,
    List<PickupPointModel>? pickupPoints,
    List<Map<String, dynamic>>? internationalCompanies,
    List<Map<String, dynamic>>? handlingAlerts,
    int? selectedOriginBranchId,
    bool clearOriginBranchId = false,
    int? selectedDestinationBranchId,
    bool clearDestinationBranchId = false,
    int? selectedPickupPointId,
    bool clearPickupPointId = false,
    int? selectedInternationalCompanyId,
    bool clearInternationalCompanyId = false,
    String? orderRef,
    String? trackingNumber,
    String? contentDesc,
    int? piecesCount,
    List<int>? selectedHandlingAlertIds,
    String? receiverName,
    String? receiverPhone,
    String? receiverAddress,
    String? notes,
    bool? isConsolidated,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    ShipmentModel? createdShipment,
    bool clearCreatedShipment = false,
  }) {
    return ImportShipmentState(
      branches: branches ?? this.branches,
      pickupPoints: pickupPoints ?? this.pickupPoints,
      internationalCompanies:
          internationalCompanies ?? this.internationalCompanies,
      handlingAlerts: handlingAlerts ?? this.handlingAlerts,
      selectedOriginBranchId: clearOriginBranchId
          ? null
          : (selectedOriginBranchId ?? this.selectedOriginBranchId),
      selectedDestinationBranchId: clearDestinationBranchId
          ? null
          : (selectedDestinationBranchId ?? this.selectedDestinationBranchId),
      selectedPickupPointId: clearPickupPointId
          ? null
          : (selectedPickupPointId ?? this.selectedPickupPointId),
      selectedInternationalCompanyId: clearInternationalCompanyId
          ? null
          : (selectedInternationalCompanyId ??
              this.selectedInternationalCompanyId),
      orderRef: orderRef ?? this.orderRef,
      trackingNumber: trackingNumber ?? this.trackingNumber,
      contentDesc: contentDesc ?? this.contentDesc,
      piecesCount: piecesCount ?? this.piecesCount,
      selectedHandlingAlertIds:
          selectedHandlingAlertIds ?? this.selectedHandlingAlertIds,
      receiverName: receiverName ?? this.receiverName,
      receiverPhone: receiverPhone ?? this.receiverPhone,
      receiverAddress: receiverAddress ?? this.receiverAddress,
      notes: notes ?? this.notes,
      isConsolidated: isConsolidated ?? this.isConsolidated,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdShipment: clearCreatedShipment
          ? null
          : (createdShipment ?? this.createdShipment),
    );
  }
}

class ImportShipmentCubit extends Cubit<ImportShipmentState> {
  final ShippingRepository _shippingRepository;
  final MetadataRepository _metadataRepository;

  ImportShipmentCubit({
    required ShippingRepository shippingRepository,
    required MetadataRepository metadataRepository,
  })  : _shippingRepository = shippingRepository,
        _metadataRepository = metadataRepository,
        super(const ImportShipmentState());

  Future<void> initialize() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final allowedBranches = await _metadataRepository.getBranches();
      final points = await _metadataRepository.getPickupPoints();
      final companies = await _metadataRepository.getInternationalCompanies();
      final alerts = await _metadataRepository.getHandlingAlerts();

      final branches = allowedBranches.allowedOrigins.isNotEmpty
          ? allowedBranches.allowedOrigins
          : allowedBranches.allowedDestinations;

      final sharurahBranch = branches.cast<BranchModel?>().firstWhere(
            (b) => b != null && b.name.contains('شرورة'),
            orElse: () => null,
          );

      final defaultOriginId = sharurahBranch?.id ??
          allowedBranches.defaultOrigin?.id ??
          (branches.isNotEmpty ? branches.first.id : null);

      final validPoints = defaultOriginId == null
          ? points
          : points.where((p) => p.branchId != defaultOriginId).toList();

      emit(state.copyWith(
        branches: branches,
        pickupPoints: points,
        internationalCompanies: companies,
        handlingAlerts: alerts,
        selectedOriginBranchId: defaultOriginId,
        clearDestinationBranchId: true,
        selectedPickupPointId: validPoints.isNotEmpty ? validPoints.first.id : null,
        clearPickupPointId: validPoints.isEmpty,
        isLoading: false,
        clearError: true,
      ));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  void selectOriginBranch(int? branchId) {
    final nextDestBranchId = state.selectedDestinationBranchId == branchId
        ? null
        : state.selectedDestinationBranchId;

    final validPoints = state.pickupPoints.where((p) {
      if (branchId != null && p.branchId == branchId) return false;
      if (nextDestBranchId != null && p.branchId != nextDestBranchId) {
        return false;
      }
      return true;
    }).toList();

    final currentPointStillValid = state.selectedPickupPointId != null &&
        validPoints.any((p) => p.id == state.selectedPickupPointId);

    emit(state.copyWith(
      selectedOriginBranchId: branchId,
      clearOriginBranchId: branchId == null,
      selectedDestinationBranchId: nextDestBranchId,
      clearDestinationBranchId: nextDestBranchId == null,
      selectedPickupPointId: currentPointStillValid
          ? state.selectedPickupPointId
          : (validPoints.isNotEmpty ? validPoints.first.id : null),
      clearPickupPointId: !currentPointStillValid && validPoints.isEmpty,
    ));
  }

  void selectDestinationBranch(int? branchId) {
    final validPoints = state.pickupPoints.where((p) {
      if (state.selectedOriginBranchId != null &&
          p.branchId == state.selectedOriginBranchId) {
        return false;
      }
      if (branchId != null && p.branchId != branchId) return false;
      return true;
    }).toList();

    final currentPointStillValid = state.selectedPickupPointId != null &&
        validPoints.any((p) => p.id == state.selectedPickupPointId);

    emit(state.copyWith(
      selectedDestinationBranchId: branchId,
      clearDestinationBranchId: branchId == null,
      selectedPickupPointId: currentPointStillValid
          ? state.selectedPickupPointId
          : (validPoints.isNotEmpty ? validPoints.first.id : null),
      clearPickupPointId: !currentPointStillValid && validPoints.isEmpty,
    ));
  }

  void selectPickupPoint(int? pickupPointId) {
    emit(state.copyWith(
      selectedPickupPointId: pickupPointId,
      clearPickupPointId: pickupPointId == null,
    ));
  }

  void selectInternationalCompany(int? companyId) {
    emit(state.copyWith(
      selectedInternationalCompanyId: companyId,
      clearInternationalCompanyId: companyId == null,
    ));
  }

  void setOrderRef(String value) {
    emit(state.copyWith(orderRef: value));
  }

  void setTrackingNumber(String value) {
    emit(state.copyWith(trackingNumber: value));
  }

  void setContentDesc(String value) {
    emit(state.copyWith(contentDesc: value));
  }

  void setPiecesCount(int count) {
    emit(state.copyWith(piecesCount: count < 1 ? 1 : count));
  }

  void toggleHandlingAlert(int alertId) {
    final current = List<int>.from(state.selectedHandlingAlertIds);
    if (current.contains(alertId)) {
      current.remove(alertId);
    } else {
      current.add(alertId);
    }
    emit(state.copyWith(selectedHandlingAlertIds: current));
  }

  void setReceiverInfo({
    String? name,
    String? phone,
    String? address,
  }) {
    emit(state.copyWith(
      receiverName: name ?? state.receiverName,
      receiverPhone: phone ?? state.receiverPhone,
      receiverAddress: address ?? state.receiverAddress,
    ));
  }

  void setNotes(String notes) {
    emit(state.copyWith(notes: notes));
  }

  void setIsConsolidated(bool value) {
    emit(state.copyWith(isConsolidated: value));
  }

  void prefillReceiverFromUser(UserModel? user) {
    if (user == null) return;
    final phone = (user.phone != null && user.phone!.trim().isNotEmpty)
        ? user.phone!.trim()
        : (user.partner?.phone?.trim() ?? '');
    emit(state.copyWith(
      receiverName: user.name.trim().isNotEmpty ? user.name.trim() : state.receiverName,
      receiverPhone: phone.isNotEmpty ? phone : state.receiverPhone,
    ));
  }

  Future<bool> submitImportShipment() async {
    if (state.isSubmitting) return false;

    if (state.selectedOriginBranchId == null) {
      emit(state.copyWith(errorMessage: 'يرجى اختيار فرع الاستلام'));
      return false;
    }
    if (state.selectedPickupPointId == null) {
      emit(state.copyWith(errorMessage: 'يرجى اختيار نقطة الاستلام'));
      return false;
    }
    if (state.receiverName.trim().isEmpty) {
      emit(state.copyWith(errorMessage: 'يرجى إدخال اسم المستلم'));
      return false;
    }
    if (state.receiverPhone.trim().isEmpty) {
      emit(state.copyWith(errorMessage: 'يرجى إدخال رقم هاتف المستلم'));
      return false;
    }
    if (state.orderRef.trim().isEmpty) {
      emit(state.copyWith(errorMessage: 'يرجى إدخال رقم مرجع الطلب'));
      return false;
    }

    emit(state.copyWith(isSubmitting: true, clearError: true));
    try {
      int? destinationBranchId = state.selectedDestinationBranchId;
      if (destinationBranchId == null && state.selectedPickupPointId != null) {
        final selectedPoint =
            state.pickupPoints.cast<PickupPointModel?>().firstWhere(
                  (p) => p?.id == state.selectedPickupPointId,
                  orElse: () => null,
                );
        destinationBranchId = selectedPoint?.branchId;
      }

      final trimmedNotes = state.notes.trim();
      final trimmedOrderRef = state.orderRef.trim();
      final trimmedTrackingNumber = state.trackingNumber.trim();
      final trimmedContentDesc = state.contentDesc.trim();
      final payload = <String, dynamic>{
        'origin_branch_id': state.selectedOriginBranchId,
        if (destinationBranchId != null)
          'destination_branch_id': destinationBranchId,
        'pickup_point_id': state.selectedPickupPointId,
        'is_import': true,
        'is_consolidated': state.isConsolidated,
        'shipping_cost_payer': 'receiver',
        'pieces_count': state.piecesCount,
        if (state.selectedInternationalCompanyId != null)
          'international_company_id': state.selectedInternationalCompanyId,
        if (trimmedOrderRef.isNotEmpty) 'order_ref': trimmedOrderRef,
        if (trimmedTrackingNumber.isNotEmpty)
          'tracking_number': trimmedTrackingNumber,
        if (trimmedContentDesc.isNotEmpty) 'content_desc': trimmedContentDesc,
        if (state.selectedHandlingAlertIds.isNotEmpty)
          'handling_alert_ids': state.selectedHandlingAlertIds,
        'receiver': {
          'name': state.receiverName.trim(),
          'phone': state.receiverPhone.trim(),
          'address': state.receiverAddress.trim(),
        },
        if (trimmedNotes.isNotEmpty) 'notes': trimmedNotes,
      };

      final shipment = await _shippingRepository.createShipment(payload);
      emit(state.copyWith(
        isSubmitting: false,
        createdShipment: shipment,
        clearError: true,
      ));
      return true;
    } catch (e) {
      emit(state.copyWith(
        isSubmitting: false,
        errorMessage: e.toString(),
      ));
      return false;
    }
  }
}
