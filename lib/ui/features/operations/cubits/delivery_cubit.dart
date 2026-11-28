import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/shipment_model.dart';
import '../../../../data/repositories/operations_repository.dart';

class DeliveryState {
  final bool isLoading;
  final String? errorMessage;
  final ShipmentModel? shipment;
  final bool codCollected;

  const DeliveryState({
    this.isLoading = false,
    this.errorMessage,
    this.shipment,
    this.codCollected = false,
  });

  DeliveryState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    ShipmentModel? shipment,
    bool clearShipment = false,
    bool? codCollected,
  }) {
    return DeliveryState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      shipment: clearShipment ? null : (shipment ?? this.shipment),
      codCollected: codCollected ?? this.codCollected,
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
  ShipmentModel? get shipment => state.shipment;
  bool get codCollected => state.codCollected;

  void toggleCodCollected(bool value) {
    emit(state.copyWith(codCollected: value));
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
      if (res['shipment'] != null) {
        final ship = ShipmentModel.fromJson(res['shipment']);
        final cod = ship.financials?.codAmount ?? 0.0;
        emit(state.copyWith(
          shipment: ship,
          codCollected: cod <= 0,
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

    final codRequired = (state.shipment!.financials?.codAmount ?? 0.0) > 0;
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
