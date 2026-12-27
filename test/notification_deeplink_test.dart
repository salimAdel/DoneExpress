import 'package:flutter_test/flutter_test.dart';
import 'package:done_express/core/services/notification_service.dart';

void main() {
  group('NotificationService deep-link payload resolution', () {
    test('extractPayloadFromData prioritizes route, then shipment_name, then tracking_number', () {
      expect(
        NotificationService.extractPayloadFromData({
          'type': 'missing_tracking_reminder',
          'shipment_id': '42',
          'shipment_name': 'DN021028',
          'tracking_number': 'DN021028',
          'route': '/shipment-details/DN021028',
        }),
        '/shipment-details/DN021028',
      );

      expect(
        NotificationService.extractPayloadFromData({
          'shipment_id': '42',
          'shipment_name': 'DN021029',
        }),
        '/shipment-details/DN021029',
      );

      expect(
        NotificationService.extractPayloadFromData({
          'shipment_id': '42',
          'tracking_number': 'DN021030',
        }),
        '/shipment-details/DN021030',
      );

      expect(
        NotificationService.extractPayloadFromData({'shipment_id': '99'}),
        '/shipment-details/99',
      );

      expect(NotificationService.extractPayloadFromData({}), isNull);
    });

    test('resolveTargetRoute normalizes shipment routes and blocks disallowed paths', () {
      expect(
        NotificationService.resolveTargetRoute('DN021028'),
        '/shipment-details/DN021028',
      );
      expect(
        NotificationService.resolveTargetRoute('/shipment-details/DN021028'),
        '/shipment-details/DN021028',
      );
      expect(
        NotificationService.resolveTargetRoute('/shipments/DN021028'),
        '/shipment-details/DN021028',
      );
      expect(
        NotificationService.resolveTargetRoute('/shipments/import'),
        '/shipments/import',
      );
      expect(
        NotificationService.resolveTargetRoute('/shipments/consolidate'),
        '/shipments/consolidate',
      );
      expect(
        NotificationService.resolveTargetRoute('/dashboard'),
        '/dashboard',
      );
      expect(
        NotificationService.resolveTargetRoute('//evil.com/phish'),
        isNull,
      );
      expect(
        NotificationService.resolveTargetRoute('/shipments/../admin'),
        isNull,
      );
      expect(
        NotificationService.resolveTargetRoute('/unknown-route'),
        isNull,
      );
    });

    test('isPushRoute distinguishes detail routes from shell root tabs', () {
      expect(NotificationService.isPushRoute('/shipment-details/DN021028'), isTrue);
      expect(NotificationService.isPushRoute('/ops/trips/15'), isTrue);
      expect(NotificationService.isPushRoute('/dashboard'), isFalse);
      expect(NotificationService.isPushRoute('/shipments'), isFalse);
      expect(NotificationService.isPushRoute('/ops/hub'), isFalse);
    });
  });
}
