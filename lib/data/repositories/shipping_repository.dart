import '../services/shipping_service.dart';
import '../models/shipment_model.dart';
import '../models/pricing_model.dart';
import '../models/tracking_model.dart';
import '../models/dashboard_summary_model.dart';
import '../../core/storage/local_cache_service.dart';

class ShippingRepository {
  final ShippingService _shippingService;
  ShippingRepository({required ShippingService shippingService})
      : _shippingService = shippingService;

  Future<List<ShipmentModel>> getShipments({
    int page = 1,
    int limit = 20,
    String? state,
    String? search,
    bool isEmployee = false,
  }) async {
    try {
      final shipments = await _shippingService.getShipments(
        page: page,
        limit: limit,
        state: state,
        search: search,
        isEmployee: isEmployee,
      );
      if (shipments.isNotEmpty && (state == null || state.isEmpty) && (search == null || search.isEmpty)) {
        await LocalCacheService.cacheShipments(shipments);
      }
      return shipments;
    } catch (_) {
      final cached = LocalCacheService.getCachedShipments();
      if (cached.isNotEmpty) {
        if (state != null && state.isNotEmpty) {
          return cached.where((s) => s.status == state).toList();
        }
        if (search != null && search.isNotEmpty) {
          final q = search.toLowerCase();
          return cached.where((s) =>
              s.name.toLowerCase().contains(q) ||
              s.trackingNumber.toLowerCase().contains(q) ||
              (s.receiver?.name.toLowerCase().contains(q) ?? false)).toList();
        }
        return cached;
      }
      rethrow;
    }
  }

  Future<List<ShipmentModel>> getAvailableForConsolidation({int? branchId}) {
    return _shippingService.getAvailableForConsolidation(branchId: branchId);
  }

  Future<ShipmentModel> consolidateShipments(Map<String, dynamic> payload) {
    return _shippingService.consolidateShipments(payload);
  }

  Future<ShipmentModel> getShipment(String trackingOrName, {bool isEmployee = false}) async {
    try {
      return await _shippingService.getShipment(trackingOrName, isEmployee: isEmployee);
    } catch (_) {
      final cached = LocalCacheService.getCachedShipments();
      final match = cached.where((s) => s.name == trackingOrName || s.trackingNumber == trackingOrName);
      if (match.isNotEmpty) {
        return match.first;
      }
      rethrow;
    }
  }

  Future<ShipmentModel> createShipment(Map<String, dynamic> payload) {
    return _shippingService.createShipment(payload);
  }

  Future<ShipmentModel> updateShipment(String shipmentNameOrRef, Map<String, dynamic> payload) {
    return _shippingService.updateShipment(shipmentNameOrRef, payload);
  }

  Future<PricingCalculationResult> estimateCost(Map<String, dynamic> payload) {
    return _shippingService.estimateCost(payload);
  }

  Future<({ShipmentModel shipment, TrackingTimelineModel? timeline})> getOpsShipmentWithTimeline(
    String trackingOrName,
  ) {
    return _shippingService.getOpsShipmentWithTimeline(trackingOrName);
  }

  Future<TrackingTimelineModel> trackShipment(String trackingNumber, {bool isEmployee = false}) {
    return _shippingService.trackShipment(trackingNumber, isEmployee: isEmployee);
  }

  Future<void> cancelShipment(String name, String reason) {
    return _shippingService.cancelShipment(name, reason);
  }

  Future<ShipmentModel> createReturnShipment({
    required String trackingNumber,
    required String returnReason,
    required String returnPickupMethod,
    String? notes,
  }) {
    return _shippingService.createReturnShipment(
      trackingNumber: trackingNumber,
      returnReason: returnReason,
      returnPickupMethod: returnPickupMethod,
      notes: notes,
    );
  }

  Future<DashboardSummaryModel> getDashboardSummary() async {
    try {
      final summary = await _shippingService.getDashboardSummary();
      await LocalCacheService.cacheDashboardSummary(summary);
      return summary;
    } catch (_) {
      final cached = LocalCacheService.getCachedDashboardSummary();
      if (cached != null) {
        return cached;
      }
      rethrow;
    }
  }
}

