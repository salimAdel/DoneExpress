import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/models/tracking_model.dart';
import '../../../../data/repositories/operations_repository.dart';

class LookupState {
  final bool isLoading;
  final String? errorMessage;
  final ShipmentModel? shipment;
  final List<TrackingEventModel> trackingEvents;
  final String currentQuery;

  const LookupState({
    this.isLoading = false,
    this.errorMessage,
    this.shipment,
    this.trackingEvents = const [],
    this.currentQuery = '',
  });

  LookupState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    ShipmentModel? shipment,
    bool clearShipment = false,
    List<TrackingEventModel>? trackingEvents,
    String? currentQuery,
  }) {
    return LookupState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      shipment: clearShipment ? null : (shipment ?? this.shipment),
      trackingEvents: trackingEvents ?? this.trackingEvents,
      currentQuery: currentQuery ?? this.currentQuery,
    );
  }
}

class LookupCubit extends Cubit<LookupState> {
  final OperationsRepository _repository;

  LookupCubit({required OperationsRepository repository})
      : _repository = repository,
        super(const LookupState());

  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;
  ShipmentModel? get shipment => state.shipment;
  List<TrackingEventModel> get trackingEvents => state.trackingEvents;
  String get currentQuery => state.currentQuery;

  Future<void> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    emit(state.copyWith(
      currentQuery: trimmed,
      isLoading: true,
      clearError: true,
    ));

    try {
      final res = await _repository.lookupShipment(trimmed);
      ShipmentModel? foundShipment;
      if (res['shipment'] != null) {
        foundShipment = ShipmentModel.fromJson(res['shipment']);
      }

      List<TrackingEventModel> events = [];
      if (res['shipment'] != null && res['shipment']['tracking_events'] is List) {
        final eventsList = res['shipment']['tracking_events'] as List;
        events = eventsList.map((e) => TrackingEventModel.fromJson(e)).toList();
      }

      if (foundShipment == null) {
        emit(state.copyWith(
          clearShipment: true,
          trackingEvents: [],
          isLoading: false,
          errorMessage: 'لم يتم العثور على أي شحنة مطابقة للرمز: $trimmed',
        ));
      } else {
        emit(state.copyWith(
          shipment: foundShipment,
          trackingEvents: events,
          isLoading: false,
          clearError: true,
        ));
      }
    } catch (e) {
      emit(state.copyWith(
        clearShipment: true,
        trackingEvents: [],
        isLoading: false,
        errorMessage: e.toString(),
      ));
    }
  }

  void clear() {
    emit(const LookupState());
  }
}

typedef LookupViewModel = LookupCubit;
