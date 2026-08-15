import 'package:dartz/dartz.dart';
import '../../domain/entities/session.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../datasources/auth_local_datasource.dart';
import '../models/session_model.dart';
import '../models/user_model.dart';
import '../services/social_auth_flow_service.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/dio_client.dart';
import 'package:dio/dio.dart';

// Redirect URI — both platforms now read from dart-define so it can be updated
// without a code change. For Android, use the reverse-client-ID format:
//   com.googleusercontent.apps.{CLIENT_ID_PREFIX}:/oauth2redirect
// For iOS, use the bundle ID scheme:
//   com.xxfatexx.locallink:/oauth2redirect
String get _googleRedirectUri => const String.fromEnvironment(
      'GOOGLE_REDIRECT_URI',
      defaultValue: 'com.xxfatexx.locallink:/oauth2redirect',
    );

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remote;
  final AuthLocalDataSource? local;
  final DioClient dioClient;
  final SocialAuthFlowService socialFlow;
  Future<User?>? _getCurrentUserInFlight;
  DateTime? _getCurrentUserCooldownUntil;
  static const Duration _getCurrentUserFailureCooldown = Duration(seconds: 10);

  AuthRepositoryImpl({
    required this.remote,
    this.local,
    required this.dioClient,
    SocialAuthFlowService? socialFlow,
  }) : socialFlow = socialFlow ?? SocialAuthFlowService();

  @override
  Future<void> sendOtp(String phone, {String context = 'login'}) async {
    await remote.sendOtp(phone, context: context);
  }

  @override
  Future<User> verifyOtp(String phone, String code, {String? name}) async {
    final response     = await remote.verifyOtp(phone, code, name: name);
    final userData     = response['user'] as Map<String, dynamic>;
    final token        = response['access_token'] as String;
    final refreshToken = response['refresh_token'] as String?;

    final user = UserModel.fromJson(userData);
    await local?.saveToken(token);
    if (refreshToken != null) await local?.saveRefreshToken(refreshToken);
    await local?.saveUser(user);
    dioClient.setAuthToken(token);
    return user;
  }

  @override
  Future<void> verifyOtpOnly(String phone, String code) async {
    await remote.verifyOtpOnly(phone, code);
  }

  @override
  Future<User> loginWithPhone(String phone, String password) async {
    final response     = await remote.phoneLogin(phone, password);
    final userData     = response['user'] as Map<String, dynamic>;
    final token        = response['access_token'] as String;
    final refreshToken = response['refresh_token'] as String?;
    final user = UserModel.fromJson(userData);
    await local?.saveToken(token);
    if (refreshToken != null) await local?.saveRefreshToken(refreshToken);
    await local?.saveUser(user);
    dioClient.setAuthToken(token);
    return user;
  }

  @override
  Future<void> resetPassword(String phone, String code, String password) async {
    await remote.resetPassword(phone, code, password);
  }

  @override
  Future<User> socialLogin(String provider) async {
    // 1. Drive the device-side OAuth flow (AppAuth / native Apple SDK).
    final SocialAuthCredentials credentials;
    switch (provider) {
      case 'google':
        credentials = await socialFlow.signInWithGoogle(
          clientId:    const String.fromEnvironment('GOOGLE_CLIENT_ID'),
          redirectUri: _googleRedirectUri,
        );
      case 'apple':
        credentials = await socialFlow.signInWithApple();
      default:
        throw SocialAuthException('Unknown provider: $provider');
    }

    // 2. Exchange the authorization code on the backend.
    try {
      final response     = await remote.socialLogin(credentials);
      final userData     = response['user'] as Map<String, dynamic>;
      final token        = response['access_token'] as String;
      final refreshToken = response['refresh_token'] as String?;
      final user         = UserModel.fromJson(userData);

      await local?.saveToken(token);
      if (refreshToken != null) await local?.saveRefreshToken(refreshToken);
      await local?.saveUser(user);
      dioClient.setAuthToken(token);
      return user;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        // No platform account linked to this social identity.
        final data = e.response?.data;
        final displayName = (data is Map) ? data['display_name'] as String? : null;
        final email       = (data is Map) ? data['email']        as String? : null;
        throw SocialAccountNotFoundException(provider, displayName: displayName, email: email);
      }
      rethrow;
    }
  }

  @override
  Future<void> peekOtp(String phone, String code) async {
    await remote.peekOtp(phone, code);
  }

  @override
  Future<Either<Failure, User>> login(String email, String password) async {
    try {
      final response     = await remote.login(email, password);
      final userData     = response['user'] as Map<String, dynamic>;
      final token        = response['access_token'] as String;
      final refreshToken = response['refresh_token'] as String?;
      final user = UserModel.fromJson(userData);
      await local?.saveToken(token);
      if (refreshToken != null) await local?.saveRefreshToken(refreshToken);
      await local?.saveUser(user);
      dioClient.setAuthToken(token);
      return Right(user);
    } catch (e) {
      return Left(_mapFailure(e));
    }
  }

  @override
  Future<Either<Failure, User>> register(String name, String email, String password) async {
    try {
      final response     = await remote.register(name, email, password);
      final userData     = response['user'] as Map<String, dynamic>;
      final token        = response['access_token'] as String;
      final refreshToken = response['refresh_token'] as String?;
      final user = UserModel.fromJson(userData);
      await local?.saveToken(token);
      if (refreshToken != null) await local?.saveRefreshToken(refreshToken);
      await local?.saveUser(user);
      dioClient.setAuthToken(token);
      return Right(user);
    } catch (e) {
      return Left(_mapFailure(e));
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    try {
      await remote.logout();
      await local?.clear();
      dioClient.removeAuthToken();
      return const Right(null);
    } catch (e) {
      // Even if logout fails on server, clear local data
      await local?.clear();
      dioClient.removeAuthToken();
      return const Right(null);
    }
  }

  @override
  Future<void> deleteAccount({
    required String code,
    String? reason,
    String? reasonDetail,
  }) async {
    try {
      await remote.deleteAccount(
        code: code,
        reason: reason,
        reasonDetail: reasonDetail,
      );
    } finally {
      await local?.clear();
      dioClient.removeAuthToken();
    }
  }

  @override
  Future<Either<Failure, User?>> getCurrentUser() async {
    final inFlight = _getCurrentUserInFlight;
    if (inFlight != null) {
      return Right(await inFlight);
    }

    final cooldownUntil = _getCurrentUserCooldownUntil;
    if (cooldownUntil != null && DateTime.now().isBefore(cooldownUntil)) {
      return Right(local?.getUser());
    }

    _getCurrentUserInFlight = _getCurrentUserInternal();
    try {
      return Right(await _getCurrentUserInFlight);
    } finally {
      _getCurrentUserInFlight = null;
    }
  }

  Future<User?> _getCurrentUserInternal() async {
    try {
      final token = local?.getToken();
      if (token == null) return null;
      
      // Set token in Dio for authorized request
      dioClient.setAuthToken(token);
      
      final user = await remote.getCurrentUser();
      if (user != null) {
        await local?.saveUser(user);
        _getCurrentUserCooldownUntil = null;
      }
      return user;
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      if (statusCode == 401 || statusCode == 403) {
        // Token clearing is handled by AuthRefreshInterceptor (which attempts
        // a refresh first, then calls onLogout on failure). Clearing tokens
        // here races with the interceptor and can invalidate a just-refreshed
        // token. Simply return null and let the interceptor manage auth state.
        _getCurrentUserCooldownUntil = null;
        return null;
      }

      final message = e.toString().toLowerCase();
      final isTransportFailure =
          message.contains('connection refused') ||
          message.contains('socketexception') ||
          message.contains('connection error') ||
          message.contains('failed host lookup') ||
          message.contains('network is unreachable') ||
          message.contains('timed out');

      if (isTransportFailure) {
        _getCurrentUserCooldownUntil = DateTime.now().add(
          _getCurrentUserFailureCooldown,
        );
      }
      return local?.getUser();
    } catch (e) {
      final message = e.toString().toLowerCase();
      final isTransportFailure =
          message.contains('connection refused') ||
          message.contains('socketexception') ||
          message.contains('connection error') ||
          message.contains('failed host lookup') ||
          message.contains('network is unreachable') ||
          message.contains('timed out');

      if (isTransportFailure) {
        _getCurrentUserCooldownUntil = DateTime.now().add(
          _getCurrentUserFailureCooldown,
        );
      }
      return local?.getUser();
    }
  }

  Failure _mapFailure(Object error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionError:
          return const NetworkFailure(
            'Нет соединения с API. Проверьте базовый URL и доступность сервера.',
          );
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return const TimeoutFailure();
        case DioExceptionType.badResponse:
          final statusCode = error.response?.statusCode;
          final message = _extractMessage(error);
          if (statusCode == 401) return UnauthorizedFailure(message);
          if (statusCode == 403) return ForbiddenFailure(message);
          if (statusCode == 404) return NotFoundFailure(message);
          if (statusCode == 409) return ApiFailure(message, statusCode: statusCode);
          if (statusCode == 422) return ValidationFailure(message);
          if (statusCode == 429) return ApiFailure(message, statusCode: statusCode);
          if (statusCode != null && statusCode >= 500) return ServerFailure(message);
          return ApiFailure(message, statusCode: statusCode);
        case DioExceptionType.unknown:
          if ((error.error?.toString() ?? '').contains('SocketException')) {
            return const NetworkFailure(
              'Сервер недоступен. Проверьте API_BASE_URL и запущен ли backend.',
            );
          }
          return UnknownFailure(error.message ?? 'Неизвестная ошибка сети');
        case DioExceptionType.cancel:
        case DioExceptionType.badCertificate:
          return UnknownFailure(error.message ?? 'Ошибка запроса');
      }
    }
    return UnknownFailure(error.toString());
  }

  String _extractMessage(DioException error) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final message = data['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    return error.message ?? 'Ошибка запроса';
  }

  // ─── Step-by-step Phone Registration ──────────────────────────────────────

  @override
  Future<void> regValidateName(String name) async {
    await remote.regValidateName(name);
  }

  @override
  Future<Map<String, dynamic>> regSendOtp(String phone) async {
    return remote.regSendOtp(phone);
  }

  @override
  Future<String> regVerifyOtp(String phone, String code) async {
    return remote.regVerifyOtp(phone, code);
  }

  @override
  Future<bool> regCheckAgentCode(String code) async {
    return remote.checkAgentCode(code);
  }

  @override
  Future<User> regComplete({
    required String registrationToken,
    required String name,
    required String phone,
    required String password,
    required bool termsAccepted,
    String? email,
    bool emailNotifications = false,
    String? agentCode,
  }) async {
    final response = await remote.regComplete(
      registrationToken:  registrationToken,
      name:               name,
      phone:              phone,
      password:           password,
      termsAccepted:      termsAccepted,
      email:              email,
      emailNotifications: emailNotifications,
      agentCode:          agentCode,
    );
    final userData     = response['user'] as Map<String, dynamic>;
    final token        = response['access_token'] as String;
    final refreshToken = response['refresh_token'] as String?;
    final user         = UserModel.fromJson(userData);
    await local?.saveToken(token);
    if (refreshToken != null) await local?.saveRefreshToken(refreshToken);
    await local?.saveUser(user);
    dioClient.setAuthToken(token);
    return user;
  }

  // ─── Device Sessions ───────────────────────────────────────────────────────

  @override
  Future<List<Session>> getSessions() async {
    final list = await remote.getSessions();
    return list.map(SessionModel.fromJson).toList();
  }

  @override
  Future<void> revokeSession(int id) => remote.revokeSession(id);

  @override
  Future<void> revokeAllOtherSessions() => remote.revokeAllOtherSessions();

  // ─── Social Provider Linking ──────────────────────────────────────────────

  @override
  Future<List<Map<String, dynamic>>> getLinkedProviders() =>
      remote.getLinkedProviders();

  @override
  Future<void> linkProvider(String provider) async {
    final credentials = await _acquireSocialCredentials(provider);
    await remote.linkProvider(credentials);
  }

  @override
  Future<void> unlinkProvider(String provider) =>
      remote.unlinkProvider(provider);

  @override
  Future<void> saveUserLocally(User user) async {
    final model = user is UserModel
        ? user
        : UserModel(
            id: user.id,
            name: user.name,
            email: user.email,
            phone: user.phone,
            avatarUrl: user.avatarUrl,
            about: user.about,
            nameChangedAt: user.nameChangedAt,
            createdAt: user.createdAt,
            telegram: user.telegram,
            whatsapp: user.whatsapp,
            instagram: user.instagram,
            facebook: user.facebook,
            privateProfile: user.privateProfile,
            showOnlineStatus: user.showOnlineStatus,
            showLastSeen: user.showLastSeen,
            showAvatar: user.showAvatar,
            limitNewUserMsgs: user.limitNewUserMsgs,
            msgLimit: user.msgLimit,
            allowListingCall: user.allowListingCall,
            currency: user.currency,
          );
    await local?.saveUser(model);
  }

  Future<SocialAuthCredentials> _acquireSocialCredentials(String provider) {
    switch (provider) {
      case 'google':
        return socialFlow.signInWithGoogle(
          clientId: const String.fromEnvironment('GOOGLE_CLIENT_ID'),
          redirectUri: _googleRedirectUri,
        );
      case 'apple':
        return socialFlow.signInWithApple();
      default:
        throw SocialAuthException('Unknown provider: $provider');
    }
  }
}

