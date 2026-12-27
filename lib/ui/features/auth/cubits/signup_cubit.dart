import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/models/user_model.dart';
import '../../../../data/repositories/auth_repository.dart';

class SignupState {
  final int step; // 0: Info, 1: OTP, 2: Password
  final String name;
  final String phone;
  final String verificationToken;
  final int resendSeconds;
  final bool isLoading;
  final String? errorMessage;

  const SignupState({
    this.step = 0,
    this.name = '',
    this.phone = '',
    this.verificationToken = '',
    this.resendSeconds = 0,
    this.isLoading = false,
    this.errorMessage,
  });

  SignupState copyWith({
    int? step,
    String? name,
    String? phone,
    String? verificationToken,
    int? resendSeconds,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SignupState(
      step: step ?? this.step,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      verificationToken: verificationToken ?? this.verificationToken,
      resendSeconds: resendSeconds ?? this.resendSeconds,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SignupCubit extends Cubit<SignupState> {
  final AuthRepository _authRepository;
  Timer? _resendTimer;

  SignupCubit({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const SignupState());

  void clearError() {
    if (state.errorMessage != null) {
      emit(state.copyWith(clearError: true));
    }
  }

  void goToStep(int step) {
    emit(state.copyWith(step: step, clearError: true));
  }

  void _startResendTimer(int seconds) {
    _resendTimer?.cancel();
    if (seconds <= 0) {
      emit(state.copyWith(resendSeconds: 0));
      return;
    }
    emit(state.copyWith(resendSeconds: seconds));
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (isClosed) {
        timer.cancel();
        return;
      }
      final next = state.resendSeconds - 1;
      if (next <= 0) {
        timer.cancel();
        emit(state.copyWith(resendSeconds: 0));
      } else {
        emit(state.copyWith(resendSeconds: next));
      }
    });
  }

  Future<bool> requestOtp({
    required String name,
    required String phone,
  }) async {
    if (state.isLoading) return false;
    final cleanName = name.trim();
    final cleanPhone = phone.trim();
    emit(state.copyWith(
      isLoading: true,
      clearError: true,
      name: cleanName,
      phone: cleanPhone,
    ));
    try {
      final res = await _authRepository.requestSignupOtp(
        name: cleanName,
        phone: cleanPhone,
      );
      final normalizedPhone = res['phone']?.toString().trim();
      final resendAfter = res['resend_after_seconds'] is int
          ? res['resend_after_seconds'] as int
          : int.tryParse(res['resend_after_seconds']?.toString() ?? '') ?? 60;
      emit(state.copyWith(
        step: 1,
        phone: (normalizedPhone != null && normalizedPhone.isNotEmpty) ? normalizedPhone : cleanPhone,
        isLoading: false,
        clearError: true,
      ));
      _startResendTimer(resendAfter);
      return true;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> resendOtp() async {
    if (state.isLoading || state.resendSeconds > 0) return false;
    return requestOtp(name: state.name, phone: state.phone);
  }

  Future<bool> verifyOtp(String otp) async {
    if (state.isLoading) return false;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final verificationToken = await _authRepository.verifySignupOtp(
        phone: state.phone,
        otp: otp.trim(),
      );
      _resendTimer?.cancel();
      emit(state.copyWith(
        step: 2,
        verificationToken: verificationToken,
        resendSeconds: 0,
        isLoading: false,
        clearError: true,
      ));
      return true;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }

  Future<UserModel?> completeSignup(String password) async {
    if (state.isLoading) return null;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final user = await _authRepository.completeSignup(
        name: state.name,
        phone: state.phone,
        verificationToken: state.verificationToken,
        password: password,
      );
      emit(state.copyWith(isLoading: false, clearError: true));
      return user;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return null;
    }
  }

  @override
  Future<void> close() {
    _resendTimer?.cancel();
    return super.close();
  }
}
