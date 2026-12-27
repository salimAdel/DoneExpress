import 'package:flutter/foundation.dart';
import '../../core/network/api_client.dart';
import '../models/shipment_model.dart';
import '../models/trip_model.dart';
import '../models/branch_model.dart';
import '../models/package_type_model.dart';
import '../models/commission_model.dart';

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
      return _parseBranchesList(res);
    } catch (_) {
      return [];
    }
  }

  Future<List<PackageTypeModel>> getPackageTypes({int? shipmentId, int? branchId}) async {
    final query = <String, String>{};
    if (shipmentId != null) query['shipment_id'] = shipmentId.toString();
    if (branchId != null) query['branch_id'] = branchId.toString();
    try {
      final res = await _apiClient.get(
        '/api/v1/ops/package-types',
        queryParams: query.isNotEmpty ? query : null,
      );
      return _parsePackageTypesList(res);
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getHandlingAlerts() async {
    try {
      final res = await _apiClient.get('/api/v1/ops/handling-alerts');
      return _parseHandlingAlertsList(res);
    } catch (_) {
      return [];
    }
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

    final res = await _apiClient.get('/api/v1/ops/shipments/pending-receipt', queryParams: query);
    return _parseShipmentsList(res);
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
          result.add(ShipmentModel.fromJson(item, isOps: true));
        } else if (item is Map) {
          result.add(ShipmentModel.fromJson(Map<String, dynamic>.from(item), isOps: true));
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
      queryParams: {'query': query.trim()},
    );
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  // Procedure 4: Direct Branch Delivery to Customer (6-digit OTP, Cash Custody / Bank Transfer, Optional Delivery Photo)
  Future<Map<String, dynamic>> deliverToCustomer({
    required String trackingNumber,
    String? deliveryCode,
    bool codCollected = false,
    String? collectionMethod,
    int? bankJournalId,
    String? bankTransferReference,
    String? bankTransferReceiptBase64,
    String? bankTransferReceiptFilename,
    String? deliveryPhotoBase64,
    String? deliveryPhotoFilename,
    String? notes,
  }) async {
    final encoded = Uri.encodeComponent(trackingNumber.trim());
    final body = <String, dynamic>{
      'cod_collected': codCollected,
    };
    if (deliveryCode != null && deliveryCode.trim().isNotEmpty) {
      body['delivery_code'] = deliveryCode.trim();
    }
    if (collectionMethod != null && collectionMethod.trim().isNotEmpty) {
      body['collection_method'] = collectionMethod.trim();
    }
    if (bankJournalId != null && bankJournalId > 0) {
      body['bank_journal_id'] = bankJournalId;
    }
    if (bankTransferReference != null && bankTransferReference.trim().isNotEmpty) {
      body['bank_transfer_reference'] = bankTransferReference.trim();
    }
    if (bankTransferReceiptBase64 != null && bankTransferReceiptBase64.isNotEmpty) {
      body['bank_transfer_receipt'] = bankTransferReceiptBase64;
    }
    if (bankTransferReceiptFilename != null && bankTransferReceiptFilename.isNotEmpty) {
      body['bank_transfer_receipt_filename'] = bankTransferReceiptFilename;
    }
    if (deliveryPhotoBase64 != null && deliveryPhotoBase64.isNotEmpty) {
      body['delivery_photo'] = deliveryPhotoBase64;
    }
    if (deliveryPhotoFilename != null && deliveryPhotoFilename.isNotEmpty) {
      body['delivery_photo_filename'] = deliveryPhotoFilename;
    }
    if (notes != null && notes.isNotEmpty) body['notes'] = notes;

    final res = await _apiClient.post('/api/v1/ops/shipments/$encoded/deliver', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> resendDeliveryCode(String trackingNumber) async {
    final encoded = Uri.encodeComponent(trackingNumber.trim());
    final res = await _apiClient.post('/api/v1/ops/shipments/$encoded/resend-delivery-code', {});
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getOpsBankAccounts() async {
    try {
      final res = await _apiClient.get('/api/v1/ops/bank-accounts');
      if (res is List) {
        return res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
      if (res is Map) {
        final raw = res['bank_accounts'] ?? res['data'] ?? [];
        if (raw is List) {
          return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
    } catch (e) {
      debugPrint('Error getting ops bank accounts: $e');
    }
    return [];
  }

  Future<Map<String, dynamic>> getCustodySummary() async {
    final res = await _apiClient.get('/api/v1/ops/custody/summary');
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  /// Resubmit a rejected bank transfer receipt either by collection ID or shipment tracking number.
  Future<Map<String, dynamic>> resubmitBankReceipt({
    int? collectionId,
    String? trackingNumber,
    required int bankJournalId,
    String? bankTransferReference,
    required String bankTransferReceiptBase64,
    String? bankTransferReceiptFilename,
    String? notes,
  }) async {
    final body = <String, dynamic>{
      'bank_journal_id': bankJournalId,
      'bank_transfer_receipt': bankTransferReceiptBase64,
    };
    if (bankTransferReference != null && bankTransferReference.trim().isNotEmpty) {
      body['bank_transfer_reference'] = bankTransferReference.trim();
    }
    if (bankTransferReceiptFilename != null && bankTransferReceiptFilename.trim().isNotEmpty) {
      body['bank_transfer_receipt_filename'] = bankTransferReceiptFilename.trim();
    }
    if (notes != null && notes.trim().isNotEmpty) {
      body['notes'] = notes.trim();
    }

    final String path;
    if (collectionId != null && collectionId > 0) {
      path = '/api/v1/ops/collections/$collectionId/resubmit-receipt';
    } else if (trackingNumber != null && trackingNumber.trim().isNotEmpty) {
      final encoded = Uri.encodeComponent(trackingNumber.trim());
      path = '/api/v1/ops/shipments/$encoded/resubmit-receipt';
    } else {
      throw ArgumentError('Either collectionId or trackingNumber must be provided');
    }

    final res = await _apiClient.post(path, body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  /// Report a failed delivery attempt, return to warehouse, or mark returned.
  Future<Map<String, dynamic>> reportFailedDelivery({
    required String trackingNumber,
    required String reason,
    String action = 'attempt',
    String? notes,
    String? photoBase64,
    String? photoFilename,
  }) async {
    final encoded = Uri.encodeComponent(trackingNumber.trim());
    final body = <String, dynamic>{
      'reason': reason,
      'action': action,
    };
    if (notes != null && notes.trim().isNotEmpty) {
      body['notes'] = notes.trim();
    }
    if (photoBase64 != null && photoBase64.isNotEmpty) {
      body['photo'] = photoBase64;
    }
    if (photoFilename != null && photoFilename.trim().isNotEmpty) {
      body['photo_filename'] = photoFilename.trim();
    }

    final res = await _apiClient.post('/api/v1/ops/shipments/$encoded/failed-delivery', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  /// Fetch courier commissions summary, lines, and recent settlements.
  Future<CourierCommissionsResponse> getCourierCommissions({
    String? state,
    String? dateFrom,
    String? dateTo,
    int limit = 50,
  }) async {
    final query = <String, String>{
      'limit': limit.toString(),
    };
    if (state != null && state.trim().isNotEmpty) query['state'] = state.trim();
    if (dateFrom != null && dateFrom.trim().isNotEmpty) query['date_from'] = dateFrom.trim();
    if (dateTo != null && dateTo.trim().isNotEmpty) query['date_to'] = dateTo.trim();

    final res = await _apiClient.get(
      '/api/v1/ops/courier/commissions',
      queryParams: query,
    );
    return CourierCommissionsResponse.fromJson(res);
  }

  Future<List<Map<String, dynamic>>> getOpsPickupPoints({required int branchId}) async {
    try {
      final res = await _apiClient.get(
        '/api/v1/ops/pickup-points',
        queryParams: {'branch_id': branchId.toString()},
      );
      if (res is List) {
        return res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
      if (res is Map) {
        final raw = res['pickup_points'] ?? res['data'] ?? [];
        if (raw is List) {
          return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
    } catch (e) {
      debugPrint('Error getting ops pickup points: $e');
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> getOpsShelves({required int pickupPointId}) async {
    try {
      final res = await _apiClient.get(
        '/api/v1/ops/pickup-points/$pickupPointId/shelves',
      );
      if (res is List) {
        return res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
      if (res is Map) {
        final raw = res['shelves'] ?? res['data'] ?? [];
        if (raw is List) {
          return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
    } catch (e) {
      debugPrint('Error getting ops shelves: $e');
    }
    return [];
  }

  Future<Map<String, dynamic>> assignPickupPointAndShelf({
    required dynamic shipmentIdOrTracking,
    required int pickupPointId,
    required int shelfId,
    String? notes,
  }) async {
    final encoded = Uri.encodeComponent(shipmentIdOrTracking.toString().trim());
    final body = <String, dynamic>{
      'pickup_point_id': pickupPointId,
      'shelf_id': shelfId,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    final res = await _apiClient.post('/api/v1/ops/shipments/$encoded/assign-pickup-point', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getOpsCouriers({int? branchId, String? search}) async {
    try {
      final query = <String, String>{};
      if (branchId != null && branchId > 0) query['branch_id'] = branchId.toString();
      if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
      final res = await _apiClient.get(
        '/api/v1/ops/couriers',
        queryParams: query.isNotEmpty ? query : null,
      );
      if (res is List) {
        return res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
      if (res is Map) {
        final raw = res['couriers'] ?? res['data'] ?? [];
        if (raw is List) {
          return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
    } catch (e) {
      debugPrint('Error getting ops couriers: $e');
    }
    return [];
  }

  Future<Map<String, dynamic>> assignCourier({
    required dynamic shipmentIdOrTracking,
    required int courierId,
    String? notes,
  }) async {
    final encoded = Uri.encodeComponent(shipmentIdOrTracking.toString().trim());
    final body = <String, dynamic>{
      'courier_id': courierId,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    final res = await _apiClient.post('/api/v1/ops/shipments/$encoded/assign-courier', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getThirdPartyCarriers({String? search}) async {
    try {
      final query = <String, String>{};
      if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
      final res = await _apiClient.get(
        '/api/v1/ops/third-party-carriers',
        queryParams: query.isNotEmpty ? query : null,
      );
      if (res is List) {
        return res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
      if (res is Map) {
        final raw = res['carriers'] ?? res['data'] ?? [];
        if (raw is List) {
          return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
    } catch (e) {
      debugPrint('Error getting third party carriers: $e');
    }
    return [];
  }

  Future<Map<String, dynamic>> handoverThirdParty({
    required dynamic shipmentIdOrTracking,
    required int thirdPartyPartnerId,
    required String thirdPartyTrackingNumber,
    String? notes,
  }) async {
    final encoded = Uri.encodeComponent(shipmentIdOrTracking.toString().trim());
    final body = <String, dynamic>{
      'third_party_partner_id': thirdPartyPartnerId,
      'third_party_tracking_number': thirdPartyTrackingNumber.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    final res = await _apiClient.post('/api/v1/ops/shipments/$encoded/handover-third-party', body);
    return res is Map<String, dynamic> ? res : <String, dynamic>{};
  }

  Future<List<ShipmentModel>> getReadyForDelivery({
    int? branchId,
    int? pickupPointId,
    bool assignedToMe = false,
    String? search,
  }) async {
    final query = <String, String>{};
    if (branchId != null) query['branch_id'] = branchId.toString();
    if (pickupPointId != null) query['pickup_point_id'] = pickupPointId.toString();
    if (assignedToMe) query['assigned_to_me'] = '1';
    if (search != null && search.trim().isNotEmpty) query['search'] = search.trim();
    final res = await _apiClient.get(
      '/api/v1/ops/shipments/ready-for-delivery',
      queryParams: query.isNotEmpty ? query : null,
    );
    return _parseShipmentsList(res);
  }
}

