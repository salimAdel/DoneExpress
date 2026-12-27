import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/user_model.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/repositories/shipping_repository.dart';

class ConsolidateShipmentsState {
  final List<ShipmentModel> availableShipments;
  final List<PickupPointModel> pickupPoints;
  final Set<int> selectedIds;
  final String deliveryMethod; // 'pickup_point' or 'home_delivery'
  final int? selectedPickupPointId;
  final String receiverName;
  final String receiverPhone;
  final String receiverAddress;
  final String notes;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final ShipmentModel? createdShipment;

  const ConsolidateShipmentsState({
    this.availableShipments = const [],
    this.pickupPoints = const [],
    this.selectedIds = const {},
    this.deliveryMethod = 'pickup_point',
    this.selectedPickupPointId,
    this.receiverName = '',
    this.receiverPhone = '',
    this.receiverAddress = '',
    this.notes = '',
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.createdShipment,
  });

  List<ShipmentModel> get selectedShipments =>
      availableShipments.where((s) => selectedIds.contains(s.id)).toList();

  ShipmentModel? get anchorShipment =>
      selectedShipments.isNotEmpty ? selectedShipments.first : null;

  int? get lockedHubBranchId => anchorShipment?.currentBranch?.id;
  int? get lockedOriginBranchId => anchorShipment?.originBranch?.id;
  int? get lockedDestinationBranchId => anchorShipment?.destinationBranch?.id;

  int get totalPieces =>
      selectedShipments.fold(0, (sum, s) => sum + (s.piecesCount > 0 ? s.piecesCount : 1));

  bool isCompatibleWithSelection(ShipmentModel shipment) {
    final anchor = anchorShipment;
    if (anchor == null) return true;
    return shipment.currentBranch?.id == anchor.currentBranch?.id &&
        shipment.originBranch?.id == anchor.originBranch?.id &&
        shipment.destinationBranch?.id == anchor.destinationBranch?.id;
  }

  List<PickupPointModel> get destinationPickupPoints {
    final destId = lockedDestinationBranchId;
    if (destId == null) return const [];
    return pickupPoints.where((p) => p.branchId == destId).toList();
  }

  ConsolidateShipmentsState copyWith({
    List<ShipmentModel>? availableShipments,
    List<PickupPointModel>? pickupPoints,
    Set<int>? selectedIds,
    String? deliveryMethod,
    int? selectedPickupPointId,
    bool clearPickupPointId = false,
    String? receiverName,
    String? receiverPhone,
    String? receiverAddress,
    String? notes,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    ShipmentModel? createdShipment,
    bool clearCreatedShipment = false,
  }) {
    return ConsolidateShipmentsState(
      availableShipments: availableShipments ?? this.availableShipments,
      pickupPoints: pickupPoints ?? this.pickupPoints,
      selectedIds: selectedIds ?? this.selectedIds,
      deliveryMethod: deliveryMethod ?? this.deliveryMethod,
      selectedPickupPointId: clearPickupPointId
          ? null
          : (selectedPickupPointId ?? this.selectedPickupPointId),
      receiverName: receiverName ?? this.receiverName,
      receiverPhone: receiverPhone ?? this.receiverPhone,
      receiverAddress: receiverAddress ?? this.receiverAddress,
      notes: notes ?? this.notes,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdShipment: clearCreatedShipment
          ? null
          : (createdShipment ?? this.createdShipment),
    );
  }
}

class ConsolidateShipmentsCubit extends Cubit<ConsolidateShipmentsState> {
  final ShippingRepository _shippingRepository;
  final MetadataRepository _metadataRepository;

  ConsolidateShipmentsCubit({
    required ShippingRepository shippingRepository,
    required MetadataRepository metadataRepository,
  })  : _shippingRepository = shippingRepository,
        _metadataRepository = metadataRepository,
        super(const ConsolidateShipmentsState());

  Future<void> initialize({UserModel? user}) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final results = await Future.wait([
        _shippingRepository.getAvailableForConsolidation(),
        _metadataRepository.getPickupPoints(),
      ]);
      final shipments = results[0] as List<ShipmentModel>;
      final points = results[1] as List<PickupPointModel>;

      final defaultName = user?.name.trim() ?? '';
      final defaultPhone = (user?.phone?.trim().isNotEmpty == true)
          ? user!.phone!.trim()
          : (user?.partner?.phone?.trim() ?? '');

      emit(state.copyWith(
        availableShipments: shipments,
        pickupPoints: points,
        selectedIds: const {},
        clearPickupPointId: true,
        receiverName: state.receiverName.isEmpty ? defaultName : state.receiverName,
        receiverPhone: state.receiverPhone.isEmpty ? defaultPhone : state.receiverPhone,
        isLoading: false,
        clearError: true,
      ));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  void clearError() {
    if (state.errorMessage != null) {
      emit(state.copyWith(clearError: true));
    }
  }

