import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/shipping_repository.dart';
import '../../../../data/models/tracking_model.dart';

class TrackingState {
  final TrackingTimelineModel? timeline;
  final bool isLoading;
  final String? errorMessage;
  final String trackingInput;

  const TrackingState({
    this.timeline,
    this.isLoading = false,
    this.errorMessage,
    this.trackingInput = '',
  });

  TrackingState copyWith({
    TrackingTimelineModel? timeline,
    bool clearTimeline = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? trackingInput,
  }) {
    return TrackingState(
      timeline: clearTimeline ? null : (timeline ?? this.timeline),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      trackingInput: trackingInput ?? this.trackingInput,
    );
  }
}

class TrackingCubit extends Cubit<TrackingState> {
  final ShippingRepository _shippingRepository;

  TrackingCubit({required ShippingRepository shippingRepository})
      : _shippingRepository = shippingRepository,
        super(const TrackingState());

  TrackingTimelineModel? get timeline => state.timeline;
  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;
  String get trackingInput => state.trackingInput;

  Future<void> track(String trackingNumber) async {
    final query = trackingNumber.trim();
    if (query.isEmpty) return;

    emit(state.copyWith(
      trackingInput: query,
      isLoading: true,
      clearError: true,
    ));

    try {
      final res = await _shippingRepository.trackShipment(query);
      emit(state.copyWith(
        timeline: res,
        isLoading: false,
        clearError: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        clearTimeline: true,
        isLoading: false,
        errorMessage: e.toString(),
      ));
    }
  }

  void clear() {
    emit(const TrackingState());
  }
}

typedef TrackingViewModel = TrackingCubit;
