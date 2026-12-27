import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/local_storage.dart';
import '../models/user_model.dart';

class AuthService {
  final ApiClient _apiClient;
  AuthService({required ApiClient apiClient}) : _apiClient = apiClient;

  ApiClient get apiClient => _apiClient;

  Future<Map<String, dynamic>> login({
    required String login,
    required String password,
    String? db,
  }) async {
    final body = <String, dynamic>{
      'login': login,
      'password': password,
      'device_name': 'DoneExpress Flutter App',
    };
    if (db != null && db.trim().isNotEmpty) {
      body['db'] = db.trim();
    }
    final response = await _apiClient.post('/api/v1/auth/login', body);
    final map = response as Map<String, dynamic>;
    final token = map['token']?.toString().trim() ?? '';
    if (token.isEmpty) {
      throw ApiException('Authentication failed: missing token');
    }

    return map;
  }

  Future<UserModel> getProfile() async {
    final response = await _apiClient.get('/api/v1/auth/me');
    return UserModel.fromJson(response);
  }

  Future<Map<String, dynamic>> getOpsProfile() async {
    final response = await _apiClient.get('/api/v1/ops/profile');
    if (response is Map) {
      final map = Map<String, dynamic>.from(response);
      if (map['data'] is Map) {
        return Map<String, dynamic>.from(map['data']);
      }
      return map;
    }
    return {};
  }

  Future<Map<String, dynamic>> requestSignupOtp({
    required String name,
    required String phone,
  }) async {
    final response = await _apiClient.post('/api/v1/auth/signup/request-otp', {
      'name': name.trim(),
      'phone': phone.trim(),
    });
    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }
    return {};
  }

  Future<Map<String, dynamic>> verifySignupOtp({
    required String phone,
    required String otp,
  }) async {
    final response = await _apiClient.post('/api/v1/auth/signup/verify-otp', {
      'phone': phone.trim(),
      'otp': otp.trim(),
    });
    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }
    return {};
  }

  Future<Map<String, dynamic>> completeSignup({
    required String name,
    required String phone,
    required String verificationToken,
    required String password,
  }) async {
    final response = await _apiClient.post('/api/v1/auth/signup/complete', {
      'name': name.trim(),
      'phone': phone.trim(),
      'verification_token': verificationToken.trim(),
      'password': password,
      'device_name': 'DoneExpress Flutter App',
    });
    final map = response is Map ? Map<String, dynamic>.from(response) : <String, dynamic>{};
    final token = map['token']?.toString().trim() ?? '';
    if (token.isEmpty) {
      throw ApiException('Registration failed: missing token');
    }
    return map;
  }

  Future<void> logout() async {
    try {
      await NotificationService().unregisterToken(_apiClient);
    } catch (_) {}
    try {
      await _apiClient
          .post('/api/v1/auth/logout', {})
          .timeout(const Duration(milliseconds: 1500));
    } catch (_) {}
    await LocalStorage.clearAuth();
  }
}
