import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../localization/app_strings.dart';
import '../storage/local_storage.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiClient {
  Future<Map<String, String>> _buildHeaders({bool includeBranchHeader = false}) async {
    final token = await LocalStorage.getToken();
    final lang = await LocalStorage.getLang();
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Accept-Language': lang,
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
      headers['X-API-Key'] = token;
    }
    if (includeBranchHeader) {
      final activeBranchId = await LocalStorage.getActiveBranchId();
      if (activeBranchId != null && activeBranchId > 0) {
        headers['X-Branch-Id'] = activeBranchId.toString();
      }
    }
    return headers;
  }

  Uri _buildUri(String base, String endpoint) {
    var cleanBase = base.trim().replaceAll(RegExp(r'/+$'), '');
    if (!kDebugMode) {
      if (cleanBase.startsWith('http://')) {
        cleanBase = 'https://${cleanBase.substring(7)}';
      } else if (!cleanBase.startsWith('https://')) {
        cleanBase = 'https://$cleanBase';
      }
    } else if (!cleanBase.startsWith('http://') && !cleanBase.startsWith('https://')) {
      cleanBase = 'https://$cleanBase';
    }
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return Uri.parse('$cleanBase$cleanEndpoint');
  }

  Future<http.Response> _sendRequest(Future<http.Response> Function() requestFn) async {
    try {
      return await requestFn();
    } on SocketException {
      throw ApiException('تعذر الاتصال بالخادم. يرجى التحقق من اتصال الإنترنت.');
    } on TimeoutException {
      throw ApiException('تعذر الاتصال بالخادم. يرجى التحقق من اتصال الإنترنت.');
    } on http.ClientException {
      throw ApiException('تعذر الاتصال بالخادم. يرجى التحقق من اتصال الإنترنت.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('تعذر الاتصال بالخادم. يرجى التحقق من اتصال الإنترنت.');
    }
  }

  Future<dynamic> get(String endpoint, {Map<String, String>? queryParams, String? customBase}) async {
    final base = customBase ?? await LocalStorage.getBaseUrl();
    var uri = _buildUri(base, endpoint);
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }

    final isOpsEndpoint = endpoint.contains('/api/v1/ops/');
    final headers = await _buildHeaders(includeBranchHeader: isOpsEndpoint);
    final response = await _sendRequest(() => http.get(uri, headers: headers).timeout(const Duration(seconds: 25)));
    return _handleResponse(response);
  }

  Future<dynamic> post(String endpoint, dynamic body, {String? customBase}) async {
    final base = customBase ?? await LocalStorage.getBaseUrl();
    final uri = _buildUri(base, endpoint);
    final isOpsEndpoint = endpoint.contains('/api/v1/ops/');
    final headers = await _buildHeaders(includeBranchHeader: isOpsEndpoint);

    final response = await _sendRequest(() => http
        .post(uri, headers: headers, body: jsonEncode(body))
        .timeout(const Duration(seconds: 25)));
    return _handleResponse(response);
  }

  Future<dynamic> put(String endpoint, dynamic body, {String? customBase}) async {
    final base = customBase ?? await LocalStorage.getBaseUrl();
    final uri = _buildUri(base, endpoint);
    final isOpsEndpoint = endpoint.contains('/api/v1/ops/');
    final headers = await _buildHeaders(includeBranchHeader: isOpsEndpoint);

    final response = await _sendRequest(() => http
        .put(uri, headers: headers, body: jsonEncode(body))
        .timeout(const Duration(seconds: 25)));
    return _handleResponse(response);
  }

  Future<dynamic> delete(String endpoint, {String? customBase}) async {
    final base = customBase ?? await LocalStorage.getBaseUrl();
    final uri = _buildUri(base, endpoint);
    final isOpsEndpoint = endpoint.contains('/api/v1/ops/');
    final headers = await _buildHeaders(includeBranchHeader: isOpsEndpoint);

    final response = await _sendRequest(() => http.delete(uri, headers: headers).timeout(const Duration(seconds: 25)));
    return _handleResponse(response);
  }

  Future<Uint8List> getBytes(
    String endpoint, {
    Map<String, String>? queryParams,
    String? customBase,
    String accept = 'application/pdf, */*',
  }) async {
    final base = customBase ?? await LocalStorage.getBaseUrl();
    var uri = _buildUri(base, endpoint);
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }

    final isOpsEndpoint = endpoint.contains('/api/v1/ops/');
    final headers = await _buildHeaders(includeBranchHeader: isOpsEndpoint);
    headers['Accept'] = accept;
    final response = await _sendRequest(
      () => http.get(uri, headers: headers).timeout(const Duration(seconds: 45)),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final bytes = response.bodyBytes;
      final contentType = (response.headers['content-type'] ?? '').toLowerCase();
      if (bytes.isEmpty) {
        throw ApiException(
          AppStrings.t('ملف البوليصة فارغ من الخادم', 'Empty waybill file returned by server'),
          response.statusCode,
        );
      }
      if (contentType.contains('application/json')) {
        _handleResponse(response);
      }
      return bytes;
    }

    _handleResponse(response);
    throw ApiException('فشل تحميل الملف (${response.statusCode})', response.statusCode);
  }

  dynamic handleResponse(http.Response response) => _handleResponse(response);

  dynamic _handleResponse(http.Response response) {
    dynamic jsonBody;
    try {
      jsonBody = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      if (response.statusCode == 404) {
        throw ApiException('المسار غير موجود في الخادم (404)', 404);
      }
      if (response.statusCode == 401) {
        throw ApiException('جلسة الدخول منتهية، يرجى تسجيل الدخول', 401);
      }
      if (response.statusCode == 403) {
        throw ApiException(
          AppStrings.t('ليس لديك صلاحية لتنفيذ هذه العملية', 'You do not have permission to perform this operation'),
          403,
        );
      }
      throw ApiException('استجابة غير صالحة من الخادم (${response.statusCode})', response.statusCode);
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (jsonBody is Map<String, dynamic> && jsonBody.containsKey('success') && jsonBody['success'] == false) {
        final msg = jsonBody['message'] ?? jsonBody['details'] ?? 'حدث خطأ في الخادم';
        throw ApiException(msg.toString(), response.statusCode);
      }
      if (jsonBody is Map<String, dynamic> && jsonBody.containsKey('data')) {
        return jsonBody['data'];
      }
      return jsonBody;
    } else {
      if (response.statusCode == 403) {
        final code = (jsonBody is Map<String, dynamic>)
            ? (jsonBody['code'] ?? (jsonBody['error'] is Map ? jsonBody['error']['code'] : null))?.toString()
            : null;
        if (code == null || code.startsWith('FORBIDDEN')) {
          throw ApiException(
            AppStrings.t('ليس لديك صلاحية لتنفيذ هذه العملية', 'You do not have permission to perform this operation'),
            403,
          );
        }
      }
      String errorMsg = 'حدث خطأ (${response.statusCode})';
      if (jsonBody is Map<String, dynamic>) {
        if (jsonBody['error'] is Map) {
          final errMap = jsonBody['error'] as Map;
          errorMsg = errMap['data']?['message']?.toString() ??
              errMap['message']?.toString() ??
              'خطأ في خادم أودو';
        } else if (jsonBody['error'] != null) {
          errorMsg = jsonBody['error'].toString();
        } else if (jsonBody['message'] != null) {
          errorMsg = jsonBody['message'].toString();
        } else if (jsonBody['details'] != null) {
          errorMsg = jsonBody['details'].toString();
        }
      }
      throw ApiException(errorMsg, response.statusCode);
    }
  }
}

