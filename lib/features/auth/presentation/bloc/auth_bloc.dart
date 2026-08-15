import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:dio/dio.dart';
import 'package:logger/logger.dart';

import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/register_usecase.dart';
import '../../domain/usecases/logout_usecase.dart';
import '../../domain/usecases/get_current_user_usecase.dart';
import '../../domain/usecases/social_login_usecase.dart';
import '../../domain/usecases/link_provider_usecase.dart';
import '../../data/services/social_auth_flow_service.dart';
import '../../../../core/usecases/usecase.dart';
import 'auth_event.dart';
import 'auth_state.dart';

export 'auth_event.dart';
export 'auth_state.dart';

final _logger = Logger();

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository repository;
  final LoginUseCase loginUseCase;
  final RegisterUseCase registerUseCase;
  final LogoutUseCase logoutUseCase;
  final GetCurrentUserUseCase getCurrentUserUseCase;
  final SocialLoginUseCase socialLoginUseCase;
  final LinkProviderUseCase linkProviderUseCase;

  AuthBloc({
    required this.repository,
    required this.loginUseCase,
    required this.registerUseCase,
    required this.logoutUseCase,
    required this.getCurrentUserUseCase,
    required this.socialLoginUseCase,
    required this.linkProviderUseCase,
  }) : super(AuthInitial()) {
    on<PhoneSendOtpRequested>(
      transformer: droppable(),
      (event, emit) async {
      emit(AuthLoading());
      try {
        await repository.sendOtp(event.phone, context: event.context);
        emit(OtpSent(event.phone));
      } catch (e) {
        // 429 with retry_after = app cooldown (code already sent) → go to OTP screen
        // 429 without retry_after = IP throttle (no code sent) → show error
        if (e is DioException && e.response?.statusCode == 429) {
          final data = e.response?.data;
          final retryAfter = data is Map ? data['retry_after'] : null;
          if (retryAfter != null) {
            _logger.i('SendOtp cooldown active, navigating to OTP screen');
            emit(OtpSent(event.phone));
            return;
          }
        }
        final err = _parseError(e);
        _logger.e('SendOtp error: ${err.key}', error: e);
        emit(err);
        emit(AuthUnauthenticated());
      }
    });

    on<PhoneVerifyOtpRequested>(
      transformer: droppable(),
      (event, emit) async {
      emit(AuthLoading());
      try {
        final user = await repository.verifyOtp(event.phone, event.code, name: event.name);
        _logger.i('Phone verify successful: ${user.phone}');
        emit(AuthAuthenticated(user));
      } catch (e) {
        final err = _parseError(e);
        _logger.e('VerifyOtp error: ${err.key}', error: e);
        emit(err);
        emit(OtpSent(event.phone)); // stay on OTP screen
      }
    });

    on<LoginOtpVerifyRequested>(
      transformer: droppable(),
      (event, emit) async {
      emit(AuthLoading());
      try {
        await repository.verifyOtpOnly(event.phone, event.code);
        _logger.i('OTP verified (only) for: ${event.phone}');
        emit(OtpVerified(event.phone));
      } catch (e) {
        final err = _parseError(e);
        _logger.e('LoginOtpVerify error: ${err.key}', error: e);
        emit(err);
        emit(OtpSent(event.phone)); // stay on OTP screen
      }
    });

    on<LoginWithPhoneRequested>((event, emit) async {
      emit(AuthLoading());
      try {
        final user = await repository.loginWithPhone(event.phone, event.password);
        _logger.i('Phone login successful: ${user.phone}');
        emit(AuthAuthenticated(user));
      } catch (e) {
        final err = _parseError(e);
        _logger.e('PhoneLogin error: ${err.key}', error: e);
        emit(err);
        emit(OtpVerified(event.phone)); // stay on password screen
      }
    });

    on<ResetPasswordRequested>((event, emit) async {
      emit(AuthLoading());
      try {
        await repository.resetPassword(event.phone, event.code, event.password);
        _logger.i('Password reset successful: ${event.phone}');
        emit(PasswordResetSuccess());
      } catch (e) {
        final err = _parseError(e);
        _logger.e('ResetPassword error: ${err.key}', error: e);
        emit(err);
        emit(AuthUnauthenticated());
      }
    });

    on<PeekOtpRequested>((event, emit) async {
      emit(AuthLoading());
      try {
        await repository.peekOtp(event.phone, event.code);
        _logger.i('OTP peeked (valid) for: ${event.phone}');
        emit(OtpPeeked(event.phone, event.code));
      } catch (e) {
        final err = _parseError(e);
        _logger.e('PeekOtp error: ${err.key}', error: e);
        emit(err);
        emit(OtpSent(event.phone)); // stay on OTP screen
      }
    });

    on<LoginRequested>((event, emit) async {
      emit(AuthLoading());
      _logger.i('Login attempt: ${event.email}');
      final result = await loginUseCase(
        LoginParams(email: event.email, password: event.password),
      );
      result.fold(
        (failure) {
          _logger.e('Login error: ${failure.message}');
          emit(AuthError('auth.serverError', rawMessage: failure.message));
          emit(AuthUnauthenticated());
        },
        (user) {
          _logger.i('Login successful: ${user.email}');
          emit(AuthAuthenticated(user));
        },
      );
    });

    on<RegisterRequested>((event, emit) async {
      emit(AuthLoading());
      _logger.i('Register attempt: ${event.email}');
      final result = await registerUseCase(
        RegisterParams(
          name: event.name,
          email: event.email,
          password: event.password,
        ),
      );
      result.fold(
        (failure) {
          _logger.e('Register error: ${failure.message}');
          emit(AuthError('auth.serverError', rawMessage: failure.message));
          emit(AuthUnauthenticated());
        },
        (user) {
          _logger.i('Register successful: ${user.email}');
          emit(AuthAuthenticated(user));
        },
      );
    });

    on<LogoutRequested>((event, emit) async {
      emit(AuthLoading());
      _logger.i('Logout attempt');
      final result = await logoutUseCase(const NoParams());
      result.fold(
        (failure) {
          _logger.e('Logout error: ${failure.message}');
          emit(AuthError('auth.serverError', rawMessage: failure.message));
          emit(AuthUnauthenticated());
        },
        (_) {
          _logger.i('Logout successful');
          emit(AuthUnauthenticated());
        },
      );
    });

    on<CheckAuthEvent>((event, emit) async {
      final result = await getCurrentUserUseCase(const NoParams());
      result.fold(
        (failure) {
          _logger.e('Check auth error: ${failure.message}');
          emit(AuthUnauthenticated());
        },
        (user) {
          if (user != null) {
            emit(AuthAuthenticated(user));
          } else {
            emit(AuthUnauthenticated());
          }
        },
      );
    });

    on<RestoreAuthUserEvent>((event, emit) {
      emit(AuthAuthenticated(event.user));
    });

    on<SetUnauthenticatedEvent>((event, emit) {
      emit(AuthUnauthenticated());
    });

    on<ProfileUpdatedEvent>((event, emit) async {
      emit(AuthAuthenticated(event.user));
      // Persist the updated profile so that the new avatar (and any other
      // changed fields) survive app restarts and offline launches.
      try {
        await repository.saveUserLocally(event.user);
      } catch (e) {
        _logger.w('Failed to persist updated user locally: $e');
      }
    });

    on<SocialLoginRequested>((event, emit) async {
      emit(AuthLoading());
      try {
        final user = await socialLoginUseCase(event.provider);
        _logger.i('Social login successful: ${event.provider} user=${user.id}');
        emit(AuthAuthenticated(user));
      } on SocialAuthCancelledException {
        _logger.i('Social login cancelled by user: ${event.provider}');
        emit(AuthUnauthenticated());
      } on SocialAccountNotFoundException catch (e) {
        _logger.i('Social login: no account for ${event.provider}, displayName=${e.displayName}');
        emit(SocialAccountNotFound(event.provider, socialDisplayName: e.displayName, socialEmail: e.email));
      } catch (e) {
        final err = _parseError(e);
        _logger.e('Social login error [${event.provider}]: ${err.key}', error: e);
        emit(err);
        emit(AuthUnauthenticated());
      }
    });

    on<SocialLinkAfterAuthRequested>((event, emit) async {
      emit(AuthLoading());
      try {
        await linkProviderUseCase(event.provider);
        _logger.i('Social provider linked after auth: ${event.provider}');
        // Refresh user from local cache / server to reflect new linked provider.
        final result = await getCurrentUserUseCase(const NoParams());
        result.fold(
          (_) => emit(AuthUnauthenticated()),
          (user) {
            if (user != null) {
              emit(SocialLinkSuccess(user));
              emit(AuthAuthenticated(user));
            } else {
              emit(AuthUnauthenticated());
            }
          },
        );
      } on SocialAuthCancelledException {
        _logger.i('Social link cancelled by user: ${event.provider}');
        // Stay authenticated — user just cancelled the OAuth popup.
        final result = await getCurrentUserUseCase(const NoParams());
        result.fold(
          (_) => emit(AuthUnauthenticated()),
          (user) => user != null ? emit(AuthAuthenticated(user)) : emit(AuthUnauthenticated()),
        );
      } catch (e) {
        final err = _parseError(e);
        _logger.e('Social link error [${event.provider}]: ${err.key}', error: e);
        emit(err);
        // Restore authenticated state if we already have a user.
        final result = await getCurrentUserUseCase(const NoParams());
        result.fold(
          (_) => emit(AuthUnauthenticated()),
          (user) => user != null ? emit(AuthAuthenticated(user)) : emit(AuthUnauthenticated()),
        );
      }
    });
  }

  /// Returns a localizable error key for [AuthError].
  /// The key is translated in UI via [AuthErrorMessage.of].
  /// Raw server message is preserved as fallback in [AuthError.rawMessage].
  AuthError _parseError(dynamic error) {
    _logger.e('Auth error [${error.runtimeType}]: $error');

    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return AuthError('auth.timeout');
        case DioExceptionType.connectionError:
        case DioExceptionType.unknown:
          return AuthError('auth.noInternet');
        case DioExceptionType.badResponse:
          final statusCode = error.response?.statusCode;
          final data = error.response?.data;
          final serverMsg = data is Map ? data['message'] as String? : null;
          _logger.e('BadResponse: $statusCode — $data');

          switch (statusCode) {
            case 401: return AuthError('auth.wrongPassword');
            case 404: return AuthError('auth.userNotFound');
            case 409: return AuthError('auth.phoneTaken');
            case 429:
              final retryAfter = data is Map ? data['retry_after'] : null;
              return AuthError(
                retryAfter != null ? 'auth.cooldown' : 'auth.tooManyOtp',
                rawMessage: retryAfter != null ? retryAfter.toString() : null,
              );
            case 503: return AuthError('auth.smsUnavailable');
            case 422:
              return _mapServerMsg422(serverMsg);
            default:
              return AuthError('auth.serverError');
          }
        default:
          return AuthError('auth.serverError');
      }
    }
    return AuthError('auth.serverError');
  }

  AuthError _mapServerMsg422(String? msg) {
    if (msg == null) return AuthError('auth.serverError');
    const keys = {
      'No active code for this number. Please request a new one.': 'auth.otpNoCode',
      'Code has expired. Please request a new one.':               'auth.otpExpired',
      'Too many incorrect attempts. Please request a new code.':   'auth.otpTooMany',
      'Incorrect code.':                                           'auth.otpWrong',
      'No account found with this phone number.':                  'auth.userNotFound',
    };
    final key = keys[msg];
    return key != null ? AuthError(key) : AuthError('auth.serverError', rawMessage: msg);
  }
}


