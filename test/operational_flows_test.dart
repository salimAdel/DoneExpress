import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:done_express/core/network/api_client.dart';
import 'package:done_express/core/services/app_update_service.dart';
import 'package:done_express/data/models/branch_model.dart';
import 'package:done_express/data/models/package_type_model.dart';
import 'package:done_express/data/models/pickup_point_model.dart';
import 'package:done_express/data/models/pricing_model.dart';
import 'package:done_express/data/models/shipment_model.dart';
import 'package:done_express/data/models/trip_model.dart';
import 'package:done_express/data/models/safe_parser.dart';
import 'package:done_express/data/repositories/shipping_repository.dart';
import 'package:done_express/data/repositories/metadata_repository.dart';
import 'package:done_express/data/repositories/operations_repository.dart';
import 'package:done_express/data/services/shipping_service.dart';
import 'package:done_express/data/services/metadata_service.dart';
import 'package:done_express/data/services/operations_service.dart';
import 'package:done_express/ui/features/new_shipment/cubits/new_shipment_cubit.dart';
import 'package:done_express/ui/features/operations/cubits/delivery_cubit.dart';
import 'package:done_express/ui/features/operations/cubits/receiving_cubit.dart';
import 'package:done_express/ui/features/operations/cubits/trips_cubit.dart';

// ---------------------------------------------------------------------------
// Test Doubles / Fake Repositories
// ---------------------------------------------------------------------------

class FakeShippingRepository extends ShippingRepository {
  FakeShippingRepository() : super(shippingService: ShippingService(apiClient: ApiClient()));

  Map<String, dynamic>? lastEstimatedPayload;
  Map<String, dynamic>? lastCreatedPayload;
  bool shouldThrowOnCreate = false;

  @override
  Future<PricingCalculationResult> estimateCost(Map<String, dynamic> payload) async {
    lastEstimatedPayload = payload;
    return PricingCalculationResult.fromJson({
      'shipping_fee': 45.0,
      'cod_fee': 10.0,
      'insurance_fee': 5.0,
      'vat_amount': 7.5,
      'total_price': 67.5,
      'estimated_days': 2,
    });
  }

  @override
  Future<ShipmentModel> createShipment(Map<String, dynamic> payload) async {
    lastCreatedPayload = payload;
    if (shouldThrowOnCreate) {
      throw ApiException('فشل إنشاء الشحنة: بيانات غير صالحة', 400);
    }
    return ShipmentModel.fromJson({
      'id': 999,
      'name': 'SH/2026/0999',
      'tracking_number': 'DNX-999-TEST',
      'state': 'draft',
      'receiver_name': payload['receiver']?['name'] ?? 'مستلم تجريبي',
      'weight': payload['weight'] ?? 1.0,
      'pieces_count': payload['pieces_count'] ?? 1,
      'shipping_fee': 45.0,
      'total_price': 67.5,
    });
  }
}

class FakeMetadataRepository extends MetadataRepository {
  FakeMetadataRepository() : super(metadataService: MetadataService(apiClient: ApiClient()));

  @override
  Future<AllowedBranchesModel> getBranches() async {
    return AllowedBranchesModel(
      defaultOrigin: BranchModel(id: 1, name: 'فرع الرياض الرئيسي', code: 'RUH-01'),
      allowedDestinations: [
        BranchModel(id: 1, name: 'فرع الرياض الرئيسي', code: 'RUH-01'),
        BranchModel(id: 2, name: 'فرع جدة', code: 'JED-01'),
      ],
    );
  }

  @override
  Future<List<PickupPointModel>> getPickupPoints({int? branchId}) async {
    return [
      PickupPointModel(
        id: 10,
        name: 'نقطة استلام العليا',
        branchId: 1,
        address: 'حي العليا، شارع التحلية',
      ),
    ];
  }

  @override
  Future<List<PackageTypeModel>> getPackageTypes() async {
    return [
      PackageTypeModel(id: 1, name: 'طرد عادي', code: 'STD'),
      PackageTypeModel(id: 2, name: 'مستندات سريعة', code: 'DOC'),
    ];
  }
}

class FakeOperationsRepository extends OperationsRepository {
  FakeOperationsRepository() : super(service: OperationsService(apiClient: ApiClient()));

