import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../features/auth/data/datasources/auth_local_datasource.dart';
import '../../features/auth/data/datasources/auth_remote_datasource.dart';
import '../constants/api_constants.dart';

/// Dio interceptor that transparently refreshes access tokens using RTR.
///
/// On 401 responses (except the refresh endpoint itself) it:
///  1. Suspends further requests by queuing them.
///  2. Calls POST /auth/refresh with the stored refresh token.
///  3. On success: saves new tokens, retries all queued requests.
///  4. On failure: clears local state and triggers [onLogout].
class AuthRefreshInterceptor extends Interceptor {
  final AuthLocalDataSource _local;
  final AuthRemoteDataSource _remote;
  final Dio _dio;
  final void Function(String accessToken) _onTokensRefreshed;
  final void Function() _onLogout;

  bool _isRefreshing = false;
  final List<({RequestOptions options, ErrorInterceptorHandler handler})>
      _pendingRequests = [];

  AuthRefreshInterceptor({
    required AuthLocalDataSource local,
    required AuthRemoteDataSource remote,
    required Dio dio,
    required void Function(String accessToken) onTokensRefreshed,
    required void Function() onLogout,
  })  : _local = local,
        _remote = remote,
        _dio = dio,
        _onTokensRefreshed = onTokensRefreshed,
        _onLogout = onLogout;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode    = err.response?.statusCode;
    final path          = err.requestOptions.path;
    final alreadyRetried = err.requestOptions.extra['_retried'] == true;

    // Only intercept 401s that are NOT from auth/unauthenticated endpoints
    // and haven't already been retried.
    // Login, OTP verification, registration, and social auth return 401 for
    // "wrong credentials" — never for "token expired", so we must NOT try to
    // refresh on those paths to avoid spurious logouts.
    final isNoAuthEndpoint =
        path.contains(ApiConstants.refreshToken) ||
        path.contains(ApiConstants.sendOtp) ||
        path.contains(ApiConstants.verifyOtp) ||
        path.contains(ApiConstants.verifyOtpOnly) ||
        path.contains(ApiConstants.phonePeekOtp) ||
        path.contains(ApiConstants.phoneLogin) ||
        path.contains(ApiConstants.phoneResetPassword) ||
        path.contains(ApiConstants.regValidateName) ||
        path.contains(ApiConstants.regSendOtp) ||
        path.contains(ApiConstants.regVerifyOtp) ||
        path.contains(ApiConstants.regComplete) ||
        path.contains(ApiConstants.socialAuth) ||
        path.contains(ApiConstants.login) ||
        path.contains(ApiConstants.register);

    if (statusCode != 401 || isNoAuthEndpoint || alreadyRetried) {
      handler.next(err);
      return;
    }

    // Queue this request and start (or wait for) a refresh.
    if (_isRefreshing) {
      _pendingRequests.add((options: err.requestOptions, handler: handler));
      return;
    }

    _isRefreshing = true;

    try {
      final refreshToken = _local.getRefreshToken();
      if (refreshToken == null) {
        _forceLogout();
        handler.next(err);
        return;
      }

      final data = await _remote.refreshTokens(refreshToken);
      final newAccess  = data['access_token']  as String;
      final newRefresh = data['refresh_token'] as String;

      await _local.saveToken(newAccess);
      await _local.saveRefreshToken(newRefresh);
      _onTokensRefreshed(newAccess);

      // Retry this request.
      handler.resolve(await _retry(err.requestOptions, newAccess));

      // Drain queue.
      for (final pending in List.of(_pendingRequests)) {
        try {
          pending.handler.resolve(
            await _retry(pending.options, newAccess),
          );
        } catch (retryErr) {
          pending.handler.next(
            DioException(
              requestOptions: pending.options,
              error: retryErr,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[AuthRefreshInterceptor] token refresh failed: $e');
      _forceLogout();
      handler.next(err);
      for (final pending in List.of(_pendingRequests)) {
        pending.handler.next(
          DioException(
            requestOptions: pending.options,
            error: e,
            type: DioExceptionType.unknown,
          ),
        );
      }
    } finally {
      _pendingRequests.clear();
      _isRefreshing = false;
    }
  }

  Future<Response<dynamic>> _retry(
      RequestOptions options, String accessToken) {
    // Use the full URI to preserve any custom baseUrl set by DioClient sticky-host logic.
    final uri = options.uri.toString();
    return _dio.request<dynamic>(
      uri,
      data: options.data,
      queryParameters: options.queryParameters,
      cancelToken: options.cancelToken,
      onReceiveProgress: options.onReceiveProgress,
      onSendProgress: options.onSendProgress,
      options: Options(
        method: options.method,
        headers: {
          ...options.headers,
          'Authorization': 'Bearer $accessToken',
        },
        extra: {...options.extra, '_retried': true},
        responseType: options.responseType,
        contentType: options.contentType,
        receiveTimeout: options.receiveTimeout,
        sendTimeout: options.sendTimeout,
        validateStatus: options.validateStatus,
        receiveDataWhenStatusError: options.receiveDataWhenStatusError,
        followRedirects: options.followRedirects,
        maxRedirects: options.maxRedirects,
        listFormat: options.listFormat,
      ),
    );
  }

  void _forceLogout() {
    _local.clear();
    _onLogout();
  }
}
