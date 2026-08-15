import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dio/dio.dart';
import '../../data/repositories/auth_repository_impl.dart';
import 'registration_state.dart';
import '../../../../core/utils/logger.dart' show AppLogger;

class RegistrationCubit extends Cubit<RegistrationState> {
  final AuthRepositoryImpl _repo;

  RegistrationCubit(this._repo)
      : super(const RegistrationIdle(step: 1, data: RegistrationData()));

  // ─── Step 1 — Validate Name ───────────────────────────────────────────────

  Future<void> validateName(String name) async {
    final trimmed = name.trim();
    final currentData = _currentData;
    emit(RegistrationLoading(step: 1, data: currentData));
    try {
      await _repo.regValidateName(trimmed);
      emit(RegistrationIdle(
        step: 2,
        data: currentData.copyWith(name: trimmed),
      ));
    } catch (e) {
      emit(RegistrationError(
        step: 1,
        data: currentData,
        message: _parseError(e),
      ));
    }
  }

  // ─── Step 2 — Send OTP ────────────────────────────────────────────────────

  Future<void> sendOtp(String phone) async {
    if (state is RegistrationLoading) return; // drop duplicate taps
    final currentData = _currentData;
    emit(RegistrationLoading(step: 2, data: currentData));
    try {
      await _repo.regSendOtp(phone);
      final updated = currentData.copyWith(phone: phone);
      emit(RegistrationOtpSent(data: updated));
    } on DioException catch (e) {
      if (e.response?.statusCode == 429) {
        final data = e.response?.data;
        final retryAfter = data is Map ? data['retry_after'] : null;
        if (retryAfter != null) {
          // Code already sent — go to OTP screen with cooldown info
          AppLogger.i('RegSendOtp cooldown, proceeding to OTP screen');
          emit(RegistrationOtpSent(data: currentData.copyWith(phone: phone)));
          return;
        }
        // IP throttle — no code sent
        emit(RegistrationError(
          step: 2,
          data: currentData,
          message: 'Слишком много попыток. Подождите немного.',
        ));
        return;
      }
      emit(RegistrationError(
        step: 2,
        data: currentData,
        message: _parseError(e),
      ));
    } catch (e) {
      emit(RegistrationError(
        step: 2,
        data: currentData,
        message: _parseError(e),
      ));
    }
  }

  /// Resend OTP while already on step 3
  Future<void> resendOtp() async {
    final currentData = _currentData;
    final phone = currentData.phone;
    if (phone.isEmpty) return;
    emit(RegistrationLoading(step: 3, data: currentData));
    try {
      await _repo.regSendOtp(phone);
      emit(RegistrationOtpResent(data: currentData));
    } catch (e) {
      emit(RegistrationError(
        step: 3,
        data: currentData,
        message: _parseError(e),
      ));
    }
  }

  // ─── Step 3 — Verify OTP ─────────────────────────────────────────────────

  Future<void> verifyOtp(String code) async {
    if (state is RegistrationLoading) return; // drop duplicate taps
    final currentData = _currentData;
    emit(RegistrationLoading(step: 3, data: currentData));
    try {
      final token = await _repo.regVerifyOtp(currentData.phone, code);
      emit(RegistrationOtpVerified(
        data: currentData.copyWith(registrationToken: token),
      ));
    } catch (e) {
      emit(RegistrationError(
        step: 3,
        data: currentData,
        message: _parseError(e),
      ));
    }
  }

  // ─── Step 4 — Save password before advancing ─────────────────────────────

  void savePassword(String password) {
    emit(RegistrationIdle(
      step: 5,
      data: _currentData.copyWith(pendingPassword: password),
    ));
  }

  // ─── Step 4+5 — Complete Registration ────────────────────────────────────

  Future<void> complete({
    required String password,
    required bool termsAccepted,
    String? email,
    bool emailNotifications = false,
    String? agentCode,
  }) async {
    final currentData = _currentData;
    final effectivePassword = password.isNotEmpty ? password : currentData.pendingPassword;
    if (effectivePassword.isEmpty) {
      emit(RegistrationError(step: 4, data: currentData, message: 'Введите пароль'));
      return;
    }
    emit(RegistrationLoading(step: 6, data: currentData));
    try {
      final user = await _repo.regComplete(
        registrationToken:  currentData.registrationToken,
        name:               currentData.name,
        phone:              currentData.phone,
        password:           effectivePassword,
        termsAccepted:      termsAccepted,
        email:              email,
        emailNotifications: emailNotifications,
        agentCode:          currentData.agentCode.isEmpty ? null : currentData.agentCode,
      );
      emit(RegistrationCompleted(user: user));
    } catch (e) {
      // On session expiry, restart from step 1
      final msg = _parseError(e);
      final isExpired = msg.toLowerCase().contains('session') ||
          msg.toLowerCase().contains('expired');
      emit(RegistrationError(
        step: isExpired ? 1 : 6,
        data: isExpired ? const RegistrationData() : currentData,
        message: msg,
      ));
    }
  }

  /// Validate agent code against the server, then advance to step 6 (email).
  /// If [skip] is true the code is cleared and we move forward without a check.
  Future<void> submitAgentCode(String code, {bool skip = false}) async {
    final trimmed = code.trim();

    if (skip || trimmed.isEmpty) {
      emit(RegistrationIdle(step: 6, data: _currentData.copyWith(agentCode: '')));
      return;
    }

    final currentData = _currentData;
    emit(RegistrationLoading(step: 5, data: currentData));
    try {
      final exists = await _repo.regCheckAgentCode(trimmed);
      if (exists) {
        emit(RegistrationIdle(step: 6, data: currentData.copyWith(agentCode: trimmed)));
      } else {
        emit(RegistrationError(step: 5, data: currentData, message: 'agent_code_not_found'));
      }
    } catch (_) {
      emit(RegistrationError(step: 5, data: currentData, message: 'agent_code_not_found'));
    }
  }

  // ─── Navigation helpers ───────────────────────────────────────────────────

  void goBack() {
    final s = state;
    int currentStep;
    RegistrationData data;
    if (s is RegistrationIdle) {
      currentStep = s.step;
      data = s.data;
    } else if (s is RegistrationError) {
      currentStep = s.step;
      data = s.data;
    } else if (s is RegistrationOtpSent) {
      currentStep = 3;
      data = s.data;
    } else if (s is RegistrationOtpVerified) {
      currentStep = 4;
      data = s.data;
    } else {
      return;
    }
    if (currentStep > 1) {
      emit(RegistrationIdle(step: currentStep - 1, data: data));
    }
  }

  void goToStep(int step) {
    emit(RegistrationIdle(step: step, data: _currentData));
  }

  // ─── Internals ────────────────────────────────────────────────────────────

  RegistrationData get _currentData {
    final s = state;
    if (s is RegistrationIdle)      return s.data;
    if (s is RegistrationLoading)   return s.data;
    if (s is RegistrationError)     return s.data;
    if (s is RegistrationOtpSent)   return s.data;
    if (s is RegistrationOtpResent) return s.data;
    if (s is RegistrationOtpVerified) return s.data;
    return const RegistrationData();
  }

  String _parseError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final msg = data['message'];
        if (msg is String && msg.isNotEmpty) return msg;
      }
      switch (error.response?.statusCode) {
        case 422: return 'Проверьте введённые данные.';
        case 429: return 'Слишком много попыток. Подождите немного.';
        case 503: return 'Сервис временно недоступен. Попробуйте позже.';
        default:  return 'Ошибка сервера. Попробуйте ещё раз.';
      }
    }
    return 'Что-то пошло не так. Попробуйте ещё раз.';
  }
}
