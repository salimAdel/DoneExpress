import '../services/auth_service.dart';
import '../models/branch_model.dart';
import '../models/user_model.dart';
import '../../core/storage/local_storage.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';

class AuthRepository {
  final AuthService _authService;
  AuthRepository({required AuthService authService}) : _authService = authService;

  UserModel? _currentUser;
  UserModel? get currentUser => _currentUser;

  Future<UserModel> login({
    required String login,
    required String password,
    String? db,
  }) async {
    final res = await _authService.login(login: login, password: password, db: db);
    final token = res['token']?.toString().trim() ?? '';
    if (token.isEmpty) {
      throw ApiException('Authentication failed: missing token');
    }
    await LocalStorage.saveToken(token);

    if (res['user'] != null) {
      final userMap = Map<String, dynamic>.from(res['user']);
      if (res['partner'] != null) {
        userMap['partner'] = res['partner'];
      }
      _currentUser = UserModel.fromJson(userMap);
    } else {
      _currentUser = await _authService.getProfile();
    }

    if (_currentUser!.isEmployee) {
      _currentUser = await _enrichWithOpsProfile(_currentUser!);
    }

    // Register FCM device token with backend and subscribe to role-based topics
    try {
      await NotificationService().registerTokenWithBackend(
        _authService.apiClient,
        role: _currentUser?.isCourier == true ? 'courier' : _currentUser?.userType,
      );
    } catch (_) {}

    return _currentUser!;
  }

  Future<Map<String, dynamic>> requestSignupOtp({
    required String name,
    required String phone,
  }) {
    return _authService.requestSignupOtp(name: name, phone: phone);
  }

  Future<String> verifySignupOtp({
    required String phone,
    required String otp,
  }) async {
    final res = await _authService.verifySignupOtp(phone: phone, otp: otp);
    final token = res['verification_token']?.toString().trim() ?? '';
    if (token.isEmpty) {
      throw ApiException('Verification failed: missing verification token');
    }
    return token;
  }

  Future<UserModel> completeSignup({
    required String name,
    required String phone,
    required String verificationToken,
    required String password,
  }) async {
    final res = await _authService.completeSignup(
      name: name,
      phone: phone,
      verificationToken: verificationToken,
      password: password,
    );
    final token = res['token']?.toString().trim() ?? '';
    if (token.isEmpty) {
      throw ApiException('Registration failed: missing token');
    }
    await LocalStorage.saveToken(token);

    if (res['user'] is Map) {
      final userMap = Map<String, dynamic>.from(res['user']);
      if (res['partner'] != null) {
        userMap['partner'] = res['partner'];
      }
      _currentUser = UserModel.fromJson(userMap);
    } else {
      _currentUser = await _authService.getProfile();
    }

    try {
      await NotificationService().registerTokenWithBackend(
        _authService.apiClient,
        role: _currentUser?.userType ?? 'customer',
      );
    } catch (_) {}

    return _currentUser!;
  }

  Future<UserModel?> loadSavedUser() async {
    final token = await LocalStorage.getToken();
    if (token == null || token.isEmpty) return null;

    try {
      final user = await _authService.getProfile();
      if (user.id <= 0) {
        await LocalStorage.clearAuth();
        _currentUser = null;
        return null;
      }
      _currentUser = user.isEmployee
          ? await _enrichWithOpsProfile(user)
          : user;

      // Ensure device token registered and topic subscriptions synced for active session
      try {
        await NotificationService().registerTokenWithBackend(
          _authService.apiClient,
          role: _currentUser?.isCourier == true ? 'courier' : _currentUser?.userType,
        );
      } catch (_) {}

      return _currentUser;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await LocalStorage.clearAuth();
        _currentUser = null;
        return null;
      }
      // Keep session token on server errors (e.g. 500, 502, 503)
      return null;
    } catch (_) {
      // Do not clear credentials on network/timeout errors; keep saved token for reconnect
      return null;
    }
  }

  Future<void> logout() async {
    try {
      await NotificationService().unregisterToken(_authService.apiClient);
    } catch (_) {
      // Ignore errors when unregistering push notifications
    }
    try {
      await _authService.logout();
    } catch (_) {
      // Ignore network errors when notifying server
    } finally {
      _currentUser = null;
      await LocalStorage.clearAuth();
    }
  }

  Future<UserModel> _enrichWithOpsProfile(UserModel user) async {
    if (!user.isEmployee) return user;
    try {
      final opsData = await _authService.getOpsProfile();
      if (opsData.isEmpty) return user;
      final role = opsData['role'] is String && (opsData['role'] as String).isNotEmpty
          ? opsData['role'] as String
          : user.role;
      final opsUserType = opsData['user_type'] is String &&
              (opsData['user_type'] as String).isNotEmpty
          ? (opsData['user_type'] as String).toLowerCase()
          : user.userType;
      final isHq = (opsData['is_hq'] ?? opsData['isHq']) == true;
      final isCourierFlag =
          (opsData['is_courier_only'] ?? opsData['isCourierOnly'] ?? opsData['is_courier'] ?? opsData['isCourier']) == true ||
          role?.toLowerCase() == 'courier' ||
          opsUserType == 'courier';
      final canActAsCourierFlag =
          (opsData['can_act_as_courier'] ?? opsData['canActAsCourier']) == true ||
          isCourierFlag;
      final courierPaymentType =
          opsData['courier_payment_type'] is String &&
                  (opsData['courier_payment_type'] as String).isNotEmpty
              ? opsData['courier_payment_type'] as String
              : user.courierPaymentType;
      final rawPickupPoint = opsData['pickup_point'] ?? opsData['pickupPoint'];
      final pickupPoint = rawPickupPoint is Map
          ? Map<String, dynamic>.from(rawPickupPoint)
          : user.pickupPoint;
      final permissions = opsData['permissions'] is Map
          ? OpsPermissions.fromJson(opsData['permissions'])
          : user.permissions;
      final rawActiveBranch = opsData['active_branch'] ?? opsData['activeBranch'];
      final activeBranch = rawActiveBranch is Map
          ? BranchModel.fromJson(Map<String, dynamic>.from(rawActiveBranch))
          : user.activeBranch;
      final rawAllowedBranches =
          opsData['allowed_branches'] ?? opsData['allowedBranches'];
      final allowedBranches = rawAllowedBranches is List
          ? rawAllowedBranches
              .whereType<Map>()
              .map((b) => BranchModel.fromJson(Map<String, dynamic>.from(b)))
              .toList()
          : user.allowedBranches;
      return user.copyWith(
        userType: opsUserType,
        role: role,
        isHq: isHq,
        isCourierFlag: isCourierFlag,
        canActAsCourierFlag: canActAsCourierFlag,
        courierPaymentType: courierPaymentType,
        pickupPoint: pickupPoint,
        permissions: permissions,
        activeBranch: activeBranch,
        allowedBranches: allowedBranches,
      );
    } catch (_) {
      return user;
    }
  }
}