  List<ShipmentModel> pendingShipments = [];
  List<TripModel> tripList = [];
  Map<String, dynamic>? lookupResult;
  bool deliveredCalled = false;
  bool receiveCalled = false;
  String? lastPickupPhotoBase64;
  String? lastPickupPhotoFilename;
  String? lastScannedTracking;
  int? lastRemovedShipmentId;

  @override
  Future<Map<String, dynamic>> lookupShipment(String trackingNumber) async {
    if (lookupResult != null) return lookupResult!;
    throw ApiException('لم يتم العثور على الشحنة', 404);
  }

  @override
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
    deliveredCalled = true;
    return {'success': true, 'state': 'delivered'};
  }

  @override
  Future<List<ShipmentModel>> getPendingReceipt({
    int? branchId,
    String? state,
    bool? isImport,
    String? search,
  }) async {
    var list = List<ShipmentModel>.from(pendingShipments);
    if (search != null && search.isNotEmpty) {
      list = list.where((s) => s.trackingNumber.contains(search) || s.name.contains(search)).toList();
    }
    return list;
  }

  @override
  Future<Map<String, dynamic>> receiveShipment({
    required dynamic shipmentIdOrTracking,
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
    receiveCalled = true;
    lastPickupPhotoBase64 = pickupPhotoBase64;
    lastPickupPhotoFilename = pickupPhotoFilename;
    return {'success': true, 'state': 'received'};
  }

  @override
  Future<List<TripModel>> getTrips({String? state, int? branchId, String? role}) async {
    if (state != null) {
      return tripList.where((t) => t.state == state).toList();
    }
    return tripList;
  }

  @override
  Future<List<BranchModel>> getBranches() async {
    return [
      BranchModel(id: 1, name: 'فرع الرياض الرئيسي', code: 'RUH'),
      BranchModel(id: 2, name: 'فرع الدمام', code: 'DMM'),
    ];
  }

  @override
  Future<TripModel> getTripDetails(int tripId) async {
    return tripList.firstWhere(
      (t) => t.id == tripId,
      orElse: () => TripModel.fromJson({'id': tripId, 'state': 'in_transit'}),
    );
  }

  @override
  Future<TripModel> createTrip({
    required int destinationBranchId,
    int? originBranchId,
    String? expectedArrivalDatetime,
    String? notes,
  }) async {
    final trip = TripModel.fromJson({
      'id': 505,
      'destination_branch_id': destinationBranchId,
      'origin_branch_id': originBranchId,
      'state': 'draft',
      'lines': [],
    });
    tripList.add(trip);
    return trip;
  }

  @override
  Future<Map<String, dynamic>> scanShipmentToTrip({
    required int tripId,
    required String trackingNumber,
    String? notes,
  }) async {
    lastScannedTracking = trackingNumber;
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> removeShipmentFromTrip({
    required int tripId,
    required int shipmentId,
  }) async {
    lastRemovedShipmentId = shipmentId;
    return {'success': true};
  }
}

// ---------------------------------------------------------------------------
// Main Unit Test Suite
// ---------------------------------------------------------------------------

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  // =========================================================================
  // 1. ApiClient Error & Response Parsing Tests
  // =========================================================================
  group('ApiClient Response & Error Parsing', () {
    final client = ApiClient();

    test('parses 200 OK with unwrapped data object', () {
      final response = http.Response(
        jsonEncode({
          'success': true,
          'data': {'id': 42, 'status': 'active'},
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      final result = client.handleResponse(response);
      expect(result, isA<Map<String, dynamic>>());
      expect(result['id'], 42);
      expect(result['status'], 'active');
    });

    test('throws ApiException on 200 OK when success is explicitly false', () {
      final response = http.Response(
        jsonEncode({
          'success': false,
          'message': 'الحساب معلق مؤقتاً',
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      expect(
        () => client.handleResponse(response),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'الحساب معلق مؤقتاً')),
      );
    });

    test('throws clean Arabic message on 401 Unauthorized with HTML body', () {
      final response = http.Response('<html><body>401 Unauthorized</body></html>', 401);

      expect(
        () => client.handleResponse(response),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.message, 'message', contains('جلسة الدخول منتهية'))),
      );
    });

    test('throws clean Arabic message on 404 Not Found with non-JSON body', () {
      final response = http.Response('Not Found', 404);

      expect(
        () => client.handleResponse(response),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 404)
            .having((e) => e.message, 'message', contains('المسار غير موجود في الخادم'))),
      );
    });

    test('throws clean message on 500 Server Error with non-JSON body', () {
      final response = http.Response('Internal Server Error', 500);

      expect(
        () => client.handleResponse(response),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 500)
            .having((e) => e.message, 'message', contains('استجابة غير صالحة من الخادم (500)'))),
      );
    });

    test('extracts custom error message from 400 Bad Request JSON payload', () {
      final response = http.Response(
        jsonEncode({'error': 'رقم التتبع غير مطابق للمواصفات'}),
        400,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      expect(
        () => client.handleResponse(response),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 400)
            .having((e) => e.message, 'message', 'رقم التتبع غير مطابق للمواصفات')),
      );
    });

    test('extracts details string from 422 Unprocessable Entity payload', () {
      final response = http.Response(
        jsonEncode({'details': 'الوزن يتجاوز الحد الأقصى المسموح'}),
        422,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      expect(
        () => client.handleResponse(response),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.message, 'message', 'الوزن يتجاوز الحد الأقصى المسموح')),
      );
    });

    test('safely extracts nested Odoo error map message without TypeError', () {
      final response = http.Response(
        jsonEncode({
          'error': {
            'code': 200,
            'message': 'Odoo Server Error',
            'data': {
              'name': 'odoo.exceptions.UserError',
              'message': 'لا يمكنك تأكيد هذه الشحنة حالياً',
            }
          }
        }),
        400,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      expect(
        () => client.handleResponse(response),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 400)
            .having((e) => e.message, 'message', 'لا يمكنك تأكيد هذه الشحنة حالياً')),
      );
    });
  });

  // =========================================================================
  // 2. SafeParser Odoo Sanitization
  // =========================================================================
  group('SafeParser Odoo Sanitization', () {
    test('parseString handles boolean false and strings', () {
      expect(parseString(false, 'default'), 'default');
      expect(parseString(null, 'default'), 'default');
      expect(parseString('  Valid Text  '), 'Valid Text');
    });

    test('parseStringOrNull converts boolean false and empty to null', () {
      expect(parseStringOrNull(false), isNull);
      expect(parseStringOrNull(null), isNull);
      expect(parseStringOrNull('   '), isNull);
      expect(parseStringOrNull('DoneExpress'), 'DoneExpress');
    });
  });

  // =========================================================================
  // 2. NewShipmentCubit Validations, Calculations, & Flow
  // =========================================================================
  group('NewShipmentCubit Flow & Validations', () {
    late FakeShippingRepository fakeShippingRepo;
    late FakeMetadataRepository fakeMetadataRepo;
    late NewShipmentCubit cubit;

    setUp(() {
      fakeShippingRepo = FakeShippingRepository();
      fakeMetadataRepo = FakeMetadataRepository();
      cubit = NewShipmentCubit(
        shippingRepository: fakeShippingRepo,
        metadataRepository: fakeMetadataRepo,
      );
    });

    tearDown(() {
      cubit.close();
    });

    test('initializes default values and loads metadata', () async {
      expect(cubit.state.currentStep, 0);
      expect(cubit.state.weight, 1.0);
      expect(cubit.state.piecesCount, 1);
      expect(cubit.state.shippingCostPayer, 'receiver');

      await cubit.initialize();

      expect(cubit.state.allowedBranches?.allowedDestinations.length, 2);
      expect(cubit.state.packageTypes.length, 2);
      expect(cubit.state.selectedDestination?.id, 1);
      expect(cubit.state.selectedPickupPoint?.id, 10);
      expect(cubit.state.selectedPackageType?.id, 1);
    });

    test('wizard step navigation clamps correctly', () {
      expect(cubit.state.currentStep, 0);
      cubit.previousStep();
      expect(cubit.state.currentStep, 0); // cannot go below 0

      cubit.nextStep();
      expect(cubit.state.currentStep, 1);

      cubit.nextStep();
      expect(cubit.state.currentStep, 2);

      cubit.nextStep();
      expect(cubit.state.currentStep, 3);

      cubit.nextStep();
      expect(cubit.state.currentStep, 3); // cannot exceed 3

      cubit.previousStep();
      expect(cubit.state.currentStep, 2);
    });

    test('validation prevents submission when destination branch is missing', () async {
      // Default state has no selected destination
      final success = await cubit.submitShipment();
      expect(success, isFalse);
      expect(cubit.state.errorMessage, contains('اختيار فرع الوجهة'));
    });

    test('validation prevents submission when receiver name or phone is empty', () async {
      await cubit.initialize();
      expect(cubit.state.selectedDestination, isNotNull);

      // Name is empty
      var success = await cubit.submitShipment();
      expect(success, isFalse);
      expect(cubit.state.errorMessage, contains('اسم المستلم'));

      // Set name but leave phone empty
      cubit.setReceiverInfo('محمد أحمد', '', 'شارع الملك فهد');
      success = await cubit.submitShipment();
      expect(success, isFalse);
      expect(cubit.state.errorMessage, contains('رقم هاتف المستلم'));
    });

    test('validation prevents submission when weight, pieces, or value are invalid', () async {
      await cubit.initialize();
      cubit.setReceiverInfo('محمد أحمد', '0501234567', 'شارع الملك فهد');

      // Zero or negative weight
      cubit.setPackageSpecs(weight: 0.0);
      var success = await cubit.submitShipment();
      expect(success, isFalse);
      expect(cubit.state.errorMessage, contains('وزن الشحنة يجب أن يكون أكبر من الصفر'));

      // Zero pieces
      cubit.setPackageSpecs(weight: 2.0, pieces: 0);
      success = await cubit.submitShipment();
      expect(success, isFalse);
      expect(cubit.state.errorMessage, contains('عدد القطع يجب أن يكون قطعة واحدة على الأقل'));

      // Negative package value
      cubit.setPackageSpecs(pieces: 1);
      cubit.setFinancials(val: -50.0);
      success = await cubit.submitShipment();
      expect(success, isFalse);
      expect(cubit.state.errorMessage, contains('قيمة الشحنة لا يمكن أن تكون سالبة'));
    });

    test('calculates quote and updates pricingQuote in state', () async {
      await cubit.initialize();
      cubit.setPackageSpecs(weight: 5.5, pieces: 3);
      cubit.setFinancials(val: 200.0, payer: 'sender', paymentMethod: 'prepaid');

      await cubit.calculateQuote();
      expect(fakeShippingRepo.lastEstimatedPayload?['payment_method'], 'prepaid');

      cubit.setFinancials(val: 200.0, payer: 'sender', paymentMethod: 'cod');
      await cubit.calculateQuote();

      expect(cubit.state.pricingQuote, isNotNull);
      expect(cubit.state.pricingQuote?.totalPrice, 67.5);
      expect(fakeShippingRepo.lastEstimatedPayload?['weight'], 5.5);
      expect(fakeShippingRepo.lastEstimatedPayload?['payment_method'], 'cod');
      expect(fakeShippingRepo.lastEstimatedPayload?['shipping_cost_payer'], 'sender');
    });

    test('submits shipment successfully and resets state cleanly', () async {
      await cubit.initialize();
      cubit.setReceiverInfo('سالم عبد الله', '0501234567', 'حي الملقا');
      cubit.setPackageSpecs(weight: 2.0, pieces: 1, description: 'أجهزة إلكترونية');

      final success = await cubit.submitShipment();
      expect(success, isTrue);
      expect(cubit.state.createdShipment, isNotNull);
      expect(cubit.state.createdShipment?.trackingNumber, 'DNX-999-TEST');
      expect(cubit.state.errorMessage, isNull);

      // Verify reset
      cubit.reset();
      expect(cubit.state.currentStep, 0);
      expect(cubit.state.receiverName, '');
      expect(cubit.state.receiverPhone, '');
      expect(cubit.state.createdShipment, isNull);
      expect(cubit.state.pricingQuote, isNull);
    });
  });

  // =========================================================================
  // 3. Operations Cubits (Delivery, Receiving, Trips)
  // =========================================================================
  group('Operations Cubits Suite', () {
    late FakeOperationsRepository opsRepo;

    setUp(() {
      opsRepo = FakeOperationsRepository();
    });

    // -----------------------------------------------------------------------
    // DeliveryCubit Tests
    // -----------------------------------------------------------------------
    test('DeliveryCubit blocks delivery if COD amount is unpaid', () async {
      final deliveryCubit = DeliveryCubit(repository: opsRepo);

      opsRepo.lookupResult = {
        'shipment': {
          'id': 101,
          'name': 'SH/2026/101',
          'tracking_number': 'TRK-101',
          'state': 'out_for_delivery',
          'financials': {'cod_amount': 150.0},
        }
      };

      await deliveryCubit.findShipmentForDelivery('TRK-101');
      expect(deliveryCubit.state.shipment, isNotNull);
      expect(deliveryCubit.state.codCollected, isFalse);

      // Attempt delivery without collecting COD
      var delivered = await deliveryCubit.deliverShipment();
      expect(delivered, isFalse);
      expect(deliveryCubit.state.errorMessage, contains('تحصيل مبلغ الدفع عند الاستلام'));
      expect(opsRepo.deliveredCalled, isFalse);

      // Confirm COD collection and re-attempt
      deliveryCubit.toggleCodCollected(true);
      expect(deliveryCubit.state.codCollected, isTrue);

      delivered = await deliveryCubit.deliverShipment();
      expect(delivered, isTrue);
      expect(opsRepo.deliveredCalled, isTrue);

      deliveryCubit.close();
    });

    // -----------------------------------------------------------------------
    // ReceivingCubit Tests
    // -----------------------------------------------------------------------
    test('ReceivingCubit filters and receives shipment', () async {
      final receivingCubit = ReceivingCubit(repository: opsRepo);

      opsRepo.pendingShipments = [
        ShipmentModel.fromJson({
          'id': 201,
          'name': 'SH/201',
          'tracking_number': 'TRK-201',
          'state': 'in_transit',
        }),
        ShipmentModel.fromJson({
          'id': 202,
          'name': 'SH/202',
          'tracking_number': 'TRK-202',
          'state': 'in_transit',
        }),
      ];

      await receivingCubit.loadPendingShipments();
      expect(receivingCubit.state.shipments.length, 2);

      // Filter by search query
      receivingCubit.setSearchQuery('202');
      await receivingCubit.loadPendingShipments(showLoader: false);
      expect(receivingCubit.state.searchQuery, '202');
      expect(receivingCubit.state.shipments.length, 1);
      expect(receivingCubit.state.shipments.first.trackingNumber, 'TRK-202');

      // Clear search and receive shipment with photo proof
      receivingCubit.setSearchQuery('');
      final received = await receivingCubit.receiveShipment(
        shipmentIdOrTracking: 201,
        weight: 3.5,
        pickupPhotoBase64: 'data:image/jpeg;base64,/9j/4AAQSkZJRg...',
        pickupPhotoFilename: 'proof_201.jpg',
      );
      expect(received, isTrue);
      expect(opsRepo.receiveCalled, isTrue);
      expect(opsRepo.lastPickupPhotoBase64, 'data:image/jpeg;base64,/9j/4AAQSkZJRg...');
      expect(opsRepo.lastPickupPhotoFilename, 'proof_201.jpg');

      receivingCubit.close();
    });

    test('ShipmentModel correctly parses pickup_proof and has_pickup_photo', () {
      final json = {
        'id': 301,
        'name': 'SH/2026/301',
        'has_pickup_photo': true,
        'pickup_proof': {
          'has_photo': true,
          'photo_url': 'https://api.doneexpress.com/proofs/sh301.jpg',
          'pickup_datetime': '2026-11-28 14:30:00',
          'pickup_courier': 'سالم المندوب',
        },
      };

      final shipment = ShipmentModel.fromJson(json);
      expect(shipment.hasPickupPhoto, isTrue);
      expect(shipment.pickupProof, isNotNull);
      expect(shipment.pickupProof?.photoUrl, 'https://api.doneexpress.com/proofs/sh301.jpg');
      expect(shipment.pickupProof?.pickupCourier, 'سالم المندوب');

      final serialized = shipment.toJson();
      expect(serialized['has_pickup_photo'], isTrue);
      expect(serialized['pickup_proof'], isNotNull);
      expect(serialized['pickup_proof']['photo_url'], 'https://api.doneexpress.com/proofs/sh301.jpg');
    });

    // -----------------------------------------------------------------------
    // TripsCubit Tests
    // -----------------------------------------------------------------------
    test('TripsCubit manages trips lifecycle, scanning, and removal', () async {
      final tripsCubit = TripsCubit(repository: opsRepo);

      await tripsCubit.initialize();
      expect(tripsCubit.state.branches.length, 2);

      // Create a new trip
      final newTrip = await tripsCubit.createTrip(destinationBranchId: 2, originBranchId: 1);
      expect(newTrip, isNotNull);
      expect(tripsCubit.state.currentTrip?.id, 505);
      expect(tripsCubit.state.trips.length, 1);

      // Scan shipment to trip
      final scanned = await tripsCubit.scanShipmentToTrip('TRK-999');
      expect(scanned, isTrue);
      expect(opsRepo.lastScannedTracking, 'TRK-999');

      // Remove shipment from trip
      final removed = await tripsCubit.removeShipmentFromTrip(101);
      expect(removed, isTrue);
      expect(opsRepo.lastRemovedShipmentId, 101);

      tripsCubit.close();
    });

    test('TripsCubit blocks trip creation if origin equals destination or branch is invalid', () async {
      final tripsCubit = TripsCubit(repository: opsRepo);

      // Destination <= 0
      var trip = await tripsCubit.createTrip(destinationBranchId: 0);
      expect(trip, isNull);
      expect(tripsCubit.state.errorMessage, contains('بيانات فرع الانطلاق والوجهة غير صالحة'));

      // Origin equals destination
      trip = await tripsCubit.createTrip(destinationBranchId: 1, originBranchId: 1);
      expect(trip, isNull);
      expect(tripsCubit.state.errorMessage, contains('بيانات فرع الانطلاق والوجهة غير صالحة'));

      tripsCubit.close();
    });
  });

  // =========================================================================
  // 5. AppUpdateService Semantic Versioning & Update Evaluation
  // =========================================================================
  group('AppUpdateService Semantic Versioning & Update Evaluation', () {
    test('isVersionOlder handles major, minor, patch, and equal versions', () {
      // Major change
      expect(AppUpdateService.isVersionOlder('1.0.0', '2.0.0'), isTrue);
      expect(AppUpdateService.isVersionOlder('2.0.0', '1.0.0'), isFalse);

      // Minor change
      expect(AppUpdateService.isVersionOlder('1.0.0', '1.1.0'), isTrue);
      expect(AppUpdateService.isVersionOlder('1.1.0', '1.0.0'), isFalse);

      // Patch change
      expect(AppUpdateService.isVersionOlder('1.1.0', '1.1.1'), isTrue);
      expect(AppUpdateService.isVersionOlder('1.1.1', '1.1.0'), isFalse);

      // Equal versions
      expect(AppUpdateService.isVersionOlder('1.1.1', '1.1.1'), isFalse);

      // Downgrade / older target
      expect(AppUpdateService.isVersionOlder('1.2.0', '1.1.5'), isFalse);

      // Formatting variations (v prefix, build number suffix)
      expect(AppUpdateService.isVersionOlder('v1.0.0+1', '1.0.1+5'), isTrue);
      expect(AppUpdateService.isVersionOlder('1.2.0-beta', '1.2.0'), isFalse);
    });

    test('checkUpdate accurately evaluates forceUpdate, optionalUpdate, and upToDate', () async {
      final service = AppUpdateService();
      const config = UpdateConfig(
        minRequiredVersion: '1.2.0',
        latestVersion: '1.3.0',
        storeUrlAndroid: 'https://play.google.com/store/apps/details?id=com.doneexpress.app',
        storeUrlIos: 'https://apps.apple.com/app/id0000000000',
        releaseNotes: 'تحديث رئيسي للأمان والأداء',
      );

      // Force update: current < minRequiredVersion (1.1.0 < 1.2.0)
      final forceResult = await service.checkUpdate(
        overrideCurrentVersion: '1.1.0',
        overrideConfig: config,
      );
      expect(forceResult.status, UpdateStatus.forceUpdate);
      expect(forceResult.isForceUpdate, isTrue);

      // Optional update: current >= minRequiredVersion but < latestVersion (1.2.0 < 1.3.0)
      final optionalResult = await service.checkUpdate(
        overrideCurrentVersion: '1.2.0',
        overrideConfig: config,
      );
      expect(optionalResult.status, UpdateStatus.optionalUpdate);
      expect(optionalResult.isOptionalUpdate, isTrue);

      // Up to date: current >= latestVersion (1.3.0 >= 1.3.0)
      final upToDateResult = await service.checkUpdate(
        overrideCurrentVersion: '1.3.0',
        overrideConfig: config,
      );
      expect(upToDateResult.status, UpdateStatus.upToDate);
      expect(upToDateResult.isUpToDate, isTrue);

      // Newer than latest (e.g. dev build 1.4.0)
      final newerResult = await service.checkUpdate(
        overrideCurrentVersion: '1.4.0',
        overrideConfig: config,
      );
      expect(newerResult.status, UpdateStatus.upToDate);
    });
  });
}
