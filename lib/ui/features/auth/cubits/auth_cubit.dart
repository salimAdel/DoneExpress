import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/models/user_model.dart';
import '../../../../core/storage/local_storage.dart';

class AuthState {
  final UserModel? user;
  final bool isLoading;
  final String? errorMessage;

  const AuthState({
    this.user,
    this.isLoading = false,
    this.errorMessage,
  });

  bool get isAuthenticated => user != null && user!.id > 0;
  bool get isEmployee => user != null && user!.id > 0 && user!.isEmployee;
  bool get isCustomer => !isEmployee;
  String? get role => user?.role;
  bool get isHq => user?.isHq ?? false;
  OpsPermissions get permissions => user?.permissions ?? const OpsPermissions();

  AuthState copyWith({
    UserModel? user,
    bool clearUser = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository _authRepository;

  AuthCubit({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const AuthState());

  UserModel? get user => state.user;
  bool get isAuthenticated => state.isAuthenticated;
  bool get isEmployee => state.isEmployee;
  bool get isCustomer => state.isCustomer;
  String? get role => state.role;
  bool get isHq => state.isHq;
  OpsPermissions get permissions => state.permissions;
  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;

  Future<void> initialize() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final user = await _authRepository.loadSavedUser();
      if (user != null && user.id > 0) {
        emit(state.copyWith(user: user, isLoading: false, clearError: true));
      } else {
        emit(state.copyWith(clearUser: true, isLoading: false));
      }
    } catch (_) {
      emit(state.copyWith(clearUser: true, isLoading: false));
    }
  }

  Future<bool> login(String login, String password, [String? db]) async {
    if (state.isLoading) return false;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final user = await _authRepository.login(
        login: login.trim(),
        password: password.trim(),
        db: (db != null && db.trim().isNotEmpty) ? db.trim() : LocalStorage.defaultDb,
      );
      emit(state.copyWith(user: user, isLoading: false, clearError: true));
      return true;
    } catch (e) {
      emit(state.copyWith(clearUser: true, isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }

  Future<void> logout() async {
    emit(const AuthState());
    await _authRepository.logout();
  }
}

typedef AuthViewModel = AuthCubit;
