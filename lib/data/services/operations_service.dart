import 'package:flutter/foundation.dart';
import '../../core/network/api_client.dart';
import '../models/shipment_model.dart';
import '../models/trip_model.dart';
import '../models/branch_model.dart';
import '../models/package_type_model.dart';

class OperationsService {
  final ApiClient _apiClient;
  OperationsService({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<Map<String, dynamic>> getOpsProfile() async {
    final res = await _apiClient.get('/api/v1/ops/profile');
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  List<BranchModel> _parseBranchesList(dynamic res) {
    final Map<int, BranchModel> branchMap = {};

    void addBranch(dynamic item) {
      if (item is Map) {
        final b = BranchModel.fromJson(Map<String, dynamic>.from(item));
        if (b.id > 0) {
          branchMap[b.id] = b;
        }
      }
    }

    if (res is List) {
      for (final item in res) {
        addBranch(item);
      }
    } else if (res is Map) {
      if (res['destinations'] is List) {
        for (final item in res['destinations']) {
          addBranch(item);
        }
      }
      if (res['origins'] is List) {
        for (final item in res['origins']) {
          addBranch(item);
        }
      }
      if (res['branches'] is List) {
        for (final item in res['branches']) {
          addBranch(item);
        }
      }
      if (res['data'] is List) {
        for (final item in res['data']) {
          addBranch(item);
        }
      } else if (res['data'] is Map) {
        final dataMap = res['data'] as Map;
        if (dataMap['destinations'] is List) {
          for (final item in dataMap['destinations']) {
            addBranch(item);
          }
        }
        if (dataMap['origins'] is List) {
          for (final item in dataMap['origins']) {
            addBranch(item);
          }
        }
      }
    }
    return branchMap.values.toList();
  }

  List<PackageTypeModel> _parsePackageTypesList(dynamic res) {
    final list = <PackageTypeModel>[];
    Iterable? items;
    if (res is List) {
      items = res;
    } else if (res is Map) {
      if (res['package_types'] is List) {
        items = res['package_types'] as List;
      } else if (res['data'] is List) {
        items = res['data'] as List;
      }
    }
    if (items != null) {
      for (final item in items) {
        if (item is Map) {
          list.add(PackageTypeModel.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return list;
  }

  List<Map<String, dynamic>> _parseHandlingAlertsList(dynamic res) {
    final list = <Map<String, dynamic>>[];
    Iterable? items;
    if (res is List) {
      items = res;
    } else if (res is Map) {
      if (res['handling_alerts'] is List) {
        items = res['handling_alerts'] as List;
      } else if (res['data'] is List) {
        items = res['data'] as List;
      }
    }
    if (items != null) {
      for (final item in items) {
        if (item is Map) {
          list.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return list;
  }

  Future<List<BranchModel>> getBranches() async {
    try {
      final res = await _apiClient.get('/api/v1/ops/branches');
      final list = _parseBranchesList(res);
      if (list.isNotEmpty) return list;
    } catch (_) {}

    try {
      final res = await _apiClient.get('/api/v1/store/branches');
      final list = _parseBranchesList(res);
      if (list.isNotEmpty) return list;
    } catch (_) {}

    return [];
  }

  Future<List<PackageTypeModel>> getPackageTypes() async {
    try {
      final res = await _apiClient.get('/api/v1/ops/package-types');
      final list = _parsePackageTypesList(res);
      if (list.isNotEmpty) return list;
    } catch (_) {}

    try {
      final res = await _apiClient.get('/api/v1/store/package-types');
      final list = _parsePackageTypesList(res);
      if (list.isNotEmpty) return list;
    } catch (_) {}

    return [];
  }

  Future<List<Map<String, dynamic>>> getHandlingAlerts() async {
    try {
      final res = await _apiClient.get('/api/v1/ops/handling-alerts');
      final list = _parseHandlingAlertsList(res);
      if (list.isNotEmpty) return list;
    } catch (_) {}

    try {
      final res = await _apiClient.get('/api/v1/store/handling-alerts');
      final list = _parseHandlingAlertsList(res);
      if (list.isNotEmpty) return list;
    } catch (_) {}

    return [];
  }

  // Procedure 1: Pending receipt shipments & classification
  Future<List<ShipmentModel>> getPendingReceipt({
    int? branchId,
    String? state,
    bool? isImport,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    final query = <String, String>{
      'limit': limit.toString(),
      'offset': offset.toString(),
    };
    if (branchId != null) query['branch_id'] = branchId.toString();
    if (state != null && state.isNotEmpty) query['state'] = state;
    if (isImport != null) query['is_import'] = isImport ? '1' : '0';
    if (search != null && search.isNotEmpty) query['search'] = search;

    try {
      final res = await _apiClient.get('/api/v1/ops/shipments/pending-receipt', queryParams: query);
      final list = _parseShipmentsList(res);
      if (list.isNotEmpty) return list;
      if (res is List || (res is Map && (res.containsKey('shipments') || res.containsKey('data')))) {
        return list;
      }
    } catch (e) {
      debugPrint('Error getting ops pending shipments: $e');
    }

    // Fallback: search store shipments that are pending / created
    try {
      final storeQuery = <String, String>{
        'limit': limit.toString(),
        'page': ((offset ~/ limit) + 1).toString(),
        'status': 'created',
        'state': 'created',
      };
      if (search != null && search.isNotEmpty) storeQuery['search'] = search;
      final res = await _apiClient.get('/api/v1/store/shipments', queryParams: storeQuery);
      return _parseShipmentsList(res);
    } catch (e) {
      debugPrint('Error getting store pending shipments fallback: $e');
    }
    return [];
  }

  List<ShipmentModel> _parseShipmentsList(dynamic res) {
    List rawList = [];
    if (res is List) {
      rawList = res;
    } else if (res is Map) {
      if (res['shipments'] is List) {
        rawList = res['shipments'];
      } else if (res['data'] is List) {
        rawList = res['data'];
      } else if (res['data'] is Map && res['data']['shipments'] is List) {
        rawList = res['data']['shipments'];
      }
    }

    final result = <ShipmentModel>[];
    for (var item in rawList) {
      try {
        if (item is Map<String, dynamic>) {
          result.add(ShipmentModel.fromJson(item));
        } else if (item is Map) {
          result.add(ShipmentModel.fromJson(Map<String, dynamic>.from(item)));
        }
      } catch (e) {
        debugPrint('Error parsing shipment item: $e');
      }
    }
    return result;
  }

  Future<Map<String, dynamic>> receiveShipment({
    dynamic shipmentIdOrTracking,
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
    final body = <String, dynamic>{};
    if (shipmentIdOrTracking is int) {
      body['shipment_id'] = shipmentIdOrTracking;
    } else if (shipmentIdOrTracking != null) {
      body['tracking_number'] = shipmentIdOrTracking.toString();
    }
    if (trackingNumber != null && trackingNumber.isNotEmpty) {
      body['tracking_number'] = trackingNumber;
    }
    if (packageTypeId != null) body['package_type_id'] = packageTypeId;
    if (weight != null) body['weight'] = weight;
    if (volume != null) body['volume'] = volume;
    if (piecesCount != null) body['pieces_count'] = piecesCount;
    if (handlingAlertIds != null) body['handling_alert_ids'] = handlingAlertIds;
    if (notes != null && notes.isNotEmpty) body['notes'] = notes;
    if (pickupPhotoBase64 != null && pickupPhotoBase64.isNotEmpty) {
      body['pickup_photo'] = pickupPhotoBase64;
    }
    if (pickupPhotoFilename != null && pickupPhotoFilename.isNotEmpty) {
      body['pickup_photo_filename'] = pickupPhotoFilename;
    }

    final res = await _apiClient.post('/api/v1/ops/shipments/receive', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  // Procedure 2: Transport Trips & Consolidation / Deconsolidation
  Future<List<TripModel>> getTrips({
    String? state,
    int? branchId,
    String? role,
    int limit = 50,
    int offset = 0,
  }) async {
    final query = <String, String>{
      'limit': limit.toString(),
      'offset': offset.toString(),
    };
    if (state != null && state.isNotEmpty) query['state'] = state;
    if (branchId != null) query['branch_id'] = branchId.toString();
    if (role != null && role.isNotEmpty) query['role'] = role;

    try {
      final res = await _apiClient.get('/api/v1/ops/trips', queryParams: query);
      if (res is Map && res['trips'] is List) {
        return (res['trips'] as List).map((item) => TripModel.fromJson(item)).toList();
      } else if (res is Map && res['data'] is List) {
        return (res['data'] as List).map((item) => TripModel.fromJson(item)).toList();
      } else if (res is List) {
        return res.map((item) => TripModel.fromJson(item)).toList();
      }
    } catch (e, st) {
      debugPrint('OperationsService.getTrips error: $e\n$st');
      rethrow;
    }
    return [];
  }

  Future<TripModel> getTripDetails(int tripId) async {
    final res = await _apiClient.get('/api/v1/ops/trips/$tripId');
    if (res is Map && res['trip'] != null) {
      return TripModel.fromJson(res['trip']);
    }
    if (res is Map && res['data'] != null) {
      return TripModel.fromJson(res['data']);
    }
    return TripModel.fromJson(res is Map<String, dynamic> ? res : <String, dynamic>{});
  }

  Future<TripModel> createTrip({
    required int destinationBranchId,
    int? originBranchId,
    String? expectedArrivalDatetime,
    String? notes,
  }) async {
    final body = <String, dynamic>{
      'destination_branch_id': destinationBranchId,
    };
    if (originBranchId != null) body['origin_branch_id'] = originBranchId;
    if (expectedArrivalDatetime != null && expectedArrivalDatetime.isNotEmpty) {
      body['expected_arrival_datetime'] = expectedArrivalDatetime;
    }
    if (notes != null && notes.isNotEmpty) body['notes'] = notes;

    final res = await _apiClient.post('/api/v1/ops/trips', body);
    if (res is Map && res['trip'] != null) {
      return TripModel.fromJson(res['trip']);
    }
    if (res is Map && res['data'] != null) {
      return TripModel.fromJson(res['data']);
    }
    return TripModel.fromJson(res is Map<String, dynamic> ? res : <String, dynamic>{});
  }

  Future<Map<String, dynamic>> scanShipmentToTrip({
    required int tripId,
    required String trackingNumber,
    String? notes,
  }) async {
    final body = <String, dynamic>{
      'tracking_number': trackingNumber,
    };
    if (notes != null && notes.isNotEmpty) body['notes'] = notes;

    final res = await _apiClient.post('/api/v1/ops/trips/$tripId/scan-shipment', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  Future<void> removeShipmentFromTrip({
    required int tripId,
    required int shipmentId,
  }) async {
    await _apiClient.delete('/api/v1/ops/trips/$tripId/shipments/$shipmentId');
  }

  Future<TripModel> departTrip(int tripId) async {
    final res = await _apiClient.post('/api/v1/ops/trips/$tripId/depart', {});
    if (res is Map && res['trip'] != null) {
      return TripModel.fromJson(res['trip']);
    }
    if (res is Map && res['data'] != null) {
      return TripModel.fromJson(res['data']);
    }
    return TripModel.fromJson(res is Map<String, dynamic> ? res : <String, dynamic>{});
  }

  Future<TripModel> arriveTrip(int tripId) async {
    final res = await _apiClient.post('/api/v1/ops/trips/$tripId/arrive', {});
    if (res is Map && res['trip'] != null) {
      return TripModel.fromJson(res['trip']);
    }
    if (res is Map && res['data'] != null) {
      return TripModel.fromJson(res['data']);
    }
    return TripModel.fromJson(res is Map<String, dynamic> ? res : <String, dynamic>{});
  }

  Future<Map<String, dynamic>> deconsolidateScan({
    required int tripId,
    required String trackingNumber,
    String? notes,
  }) async {
    final body = <String, dynamic>{
      'tracking_number': trackingNumber,
    };
    if (notes != null && notes.isNotEmpty) body['notes'] = notes;

    final res = await _apiClient.post('/api/v1/ops/trips/$tripId/deconsolidate-scan', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  Future<TripModel> closeTrip(int tripId) async {
    final res = await _apiClient.post('/api/v1/ops/trips/$tripId/close', {});
    if (res is Map && res['trip'] != null) {
      return TripModel.fromJson(res['trip']);
    }
    if (res is Map && res['data'] != null) {
      return TripModel.fromJson(res['data']);
    }
    return TripModel.fromJson(res is Map<String, dynamic> ? res : <String, dynamic>{});
  }

  // Procedure 3: Lookup & Details
  Future<Map<String, dynamic>> lookupShipment(String query) async {
    final res = await _apiClient.get(
      '/api/v1/ops/shipments/lookup',
      queryParams: {'q': query.trim()},
    );
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  // Procedure 4: Direct Branch Delivery to Customer
  Future<Map<String, dynamic>> deliverToCustomer({
    required String trackingNumber,
    bool codCollected = false,
    String? notes,
  }) async {
    final encoded = Uri.encodeComponent(trackingNumber.trim());
    final body = <String, dynamic>{
      'cod_collected': codCollected,
    };
    if (notes != null && notes.isNotEmpty) body['notes'] = notes;

    final res = await _apiClient.post('/api/v1/ops/shipments/$encoded/deliver', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }
}

