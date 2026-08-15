import 'package:dio/dio.dart';
import '../errors/exceptions.dart';

/// Interceptor для обработки токенов и ошибок API
class ApiInterceptor extends Interceptor {
  final Dio dio;
  final Future<String?> Function() getAccessToken;
  final Future<String?> Function() getRefreshToken;
  final Future<void> Function(String token) saveAccessToken;
  final Future<void> Function() onUnauthorized;

  ApiInterceptor({
    required this.dio,
    required this.getAccessToken,
    required this.getRefreshToken,
    required this.saveAccessToken,
    required this.onUnauthorized,
  });

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Автоматически добавляем токен к каждому запросу
    final token = await getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    super.onRequest(options, handler);
  }

  @override
  void onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // Обработка 401 - попытка обновить токен
    if (err.response?.statusCode == 401) {
      // Пытаемся обновить токен
      final isRefreshed = await _refreshToken();

      if (isRefreshed) {
        // Повторяем оригинальный запрос с новым токеном
        try {
          final response = await _retry(err.requestOptions);
          return handler.resolve(response);
        } catch (e) {
          // Если повторный запрос тоже упал
          await onUnauthorized();
          return handler.reject(err);
        }
      } else {
        // Не удалось обновить токен - разлогиниваем
        await onUnauthorized();
        return handler.reject(err);
      }
    }

    // Преобразуем DioException в наши кастомные исключения
    final exception = _handleError(err);
    
    return handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        error: exception,
        response: err.response,
        type: err.type,
      ),
    );
  }

  /// Попытка обновить access token через refresh token
  Future<bool> _refreshToken() async {
    try {
      final refreshToken = await getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        return false;
      }

      // Запрос на обновление токена
      final response = await dio.post(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      if (response.statusCode == 200) {
        final newAccessToken = response.data['access_token'] as String?;
        if (newAccessToken != null) {
          await saveAccessToken(newAccessToken);
          return true;
        }
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  /// Повторить запрос с новым токеном
  Future<Response> _retry(RequestOptions requestOptions) async {
    final token = await getAccessToken();
    
    final options = Options(
      method: requestOptions.method,
      headers: {
        ...requestOptions.headers,
        'Authorization': 'Bearer $token',
      },
    );

    return dio.request(
      requestOptions.path,
      data: requestOptions.data,
      queryParameters: requestOptions.queryParameters,
      options: options,
    );
  }

  /// Преобразование DioException в наши исключения
  Exception _handleError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return TimeoutException();

      case DioExceptionType.badResponse:
        return _handleResponseError(error.response);

      case DioExceptionType.cancel:
        return AppException('Запрос отменен');

      case DioExceptionType.connectionError:
        return NetworkException();

      case DioExceptionType.badCertificate:
        return AppException('Ошибка SSL сертификата');

      case DioExceptionType.unknown:
        if (error.error != null && error.error.toString().contains('SocketException')) {
          return NetworkException();
        }
        return UnknownException(error.message ?? 'Неизвестная ошибка');
    }
  }

  /// Обработка ошибок по статус коду
  Exception _handleResponseError(Response? response) {
    if (response == null) {
      return ServerException();
    }

    final statusCode = response.statusCode ?? 0;
    final message = _extractErrorMessage(response);

    switch (statusCode) {
      case 400:
        return AppException(message, statusCode: 400);

      case 401:
        return UnauthorizedException(message);

      case 403:
        return ForbiddenException(message);

      case 404:
        return NotFoundException(message);

      case 422:
        final errors = _extractValidationErrors(response);
        return ValidationException(message, errors: errors);

      case 500:
      case 501:
      case 502:
      case 503:
        return ServerException(message, statusCode);

      default:
        if (statusCode >= 400 && statusCode < 500) {
          return AppException(message, statusCode: statusCode);
        } else if (statusCode >= 500) {
          return ServerException(message, statusCode);
        } else {
          return UnknownException(message);
        }
    }
  }

  /// Извлечение сообщения об ошибке из response
  String _extractErrorMessage(Response response) {
    try {
      final data = response.data;

      if (data is Map) {
        // Пытаемся найти сообщение в разных форматах
        if (data.containsKey('message')) {
          return data['message'] as String;
        }
        if (data.containsKey('error')) {
          final error = data['error'];
          if (error is String) return error;
          if (error is Map && error.containsKey('message')) {
            return error['message'] as String;
          }
        }
      }

      return 'Ошибка сервера';
    } catch (e) {
      return 'Ошибка сервера';
    }
  }

  /// Извлечение ошибок валидации
  Map<String, List<String>>? _extractValidationErrors(Response response) {
    try {
      final data = response.data;

      if (data is Map && data.containsKey('errors')) {
        final errors = data['errors'];
        if (errors is Map) {
          return errors.map((key, value) {
            if (value is List) {
              return MapEntry(
                key.toString(),
                value.map((e) => e.toString()).toList(),
              );
            }
            return MapEntry(key.toString(), [value.toString()]);
          });
        }
      }

      return null;
    } catch (e) {
      return null;
    }
  }
}
