import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/shipping_repository.dart';
import '../../../../data/models/dashboard_summary_model.dart';
import '../../../../data/models/shipment_model.dart';

class DashboardState {
  final DashboardSummaryModel? summary;
  final bool isLoading;
  final String? errorMessage;

  const DashboardState({
    this.summary,
    this.isLoading = false,
    this.errorMessage,
  });

  DashboardMetricsModel get metrics => summary?.metrics ?? DashboardMetricsModel();
  List<ShipmentModel> get recentShipments => summary?.recentShipments ?? [];

  DashboardState copyWith({
    DashboardSummaryModel? summary,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DashboardState(
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class DashboardCubit extends Cubit<DashboardState> {
  final ShippingRepository _shippingRepository;

  DashboardCubit({required ShippingRepository shippingRepository})
      : _shippingRepository = shippingRepository,
        super(const DashboardState());

  DashboardSummaryModel? get summary => state.summary;
  DashboardMetricsModel get metrics => state.metrics;
  List<ShipmentModel> get recentShipments => state.recentShipments;
  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;

  Future<void> loadDashboard() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final summary = await _shippingRepository.getDashboardSummary();
      emit(state.copyWith(summary: summary, isLoading: false, clearError: true));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }
}

typedef DashboardViewModel = DashboardCubit;
