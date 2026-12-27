import 'package:flutter_test/flutter_test.dart';
import 'package:done_express/core/services/notification_service.dart';
import 'package:done_express/data/models/commission_model.dart';
import 'package:done_express/data/models/shipment_model.dart';
import 'package:done_express/data/models/user_model.dart';

void main() {
  group('Courier Mode models and role routing', () {
    test('UserModel parses courier ops profile, permissions, and homeRoute', () {
      final user = UserModel.fromJson({
        'id': 12,
        'name': 'أحمد المندوب',
        'login': 'ahmed_courier',
        'user_type': 'courier',
        'role': 'courier',
        'is_hq': false,
        'is_courier': true,
        'courier_payment_type': 'commission',
        'pickup_point': {'id': 3, 'name': 'نقطة شرورة', 'code': 'PP-SH'},
        'permissions': {
          'can_receive': true,
          'can_deliver': true,
          'can_report_failed_delivery': true,
          'can_view_custody': true,
          'can_view_commissions': true,
          'can_manage_shelves': false,
          'can_create_trip': false,
        },
        'active_branch': {'id': 2, 'name': 'شرورة', 'code': 'SH', 'city': 'شرورة'},
      });

      expect(user.isCourier, isTrue);
      expect(user.isEmployee, isTrue);
      expect(user.isBranchEmployee, isFalse);
      expect(user.isCustomer, isFalse);
      expect(user.homeRoute, '/courier/deliveries');
      expect(user.courierPaymentType, 'commission');
      expect(user.pickupPoint?['code'], 'PP-SH');
      expect(user.permissions.canReceive, isTrue);
      expect(user.permissions.canDeliver, isTrue);
      expect(user.permissions.canReportFailedDelivery, isTrue);
      expect(user.permissions.canViewCustody, isTrue);
      expect(user.permissions.canViewCommissions, isTrue);
      expect(user.permissions.canManageShelves, isFalse);
      expect(user.canAccessTrips, isFalse);

      final readyShipment = ShipmentModel.fromJson({
        'id': 10,
        'name': 'DN021099',
        'state': 'ready_for_pickup',
        'delivery_method': 'home_delivery',
        'current_branch': {'id': 2, 'name': 'شرورة', 'code': 'SH'},
      }, isOps: true);

      expect(user.canDeliverShipment(readyShipment), isTrue);
      expect(user.canReportFailedDeliveryForShipment(readyShipment), isTrue);
      expect(user.canPrepareDeliveryForShipment(readyShipment), isFalse);
    });

    test('UserModel distinguishes hybrid employee-courier from pure courier', () {
      final hybrid = UserModel.fromJson({
        'id': 20,
        'name': 'سالم موظف ومندوب',
        'login': 'salim_hybrid',
        'user_type': 'employee',
        'role': 'branch_user',
        'is_hq': false,
        'is_courier': false,
        'is_courier_only': false,
        'can_act_as_courier': true,
        'courier_payment_type': 'commission',
        'permissions': {
          'can_receive': true,
          'can_deliver': true,
          'can_report_failed_delivery': true,
          'can_view_custody': true,
          'can_view_commissions': true,
          'can_manage_shelves': true,
        },
        'active_branch': {'id': 2, 'name': 'شرورة', 'code': 'SH'},
      });

      expect(hybrid.isCourier, isFalse);
      expect(hybrid.isBranchEmployee, isTrue);
      expect(hybrid.canActAsCourier, isTrue);
      expect(hybrid.homeRoute, '/ops/hub');
      expect(hybrid.permissions.canManageShelves, isTrue);
      expect(hybrid.permissions.canViewCommissions, isTrue);

      final warehouseShipment = ShipmentModel.fromJson({
        'id': 11,
        'name': 'DN021100',
        'state': 'warehouse',
        'delivery_method': 'home_delivery',
        'current_branch': {'id': 2, 'name': 'شرورة', 'code': 'SH'},
        'shelf': {'id': 5, 'name': 'A-03', 'shelf_number': '03', 'code': 'SHF-A03'},
      }, isOps: true);

      expect(hybrid.canPrepareDeliveryForShipment(warehouseShipment), isTrue);
      expect(warehouseShipment.shelf?.name, 'A-03');
      expect(warehouseShipment.shelf?.code, 'SHF-A03');
    });

    test('DeliveryCollectionModel parses breakdown and resubmission flags', () {
      final col = DeliveryCollectionModel.fromJson({
        'id': 14,
        'name': 'COL-2612-00014',
        'method': 'bank_transfer',
        'amount': 125.0,
        'goods_cod_amount': 100.0,
        'receiver_fee_amount': 25.0,
        'currency': 'SAR',
        'state': 'in_custody',
        'bank_name': 'مصرف الراجحي',
        'transfer_reference': 'TRX-998877',
        'was_bank_rejected': true,
        'rejection_reason': 'الصورة غير واضحة',
        'resubmission_count': 1,
        'can_resubmit_receipt': true,
      });

      expect(col.id, 14);
      expect(col.amount, 125.0);
      expect(col.goodsCodAmount, 100.0);
      expect(col.receiverFeeAmount, 25.0);
      expect(col.wasBankRejected, isTrue);
      expect(col.rejectionReason, 'الصورة غير واضحة');
      expect(col.resubmissionCount, 1);
      expect(col.canResubmitReceipt, isTrue);
    });

    test('CourierCommissionsResponse parses summary, lines, and recent settlements', () {
      final res = CourierCommissionsResponse.fromJson({
        'partner_id': 45,
        'partner_name': 'أحمد المندوب',
        'courier_payment_type': 'commission',
        'currency': 'SAR',
        'summary': {
          'pending_total': 180.0,
          'pending_count': 12,
          'in_settlement_total': 0.0,
          'in_settlement_count': 0,
          'settled_total': 650.0,
          'settled_count': 43,
          'total_earned': 830.0,
          'open_cash_custody_total': 425.0,
          'open_cash_custody_count': 3,
        },
        'lines': [
          {
            'id': 91,
            'name': 'DN021015 - Home Delivery',
            'shipment_id': 310,
            'shipment_name': 'DN021015',
            'tracking_number': 'DN021015',
            'date': '2026-12-26',
            'operation_type': 'home_delivery',
            'operation_type_label': 'توصيل للمنزل',
            'delivery_method': 'home_delivery',
            'amount': 15.0,
            'currency': 'SAR',
            'state': 'pending',
            'state_label': 'معلق',
            'settlement_id': null,
            'settlement_name': '',
            'notes': '',
          }
        ],
        'recent_settlements': [
          {
            'id': 5,
            'name': 'SET/2026/00005',
            'date': '2026-12-20',
            'total_amount': 650.0,
            'shipment_count': 43,
            'state': 'confirmed',
            'payment_state': 'paid',
          }
        ],
      });

      expect(res.partnerId, 45);
      expect(res.summary.pendingTotal, 180.0);
      expect(res.summary.totalEarned, 830.0);
      expect(res.summary.openCashCustodyTotal, 425.0);
      expect(res.lines.length, 1);
      expect(res.lines.first.operationTypeLabel, 'توصيل للمنزل');
      expect(res.lines.first.amount, 15.0);
      expect(res.recentSettlements.length, 1);
      expect(res.recentSettlements.first.paymentState, 'paid');
    });

    test('NotificationService routes bank_receipt_rejected to custody resubmit flow', () {
      final payload = NotificationService.extractPayloadFromData({
        'type': 'bank_receipt_rejected',
        'collection_id': '14',
        'tracking_number': 'DN021015',
      });

      expect(payload, isNotNull);
      final uri = Uri.parse(payload!);
      expect(uri.path, '/ops/custody');
      expect(uri.queryParameters['collection_id'], '14');
      expect(uri.queryParameters['tracking'], 'DN021015');
      expect(uri.queryParameters['action'], 'resubmit');

      final resolved = NotificationService.resolveTargetRoute(payload);
      expect(resolved, payload);
      expect(NotificationService.isPushRoute(resolved!), isTrue);
      expect(NotificationService.isPushRoute('/courier/deliveries'), isFalse);
      expect(NotificationService.isPushRoute('/courier/finance'), isFalse);
    });
  });
}
