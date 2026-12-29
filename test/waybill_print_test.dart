import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:done_express/core/network/api_client.dart';
import 'package:done_express/core/services/waybill_print_service.dart';

class _FakePdfApiClient extends ApiClient {
  String? lastEndpoint;
  Map<String, String>? lastQueryParams;
  Uint8List bytesToReturn;

  _FakePdfApiClient(this.bytesToReturn);

  @override
  Future<Uint8List> getBytes(
    String endpoint, {
    Map<String, String>? queryParams,
    String? customBase,
    String accept = 'application/pdf, */*',
  }) async {
    lastEndpoint = endpoint;
    lastQueryParams = queryParams;
    return bytesToReturn;
  }
}

void main() {
  group('WaybillPrintService.fetchWaybillPdf', () {
    final validPdfBytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34]);

    test('uses store label endpoint for customers with format=pdf', () async {
      final client = _FakePdfApiClient(validPdfBytes);
      final res = await WaybillPrintService.fetchWaybillPdf(
        apiClient: client,
        trackingOrName: 'DN021027',
        isEmployee: false,
      );
      expect(res, equals(validPdfBytes));
      expect(client.lastEndpoint, equals('/api/v1/store/shipments/DN021027/label'));
      expect(client.lastQueryParams, equals({'format': 'pdf'}));
    });

    test('uses ops label endpoint for employees/couriers with format=pdf', () async {
      final client = _FakePdfApiClient(validPdfBytes);
      final res = await WaybillPrintService.fetchWaybillPdf(
        apiClient: client,
        trackingOrName: 'DN021027',
        isEmployee: true,
      );
      expect(res, equals(validPdfBytes));
      expect(client.lastEndpoint, equals('/api/v1/ops/shipments/DN021027/label'));
      expect(client.lastQueryParams, equals({'format': 'pdf'}));
    });

    test('throws ApiException when server returns non-PDF payload (e.g. HTML)', () async {
      final htmlBytes = Uint8List.fromList('<html><body>not pdf</body></html>'.codeUnits);
      final client = _FakePdfApiClient(htmlBytes);
      expect(
        () => WaybillPrintService.fetchWaybillPdf(
          apiClient: client,
          trackingOrName: 'DN021027',
          isEmployee: true,
        ),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
