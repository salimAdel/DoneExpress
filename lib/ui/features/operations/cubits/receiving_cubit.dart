import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../../data/repositories/operations_repository.dart';

class ReceivingState {
  final bool isLoading;
  final String? errorMessage;
  final List<ShipmentModel> shipments;
  final List<PackageTypeModel> packageTypes;
  final List<Map<String, dynamic>> handlingAlerts;
  final bool? filterIsImport;
  final String searchQuery;

  const ReceivingState({
    this.isLoading = false,
    this.errorMessage,
    this.shipments = const [],
    this.packageTypes = const [],
    this.handlingAlerts = const [],
    this.filterIsImport,
    this.searchQuery = '',
  });

  ReceivingState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    List<ShipmentModel>? shipments,
    List<PackageTypeModel>? packageTypes,
    List<Map<String, dynamic>>? handlingAlerts,
    bool? filterIsImport,
    bool clearFilterImport = false,
    String? searchQuery,
  }) {
    return ReceivingState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      shipments: shipments ?? this.shipments,
      packageTypes: packageTypes ?? this.packageTypes,
      handlingAlerts: handlingAlerts ?? this.handlingAlerts,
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
  String? get errorMessage => state.errorMessage;
  List<ShipmentModel> get shipments => state.shipments;
  List<PackageTypeModel> get packageTypes => state.packageTypes;
  List<Map<String, dynamic>> get handlingAlerts => state.handlingAlerts;
  bool? get filterIsImport => state.filterIsImport;
  String get searchQuery => state.searchQuery;

  Future<void> initialize() async {
    await Future.wait([
      loadPendingShipments(),
      loadMetadata(),
    ]);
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
      emit(state.copyWith(isLoading: true, clearError: true));
    }

    try {
      final list = await _repository.getPendingReceipt(
        isImport: state.filterIsImport,
        search: state.searchQuery.isNotEmpty ? state.searchQuery : null,
      );
      emit(state.copyWith(shipments: list, isLoading: false, clearError: true));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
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
    if (state.isLoading) return false;
    emit(state.copyWith(isLoading: true, clearError: true));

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
      await loadPendingShipments(showLoader: false);
      return true;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }
}

typedef ReceivingViewModel = ReceivingCubit;
