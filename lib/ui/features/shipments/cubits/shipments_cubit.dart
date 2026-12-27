import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/shipping_repository.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/tracking_model.dart';

class ShipmentsState {
  final List<ShipmentModel> shipments;
  final ShipmentModel? currentShipment;
  final TrackingTimelineModel? currentTimeline;
  final bool isLoading;
  final bool isLoadingDetails;
  final String? errorMessage;
  final String selectedState;
  final String searchQuery;

  const ShipmentsState({
    this.shipments = const [],
    this.currentShipment,
    this.currentTimeline,
    this.isLoading = false,
    this.isLoadingDetails = false,
    this.errorMessage,
    this.selectedState = '',
    this.searchQuery = '',
  });

  ShipmentsState copyWith({
    List<ShipmentModel>? shipments,
    ShipmentModel? currentShipment,
    TrackingTimelineModel? currentTimeline,
    bool? isLoading,
    bool? isLoadingDetails,
    String? errorMessage,
    bool clearError = false,
    String? selectedState,
    String? searchQuery,
    bool clearCurrentShipment = false,
    bool clearCurrentTimeline = false,
  }) {
    return ShipmentsState(
      shipments: shipments ?? this.shipments,
      currentShipment: clearCurrentShipment ? null : (currentShipment ?? this.currentShipment),
      currentTimeline: clearCurrentTimeline ? null : (currentTimeline ?? this.currentTimeline),
      isLoading: isLoading ?? this.isLoading,
      isLoadingDetails: isLoadingDetails ?? this.isLoadingDetails,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      selectedState: selectedState ?? this.selectedState,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class ShipmentsCubit extends Cubit<ShipmentsState> {
  final ShippingRepository _shippingRepository;
  bool _isEmployee = false;
  int _detailsRequestSeq = 0;

  ShipmentsCubit({required ShippingRepository shippingRepository})
      : _shippingRepository = shippingRepository,
        super(const ShipmentsState());

  List<ShipmentModel> get shipments => state.shipments;
  ShipmentModel? get currentShipment => state.currentShipment;
  TrackingTimelineModel? get currentTimeline => state.currentTimeline;
  bool get isLoading => state.isLoading;
  bool get isLoadingDetails => state.isLoadingDetails;
  String? get errorMessage => state.errorMessage;
  String get selectedState => state.selectedState;
  String get searchQuery => state.searchQuery;

  Future<void> loadShipments({bool? isEmployee}) async {
    if (isEmployee != null) _isEmployee = isEmployee;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final isReturnsFilter = state.selectedState == 'returns';
      final list = await _shippingRepository.getShipments(
        state: (state.selectedState.isEmpty || isReturnsFilter) ? null : state.selectedState,
        search: state.searchQuery.isEmpty ? null : state.searchQuery,
        isEmployee: _isEmployee,
      );
      final filtered = isReturnsFilter ? list.where((s) => s.isReturn).toList() : list;
      emit(state.copyWith(shipments: filtered, isLoading: false, clearError: true));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  Future<void> loadShipmentDetails(String trackingOrName, {bool? isEmployee}) async {
    if (isEmployee != null) _isEmployee = isEmployee;
    final reqId = ++_detailsRequestSeq;

    emit(state.copyWith(
      isLoadingDetails: true,
      clearError: true,
      clearCurrentShipment: true,
      clearCurrentTimeline: true,
    ));

    try {
      if (_isEmployee) {
        final res = await _shippingRepository.getOpsShipmentWithTimeline(trackingOrName);
        if (reqId != _detailsRequestSeq) return;
        emit(state.copyWith(
          currentShipment: res.shipment,
          currentTimeline: res.timeline,
          isLoadingDetails: false,
          clearError: true,
        ));
        return;
      }

      final item = await _shippingRepository.getShipment(
        trackingOrName,
        isEmployee: false,
      );
      if (reqId != _detailsRequestSeq) return;
      TrackingTimelineModel? timeline;
      try {
        final tNum = item.trackingNumber.isNotEmpty ? item.trackingNumber : trackingOrName;
        timeline = await _shippingRepository.trackShipment(tNum, isEmployee: false);
      } catch (_) {}
      if (reqId != _detailsRequestSeq) return;

      emit(state.copyWith(
        currentShipment: item,
        currentTimeline: timeline,
        isLoadingDetails: false,
        clearError: true,
      ));
    } catch (e) {
      if (reqId != _detailsRequestSeq) return;
      emit(state.copyWith(isLoadingDetails: false, errorMessage: e.toString()));
    }
  }

  void filterByState(String stateKey) {
    if (state.selectedState == stateKey) {
      emit(state.copyWith(selectedState: ''));
    } else {
      emit(state.copyWith(selectedState: stateKey));
    }
    loadShipments();
  }

  void setFilter(String stateKey) => filterByState(stateKey);

  void search(String query) {
    emit(state.copyWith(searchQuery: query.trim()));
    loadShipments();
  }

  void setSearch(String query) => search(query);

  Future<bool> cancelShipment(String name, String reason) async {
    if (state.isLoading) return false;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await _shippingRepository.cancelShipment(name, reason);
      if (state.currentShipment != null) {
        final s = state.currentShipment!;
        if (s.name == name || s.trackingNumber == name) {
          final updatedCurrent = ShipmentModel(
            id: s.id,
            name: s.name,
            trackingNumber: s.trackingNumber,
            clientOrderRef: s.clientOrderRef,
            status: 'cancelled',
            statusLabel: 'ملغية',
            internalState: s.internalState,
            deliveryMethod: s.deliveryMethod,
            deliveryMethodLabel: s.deliveryMethodLabel,
            isImport: s.isImport,
            isConsolidated: s.isConsolidated,
            createdAt: s.createdAt,
            originBranch: s.originBranch,
            destinationBranch: s.destinationBranch,
            pickupPoint: s.pickupPoint,
            sender: s.sender,
            receiver: s.receiver,
            couriers: s.couriers,
            package: s.package,
            financials: s.financials,
            handlingAlerts: s.handlingAlerts,
            notes: s.notes,
            label: s.label,
            weight: s.weight,
            piecesCount: s.piecesCount,
            contentDescription: s.contentDescription,
          );
          emit(state.copyWith(currentShipment: updatedCurrent));
        }
      }
      await loadShipments();
      return true;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }
}

typedef ShipmentsViewModel = ShipmentsCubit;
