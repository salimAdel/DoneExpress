import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../../data/repositories/operations_repository.dart';

class ReceivingState {
  final bool isLoading;
  final bool isReceiving;
  final String? errorMessage;
  final String? listErrorMessage;
  final List<ShipmentModel> shipments;
  final List<PackageTypeModel> packageTypes;
  final List<Map<String, dynamic>> handlingAlerts;
  final List<BranchModel> branches;
  final int? selectedBranchId;
  final bool canViewAllBranches;
  final int? lockedBranchId;
  final String? lockedBranchName;
  final bool? filterIsImport;
  final String searchQuery;

  const ReceivingState({
    this.isLoading = false,
    this.isReceiving = false,
    this.errorMessage,
    this.listErrorMessage,
    this.shipments = const [],
    this.packageTypes = const [],
    this.handlingAlerts = const [],
    this.branches = const [],
    this.selectedBranchId,
    this.canViewAllBranches = false,
    this.lockedBranchId,
    this.lockedBranchName,
    this.filterIsImport,
    this.searchQuery = '',
  });

  ReceivingState copyWith({
    bool? isLoading,
    bool? isReceiving,
    String? errorMessage,
    bool clearError = false,
    String? listErrorMessage,
    bool clearListError = false,
    List<ShipmentModel>? shipments,
    List<PackageTypeModel>? packageTypes,
    List<Map<String, dynamic>>? handlingAlerts,
    List<BranchModel>? branches,
    int? selectedBranchId,
    bool clearSelectedBranch = false,
    bool? canViewAllBranches,
    int? lockedBranchId,
    String? lockedBranchName,
    bool clearLockedBranch = false,
    bool? filterIsImport,
    bool clearFilterImport = false,
    String? searchQuery,
  }) {
    return ReceivingState(
      isLoading: isLoading ?? this.isLoading,
      isReceiving: isReceiving ?? this.isReceiving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      listErrorMessage: clearListError ? null : (listErrorMessage ?? this.listErrorMessage),
      shipments: shipments ?? this.shipments,
      packageTypes: packageTypes ?? this.packageTypes,
      handlingAlerts: handlingAlerts ?? this.handlingAlerts,
      branches: branches ?? this.branches,
      selectedBranchId: clearSelectedBranch ? null : (selectedBranchId ?? this.selectedBranchId),
      canViewAllBranches: canViewAllBranches ?? this.canViewAllBranches,
      lockedBranchId: clearLockedBranch ? null : (lockedBranchId ?? this.lockedBranchId),
      lockedBranchName: clearLockedBranch ? null : (lockedBranchName ?? this.lockedBranchName),
      filterIsImport: clearFilterImport ? null : (filterIsImport ?? this.filterIsImport),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class ReceivingCubit extends Cubit<ReceivingState> {
  final OperationsRepository _repository;

  ReceivingCubit({required OperationsRepository repository})
      : _repository = repository,
        super(const ReceivingState());

  bool get isLoading => state.isLoading;
  bool get isReceiving => state.isReceiving;
  String? get errorMessage => state.errorMessage;
  String? get listErrorMessage => state.listErrorMessage;
  List<ShipmentModel> get shipments => state.shipments;
  List<PackageTypeModel> get packageTypes => state.packageTypes;
  List<Map<String, dynamic>> get handlingAlerts => state.handlingAlerts;
  List<BranchModel> get branches => state.branches;
  int? get selectedBranchId => state.selectedBranchId;
  bool get canViewAllBranches => state.canViewAllBranches;
  int? get lockedBranchId => state.lockedBranchId;
  String? get lockedBranchName => state.lockedBranchName;
  bool? get filterIsImport => state.filterIsImport;
  String get searchQuery => state.searchQuery;

  Future<void> initialize({
    bool canViewAllBranches = false,
    int? userBranchId,
    String? userBranchName,
  }) async {
    emit(state.copyWith(
      canViewAllBranches: canViewAllBranches,
      lockedBranchId: canViewAllBranches ? null : userBranchId,
      lockedBranchName: canViewAllBranches ? null : userBranchName,
      clearLockedBranch: canViewAllBranches,
      selectedBranchId: canViewAllBranches ? null : userBranchId,
      clearSelectedBranch: canViewAllBranches,
    ));

    await Future.wait([
      if (canViewAllBranches) loadBranches(),
      loadPendingShipments(),
      loadMetadata(),
    ]);
  }

  Future<void> loadBranches() async {
    try {
      final branches = await _repository.getBranches();
      emit(state.copyWith(branches: branches));
    } catch (_) {}
  }

  Future<void> loadMetadata() async {
    try {
      final types = await _repository.getPackageTypes();
      final alerts = await _repository.getHandlingAlerts();
      emit(state.copyWith(
        packageTypes: types,
        handlingAlerts: alerts,
      ));
    } catch (_) {}
  }

  Future<void> loadPendingShipments({bool showLoader = true}) async {
    if (showLoader) {
      emit(state.copyWith(isLoading: true, clearError: true, clearListError: true));
    }

    try {
      final list = await _repository.getPendingReceipt(
        branchId: state.selectedBranchId,
        isImport: state.filterIsImport,
        search: state.searchQuery.isNotEmpty ? state.searchQuery : null,
      );
      emit(state.copyWith(
        shipments: list,
        isLoading: false,
        clearError: true,
        clearListError: true,
      ));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isLoading: false, errorMessage: msg, listErrorMessage: msg));
    }
  }

  void setSelectedBranch(int? branchId) {
    if (!state.canViewAllBranches) return;
    if (state.selectedBranchId == branchId) return;
    emit(state.copyWith(
      selectedBranchId: branchId,
      clearSelectedBranch: branchId == null,
    ));
    loadPendingShipments();
  }

  void setFilterImport(bool? isImport) {
    if (state.filterIsImport == isImport) return;
    emit(state.copyWith(
      filterIsImport: isImport,
      clearFilterImport: isImport == null,
    ));
    loadPendingShipments();
  }

  void setSearchQuery(String query) {
    emit(state.copyWith(searchQuery: query.trim()));
    loadPendingShipments(showLoader: false);
  }

  Future<bool> receiveShipment({
    required dynamic shipmentIdOrTracking,
    String? trackingNumber,
    int? packageTypeId,
    double? weight,
    double? volume,
    int? piecesCount,
    List<int>? handlingAlertIds,
    String? notes,
    String? pickupPhotoBase64,
    String? pickupPhotoFilename,
  }) async {
    if (state.isReceiving) return false;
    emit(state.copyWith(isReceiving: true, clearError: true));

    try {
      await _repository.receiveShipment(
        shipmentIdOrTracking: shipmentIdOrTracking,
        trackingNumber: trackingNumber,
        packageTypeId: packageTypeId,
        weight: weight,
        volume: volume,
        piecesCount: piecesCount,
        handlingAlertIds: handlingAlertIds,
        notes: notes,
        pickupPhotoBase64: pickupPhotoBase64,
        pickupPhotoFilename: pickupPhotoFilename,
      );
      emit(state.copyWith(isReceiving: false, clearError: true));
      await loadPendingShipments(showLoader: false);
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isReceiving: false, errorMessage: msg));
      return false;
    }
  }
}

typedef ReceivingViewModel = ReceivingCubit;
