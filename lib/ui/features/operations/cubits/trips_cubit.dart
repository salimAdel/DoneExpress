import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/trip_model.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/repositories/operations_repository.dart';

class TripsState {
  final bool isLoading;
  final bool isCreating;
  final bool isActionLoading;
  final String? errorMessage;
  final String? listErrorMessage;
  final List<TripModel> trips;
  final TripModel? currentTrip;
  final List<BranchModel> branches;
  final String? filterState;

  const TripsState({
    this.isLoading = false,
    this.isCreating = false,
    this.isActionLoading = false,
    this.errorMessage,
    this.listErrorMessage,
    this.trips = const [],
    this.currentTrip,
    this.branches = const [],
    this.filterState,
  });

  TripsState copyWith({
    bool? isLoading,
    bool? isCreating,
    bool? isActionLoading,
    String? errorMessage,
    bool clearError = false,
    String? listErrorMessage,
    bool clearListError = false,
    List<TripModel>? trips,
    TripModel? currentTrip,
    bool clearCurrentTrip = false,
    List<BranchModel>? branches,
    String? filterState,
    bool clearFilterState = false,
  }) {
    return TripsState(
      isLoading: isLoading ?? this.isLoading,
      isCreating: isCreating ?? this.isCreating,
      isActionLoading: isActionLoading ?? this.isActionLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      listErrorMessage: clearListError ? null : (listErrorMessage ?? this.listErrorMessage),
      trips: trips ?? this.trips,
      currentTrip: clearCurrentTrip ? null : (currentTrip ?? this.currentTrip),
      branches: branches ?? this.branches,
      filterState: clearFilterState ? null : (filterState ?? this.filterState),
    );
  }
}

class TripsCubit extends Cubit<TripsState> {
  final OperationsRepository _repository;

  TripsCubit({required OperationsRepository repository})
      : _repository = repository,
        super(const TripsState());

  bool get isLoading => state.isLoading;
  bool get isCreating => state.isCreating;
  bool get isActionLoading => state.isActionLoading;
  String? get errorMessage => state.errorMessage;
  String? get listErrorMessage => state.listErrorMessage;
  List<TripModel> get trips => state.trips;
  TripModel? get currentTrip => state.currentTrip;
  List<BranchModel> get branches => state.branches;
  String? get filterState => state.filterState;

  Future<void> initialize() async {
    await Future.wait([
      loadTrips(),
      loadBranches(),
    ]);
  }

  Future<void> loadBranches() async {
    try {
      final b = await _repository.getBranches();
      emit(state.copyWith(branches: b));
    } catch (_) {}
  }

