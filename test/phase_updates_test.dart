import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:done_express/core/network/api_client.dart';
import 'package:done_express/data/models/shipment_model.dart';
import 'package:done_express/data/models/trip_model.dart';
import 'package:done_express/data/models/user_model.dart';

void main() {
  group('Phase 1: Unified API Status Labels', () {
    test('Ops shipment prefers state_label from API', () {
      final s = ShipmentModel.fromJson({
        'id': 10,
        'name': 'DN00010',
        'tracking_number': 'DN00010',
        'state': 'created',
        'state_label': 'تم إنشاء الطلب',
        'customer_state': 'created',
        'customer_state_label': 'تم إنشاء الطلب',
        'delivery_method': 'pickup_point',
        'delivery_method_label': 'نقطة استلام',
      }, isOps: true);

      expect(s.status, 'created');
      expect(s.statusLabel, 'تم إنشاء الطلب');
      expect(s.customerStateLabel, 'تم إنشاء الطلب');
      expect(s.deliveryMethodLabel, 'نقطة استلام');
    });

    test('Store shipment prefers status_label and fallback for created is not قيد المعالجة', () {
      final sWithLabel = ShipmentModel.fromJson({
        'id': 11,
        'name': 'DN00011',
        'status': 'created',
        'status_label': 'Order Created',
      });
      expect(sWithLabel.statusLabel, 'Order Created');

      final sFallback = ShipmentModel.fromJson({
        'id': 12,
        'name': 'DN00012',
        'status': 'created',
      });
      expect(sFallback.statusLabel, isNot('قيد المعالجة'));
      expect(sFallback.statusLabel, 'تم إنشاء الطلب');
    });

    test('TripModel prefers API state_label when provided', () {
      final trip = TripModel.fromJson({
        'id': 1,
        'name': 'TRIP-001',
        'state': 'departed',
        'state_label': 'قيد النقل إلى الفرع',
        'origin_branch': {'id': 1, 'name': 'شرورة'},
        'destination_branch': {'id': 2, 'name': 'المكلا'},
      });
      expect(trip.localizedStateLabel(true), 'قيد النقل إلى الفرع');
    });
  });

  group('Phase 2: Operations Permissions & 403 Handling', () {
    test('UserModel enforces independent can_receive and trip permissions', () {
      final user = UserModel.fromJson({
        'id': 5,
        'name': 'Staff',
        'login': 'staff',
        'user_type': 'employee',
        'role': 'branch_user',
        'is_hq': false,
        'allowed_branches': [
          {'id': 2, 'name': 'المكلا', 'code': 'MK'}
        ],
        'permissions': {
          'can_receive': false,
          'can_deliver': true,
          'can_manage_shelves': true,
          'can_create_trip': false,
          'can_depart_arrive_trip': false,
          'can_deconsolidate': false,
          'can_close_trip': false,
          'can_view_all_branches': false,
        },
      });

      final createdShipment = ShipmentModel.fromJson({
        'id': 20,
        'name': 'DN00020',
        'state': 'created',
        'current_branch': {'id': 2, 'name': 'المكلا'},
      }, isOps: true);

      final warehouseShipment = ShipmentModel.fromJson({
        'id': 21,
        'name': 'DN00021',
        'state': 'warehouse',
        'current_branch': {'id': 2, 'name': 'المكلا'},
      }, isOps: true);

      expect(user.canReceiveShipment(createdShipment), isFalse);
      expect(user.canAccessTrips, isFalse);
      expect(user.canPrepareDeliveryForShipment(warehouseShipment), isTrue);
      expect(user.isBranchAuthorized(2), isTrue);
      expect(user.isBranchAuthorized(99), isFalse);
    });

    test('ApiClient maps HTTP 403 FORBIDDEN to clear Arabic permission error', () {
      final client = ApiClient();
      final res = http.Response(
        jsonEncode({'success': false, 'code': 'FORBIDDEN', 'message': 'Forbidden'}),
        403,
      );
      expect(
        () => client.handleResponse(res),
        throwsA(isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('ليس لديك صلاحية'),
        )),
      );
    });
  });

  group('Phase 3, 4, 5: Delivery Methods, Financials & Return Shipments', () {
    test('ShipmentModel parses shelf, 3PL, cod_fee, and return fields', () {
      final s = ShipmentModel.fromJson({
        'id': 108,
        'name': 'RET-2612-00108',
        'tracking_number': 'RET-2612-00108',
        'state': 'ready_for_pickup',
        'state_label': 'جاهزة للاستلام',
        'delivery_method': 'third_party',
        'delivery_method_label': 'شركة شحن خارجية',
        'shelf': {'id': 12, 'name': 'رف A1', 'shelf_number': 'A1', 'code': 'SH-A1'},
        'delivery_courier': {'id': 25, 'name': 'أحمد المندوب', 'phone': '771122334'},
        'third_party_partner': {'id': 40, 'name': 'شركة سمسا', 'phone': '92000'},
        'third_party_tracking_number': 'EXT-998877',
        'is_return': true,
        'return_type': 'customer_return',
        'return_reason': 'wrong_size',
        'return_pickup_method': 'drop_off',
        'original_shipment_id': 105,
        'original_shipment_name': 'DN000105',
        'financials': {
          'payment_method': 'cod',
          'package_value': 200.0,
          'shipping_fee': 25.0,
          'cod_fee': 5.0,
          'shipping_cost_payer': 'receiver',
          'cod_amount': 230.0,
          'currency': 'SAR',
        },
      }, isOps: true);

      expect(s.shelf?.id, 12);
      expect(s.shelf?.name, 'رف A1');
      expect(s.couriers?.deliveryCourier?.name, 'أحمد المندوب');
      expect(s.thirdPartyPartner?.name, 'شركة سمسا');
      expect(s.thirdPartyTrackingNumber, 'EXT-998877');
      expect(s.financials?.paymentMethod, 'cod');
      expect(s.financials?.codFee, 5.0);
      expect(s.financials?.codAmount, 230.0);
      expect(s.isReturn, isTrue);
      expect(s.returnType, 'customer_return');
      expect(s.returnReason, 'wrong_size');
      expect(s.returnReasonLabel, 'مقاس غير مناسب');
      expect(s.returnPickupMethod, 'drop_off');
      expect(s.originalShipmentId, 105);
      expect(s.originalShipmentName, 'DN000105');
    });

    test('TripLineModel detects return shipments by flag or RET- prefix', () {
      final line = TripLineModel.fromJson({
        'line_id': 1,
        'shipment_id': 108,
        'name': 'RET-2612-00108',
        'tracking_number': 'RET-2612-00108',
      });
      expect(line.isReturn, isTrue);
    });
  });

  group('Customer Shipment Editing (created state only)', () {
    test('ShipmentModel parses can_edit, merchant_tracking_number, and international_company', () {
      final editable = ShipmentModel.fromJson({
        'id': 201,
        'name': 'DN021201',
        'tracking_number': 'DN021201',
        'merchant_tracking_number': '',
        'has_merchant_tracking': false,
        'international_company': {'id': 15, 'name': 'SHEIN'},
        'can_edit': true,
        'is_import': true,
        'status': 'created',
        'internal_state': 'created',
      });

      expect(editable.canEdit, isTrue);
      expect(editable.hasMerchantTracking, isFalse);
      expect(editable.merchantTrackingNumber, isNull);
      expect(editable.internationalCompanyId, 15);
      expect(editable.internationalCompanyName, 'SHEIN');

      final locked = ShipmentModel.fromJson({
        'id': 202,
        'name': 'DN021202',
        'tracking_number': 'SF99887766',
        'merchant_tracking_number': 'SF99887766',
        'has_merchant_tracking': true,
        'can_edit': false,
        'is_import': true,
        'status': 'warehouse_received',
        'internal_state': 'warehouse',
      });

      expect(locked.canEdit, isFalse);
      expect(locked.hasMerchantTracking, isTrue);
      expect(locked.merchantTrackingNumber, 'SF99887766');
    });
  });

  group('Final Delivery OTP, Custody & Bank Transfer Models', () {
    test('ShipmentModel parses delivery_proof, delivery_collection, and 3PL OTP exemption', () {
      final thirdParty = ShipmentModel.fromJson({
        'id': 301,
        'name': 'DN021301',
        'state': 'ready_for_pickup',
        'delivery_method': 'third_party',
        'delivery_code_required': false,
      }, isOps: true);
      expect(thirdParty.deliveryCodeRequired, isFalse);

      final delivered = ShipmentModel.fromJson({
        'id': 302,
        'name': 'DN021302',
        'state': 'delivered',
        'delivery_method': 'pickup_point',
        'delivery_code_required': true,
        'delivery_code_sent': true,
        'has_delivery_photo': true,
        'delivery_proof': {
          'has_photo': true,
          'photo_url': '/api/v1/ops/shipments/302/delivery-photo',
          'delivered_at': '2026-12-26T18:00:00',
          'delivered_by': {'id': 8, 'name': 'أحمد الموظف'},
          'code_verified': true,
        },
        'delivery_collection': {
          'id': 55,
          'name': 'COL-2612-00055',
          'method': 'bank_transfer',
          'amount': 230.0,
          'currency': 'SAR',
          'state': 'pending_verification',
          'bank_name': 'مصرف الراجحي',
          'transfer_reference': 'TXN-8899',
          'was_bank_rejected': false,
        },
      }, isOps: true);

      expect(delivered.deliveryCodeRequired, isTrue);
      expect(delivered.deliveryCodeSent, isTrue);
      expect(delivered.hasDeliveryPhoto, isTrue);
      expect(delivered.deliveryProof?.photoUrl, '/api/v1/ops/shipments/302/delivery-photo');
      expect(delivered.deliveryProof?.deliveredBy, 'أحمد الموظف');
      expect(delivered.deliveryProof?.codeVerified, isTrue);
      expect(delivered.deliveryCollection?.method, 'bank_transfer');
      expect(delivered.deliveryCollection?.amount, 230.0);
      expect(delivered.deliveryCollection?.state, 'pending_verification');
      expect(delivered.deliveryCollection?.bankName, 'مصرف الراجحي');
      expect(delivered.deliveryCollection?.transferReference, 'TXN-8899');
    });
  });
}