  void toggleShipment(ShipmentModel shipment) {
    final updated = Set<int>.from(state.selectedIds);
    if (updated.contains(shipment.id)) {
      updated.remove(shipment.id);
    } else {
      if (!state.isCompatibleWithSelection(shipment)) {
        emit(state.copyWith(
          errorMessage:
              'يجب أن تكون جميع الشحنات المختارة في نفس فرع التجميع ولها نفس فرع المصدر وفرع الوجهة.',
        ));
        return;
      }
      updated.add(shipment.id);
    }
    _applySelection(updated);
  }

  void selectAllCompatible() {
    if (state.availableShipments.isEmpty) return;
    final anchor = state.anchorShipment ?? state.availableShipments.first;
    final compatibleIds = state.availableShipments
        .where((s) =>
            s.currentBranch?.id == anchor.currentBranch?.id &&
            s.originBranch?.id == anchor.originBranch?.id &&
            s.destinationBranch?.id == anchor.destinationBranch?.id)
        .map((s) => s.id)
        .toSet();
    _applySelection(compatibleIds);
  }

  void clearSelection() {
    emit(state.copyWith(
      selectedIds: const {},
      clearPickupPointId: true,
      clearError: true,
    ));
  }

  void _applySelection(Set<int> updated) {
    final selected =
        state.availableShipments.where((s) => updated.contains(s.id)).toList();
    if (selected.isEmpty) {
      emit(state.copyWith(
        selectedIds: const {},
        clearPickupPointId: true,
        clearError: true,
      ));
      return;
    }

    final first = selected.first;
    final destId = first.destinationBranch?.id;
    final validPoints = destId == null
        ? const <PickupPointModel>[]
        : state.pickupPoints.where((p) => p.branchId == destId).toList();

    int? nextPpId = state.selectedPickupPointId;
    if (nextPpId == null || !validPoints.any((p) => p.id == nextPpId)) {
      final fromChild = first.pickupPoint?.id;
      if (fromChild != null && validPoints.any((p) => p.id == fromChild)) {
        nextPpId = fromChild;
      } else if (validPoints.isNotEmpty) {
        nextPpId = validPoints.first.id;
      } else {
        nextPpId = null;
      }
    }

    emit(state.copyWith(
      selectedIds: updated,
      selectedPickupPointId: nextPpId,
      clearPickupPointId: nextPpId == null,
      receiverName: first.receiver?.name.trim().isNotEmpty == true
          ? first.receiver!.name.trim()
          : state.receiverName,
      receiverPhone: first.receiver?.phone.trim().isNotEmpty == true
          ? first.receiver!.phone.trim()
          : state.receiverPhone,
      receiverAddress: first.receiver?.address?.trim().isNotEmpty == true
          ? first.receiver!.address!.trim()
          : state.receiverAddress,
      clearError: true,
    ));
  }

  void setDeliveryMethod(String method) {
    emit(state.copyWith(deliveryMethod: method, clearError: true));
  }

  void selectPickupPoint(int? pickupPointId) {
    emit(state.copyWith(
      selectedPickupPointId: pickupPointId,
      clearPickupPointId: pickupPointId == null,
      clearError: true,
    ));
  }

  void setReceiverInfo({String? name, String? phone, String? address}) {
    emit(state.copyWith(
      receiverName: name ?? state.receiverName,
      receiverPhone: phone ?? state.receiverPhone,
      receiverAddress: address ?? state.receiverAddress,
    ));
  }

  void setNotes(String notes) {
    emit(state.copyWith(notes: notes));
  }

  Future<bool> submitConsolidation() async {
    if (state.isSubmitting) return false;
    if (state.selectedIds.isEmpty) {
      emit(state.copyWith(errorMessage: 'يرجى اختيار شحنة واحدة على الأقل للتجميع'));
      return false;
    }
    if (state.deliveryMethod == 'pickup_point' &&
        state.destinationPickupPoints.isNotEmpty &&
        state.selectedPickupPointId == null) {
      emit(state.copyWith(errorMessage: 'يرجى اختيار نقطة الاستلام'));
      return false;
    }
    if (state.receiverName.trim().isEmpty || state.receiverPhone.trim().isEmpty) {
      emit(state.copyWith(errorMessage: 'يرجى إدخال اسم وهاتف المستلم'));
      return false;
    }
    if (state.deliveryMethod == 'home_delivery' && state.receiverAddress.trim().isEmpty) {
      emit(state.copyWith(errorMessage: 'يرجى إدخال عنوان التوصيل للمستلم'));
      return false;
    }

    emit(state.copyWith(isSubmitting: true, clearError: true));
    try {
      final payload = <String, dynamic>{
        'shipment_ids': state.selectedIds.toList(),
        'delivery_method': state.deliveryMethod,
        if (state.deliveryMethod == 'pickup_point' && state.selectedPickupPointId != null)
          'pickup_point_id': state.selectedPickupPointId,
        'receiver': {
          'name': state.receiverName.trim(),
          'phone': state.receiverPhone.trim(),
          'address': state.receiverAddress.trim(),
        },
        if (state.notes.trim().isNotEmpty) 'notes': state.notes.trim(),
      };
      final created = await _shippingRepository.consolidateShipments(payload);
      emit(state.copyWith(
        isSubmitting: false,
        createdShipment: created,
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
