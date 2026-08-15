import 'package:equatable/equatable.dart';
import '../../domain/entities/user.dart';

/// Collected registration data passed between steps.
/// [pendingPassword] is held only in memory for the duration of the flow.
class RegistrationData extends Equatable {
  final String name;
  final String phone;
  final String registrationToken;
  final String agentCode;
  final String pendingPassword;

  const RegistrationData({
    this.name = '',
    this.phone = '',
    this.registrationToken = '',
    this.agentCode = '',
    this.pendingPassword = '',
  });

  RegistrationData copyWith({
    String? name,
    String? phone,
    String? registrationToken,
    String? agentCode,
    String? pendingPassword,
  }) {
    return RegistrationData(
      name:              name              ?? this.name,
      phone:             phone             ?? this.phone,
      registrationToken: registrationToken ?? this.registrationToken,
      agentCode:         agentCode         ?? this.agentCode,
      pendingPassword:   pendingPassword   ?? this.pendingPassword,
    );
  }

  @override
  List<Object?> get props => [name, phone, registrationToken, agentCode];
}

// ─── States ───────────────────────────────────────────────────────────────────

abstract class RegistrationState extends Equatable {
  const RegistrationState();

  /// Returns the pending password from cubit data, or empty string.
  String get pendingPassword {
    final s = this;
    if (s is RegistrationIdle)       return s.data.pendingPassword;
    if (s is RegistrationLoading)    return s.data.pendingPassword;
    if (s is RegistrationError)      return s.data.pendingPassword;
    if (s is RegistrationOtpSent)    return s.data.pendingPassword;
    if (s is RegistrationOtpResent)  return s.data.pendingPassword;
    if (s is RegistrationOtpVerified) return s.data.pendingPassword;
    return '';
  }
}

/// Idle — current step and all collected data
class RegistrationIdle extends RegistrationState {
  final int step;
  final RegistrationData data;

  const RegistrationIdle({required this.step, required this.data});

  @override
  List<Object?> get props => [step, data];
}

/// Any network/validation call is in flight
class RegistrationLoading extends RegistrationState {
  final int step;
  final RegistrationData data;

  const RegistrationLoading({required this.step, required this.data});

  @override
  List<Object?> get props => [step, data];
}

/// A recoverable error on the current step
class RegistrationError extends RegistrationState {
  final int step;
  final RegistrationData data;
  final String message;

  const RegistrationError({
    required this.step,
    required this.data,
    required this.message,
  });

  @override
  List<Object?> get props => [step, data, message];
}

/// OTP was sent — advance to step 3
class RegistrationOtpSent extends RegistrationState {
  final RegistrationData data;

  const RegistrationOtpSent({required this.data});

  @override
  List<Object?> get props => [data];
}

/// OTP was resent on step 3
class RegistrationOtpResent extends RegistrationState {
  final RegistrationData data;

  const RegistrationOtpResent({required this.data});

  @override
  List<Object?> get props => [data];
}

/// OTP verified — advance to step 4 (password)
class RegistrationOtpVerified extends RegistrationState {
  final RegistrationData data; // includes registrationToken

  const RegistrationOtpVerified({required this.data});

  @override
  List<Object?> get props => [data];
}

/// Registration completed successfully
class RegistrationCompleted extends RegistrationState {
  final User user;

  const RegistrationCompleted({required this.user});

  @override
  List<Object?> get props => [user];
}
