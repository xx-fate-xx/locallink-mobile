import 'package:flutter/widgets.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../../domain/entities/user.dart';

abstract class AuthState {}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final User user;
  AuthAuthenticated(this.user);
}

class AuthUnauthenticated extends AuthState {}

class OtpSent extends AuthState {
  final String phone;
  OtpSent(this.phone);
}

class OtpVerified extends AuthState {
  final String phone;
  OtpVerified(this.phone);
}

class AuthError extends AuthState {
  /// Localizable error key (e.g. 'auth.noInternet').
  /// Widgets should use [AuthErrorMessage.of] to get the localized string.
  final String key;

  /// Optional raw server message — used as fallback if [key] maps to nothing.
  final String? rawMessage;

  AuthError(this.key, {this.rawMessage});

  /// Back-compat: blocs that only need the key can call AuthError(key).
  String get message => key;
}

class OtpPeeked extends AuthState {
  final String phone;
  final String code;
  OtpPeeked(this.phone, this.code);
}

class PasswordResetSuccess extends AuthState {}

/// Backend returned 404: no platform account is linked to this social identity.
/// The UI should ask the user whether to create a new account or link an existing one.
class SocialAccountNotFound extends AuthState {
  /// 'google' | 'apple'
  final String provider;

  /// Display name from the social provider (may be null for Apple re-logins).
  final String? socialDisplayName;

  /// Email from the social provider — used to pre-fill the registration form.
  final String? socialEmail;

  SocialAccountNotFound(this.provider, {this.socialDisplayName, this.socialEmail});
}

/// Provider was successfully linked / unlinked and the user object was updated.
class SocialLinkSuccess extends AuthState {
  final User user;
  SocialLinkSuccess(this.user);
}

/// Converts an [AuthError] key into a localized, user-visible string.
/// Call from widgets that have a [BuildContext].
class AuthErrorMessage {
  static String of(BuildContext context, AuthError error) {
    final l10n = AppLocalizations.of(context)!;
    switch (error.key) {
      case 'auth.noInternet':     return l10n.errorNoInternet;
      case 'auth.timeout':        return l10n.errorTimeout;
      case 'auth.wrongPassword':  return l10n.authErrorWrongPassword;
      case 'auth.userNotFound':   return l10n.authErrorUserNotFound;
      case 'auth.phoneTaken':     return l10n.regErrorPhoneTaken;
      case 'auth.smsUnavailable': return l10n.authErrorSmsUnavailable;
      case 'auth.tooManyOtp':     return l10n.authErrorTooManyOtp;
      case 'auth.cooldown':       return l10n.authErrorCooldown;
      case 'auth.otpNoCode':      return l10n.authErrorOtpNoCode;
      case 'auth.otpExpired':     return l10n.authErrorOtpExpired;
      case 'auth.otpTooMany':     return l10n.authErrorOtpTooMany;
      case 'auth.otpWrong':       return l10n.authErrorOtpWrong;
      case 'auth.serverError':    return l10n.errorServer;
      default:
        // If the server returned a translated message, use it; otherwise generic.
        return error.rawMessage?.isNotEmpty == true
            ? error.rawMessage!
            : l10n.errorGeneric;
    }
  }
}

