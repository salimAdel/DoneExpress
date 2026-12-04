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
  final int? selectedOriginBranchId;
  final int? selectedPickupPointId;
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
    this.selectedOriginBranchId,
    this.selectedPickupPointId,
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

  /// Pickup points belonging to branches other than [selectedOriginBranchId].
  List<PickupPointModel> get validPickupPoints {
    if (selectedOriginBranchId == null) return pickupPoints;
    return pickupPoints
        .where((point) => point.branchId != selectedOriginBranchId)
        .toList();
  }

  ImportShipmentState copyWith({
    List<BranchModel>? branches,
    List<PickupPointModel>? pickupPoints,
    int? selectedOriginBranchId,
    bool clearOriginBranchId = false,
    int? selectedPickupPointId,
    bool clearPickupPointId = false,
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
      selectedOriginBranchId: clearOriginBranchId
          ? null
          : (selectedOriginBranchId ?? this.selectedOriginBranchId),
      selectedPickupPointId: clearPickupPointId
          ? null
          : (selectedPickupPointId ?? this.selectedPickupPointId),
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

      final branches = allowedBranches.allowedOrigins.isNotEmpty
          ? allowedBranches.allowedOrigins
          : allowedBranches.allowedDestinations;

      final defaultOriginId = allowedBranches.defaultOrigin?.id ??
          (branches.isNotEmpty ? branches.first.id : null);

      final validPoints = defaultOriginId == null
          ? points
          : points.where((p) => p.branchId != defaultOriginId).toList();

      emit(state.copyWith(
        branches: branches,
        pickupPoints: points,
        selectedOriginBranchId: defaultOriginId,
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
    final validPoints = branchId == null
        ? state.pickupPoints
        : state.pickupPoints.where((p) => p.branchId != branchId).toList();

    final currentPointStillValid = state.selectedPickupPointId != null &&
        validPoints.any((p) => p.id == state.selectedPickupPointId);

    emit(state.copyWith(
      selectedOriginBranchId: branchId,
      clearOriginBranchId: branchId == null,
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

    emit(state.copyWith(isSubmitting: true, clearError: true));
    try {
      final trimmedNotes = state.notes.trim();
      final payload = <String, dynamic>{
        'origin_branch_id': state.selectedOriginBranchId,
        'pickup_point_id': state.selectedPickupPointId,
        'is_import': true,
        'is_consolidated': state.isConsolidated,
        'shipping_cost_payer': 'receiver',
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
