import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive/hive.dart';

import 'package:done_express/core/network/api_client.dart';
import 'package:done_express/core/storage/local_storage.dart';
import 'package:done_express/core/storage/local_cache_service.dart';
import 'package:done_express/data/models/user_model.dart';
import 'package:done_express/data/models/shipment_model.dart';
import 'package:done_express/data/models/trip_model.dart';
import 'package:done_express/data/models/dashboard_summary_model.dart';
import 'package:done_express/data/models/branch_model.dart';
import 'package:done_express/data/services/auth_service.dart';
import 'package:done_express/data/services/shipping_service.dart';
import 'package:done_express/data/services/metadata_service.dart';
import 'package:done_express/data/services/operations_service.dart';
import 'package:done_express/data/repositories/auth_repository.dart';
import 'package:done_express/data/repositories/shipping_repository.dart';
import 'package:done_express/data/repositories/metadata_repository.dart';
import 'package:done_express/data/repositories/operations_repository.dart';
import 'package:done_express/ui/features/auth/cubits/auth_cubit.dart';
import 'package:done_express/ui/features/dashboard/cubits/dashboard_cubit.dart';
import 'package:done_express/ui/features/shipments/cubits/shipments_cubit.dart';
import 'package:done_express/ui/features/new_shipment/cubits/new_shipment_cubit.dart';
import 'package:done_express/ui/features/tracking/cubits/tracking_cubit.dart';
import 'package:done_express/ui/features/calculator/cubits/calculator_cubit.dart';
import 'package:done_express/ui/features/contract/cubits/contract_cubit.dart';
import 'package:done_express/ui/features/addresses/cubits/addresses_cubit.dart';
import 'package:done_express/ui/features/settings/cubits/settings_cubit.dart';
import 'package:done_express/ui/features/operations/cubits/receiving_cubit.dart';
import 'package:done_express/ui/features/operations/cubits/trips_cubit.dart';
import 'package:done_express/ui/features/operations/cubits/lookup_cubit.dart';
import 'package:done_express/ui/features/operations/cubits/delivery_cubit.dart';
import 'package:done_express/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('DoneExpressApp smoke test initializes and displays UI with Cubits', (WidgetTester tester) async {
    final apiClient = ApiClient();
    final authService = AuthService(apiClient: apiClient);
    final shippingService = ShippingService(apiClient: apiClient);
    final metadataService = MetadataService(apiClient: apiClient);
    final operationsService = OperationsService(apiClient: apiClient);

    final authRepo = AuthRepository(authService: authService);
    final shippingRepo = ShippingRepository(shippingService: shippingService);
    final metadataRepo = MetadataRepository(metadataService: metadataService);
    final operationsRepo = OperationsRepository(service: operationsService);

    final authCubit = AuthCubit(authRepository: authRepo);
    final settingsCubit = SettingsCubit();

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: authRepo),
          RepositoryProvider.value(value: shippingRepo),
          RepositoryProvider.value(value: metadataRepo),
          RepositoryProvider.value(value: operationsRepo),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: authCubit),
            BlocProvider.value(value: settingsCubit),
            BlocProvider(
              create: (_) => DashboardCubit(shippingRepository: shippingRepo),
            ),
            BlocProvider(
              create: (_) => ShipmentsCubit(shippingRepository: shippingRepo),
            ),
            BlocProvider(
              create: (_) => NewShipmentCubit(
                shippingRepository: shippingRepo,
                metadataRepository: metadataRepo,
              ),
            ),
            BlocProvider(
              create: (_) => TrackingCubit(shippingRepository: shippingRepo),
            ),
            BlocProvider(
              create: (_) => CalculatorCubit(
                shippingRepository: shippingRepo,
                metadataRepository: metadataRepo,
              ),
            ),
            BlocProvider(
              create: (_) => ContractCubit(metadataRepository: metadataRepo),
            ),
            BlocProvider(
              create: (_) => AddressesCubit(metadataRepository: metadataRepo),
            ),
            BlocProvider(
              create: (_) => ReceivingCubit(repository: operationsRepo),
            ),
            BlocProvider(
              create: (_) => TripsCubit(repository: operationsRepo),
            ),
            BlocProvider(
              create: (_) => LookupCubit(repository: operationsRepo),
            ),
            BlocProvider(
              create: (_) => DeliveryCubit(repository: operationsRepo),
            ),
          ],
          child: const DoneExpressApp(),
        ),
      ),
    );

    await tester.pump();
    expect(find.byType(DoneExpressApp), findsOneWidget);
  });

  test('UserModel safely parses employee payload with boolean false fields', () {
    final payload = {
      'id': 2,
      'name': 'Administrator',
      'login': 'admin',
      'email': 'admin@example.com',
      'lang': 'ar_001',
      'tz': 'Asia/Riyadh',
      'user_type': 'employee',
      'partner': {
        'id': 3,
        'name': 'Administrator',
        'phone': false,
        'email': 'admin@example.com',
        'user_type': 'employee',
        'is_shipping_customer': false,
        'branch_id': null,
        'branch_name': null,
      },
    };

    final user = UserModel.fromJson(payload);
    expect(user.id, 2);
    expect(user.isEmployee, isTrue);
    expect(user.partner?.phone, isNull);
    expect(user.partner?.branchName, isNull);
  });

  test('UserModel parses nested auth/me user structure correctly and marks employee', () {
    final mePayload = {
      'user': {
        'id': 5,
        'name': 'Mandoob Salim',
        'login': 'mandoob',
        'user_type': 'courier',
      },
      'partner': {
        'id': 8,
        'name': 'Mandoob Salim',
        'branch_id': 1,
        'branch_name': 'الفرع الرئيسي',
      },
    };

    final user = UserModel.fromJson(mePayload);
    expect(user.id, 5);
    expect(user.name, 'Mandoob Salim');
    expect(user.isEmployee, isTrue);
    expect(user.partner?.branchName, 'الفرع الرئيسي');

    const authState = AuthState();
    expect(authState.isAuthenticated, isFalse);

    final invalidUser = UserModel.fromJson({});
    expect(invalidUser.id, 0);
    final invalidState = AuthState(user: invalidUser);
    expect(invalidState.isAuthenticated, isFalse);

    final validState = AuthState(user: user);
    expect(validState.isAuthenticated, isTrue);
    expect(validState.isEmployee, isTrue);
  });

  test('ShipmentModel and TripModel safely parse boolean false fields from Odoo', () {
    final shipmentPayload = {
      'id': 101,
      'name': 'SH/2026/001',
      'weight': false,
      'pieces_count': false,
      'shipping_fee': false,
      'cod_amount': false,
      'total_price': false,
      'package': {
        'weight': false,
        'pieces_count': false,
        'volume': false,
        'volumetric_weight': false,
      },
      'financials': {
        'package_value': false,
        'shipping_fee': false,
        'cod_amount': false,
        'total_price': false,
      },
    };

    final shipment = ShipmentModel.fromJson(shipmentPayload);
    expect(shipment.id, 101);
    expect(shipment.weight, 1.0);
    expect(shipment.piecesCount, 1);
    expect(shipment.financials?.shippingFee, 0.0);
    expect(shipment.financials?.codAmount, 0.0);

    final tripPayload = {
      'id': 202,
      'state': 'draft',
      'origin_branch_id': false,
      'destination_branch_id': false,
      'shipment_count': false,
      'total_pieces': false,
      'received_count': false,
      'remaining_count': false,
      'lines': [
        {
          'line_id': 1,
          'shipment_id': 101,
          'weight': false,
          'pieces_count': false,
        }
      ],
    };

    final trip = TripModel.fromJson(tripPayload);
    expect(trip.id, 202);
    expect(trip.totalPieces, 0);
    expect(trip.lines.first.weight, 0.0);
    expect(trip.lines.first.piecesCount, 1);
  });

  test('AuthRepository does not clear local token on network error', () async {
    await LocalStorage.saveToken('valid-persisted-token');

    final mockClient = ApiClient();
    final authService = AuthService(apiClient: mockClient);
    final authRepo = AuthRepository(authService: authService);

    final user = await authRepo.loadSavedUser();
    expect(user, isNull);

    final savedToken = await LocalStorage.getToken();
    expect(savedToken, 'valid-persisted-token');
  });

  test('LocalCacheService caches and retrieves shipments, dashboard, and branches offline', () async {
    final tempDir = await Directory.systemTemp.createTemp('hive_test_');
    try {
      Hive.init(tempDir.path);
      await Hive.openBox<String>(LocalCacheService.shipmentsBoxName);
      await Hive.openBox<String>(LocalCacheService.dashboardBoxName);
      await Hive.openBox<String>(LocalCacheService.metadataBoxName);

      final shipment = ShipmentModel(
        id: 1,
        name: 'SH/001',
        trackingNumber: 'TRK001',
        status: 'in_transit',
        statusLabel: 'في الطريق',
      );
      await LocalCacheService.cacheShipments([shipment]);
      final cachedShipments = LocalCacheService.getCachedShipments();
      expect(cachedShipments.length, 1);
      expect(cachedShipments.first.trackingNumber, 'TRK001');

      final dashboard = DashboardSummaryModel(
        metrics: DashboardMetricsModel(totalShipments: 10, totalCodCollected: 500.0),
        recentShipments: [shipment],
      );
      await LocalCacheService.cacheDashboardSummary(dashboard);
      final cachedDashboard = LocalCacheService.getCachedDashboardSummary();
      expect(cachedDashboard?.metrics.totalShipments, 10);
      expect(cachedDashboard?.metrics.totalCodCollected, 500.0);

      final branch = BranchModel(id: 1, name: 'الفرع الرئيسي', code: 'MAIN');
      final allowed = AllowedBranchesModel(allowedDestinations: [branch]);
      await LocalCacheService.cacheAllowedBranches(allowed);
      final cachedAllowed = LocalCacheService.getCachedAllowedBranches();
      expect(cachedAllowed?.allowedDestinations.length, 1);
      expect(cachedAllowed?.allowedDestinations.first.name, 'الفرع الرئيسي');
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('ShipmentModel correctly parses pickup proof photo and generates endpoint fallback', () {
    final payloadWithProof = {
      'id': 5,
      'name': 'SHP-2611-00005',
      'tracking_number': 'TRK-555',
      'has_pickup_photo': true,
      'pickup_proof': {
        'has_photo': true,
        'photo_url': '/api/v1/ops/shipments/5/pickup-photo',
        'pickup_datetime': '2026-11-28T19:21:45',
        'pickup_courier': {'id': 12, 'name': 'علي السالم'},
      },
    };

    final shipment = ShipmentModel.fromJson(payloadWithProof);
    expect(shipment.hasPickupPhoto, true);
    expect(shipment.pickupProof, isNotNull);
    expect(shipment.pickupProof!.hasPhoto, true);
    expect(shipment.pickupProof!.photoUrl, '/api/v1/ops/shipments/5/pickup-photo');
    expect(shipment.pickupProof!.pickupCourier, 'علي السالم');

    // Test fallback when pickup_proof is null but has_pickup_photo is true
    final payloadFallback = {
      'id': 7,
      'name': 'SHP-2611-00007',
      'has_pickup_photo': true,
    };
    final opsShipmentFallback = ShipmentModel.fromJson(payloadFallback, isOps: true);
    expect(opsShipmentFallback.hasPickupPhoto, true);
    expect(opsShipmentFallback.pickupProof?.photoUrl, '/api/v1/ops/shipments/7/pickup-photo');

    final storeShipmentFallback = ShipmentModel.fromJson(payloadFallback, isOps: false);
    expect(storeShipmentFallback.hasPickupPhoto, true);
    expect(storeShipmentFallback.pickupProof?.photoUrl, '/api/v1/store/shipments/SHP-2611-00007/pickup-photo');
  });

  test('ShipmentModel safely handles Odoo boolean false in nested string fields', () {
    final payloadWithNestedBooleans = {
      'id': 88,
      'name': 'DN021088',
      'tracking_number': false,
      'status': false,
      'state': 'warehouse',
      'origin_branch': {'id': 1, 'name': 'شرورة', 'code': false},
      'destination_branch': {'id': 2, 'name': 'تريم', 'code': false},
      'current_branch': {'id': 1, 'name': 'شرورة', 'code': false},
      'couriers': {
        'pickup_courier': {'id': 5, 'name': 'مندوب 1', 'phone': false},
        'delivery_courier': {'id': 6, 'name': 'مندوب 2', 'phone': false},
      },
      'package': {
        'package_type_id': false,
        'package_type_name': false,
        'pieces_count': 1,
        'weight': 0.0,
        'content_description': false,
      },
      'handling_alerts': [
        {'id': 1, 'name': 'قابل للكسر', 'code': false},
      ],
    };

    final s = ShipmentModel.fromJson(payloadWithNestedBooleans);
    expect(s.displayWaybill, 'DN021088');
    expect(s.status, 'warehouse');
    expect(s.originBranch?.code, '');
    expect(s.couriers?.deliveryCourier?.phone, '');
    expect(s.package?.packageTypeName, '');
    expect(s.package?.contentDescription, isNull);
    expect(s.handlingAlerts.first.code, '');
  });
}
