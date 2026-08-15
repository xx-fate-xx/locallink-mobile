import '../entities/user.dart';
import '../repositories/auth_repository.dart';

/// Drives the full social authentication flow for [provider] ('google' | 'apple').
///
/// Internally:
///  1. Launches the device-side OAuth flow (AppAuth / native Apple Sign-In).
///  2. Sends the authorization code to the backend for server-side exchange.
///  3. Returns the authenticated [User].
///
/// Throws [SocialAuthCancelledException] if the user dismisses the auth UI.
/// Throws [SocialAuthException] or [DioException] on other errors.
class SocialLoginUseCase {
  final AuthRepository repository;

  const SocialLoginUseCase(this.repository);

  Future<User> call(String provider) => repository.socialLogin(provider);
}
