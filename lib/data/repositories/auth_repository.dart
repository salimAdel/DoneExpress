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
    final token = res['token'] ?? '';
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

    _currentUser = await _enrichWithOpsProfile(_currentUser!);

    // Register FCM device token with backend and subscribe to role-based topics
    try {
      await NotificationService().registerTokenWithBackend(
        _authService.apiClient,
        role: _currentUser?.userType,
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
      _currentUser = await _enrichWithOpsProfile(user);

      // Ensure device token registered and topic subscriptions synced for active session
      try {
        await NotificationService().registerTokenWithBackend(
          _authService.apiClient,
          role: user.userType,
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
    try {
      final opsData = await _authService.getOpsProfile();
      if (opsData.isEmpty) return user;
      final role = opsData['role'] is String && (opsData['role'] as String).isNotEmpty
          ? opsData['role'] as String
          : user.role;
      final isHq = (opsData['is_hq'] ?? opsData['isHq']) == true;
      final permissions = OpsPermissions.fromJson(opsData['permissions']);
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
        role: role,
        isHq: isHq,
        permissions: permissions,
        activeBranch: activeBranch,
        allowedBranches: allowedBranches,
      );
    } catch (_) {
      return user;
    }
  }
}
