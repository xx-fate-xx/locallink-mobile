import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import '../constants/api_constants.dart';
import 'auth_refresh_interceptor.dart';
import '../../features/auth/data/datasources/auth_local_datasource.dart';
import '../../features/auth/data/datasources/auth_remote_datasource.dart';

/// Настроенный Dio client для всех API запросов
class DioClient {
  static const String _backoffRetryAttemptKey = '__retry_backoff_attempt';
  static const String requestSourceKey = '__request_source';
  static const String _baseUrlFallbackAttemptKey =
      '__base_url_fallback_attempt';
  static const int _maxBackoffRetries = 3;
  static const bool _verboseHttpLogs = bool.fromEnvironment(
    'VERBOSE_HTTP_LOGS',
    defaultValue: false,
  );
  static String? _stickyBaseUrl;

  // Global rate limiter for base URL fallback to prevent infinite retry loops
  // when the fallback host is also unreachable.
  static int _baseUrlFallbackCount = 0;
  static DateTime? _lastBaseUrlFallbackTime;
  static const int _maxBaseUrlFallbacks = 2;
  static const Duration _baseUrlFallbackCooldown = Duration(seconds: 30);

  late final Dio _dio;

  static String get currentBaseUrl {
    final sticky = _stickyBaseUrl?.trim();
    if (sticky != null && sticky.isNotEmpty) {
      return sticky;
    }
    return ApiConstants.baseUrl;
  }

  static String get currentBaseOrigin {
    final uri = Uri.parse(currentBaseUrl);
    return '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
  }

  Dio get dio => _dio;

  DioClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(
          milliseconds: ApiConstants.connectionTimeout,
        ),
        receiveTimeout: const Duration(
          milliseconds: ApiConstants.receiveTimeout,
        ),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Добавляем interceptors
    _dio.interceptors.add(
      // Custom error interceptor для логирования
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final stickyBaseUrl = _stickyBaseUrl;
          if (stickyBaseUrl != null && stickyBaseUrl.isNotEmpty) {
            options.baseUrl = stickyBaseUrl;
          }

          if (kDebugMode) {
            final source =
                options.extra[requestSourceKey]?.toString().trim().isNotEmpty ==
                    true
                ? options.extra[requestSourceKey].toString().trim()
                : 'unknown';
            debugPrint(
              '🟦 API REQ [source=$source] '
              '${options.method.toUpperCase()} ${options.path}',
            );
          }

          handler.next(options);
        },
        onResponse: (response, handler) {
          if (kDebugMode) {
            final source =
                response.requestOptions.extra[requestSourceKey]
                        ?.toString()
                        .trim()
                        .isNotEmpty ==
                    true
                ? response.requestOptions.extra[requestSourceKey]
                      .toString()
                      .trim()
                : 'unknown';
            debugPrint(
              '🟩 API RES [source=$source] '
              '${response.requestOptions.method.toUpperCase()} '
              '${response.requestOptions.path} '
              'status=${response.statusCode}',
            );
          }

          handler.next(response);
        },
        onError: (error, handler) async {
          if (kDebugMode) {
            final source =
                error.requestOptions.extra[requestSourceKey]
                        ?.toString()
                        .trim()
                        .isNotEmpty ==
                    true
                ? error.requestOptions.extra[requestSourceKey].toString().trim()
                : 'unknown';
            debugPrint('🔴 DIO ERROR: ${error.type}');
            debugPrint('🔴 Source: $source');
            debugPrint('🔴 Message: ${error.message}');
            debugPrint('🔴 Status Code: ${error.response?.statusCode}');
            if (error.response?.data != null) {
              debugPrint('🔴 Response Data: ${error.response?.data}');
            }
            debugPrint('🔴 Full Error: $error');
          }

          final options = error.requestOptions;
          final alreadyRetried =
              options.extra['__retry_on_connect_timeout'] == true;
          final alreadyRetriedOnUnknownParse =
              options.extra['__retry_on_unknown_parse'] == true;
          final isConnectionTimeout =
              error.type == DioExceptionType.connectionTimeout;
          final isConnectionError =
              error.type == DioExceptionType.connectionError;
          final isUnknownSocketLikeError =
              error.type == DioExceptionType.unknown &&
              error.error is SocketException;
          // HttpException (e.g. "Connection closed while receiving data") means
          // the server IS reachable but returned a broken response. This should
          // NOT trigger a host switch — only retry on the same host.
          final isUnknownHttpResponseError =
              error.type == DioExceptionType.unknown &&
              error.error is HttpException;
          final normalizedUnknownMessage =
              (error.error?.toString() ?? error.message ?? '').toLowerCase();
          final isUnknownConnectionReset =
              error.type == DioExceptionType.unknown &&
              (normalizedUnknownMessage.contains('connection reset') ||
                  normalizedUnknownMessage.contains('connection aborted') ||
                  normalizedUnknownMessage.contains('broken pipe') ||
                  normalizedUnknownMessage.contains(
                    'software caused connection abort',
                  ));
          final isUnknownParseFailure =
              error.type == DioExceptionType.unknown &&
              (error.error is FormatException ||
                  (error.error?.toString() ?? '').contains('FormatException'));
          final isGetRequest = options.method.toUpperCase() == 'GET';

          if ((isConnectionError ||
                  isUnknownSocketLikeError ||
                  isUnknownConnectionReset) &&
              isGetRequest &&
              options.extra[_baseUrlFallbackAttemptKey] != true &&
              ApiConstants.isEmulatorHostBaseUrl) {
            // ── Global rate limit on base URL fallback ──
            // Prevents infinite retry when the fallback host is also unreachable.
            if (_baseUrlFallbackCount >= _maxBaseUrlFallbacks) {
              final now = DateTime.now();
              final sinceLast = _lastBaseUrlFallbackTime != null
                  ? now.difference(_lastBaseUrlFallbackTime!)
                  : null;
              if (sinceLast == null || sinceLast < _baseUrlFallbackCooldown) {
                if (kDebugMode) {
                  debugPrint(
                    '🟡 BASE_URL FALLBACK SKIPPED: rate limit '
                    '($_baseUrlFallbackCount/$_maxBaseUrlFallbacks)'
                    ' — passing original error to caller',
                  );
                }
                return handler.next(error);
              }
              // Cooldown expired — reset counter
              _baseUrlFallbackCount = 0;
            }

            final fallbackBaseUrl = ApiConstants.deviceBaseUrl;
            final fallbackHost = Uri.tryParse(
              fallbackBaseUrl,
            )?.host.toLowerCase();
            final currentHost = Uri.tryParse(
              options.baseUrl,
            )?.host.toLowerCase();

            if (fallbackHost != null &&
                fallbackHost.isNotEmpty &&
                fallbackHost != currentHost) {
              // Increment global fallback counter BEFORE making the retry
              _baseUrlFallbackCount++;
              _lastBaseUrlFallbackTime = DateTime.now();

              // Switch immediately to device URL to avoid repeating emulator-host
              // failures on subsequent requests while fallback request is in flight.
              _setStickyBaseUrl(fallbackBaseUrl);

              final retryOptions = options.copyWith(
                baseUrl: fallbackBaseUrl,
                extra: {...options.extra, _baseUrlFallbackAttemptKey: true},
              );

              if (kDebugMode) {
                debugPrint(
                  '🟡 BASE_URL FALLBACK #$_baseUrlFallbackCount: '
                  '${options.baseUrl} -> $fallbackBaseUrl for ${options.path}',
                );
              }

              try {
                final response = await _dio.fetch(retryOptions);
                _setStickyBaseUrl(fallbackBaseUrl);
                return handler.resolve(response);
              } catch (retryError) {
                // Fallback failed — clear sticky URL so subsequent requests
                // go back to the original base URL.
                _clearStickyBaseUrl();

                if (retryError is DioException) {
                  return handler.reject(retryError);
                }
              }
            }
          }

          // HttpException means the server was reachable but closed the connection
          // while sending the response (e.g. Transfer-Encoding issues on dev server).
          // Retry once on the SAME host — do NOT switch hosts.
          if (isUnknownHttpResponseError &&
              isGetRequest &&
              options.extra['__retry_on_http_exception'] != true) {
            options.extra['__retry_on_http_exception'] = true;
            if (kDebugMode) {
              debugPrint(
                '🟡 RETRY (same host) ${options.path} after HttpException: ${error.error}',
              );
            }
            try {
              final response = await _dio.fetch(options);
              return handler.resolve(response);
            } catch (retryError) {
              if (retryError is DioException) {
                return handler.reject(retryError);
              }
            }
          }

          if (_canRetryOnServerThrottle(error, options, isGetRequest)) {
            final currentAttempt =
                (options.extra[_backoffRetryAttemptKey] as int?) ?? 0;
            options.extra[_backoffRetryAttemptKey] = currentAttempt + 1;

            final backoffDelay = _resolveBackoffDelay(error, currentAttempt);

            if (kDebugMode) {
              debugPrint(
                '🟡 RETRY GET ${options.path} in ${backoffDelay.inMilliseconds}ms '
                '(attempt ${currentAttempt + 1}/$_maxBackoffRetries, status=${error.response?.statusCode})',
              );
            }

            try {
              await Future<void>.delayed(backoffDelay);
              final response = await _dio.fetch(options);
              return handler.resolve(response);
            } catch (retryError) {
              if (retryError is DioException) {
                return handler.reject(retryError);
              }
            }
          }

          if (isConnectionTimeout && isGetRequest && !alreadyRetried) {
            options.extra['__retry_on_connect_timeout'] = true;

            try {
              await Future<void>.delayed(const Duration(milliseconds: 350));
              final response = await _dio.fetch(options);
              return handler.resolve(response);
            } catch (retryError) {
              if (retryError is DioException) {
                return handler.reject(retryError);
              }
            }
          }

          if (isUnknownParseFailure &&
              isGetRequest &&
              !alreadyRetriedOnUnknownParse) {
            options.extra['__retry_on_unknown_parse'] = true;

            try {
              await Future<void>.delayed(const Duration(milliseconds: 220));
              final response = await _dio.fetch(options);
              return handler.resolve(response);
            } catch (retryError) {
              if (retryError is DioException) {
                return handler.reject(retryError);
              }
            }
          }

          return handler.next(error);
        },
      ),
    );

    if (kDebugMode && _verboseHttpLogs) {
      _dio.interceptors.add(
        PrettyDioLogger(
          requestHeader: false,
          requestBody: false,
          responseBody: false,
          responseHeader: false,
          error: true,
          compact: true,
          maxWidth: 90,
        ),
      );
    }
  }

  static Options withRequestSource({Options? options, required String source}) {
    final mergedExtra = <String, dynamic>{
      ...?options?.extra,
      requestSourceKey: source,
    };

    if (options == null) {
      return Options(extra: mergedExtra);
    }

    return options.copyWith(extra: mergedExtra);
  }

  bool _canRetryOnServerThrottle(
    DioException error,
    RequestOptions options,
    bool isGetRequest,
  ) {
    if (!isGetRequest) {
      return false;
    }

    if (error.type == DioExceptionType.cancel) {
      return false;
    }

    final statusCode = error.response?.statusCode;
    if (statusCode != 429 && statusCode != 503) {
      return false;
    }

    final currentAttempt =
        (options.extra[_backoffRetryAttemptKey] as int?) ?? 0;
    if (currentAttempt >= _maxBackoffRetries) {
      return false;
    }

    return true;
  }

  Duration _resolveBackoffDelay(DioException error, int currentAttempt) {
    final retryAfterHeader = error.response?.headers.value('retry-after');
    final retryAfterSeconds = int.tryParse((retryAfterHeader ?? '').trim());
    if (retryAfterSeconds != null && retryAfterSeconds > 0) {
      final cappedSeconds = retryAfterSeconds > 8 ? 8 : retryAfterSeconds;
      return Duration(seconds: cappedSeconds);
    }

    const schedule = <Duration>[
      Duration(milliseconds: 300),
      Duration(milliseconds: 800),
      Duration(milliseconds: 1500),
    ];

    if (currentAttempt < 0) {
      return schedule.first;
    }

    if (currentAttempt >= schedule.length) {
      return schedule.last;
    }

    return schedule[currentAttempt];
  }

  void _setStickyBaseUrl(String baseUrl) {
    final normalized = baseUrl.trim();
    if (normalized.isEmpty) {
      return;
    }

    _stickyBaseUrl = normalized;
    _dio.options.baseUrl = normalized;

    if (kDebugMode) {
      debugPrint(
        '🟡 BASE_URL STICKY: using $normalized for subsequent requests',
      );
    }
  }

  /// Clear sticky base URL — subsequent requests will use [ApiConstants.baseUrl].
  void _clearStickyBaseUrl() {
    if (_stickyBaseUrl == null) {
      return;
    }

    _stickyBaseUrl = null;
    _dio.options.baseUrl = ApiConstants.baseUrl;

    if (kDebugMode) {
      debugPrint(
        '🟡 BASE_URL UNSTICK: reset to ${ApiConstants.baseUrl}',
      );
    }
  }

  void setBaseUrlOverride(String baseUrl) {
    _setStickyBaseUrl(baseUrl);
  }

  /// Добавить токен в headers
  void setAuthToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  /// Удалить токен из headers
  void removeAuthToken() {
    _dio.options.headers.remove('Authorization');
  }

  /// Wire up the JWT refresh interceptor. Call once after DI is ready.
  void setupRefreshInterceptor({
    required AuthLocalDataSource local,
    required AuthRemoteDataSource remote,
    required void Function(String accessToken) onTokensRefreshed,
    required void Function() onLogout,
  }) {
    _dio.interceptors.add(
      AuthRefreshInterceptor(
        local: local,
        remote: remote,
        dio: _dio,
        onTokensRefreshed: onTokensRefreshed,
        onLogout: onLogout,
      ),
    );
  }

  /// Установить язык
  void setLanguage(String languageCode) {
    _dio.options.headers['Accept-Language'] = languageCode;
  }

  // ═══════════════════════════════════════════════════════════════
  //                       CONVENIENCE METHODS
  // ═══════════════════════════════════════════════════════════════

  /// GET запрос
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async {
    return await _dio.get(
      path,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
      onReceiveProgress: onReceiveProgress,
    );
  }

  /// POST запрос
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    return await _dio.post(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      onReceiveProgress: onReceiveProgress,
    );
  }

  /// PUT запрос
  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    return await _dio.put(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      onReceiveProgress: onReceiveProgress,
    );
  }

  /// PATCH запрос
  Future<Response> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    return await _dio.patch(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
      onReceiveProgress: onReceiveProgress,
    );
  }

  /// DELETE запрос
  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return await _dio.delete(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  /// Загрузка файла (multipart)
  Future<Response> uploadFile(
    String path,
    String filePath, {
    String fieldName = 'file',
    Map<String, dynamic>? data,
    ProgressCallback? onSendProgress,
  }) async {
    final formData = FormData.fromMap({
      fieldName: await MultipartFile.fromFile(filePath),
      ...?data,
    });

    return await post(path, data: formData, onSendProgress: onSendProgress);
  }

  /// Загрузка нескольких файлов
  Future<Response> uploadMultipleFiles(
    String path,
    List<String> filePaths, {
    String fieldName = 'files',
    Map<String, dynamic>? data,
    ProgressCallback? onSendProgress,
  }) async {
    final files = await Future.wait(
      filePaths.map((path) => MultipartFile.fromFile(path)),
    );

    final formData = FormData.fromMap({fieldName: files, ...?data});

    return await post(path, data: formData, onSendProgress: onSendProgress);
  }
}
