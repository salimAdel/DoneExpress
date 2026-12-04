import '../../core/network/api_client.dart';
import '../models/shipment_model.dart';
import '../models/pricing_model.dart';
import '../models/tracking_model.dart';
import '../models/dashboard_summary_model.dart';

class ShippingService {
  final ApiClient _apiClient;
  ShippingService({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<List<ShipmentModel>> getShipments({
    int page = 1,
    int limit = 20,
    String? state,
    String? search,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (state != null && state.isNotEmpty) {
      query['state'] = state;
      query['status'] = state;
    }
    if (search != null && search.isNotEmpty) query['search'] = search;

    dynamic response;
    try {
      response = await _apiClient.get('/api/v1/store/shipments', queryParams: query);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        response = await _apiClient.get('/api/v1/portal/shipments', queryParams: query);
      } else {
        rethrow;
      }
    }
    
    if (response is List) {
      return response.map((item) => ShipmentModel.fromJson(item)).toList();
    } else if (response is Map && response['shipments'] is List) {
      return (response['shipments'] as List).map((item) => ShipmentModel.fromJson(item)).toList();
    } else if (response is Map && response['data'] is List) {
      return (response['data'] as List).map((item) => ShipmentModel.fromJson(item)).toList();
    }
    return [];
  }

  Future<List<ShipmentModel>> getAvailableForConsolidation({int? branchId}) async {
    final query = <String, String>{};
    if (branchId != null) {
      query['branch_id'] = branchId.toString();
    }
    final response = await _apiClient.get(
      '/api/v1/store/shipments/available-for-consolidation',
      queryParams: query.isNotEmpty ? query : null,
    );
    if (response is List) {
      return response.map((item) => ShipmentModel.fromJson(item)).toList();
    } else if (response is Map && response['shipments'] is List) {
      return (response['shipments'] as List).map((item) => ShipmentModel.fromJson(item)).toList();
    } else if (response is Map && response['data'] is List) {
      return (response['data'] as List).map((item) => ShipmentModel.fromJson(item)).toList();
    }
    return [];
  }

  Future<ShipmentModel> getShipment(String trackingOrName) async {
    final encoded = Uri.encodeComponent(trackingOrName.trim());
    try {
      final response = await _apiClient.get('/api/v1/store/shipments/$encoded');
      return ShipmentModel.fromJson(response);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        // Fallback: search by query
        final list = await getShipments(search: trackingOrName, limit: 5);
        for (var item in list) {
          if (item.name == trackingOrName || item.trackingNumber == trackingOrName) {
            return item;
          }
        }
        if (list.isNotEmpty) return list.first;
      }
      rethrow;
    }
  }

  Future<ShipmentModel> createShipment(Map<String, dynamic> payload) async {
    try {
      final response = await _apiClient.post('/api/v1/store/shipments', payload);
      if (response is Map<String, dynamic>) {
        return ShipmentModel.fromJson(response);
      } else if (response is Map) {
        return ShipmentModel.fromJson(Map<String, dynamic>.from(response));
      }
      throw ApiException('استجابة غير متوقعة من الخادم');
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        final response = await _apiClient.post('/api/v1/portal/shipments', payload);
        return ShipmentModel.fromJson(response);
      }
      rethrow;
    }
  }

  Future<PricingCalculationResult> estimateCost(Map<String, dynamic> payload) async {
    try {
      final response = await _apiClient.post('/api/v1/store/pricing/calculate', payload);
      if (response is Map<String, dynamic>) {
        return PricingCalculationResult.fromJson(response);
      } else if (response is Map) {
        return PricingCalculationResult.fromJson(Map<String, dynamic>.from(response));
      }
      return PricingCalculationResult(basePrice: 49, totalPrice: 49);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        final response = await _apiClient.post('/api/v1/portal/calculator/estimate', payload);
        return PricingCalculationResult.fromJson(response);
      }
      rethrow;
    }
  }

  Future<TrackingTimelineModel> trackShipment(String trackingNumber) async {
    final encoded = Uri.encodeComponent(trackingNumber.trim());
    try {
      final response = await _apiClient.get('/api/v1/store/shipments/$encoded/track');
      return TrackingTimelineModel.fromJson(response);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        final response = await _apiClient.get('/api/v1/portal/shipments/$encoded');
        return TrackingTimelineModel.fromJson(response);
      }
      rethrow;
    }
  }

  Future<void> cancelShipment(String name, String reason) async {
    final encoded = Uri.encodeComponent(name.trim());
    try {
      await _apiClient.post('/api/v1/store/shipments/$encoded/cancel', {'reason': reason});
    } catch (_) {
      await _apiClient.post('/api/v1/shipping/shipments/$encoded/cancel', {'reason': reason});
    }
  }

  Future<DashboardSummaryModel> getDashboardSummary() async {
    // Fetch recent shipments to compute live summary & metrics
    final shipments = await getShipments(limit: 50);

    int draft = 0;
    int inTransit = 0;
    int delivered = 0;
    int returned = 0;
    double totalCodCollected = 0.0;
    double totalCodPending = 0.0;

    for (var s in shipments) {
      final state = s.status;
      final cod = s.financials?.codAmount ?? 0.0;

      if (state == 'created' || state == 'draft') {
        draft++;
      } else if (state == 'in_transit' || state == 'received_branch' || state == 'ready_for_pickup') {
        inTransit++;
      } else if (state == 'delivered') {
        delivered++;
        totalCodCollected += cod;
      } else if (state == 'returned' || state == 'cancelled') {
        returned++;
      }

      if (state != 'delivered' && state != 'cancelled' && state != 'returned') {
        totalCodPending += cod;
      }
    }

    final metrics = DashboardMetricsModel(
      totalShipments: shipments.length,
      draftShipments: draft,
      inTransitShipments: inTransit,
      deliveredShipments: delivered,
      returnedShipments: returned,
      totalCodCollected: totalCodCollected,
      totalCodPending: totalCodPending,
    );

    return DashboardSummaryModel(
      metrics: metrics,
      recentShipments: shipments.take(5).toList(),
    );
  }
}

