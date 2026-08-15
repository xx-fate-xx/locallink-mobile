import '../../domain/entities/user.dart';

abstract class AuthEvent {}

class LoginRequested extends AuthEvent {
  final String email;
  final String password;

  LoginRequested(this.email, this.password);
}

class RegisterRequested extends AuthEvent {
  final String name;
  final String email;
  final String password;

  RegisterRequested(this.name, this.email, this.password);
}

class PhoneSendOtpRequested extends AuthEvent {
  final String phone;
  final String context;
  PhoneSendOtpRequested(this.phone, {this.context = 'login'});
}

class PhoneVerifyOtpRequested extends AuthEvent {
  final String phone;
  final String code;
  final String? name;
  PhoneVerifyOtpRequested(this.phone, this.code, {this.name});
}

/// Verifies OTP only (no login). On success emits OtpVerified.
class LoginOtpVerifyRequested extends AuthEvent {
  final String phone;
  final String code;
  LoginOtpVerifyRequested(this.phone, this.code);
}

/// Logs in with phone + password after OTP was verified.
class LoginWithPhoneRequested extends AuthEvent {
  final String phone;
  final String password;
  LoginWithPhoneRequested(this.phone, this.password);
}

/// Resets password: verifies OTP + updates password in one atomic call.
class ResetPasswordRequested extends AuthEvent {
  final String phone;
  final String code;
  final String password;
  ResetPasswordRequested(this.phone, this.code, this.password);
}

/// Peeks (validates) an OTP without consuming it.
/// Used by ForgotPasswordPage to verify the code before proceeding to step 2.
/// On success emits OtpPeeked(phone, code).
class PeekOtpRequested extends AuthEvent {
  final String phone;
  final String code;
  PeekOtpRequested(this.phone, this.code);
}

class LogoutRequested extends AuthEvent {}

class CheckAuthEvent extends AuthEvent {}

class RestoreAuthUserEvent extends AuthEvent {
  final User user;

  RestoreAuthUserEvent(this.user);
}

class SetUnauthenticatedEvent extends AuthEvent {}

/// Updates the locally-cached user profile without a full re-login.
class ProfileUpdatedEvent extends AuthEvent {
  final User user;
  ProfileUpdatedEvent(this.user);
}

/// Initiates the full social sign-in flow for [provider] ('google' | 'apple').
/// On success emits [AuthAuthenticated]. On cancel emits [AuthUnauthenticated].
/// If no account is linked to the social identity, emits [SocialAccountNotFound].
class SocialLoginRequested extends AuthEvent {
  final String provider;
  SocialLoginRequested(this.provider);
}

/// Dispatched after registration or after login-to-link flow completes.
/// Re-runs the OAuth for [provider] and calls linkProvider on the backend.
/// Emits [SocialLinkSuccess] (then [AuthAuthenticated]) or [AuthError].
class SocialLinkAfterAuthRequested extends AuthEvent {
  final String provider;
  SocialLinkAfterAuthRequested(this.provider);
}

