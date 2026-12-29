import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/repositories/operations_repository.dart';

class DeliveryState {
  final bool isLoading;
  final String? errorMessage;
  final String? listErrorMessage;
  final ShipmentModel? shipment;
  final bool codCollected;
  final List<ShipmentModel> readyShipments;
  final List<BranchModel> branches;
  final List<Map<String, dynamic>> pickupPoints;
  final int? selectedBranchId;
  final int? selectedPickupPointId;
  final bool canSelectBranch;

  const DeliveryState({
    this.isLoading = false,
    this.errorMessage,
    this.listErrorMessage,
    this.shipment,
    this.codCollected = false,
    this.readyShipments = const [],
    this.branches = const [],
    this.pickupPoints = const [],
    this.selectedBranchId,
    this.selectedPickupPointId,
    this.canSelectBranch = false,
  });

  DeliveryState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? listErrorMessage,
    bool clearListError = false,
    ShipmentModel? shipment,
    bool clearShipment = false,
    bool? codCollected,
    List<ShipmentModel>? readyShipments,
    List<BranchModel>? branches,
    List<Map<String, dynamic>>? pickupPoints,
    int? selectedBranchId,
    bool clearSelectedBranchId = false,
    int? selectedPickupPointId,
    bool clearSelectedPickupPointId = false,
    bool? canSelectBranch,
  }) {
    return DeliveryState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      listErrorMessage: clearListError ? null : (listErrorMessage ?? this.listErrorMessage),
      shipment: clearShipment ? null : (shipment ?? this.shipment),
      codCollected: codCollected ?? this.codCollected,
      readyShipments: readyShipments ?? this.readyShipments,
      branches: branches ?? this.branches,
      pickupPoints: pickupPoints ?? this.pickupPoints,
      selectedBranchId: clearSelectedBranchId ? null : (selectedBranchId ?? this.selectedBranchId),
      selectedPickupPointId: clearSelectedPickupPointId ? null : (selectedPickupPointId ?? this.selectedPickupPointId),
      canSelectBranch: canSelectBranch ?? this.canSelectBranch,
    );
  }
}

class DeliveryCubit extends Cubit<DeliveryState> {
  final OperationsRepository _repository;

  DeliveryCubit({required OperationsRepository repository})
      : _repository = repository,
        super(const DeliveryState());

  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;
  String? get listErrorMessage => state.listErrorMessage;
  ShipmentModel? get shipment => state.shipment;
  bool get codCollected => state.codCollected;

  void dismissError() {
    emit(state.copyWith(clearError: true));
  }

  void toggleCodCollected(bool value) {
    emit(state.copyWith(codCollected: value));
  }

  void selectShipmentFromList(ShipmentModel ship) {
    final cod = ship.financials?.codAmount ?? 0.0;
    emit(state.copyWith(
      shipment: ship,
      codCollected: cod <= 0,
      clearError: true,
    ));
  }

  Future<void> initializeReadyList({
    required bool canSelectBranch,
    int? defaultBranchId,
    List<BranchModel> allowedBranches = const [],
  }) async {
    emit(state.copyWith(
      canSelectBranch: canSelectBranch,
      selectedBranchId: defaultBranchId,
      branches: allowedBranches,
      isLoading: true,
      clearError: true,
    ));
    try {
      List<BranchModel> branchesList = allowedBranches;
      if (canSelectBranch && branchesList.isEmpty) {
        branchesList = await _repository.getBranches();
      }
      final branchForPoints = defaultBranchId ?? (branchesList.isNotEmpty ? branchesList.first.id : null);
      final points = branchForPoints != null
          ? await _repository.getOpsPickupPoints(branchId: branchForPoints)
          : <Map<String, dynamic>>[];
      final list = await _repository.getReadyForDelivery(
        branchId: state.selectedBranchId,
        pickupPointId: state.selectedPickupPointId,
      );
      emit(state.copyWith(
        branches: branchesList,
        pickupPoints: points,
        readyShipments: list,
        isLoading: false,
        clearError: true,
        clearListError: true,
      ));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isLoading: false, errorMessage: msg, listErrorMessage: msg));
    }
  }

  Future<void> setBranchFilter(int? branchId) async {
    emit(state.copyWith(
      selectedBranchId: branchId,
      clearSelectedBranchId: branchId == null,
      clearSelectedPickupPointId: true,
      isLoading: true,
      clearError: true,
      clearListError: true,
    ));
    try {
      final points = branchId != null
          ? await _repository.getOpsPickupPoints(branchId: branchId)
          : <Map<String, dynamic>>[];
      final list = await _repository.getReadyForDelivery(
        branchId: branchId,
      );
      emit(state.copyWith(
        pickupPoints: points,
        readyShipments: list,
        isLoading: false,
        clearError: true,
        clearListError: true,
      ));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isLoading: false, errorMessage: msg, listErrorMessage: msg));
    }
  }

  Future<void> setPickupPointFilter(int? pickupPointId) async {
    emit(state.copyWith(
      selectedPickupPointId: pickupPointId,
      clearSelectedPickupPointId: pickupPointId == null,
      isLoading: true,
      clearError: true,
      clearListError: true,
    ));
    try {
      final list = await _repository.getReadyForDelivery(
        branchId: state.selectedBranchId,
        pickupPointId: pickupPointId,
      );
      emit(state.copyWith(readyShipments: list, isLoading: false, clearError: true, clearListError: true));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isLoading: false, errorMessage: msg, listErrorMessage: msg));
    }
  }

  Future<void> findShipmentForDelivery(String trackingOrBarcode) async {
    final query = trackingOrBarcode.trim();
    if (query.isEmpty) return;

    emit(state.copyWith(
      isLoading: true,
      clearError: true,
      codCollected: false,
    ));

    try {
      final res = await _repository.lookupShipment(query);
      if (res['shipment'] is Map) {
        final ship = ShipmentModel.fromJson(Map<String, dynamic>.from(res['shipment']), isOps: true);
        final cod = ship.isReturn ? 0.0 : (ship.financials?.codAmount ?? 0.0);
        emit(state.copyWith(
          shipment: ship,
          codCollected: ship.isReturn || cod <= 0,
          isLoading: false,
          clearError: true,
        ));
      } else {
        emit(state.copyWith(
          clearShipment: true,
          isLoading: false,
          errorMessage: 'لم يتم العثور على الشحنة',
        ));
      }
    } catch (e) {
      emit(state.copyWith(
        clearShipment: true,
        isLoading: false,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<bool> deliverShipment({String? notes}) async {
    if (state.isLoading) return false;
    if (state.shipment == null) return false;

    final codRequired = !state.shipment!.isReturn && (state.shipment!.financials?.codAmount ?? 0.0) > 0;
    if (codRequired && !state.codCollected) {
      emit(state.copyWith(errorMessage: 'يجب تأكيد تحصيل مبلغ الدفع عند الاستلام (COD) أولاً'));
      return false;
    }

    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      await _repository.deliverToCustomer(
        trackingNumber: state.shipment!.trackingNumber,
        codCollected: state.codCollected,
        notes: notes,
      );
      emit(const DeliveryState());
      return true;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }

  void clear() {
    emit(const DeliveryState());
  }
}

typedef DeliveryViewModel = DeliveryCubit;
