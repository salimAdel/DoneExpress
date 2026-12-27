import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/repositories/auth_repository.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/inline_error_banner.dart';
import '../cubits/auth_cubit.dart';
import '../cubits/signup_cubit.dart';
import '../../settings/cubits/settings_cubit.dart';

class SignupView extends StatelessWidget {
  const SignupView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => SignupCubit(authRepository: ctx.read<AuthRepository>()),
      child: const _SignupBody(),
    );
  }
}

class _SignupBody extends StatefulWidget {
  const _SignupBody();

  @override
  State<_SignupBody> createState() => _SignupBodyState();
}

class _SignupBodyState extends State<_SignupBody> {
  final _step1Key = GlobalKey<FormState>();
  final _step3Key = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _otpCode => _otpControllers.map((c) => c.text.trim()).join();

  void _clearOtpBoxes() {
    for (final c in _otpControllers) {
      c.clear();
    }
  }

  void _handleOtpChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      for (int i = 0; i < 6; i++) {
        _otpControllers[i].text = i < digits.length ? digits[i] : '';
      }
      final nextIdx = digits.length >= 6 ? 5 : digits.length;
      _otpFocusNodes[nextIdx].requestFocus();
      if (digits.length == 6) {
        _submitOtp();
      }
      return;
    }

    if (digits.isNotEmpty) {
      _otpControllers[index].text = digits;
      _otpControllers[index].selection = const TextSelection.collapsed(offset: 1);
      if (index < 5) {
        _otpFocusNodes[index + 1].requestFocus();
      } else {
        _otpFocusNodes[index].unfocus();
      }
    } else if (index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
    }
  }

  Future<void> _submitStep1() async {
    if (!_step1Key.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final ok = await context.read<SignupCubit>().requestOtp(
          name: _nameController.text,
          phone: _phoneController.text,
        );
    if (ok && mounted) {
      _clearOtpBoxes();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otpFocusNodes.first.requestFocus();
      });
    }
  }

  Future<void> _submitOtp() async {
    final code = _otpCode;
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t('يرجى إدخال رمز التحقق المكوّن من 6 أرقام', 'Please enter the 6-digit verification code'),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    await context.read<SignupCubit>().verifyOtp(code);
  }

  Future<void> _submitPassword() async {
    if (!_step3Key.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final user = await context.read<SignupCubit>().completeSignup(_passwordController.text);
    if (user != null && mounted) {
      context.read<AuthCubit>().setAuthenticatedUser(user);
      await context.read<SettingsCubit>().syncFromUserLang(user.lang);
      if (mounted) {
        context.go('/dashboard');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = context.watch<SignupCubit>().state;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () {
            if (state.step > 0 && !state.isLoading) {
              context.read<SignupCubit>().goToStep(state.step - 1);
            } else {
              context.go('/login');
            }
          },
        ),
        title: Text(
          AppStrings.t('إنشاء حساب جديد', 'Create Account'),
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildStepIndicator(state.step, isDark),
                  const SizedBox(height: 28),
                  if (state.errorMessage != null) ...[
                    InlineErrorBanner(
                      message: state.errorMessage!,
                      onDismiss: () => context.read<SignupCubit>().clearError(),
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (state.step == 0)
                    _buildStep1Info(state, isDark)
                  else if (state.step == 1)
                    _buildStep2Otp(state, isDark)
                  else
                    _buildStep3Password(state, isDark),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepIndicator(int currentStep, bool isDark) {
    final labels = [
      AppStrings.t('بياناتك', 'Details'),
      AppStrings.t('التحقق OTP', 'Verify OTP'),
      AppStrings.t('كلمة المرور', 'Password'),
    ];
    return Row(
      children: List.generate(3, (idx) {
        final isActive = idx == currentStep;
        final isDone = idx < currentStep;
        final color = isDone
            ? AppColors.success
            : (isActive ? AppColors.primary : (isDark ? AppColors.darkBorder : AppColors.lightBorder));
        return Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  if (idx > 0)
                    Expanded(
                      child: Container(
                        height: 2,
                        color: idx <= currentStep
                            ? AppColors.primary
                            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      ),
                    ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isDone || isActive ? color : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: isDone
                        ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                        : Text(
                            '${idx + 1}',
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isActive
                                  ? Colors.white
                                  : (isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                            ),
                          ),
                  ),
                  if (idx < 2)
                    Expanded(
                      child: Container(
                        height: 2,
                        color: idx < currentStep
                            ? AppColors.primary
                            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                labels[idx],
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                  color: isActive
                      ? AppColors.primary
                      : (isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildStep1Info(SignupState state, bool isDark) {
    return Form(
      key: _step1Key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.t('اشترك في دن إكسبرس', 'Join DoneExpress'),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            AppStrings.t(
              'أدخل اسمك ورقم جوالك وسنرسل لك رمز تحقق مكوّن من 6 أرقام عبر رسالة SMS',
              'Enter your name and mobile number to receive a 6-digit SMS verification code',
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 13,
              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
            ),
          ),
          const SizedBox(height: 28),
          AppTextField(
            controller: _nameController,
            label: AppStrings.t('الاسم الكامل', 'Full Name'),
            hint: AppStrings.t('مثال: سالم أحمد', 'e.g. Salem Ahmed'),
            prefixIcon: Icons.person_outline_rounded,
            validator: (val) {
              if (val == null || val.trim().length < 2) {
                return AppStrings.t('يرجى إدخال الاسم الكامل', 'Please enter your full name');
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _phoneController,
            label: AppStrings.t('رقم الجوال', 'Mobile Number'),
            hint: AppStrings.t('77XXXXXXX', '77XXXXXXX'),
            prefixIcon: Icons.phone_android_rounded,
            keyboardType: TextInputType.phone,
            validator: (val) {
              final digits = (val ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.length < 8 || digits.length > 15) {
                return AppStrings.t('يرجى إدخال رقم جوال صحيح', 'Please enter a valid mobile number');
              }
              return null;
            },
          ),
          const SizedBox(height: 28),
          AppButton(
            text: AppStrings.t('إرسال رمز التحقق', 'Send Verification Code'),
            icon: Icons.sms_outlined,
            isLoading: state.isLoading,
            onPressed: _submitStep1,
            height: 50,
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                AppStrings.t('لديك حساب بالفعل؟', 'Already have an account?'),
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                ),
              ),
              TextButton(
                onPressed: () => context.go('/login'),
                child: Text(
                  AppStrings.t('تسجيل الدخول', 'Log In'),
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Otp(SignupState state, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.mark_email_read_outlined, size: 52, color: AppColors.primary),
        const SizedBox(height: 14),
        Text(
          AppStrings.t('أدخل رمز التحقق', 'Enter Verification Code'),
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          AppStrings.t(
            'تم إرسال رمز مكوّن من 6 أرقام عبر SMS إلى الرقم ${state.phone}',
            'A 6-digit SMS code was sent to ${state.phone}',
          ),
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            fontSize: 13,
            color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
          ),
        ),
        const SizedBox(height: 28),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(6, (idx) {
              return SizedBox(
                width: 48,
                height: 56,
                child: TextField(
                  controller: _otpControllers[idx],
                  focusNode: _otpFocusNodes[idx],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                    filled: true,
                    fillColor: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary, width: 2),
                    ),
                  ),
                  onChanged: (val) => _handleOtpChanged(idx, val),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 24),
        AppButton(
          text: AppStrings.t('تحقق من الرمز', 'Verify Code'),
          icon: Icons.verified_user_outlined,
          isLoading: state.isLoading,
          onPressed: _submitOtp,
          height: 50,
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: state.isLoading ? null : () => context.read<SignupCubit>().goToStep(0),
              child: Text(
                AppStrings.t('تعديل رقم الجوال', 'Change Number'),
                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: (state.resendSeconds > 0 || state.isLoading)
                  ? null
                  : () {
                      _clearOtpBoxes();
                      context.read<SignupCubit>().resendOtp();
                    },
              child: Text(
                state.resendSeconds > 0
                    ? AppStrings.t(
                        'إعادة الإرسال بعد ${state.resendSeconds} ث',
                        'Resend in ${state.resendSeconds}s',
                      )
                    : AppStrings.t('إعادة إرسال الرمز', 'Resend Code'),
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: state.resendSeconds > 0 ? Colors.grey : AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep3Password(SignupState state, bool isDark) {
    return Form(
      key: _step3Key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.lock_reset_rounded, size: 52, color: AppColors.success),
          const SizedBox(height: 14),
          Text(
            AppStrings.t('أنشئ كلمة المرور', 'Create Your Password'),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            AppStrings.t(
              'تم التحقق من رقمك بنجاح! اختر كلمة مرور لتأمين حسابك والدخول مباشرة.',
              'Your mobile number is verified! Choose a password to activate your account and sign in.',
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 13,
              color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
            ),
          ),
          const SizedBox(height: 28),
          AppTextField(
            controller: _passwordController,
            label: AppStrings.t('كلمة المرور', 'Password'),
            hint: '••••••••',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _obscurePassword,
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 20,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
            validator: (val) {
              if (val == null || val.length < 6) {
                return AppStrings.t(
                  'كلمة المرور يجب أن تكون 6 أحرف على الأقل',
                  'Password must be at least 6 characters',
                );
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _confirmPasswordController,
            label: AppStrings.t('تأكيد كلمة المرور', 'Confirm Password'),
            hint: '••••••••',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _obscureConfirm,
            suffixIcon: IconButton(
              icon: Icon(
                _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 20,
              ),
              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
            ),
            validator: (val) {
              if (val != _passwordController.text) {
                return AppStrings.t('كلمة المرور غير متطابقة', 'Passwords do not match');
              }
              return null;
            },
          ),
          const SizedBox(height: 28),
          AppButton(
            text: AppStrings.t('إنشاء الحساب والدخول', 'Create Account & Sign In'),
            icon: Icons.check_circle_outline_rounded,
            isLoading: state.isLoading,
            onPressed: _submitPassword,
            height: 50,
          ),
        ],
      ),
    );
  }
}