  Future<void> loadTrips({bool showLoader = true}) async {
    if (showLoader) {
      emit(state.copyWith(isLoading: true, clearError: true, clearListError: true));
    }

    try {
      final list = await _repository.getTrips(state: state.filterState);
      emit(state.copyWith(trips: list, isLoading: false, clearError: true, clearListError: true));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isLoading: false, errorMessage: msg, listErrorMessage: msg));
    }
  }

  void setFilterState(String? filter) {
    if (state.filterState == filter) return;
    emit(state.copyWith(
      filterState: filter,
      clearFilterState: filter == null,
    ));
    loadTrips();
  }

  int _tripDetailsSeq = 0;

  Future<void> loadTripDetails(int tripId) async {
    final seq = ++_tripDetailsSeq;
    final switchingTrip = state.currentTrip != null && state.currentTrip!.id != tripId;
    emit(state.copyWith(
      isLoading: true,
      clearError: true,
      clearCurrentTrip: switchingTrip,
    ));

    try {
      final trip = await _repository.getTripDetails(tripId);
      if (seq != _tripDetailsSeq) return;
      emit(state.copyWith(currentTrip: trip, isLoading: false, clearError: true));
    } catch (e) {
      if (seq != _tripDetailsSeq) return;
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  Future<TripModel?> createTrip({
    required int destinationBranchId,
    int? originBranchId,
    String? expectedArrivalDatetime,
    String? notes,
  }) async {
    if (state.isCreating) return null;
    if (destinationBranchId <= 0 || (originBranchId != null && originBranchId == destinationBranchId)) {
      emit(state.copyWith(errorMessage: 'بيانات فرع الانطلاق والوجهة غير صالحة'));
      return null;
    }
    emit(state.copyWith(isCreating: true, clearError: true));

    try {
      final trip = await _repository.createTrip(
        destinationBranchId: destinationBranchId,
        originBranchId: originBranchId,
        expectedArrivalDatetime: expectedArrivalDatetime,
        notes: notes,
      );
      emit(state.copyWith(currentTrip: trip, isCreating: false, clearError: true));
      await loadTrips(showLoader: false);
      return trip;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isCreating: false, errorMessage: msg));
      return null;
    }
  }

  Future<bool> scanShipmentToTrip(String trackingNumber) async {
    if (state.isActionLoading) return false;
    if (state.currentTrip == null) return false;
    emit(state.copyWith(isActionLoading: true, clearError: true));

    try {
      await _repository.scanShipmentToTrip(
        tripId: state.currentTrip!.id,
        trackingNumber: trackingNumber.trim(),
      );
      emit(state.copyWith(isActionLoading: false, clearError: true));
      await loadTripDetails(state.currentTrip!.id);
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isActionLoading: false, errorMessage: msg));
      return false;
    }
  }

  Future<bool> removeShipmentFromTrip(int shipmentId) async {
    if (state.isActionLoading) return false;
    if (state.currentTrip == null) return false;
    emit(state.copyWith(isActionLoading: true, clearError: true));

    try {
      await _repository.removeShipmentFromTrip(
        tripId: state.currentTrip!.id,
        shipmentId: shipmentId,
      );
      emit(state.copyWith(isActionLoading: false, clearError: true));
      await loadTripDetails(state.currentTrip!.id);
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isActionLoading: false, errorMessage: msg));
      return false;
    }
  }

  Future<bool> departTrip() async {
    if (state.isActionLoading) return false;
    if (state.currentTrip == null) return false;
    emit(state.copyWith(isActionLoading: true, clearError: true));

    try {
      final trip = await _repository.departTrip(state.currentTrip!.id);
      emit(state.copyWith(currentTrip: trip, isActionLoading: false, clearError: true));
      await loadTrips(showLoader: false);
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isActionLoading: false, errorMessage: msg));
      return false;
    }
  }

  Future<bool> arriveTrip() async {
    if (state.isActionLoading) return false;
    if (state.currentTrip == null) return false;
    emit(state.copyWith(isActionLoading: true, clearError: true));

    try {
      final trip = await _repository.arriveTrip(state.currentTrip!.id);
      emit(state.copyWith(currentTrip: trip, isActionLoading: false, clearError: true));
      await loadTrips(showLoader: false);
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isActionLoading: false, errorMessage: msg));
      return false;
    }
  }

  Future<bool> deconsolidateScan(String trackingNumber) async {
    if (state.isActionLoading) return false;
    if (state.currentTrip == null) return false;
    emit(state.copyWith(isActionLoading: true, clearError: true));

    try {
      await _repository.deconsolidateScan(
        tripId: state.currentTrip!.id,
        trackingNumber: trackingNumber.trim(),
      );
      emit(state.copyWith(isActionLoading: false, clearError: true));
      await loadTripDetails(state.currentTrip!.id);
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isActionLoading: false, errorMessage: msg));
      return false;
    }
  }

  Future<bool> closeTrip() async {
    if (state.isActionLoading) return false;
    if (state.currentTrip == null) return false;
    emit(state.copyWith(isActionLoading: true, clearError: true));

    try {
      final trip = await _repository.closeTrip(state.currentTrip!.id);
      emit(state.copyWith(currentTrip: trip, isActionLoading: false, clearError: true));
      await loadTrips(showLoader: false);
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isActionLoading: false, errorMessage: msg));
      return false;
    }
  }
}

typedef TripsViewModel = TripsCubit;
