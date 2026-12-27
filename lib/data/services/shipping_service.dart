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
    bool isEmployee = false,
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
    if (isEmployee) {
      query['branch_scope'] = 'all';
      response = await _apiClient.get('/api/v1/ops/shipments', queryParams: query);
    } else {
      try {
        response = await _apiClient.get('/api/v1/store/shipments', queryParams: query);
      } on ApiException catch (e) {
        if (e.statusCode == 404) {
          response = await _apiClient.get('/api/v1/portal/shipments', queryParams: query);
        } else {
          rethrow;
        }
      }
    }
    
    if (response is List) {
      return response
          .whereType<Map>()
          .map((item) => ShipmentModel.fromJson(Map<String, dynamic>.from(item), isOps: isEmployee))
          .toList();
    } else if (response is Map && response['shipments'] is List) {
      return (response['shipments'] as List)
          .whereType<Map>()
          .map((item) => ShipmentModel.fromJson(Map<String, dynamic>.from(item), isOps: isEmployee))
          .toList();
    } else if (response is Map && response['data'] is List) {
      return (response['data'] as List)
          .whereType<Map>()
          .map((item) => ShipmentModel.fromJson(Map<String, dynamic>.from(item), isOps: isEmployee))
          .toList();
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
      return response
          .whereType<Map>()
          .map((item) => ShipmentModel.fromJson(Map<String, dynamic>.from(item), isOps: false))
          .toList();
    } else if (response is Map && response['shipments'] is List) {
      return (response['shipments'] as List)
          .whereType<Map>()
          .map((item) => ShipmentModel.fromJson(Map<String, dynamic>.from(item), isOps: false))
          .toList();
    } else if (response is Map && response['data'] is List) {
      return (response['data'] as List)
          .whereType<Map>()
          .map((item) => ShipmentModel.fromJson(Map<String, dynamic>.from(item), isOps: false))
          .toList();
    }
    return [];
  }

  Future<ShipmentModel> consolidateShipments(Map<String, dynamic> payload) async {
    final response = await _apiClient.post('/api/v1/store/shipments/consolidate', payload);
    if (response is Map<String, dynamic>) {
      return ShipmentModel.fromJson(response, isOps: false);
    } else if (response is Map) {
      return ShipmentModel.fromJson(Map<String, dynamic>.from(response), isOps: false);
    }
    throw ApiException('استجابة غير متوقعة من الخادم');
  }

  Future<ShipmentModel> getShipment(String trackingOrName, {bool isEmployee = false}) async {
    final trimmed = trackingOrName.trim();
    if (isEmployee) {
      final response = await _apiClient.get(
        '/api/v1/ops/shipments/lookup',
        queryParams: {'query': trimmed},
      );
      if (response is Map) {
        final raw = response['shipment'] ??
            (response['data'] is Map ? response['data']['shipment'] : null) ??
            response['data'] ??
            response;
        if (raw is Map) {
          return ShipmentModel.fromJson(Map<String, dynamic>.from(raw), isOps: true);
        }
      }
      throw ApiException('لم يتم العثور على الشحنة');
    }
    final encoded = Uri.encodeComponent(trimmed);
    try {
      final response = await _apiClient.get('/api/v1/store/shipments/$encoded');
      return ShipmentModel.fromJson(response);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        // Fallback: search by query
        final list = await getShipments(search: trackingOrName, limit: 5, isEmployee: false);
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

  Future<({ShipmentModel shipment, TrackingTimelineModel? timeline})> getOpsShipmentWithTimeline(
    String trackingOrName,
  ) async {
    final trimmed = trackingOrName.trim();
    final response = await _apiClient.get(
      '/api/v1/ops/shipments/lookup',
      queryParams: {'query': trimmed},
    );
    if (response is Map) {
      final raw = response['shipment'] ??
          (response['data'] is Map ? response['data']['shipment'] : null) ??
          response['data'] ??
          response;
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        final shipment = ShipmentModel.fromJson(map, isOps: true);
        final timeline = TrackingTimelineModel.fromJson(map);
        return (shipment: shipment, timeline: timeline);
      }
    }
    throw ApiException('لم يتم العثور على الشحنة');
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

  Future<ShipmentModel> updateShipment(String shipmentNameOrRef, Map<String, dynamic> payload) async {
    final encoded = Uri.encodeComponent(shipmentNameOrRef.trim());
    final response = await _apiClient.put('/api/v1/store/shipments/$encoded', payload);
    if (response is Map<String, dynamic>) {
      return ShipmentModel.fromJson(response);
    }
    if (response is Map) {
      return ShipmentModel.fromJson(Map<String, dynamic>.from(response));
    }
    throw ApiException('تعذر تحديث بيانات الشحنة');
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

  Future<TrackingTimelineModel> trackShipment(String trackingNumber, {bool isEmployee = false}) async {
    final trimmed = trackingNumber.trim();
    if (isEmployee) {
      final response = await _apiClient.get(
        '/api/v1/ops/shipments/lookup',
        queryParams: {'query': trimmed},
      );
      if (response is Map) {
        final raw = response['shipment'] ??
            (response['data'] is Map ? response['data']['shipment'] : null) ??
            response['data'] ??
            response;
        if (raw is Map) {
          return TrackingTimelineModel.fromJson(Map<String, dynamic>.from(raw));
        }
      }
      throw ApiException('لم يتم العثور على الشحنة');
    }
    final encoded = Uri.encodeComponent(trimmed);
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

  Future<ShipmentModel> createReturnShipment({
    required String trackingNumber,
    required String returnReason,
    required String returnPickupMethod,
    String? notes,
  }) async {
    final encoded = Uri.encodeComponent(trackingNumber.trim());
    final payload = <String, dynamic>{
      'return_reason': returnReason,
      'return_pickup_method': returnPickupMethod,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    final response = await _apiClient.post('/api/v1/store/shipments/$encoded/return', payload);
    if (response is Map<String, dynamic>) {
      return ShipmentModel.fromJson(response);
    }
    if (response is Map) {
      return ShipmentModel.fromJson(Map<String, dynamic>.from(response));
    }
    throw ApiException('تعذر إنشاء طلب المرتجع');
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

