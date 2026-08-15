import '../models/user_model.dart';
import '../services/social_auth_flow_service.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/constants/api_constants.dart';

/// Remote data source for Auth that uses Dio directly (no Retrofit)
class AuthRemoteDataSource {
  final DioClient dioClient;

  AuthRemoteDataSource(this.dioClient);

  // ─── Social Auth ───────────────────────────────────────────────────────────

  /// Sends the OAuth authorization code to the backend for server-side
  /// token exchange and validation.  Never sends tokens directly.
  Future<Map<String, dynamic>> socialLogin(
    SocialAuthCredentials credentials,
  ) async {
    final body = <String, dynamic>{
      'provider': credentials.provider,
      'code': credentials.code,
    };

    if (credentials.codeVerifier != null) {
      body['code_verifier'] = credentials.codeVerifier;
    }
    if (credentials.redirectUri != null) {
      body['redirect_uri'] = credentials.redirectUri;
    }
    if (credentials.nonce != null) {
      body['nonce'] = credentials.nonce;
    }
    if (credentials.fullName != null) {
      body['full_name'] = credentials.fullName;
    }

    final response = await dioClient.dio.post(
      ApiConstants.socialAuth,
      data: body,
    );
    return response.data as Map<String, dynamic>;
  }

  // ─── Phone OTP Auth ────────────────────────────────────────────────────────

  Future<void> sendOtp(String phone, {String context = 'login'}) async {
    await dioClient.dio.post(
      ApiConstants.sendOtp,
      data: {'phone': phone, 'context': context},
    );
  }

  Future<Map<String, dynamic>> verifyOtp(
    String phone,
    String code, {
    String? name,
  }) async {
    final response = await dioClient.dio.post(
      ApiConstants.verifyOtp,
      data: {'phone': phone, 'code': code, if (name != null) 'name': name},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<void> verifyOtpOnly(String phone, String code) async {
    await dioClient.dio.post(
      ApiConstants.verifyOtpOnly,
      data: {'phone': phone, 'code': code},
    );
  }

  Future<Map<String, dynamic>> phoneLogin(String phone, String password) async {
    final response = await dioClient.dio.post(
      ApiConstants.phoneLogin,
      data: {'phone': phone, 'password': password},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<void> resetPassword(String phone, String code, String password) async {
    await dioClient.dio.post(
      ApiConstants.phoneResetPassword,
      data: {
        'phone': phone,
        'code': code,
        'password': password,
        'password_confirmation': password,
      },
    );
  }

  Future<void> peekOtp(String phone, String code) async {
    await dioClient.dio.post(
      ApiConstants.phonePeekOtp,
      data: {'phone': phone, 'code': code},
    );
  }

  // ─── Legacy Email/Password Auth ────────────────────────────────────────────

  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final response = await dioClient.dio.post(
        ApiConstants.login,
        data: {'email': email, 'password': password},
      );
      return response.data as Map<String, dynamic>;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
  ) async {
    try {
      final response = await dioClient.dio.post(
        ApiConstants.register,
        data: {
          'name': name,
          'email': email,
          'password': password,
          'password_confirmation': password,
        },
      );
      return response.data as Map<String, dynamic>;
    } catch (e) {
      rethrow;
    }
  }

  // ─── Common ────────────────────────────────────────────────────────────────

  Future<UserModel?> getCurrentUser() async {
    final response = await dioClient.dio.get(
      ApiConstants.me,
      options: DioClient.withRequestSource(source: 'auth.me'),
    );
    return UserModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await dioClient.dio.post(ApiConstants.logout);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteAccount({
    required String code,
    String? reason,
    String? reasonDetail,
  }) async {
    await dioClient.dio.delete(
      ApiConstants.deleteAccount,
      data: {
        'code': code,
        if (reason != null) 'reason': reason,
        if (reasonDetail != null && reasonDetail.isNotEmpty)
          'reason_detail': reasonDetail,
      },
    );
  }

  Future<void> regValidateName(String name) async {
    await dioClient.dio.post(
      ApiConstants.regValidateName,
      data: {'name': name},
    );
  }

  Future<Map<String, dynamic>> regSendOtp(String phone) async {
    final response = await dioClient.dio.post(
      ApiConstants.regSendOtp,
      data: {'phone': phone},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<String> regVerifyOtp(String phone, String code) async {
    final response = await dioClient.dio.post(
      ApiConstants.regVerifyOtp,
      data: {'phone': phone, 'code': code},
    );
    return (response.data as Map<String, dynamic>)['registration_token']
        as String;
  }

  Future<Map<String, dynamic>> regComplete({
    required String registrationToken,
    required String name,
    required String phone,
    required String password,
    required bool termsAccepted,
    String? email,
    bool emailNotifications = false,
    String? agentCode,
  }) async {
    final response = await dioClient.dio.post(
      ApiConstants.regComplete,
      data: {
        'registration_token': registrationToken,
        'name': name,
        'phone': phone,
        'password': password,
        'password_confirmation': password,
        'terms_accepted': termsAccepted,
        if (email != null && email.isNotEmpty) 'email': email,
        'email_notifications': emailNotifications,
        if (agentCode != null && agentCode.isNotEmpty) 'agent_code': agentCode,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  /// Returns true if the given agent code exists on the server.
  Future<bool> checkAgentCode(String code) async {
    final response = await dioClient.dio.get<Map<String, dynamic>>(
      ApiConstants.agentCheckCode,
      queryParameters: {'code': code},
    );
    return (response.data?['exists'] as bool?) ?? false;
  }

  // ─── Token Refresh ─────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> refreshTokens(String refreshToken) async {
    final response = await dioClient.dio.post(
      ApiConstants.refreshToken,
      data: {'refresh_token': refreshToken},
    );
    return response.data as Map<String, dynamic>;
  }

  // ─── Device Sessions ───────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getSessions() async {
    final response = await dioClient.dio.get(ApiConstants.sessions);
    final data = response.data;
    if (data is List) {
      return data.cast<Map<String, dynamic>>();
    }
    final sessions = (data as Map<String, dynamic>)['sessions'];
    if (sessions is List) {
      return sessions.cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<void> revokeSession(int id) async {
    await dioClient.dio.delete('${ApiConstants.sessions}/$id');
  }

  Future<void> revokeAllOtherSessions() async {
    await dioClient.dio.delete(ApiConstants.sessions);
  }

  // ─── Social Provider Linking ───────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getLinkedProviders() async {
    final response = await dioClient.dio.get(ApiConstants.linkedProviders);
    final data = response.data;
    if (data is List) {
      return data.cast<Map<String, dynamic>>();
    }
    final providers = (data as Map<String, dynamic>)['providers'];
    if (providers is List) {
      return providers.cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<void> linkProvider(SocialAuthCredentials credentials) async {
    final body = <String, dynamic>{
      'provider': credentials.provider,
      'code': credentials.code,
    };
    if (credentials.codeVerifier != null)
      body['code_verifier'] = credentials.codeVerifier;
    if (credentials.redirectUri != null)
      body['redirect_uri'] = credentials.redirectUri;
    if (credentials.nonce != null) body['nonce'] = credentials.nonce;
    if (credentials.fullName != null) body['full_name'] = credentials.fullName;
    await dioClient.dio.post(ApiConstants.socialLink, data: body);
  }

  Future<void> unlinkProvider(String provider) async {
    await dioClient.dio.delete(
      '${ApiConstants.socialLink.replaceFirst('/link', '')}/$provider',
    );
  }
}
