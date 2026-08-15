import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/session.dart';
import '../entities/user.dart';

/// Абстрактный репозиторий авторизации
abstract class AuthRepository {
  // Phone OTP auth (throws on failure)
  Future<void> sendOtp(String phone, {String context = 'login'});
  Future<User> verifyOtp(String phone, String code, {String? name});
  Future<void> verifyOtpOnly(String phone, String code);
  Future<void> peekOtp(String phone, String code);
  Future<User> loginWithPhone(String phone, String password);
  Future<void> resetPassword(String phone, String code, String password);

  // Social auth — Google + Apple (Authorization Code Flow + PKCE)
  // provider: 'google' | 'apple'
  Future<User> socialLogin(String provider);

  // Core auth — возвращает Either<Failure, T>
  Future<Either<Failure, User>> login(String email, String password);
  Future<Either<Failure, User>> register(String name, String email, String password);
  Future<Either<Failure, void>> logout();
  Future<void> deleteAccount({
    required String code,
    String? reason,
    String? reasonDetail,
  });
  Future<Either<Failure, User?>> getCurrentUser();

  // Step-by-step phone registration
  Future<void> regValidateName(String name);
  Future<Map<String, dynamic>> regSendOtp(String phone);
  Future<String> regVerifyOtp(String phone, String code);
  Future<bool> regCheckAgentCode(String code);
  Future<User> regComplete({
    required String registrationToken,
    required String name,
    required String phone,
    required String password,
    required bool termsAccepted,
    String? email,
    bool emailNotifications,
    String? agentCode,
  });

  // Device sessions
  Future<List<Session>> getSessions();
  Future<void> revokeSession(int id);
  Future<void> revokeAllOtherSessions();

  // Social provider linking
  Future<List<Map<String, dynamic>>> getLinkedProviders();
  Future<void> linkProvider(String provider);
  Future<void> unlinkProvider(String provider);

  /// Persist [user] to local storage so the updated profile (e.g. new avatar)
  /// survives app restarts without a network round-trip.
  Future<void> saveUserLocally(User user);
}

