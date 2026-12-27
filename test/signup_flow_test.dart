import 'package:flutter_test/flutter_test.dart';
import 'package:done_express/data/models/user_model.dart';
import 'package:done_express/data/repositories/auth_repository.dart';
import 'package:done_express/data/services/auth_service.dart';
import 'package:done_express/core/network/api_client.dart';
import 'package:done_express/ui/features/auth/cubits/signup_cubit.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(authService: AuthService(apiClient: ApiClient()));

  bool failRequest = false;
  bool failVerify = false;
  bool failComplete = false;

  @override
  Future<Map<String, dynamic>> requestSignupOtp({
    required String name,
    required String phone,
  }) async {
    if (failRequest) throw Exception('Phone already registered');
    return {
      'phone': phone.replaceAll(RegExp(r'\D'), ''),
      'expires_in_seconds': 300,
      'resend_after_seconds': 60,
    };
  }

  @override
  Future<String> verifySignupOtp({
    required String phone,
    required String otp,
  }) async {
    if (failVerify || otp != '123456') throw Exception('Invalid OTP');
    return 'verif_tok_abc123';
  }

  @override
  Future<UserModel> completeSignup({
    required String name,
    required String phone,
    required String verificationToken,
    required String password,
  }) async {
    if (failComplete || verificationToken != 'verif_tok_abc123') {
      throw Exception('Invalid verification token');
    }
    return UserModel(
      id: 99,
      name: name,
      login: phone,
      userType: 'customer',
      lang: 'ar',
    );
  }
}

void main() {
  group('SignupCubit 3-step OTP flow', () {
    test('completes full signup flow: requestOtp -> verifyOtp -> completeSignup', () async {
      final repo = _FakeAuthRepository();
      final cubit = SignupCubit(authRepository: repo);

      expect(cubit.state.step, 0);

      final requested = await cubit.requestOtp(name: 'سالم أحمد', phone: '771 234 567');
      expect(requested, isTrue);
      expect(cubit.state.step, 1);
      expect(cubit.state.phone, '771234567');
      expect(cubit.state.resendSeconds, 60);

      final badVerify = await cubit.verifyOtp('000000');
      expect(badVerify, isFalse);
      expect(cubit.state.step, 1);
      expect(cubit.state.errorMessage, contains('Invalid OTP'));

      final verified = await cubit.verifyOtp('123456');
      expect(verified, isTrue);
      expect(cubit.state.step, 2);
      expect(cubit.state.verificationToken, 'verif_tok_abc123');
      expect(cubit.state.resendSeconds, 0);

      final user = await cubit.completeSignup('secret123');
      expect(user, isNotNull);
      expect(user!.id, 99);
      expect(user.isCustomer, isTrue);
      expect(user.login, '771234567');

      await cubit.close();
    });

    test('surfaces requestOtp error without advancing step', () async {
      final repo = _FakeAuthRepository()..failRequest = true;
      final cubit = SignupCubit(authRepository: repo);

      final ok = await cubit.requestOtp(name: 'سالم', phone: '771234567');
      expect(ok, isFalse);
      expect(cubit.state.step, 0);
      expect(cubit.state.errorMessage, contains('Phone already registered'));

      await cubit.close();
    });
  });
}
