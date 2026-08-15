/// Базовое исключение приложения
class AppException implements Exception {
  final String message;
  final int? statusCode;

  AppException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

// ═══════════════════════════════════════════════════════════════
//                        SERVER EXCEPTIONS
// ═══════════════════════════════════════════════════════════════

/// Исключение сервера (5xx)
class ServerException extends AppException {
  ServerException([String message = 'Ошибка сервера', int? statusCode])
      : super(message, statusCode: statusCode);
}

/// Неавторизованный доступ (401)
class UnauthorizedException extends AppException {
  UnauthorizedException([String message = 'Требуется авторизация'])
      : super(message, statusCode: 401);
}

/// Доступ запрещен (403)
class ForbiddenException extends AppException {
  ForbiddenException([String message = 'Доступ запрещен'])
      : super(message, statusCode: 403);
}

/// Ресурс не найден (404)
class NotFoundException extends AppException {
  NotFoundException([String message = 'Данные не найдены'])
      : super(message, statusCode: 404);
}

/// Ошибка валидации (422)
class ValidationException extends AppException {
  final Map<String, List<String>>? errors;

  ValidationException(
    String message, {
    this.errors,
  }) : super(message, statusCode: 422);

  @override
  String toString() {
    if (errors == null || errors!.isEmpty) return message;

    final errorMessages = errors!.entries
        .map((entry) => '${entry.key}: ${entry.value.join(', ')}')
        .join('\n');

    return '$message\n$errorMessages';
  }
}

// ═══════════════════════════════════════════════════════════════
//                       NETWORK EXCEPTIONS
// ═══════════════════════════════════════════════════════════════

/// Нет интернет-соединения
class NetworkException extends AppException {
  NetworkException([String message = 'Нет подключения к интернету'])
      : super(message);
}

/// Превышено время ожидания
class TimeoutException extends AppException {
  TimeoutException([String message = 'Превышено время ожидания запроса'])
      : super(message);
}

// ═══════════════════════════════════════════════════════════════
//                        CACHE EXCEPTIONS
// ═══════════════════════════════════════════════════════════════

/// Исключение кеша
class CacheException extends AppException {
  CacheException([String message = 'Ошибка локального хранилища'])
      : super(message);
}

/// Данные не найдены в кеше
class CacheNotFoundException extends CacheException {
  CacheNotFoundException([String message = 'Данные не найдены в кеше'])
      : super(message);
}

// ═══════════════════════════════════════════════════════════════
//                      LOCATION EXCEPTIONS
// ═══════════════════════════════════════════════════════════════

/// Исключение геолокации
class LocationException extends AppException {
  LocationException([String message = 'Ошибка получения местоположения'])
      : super(message);
}

/// Разрешение на геолокацию не предоставлено
class LocationPermissionException extends LocationException {
  LocationPermissionException(
      [String message = 'Доступ к геолокации не предоставлен'])
      : super(message);
}

/// Геолокация отключена
class LocationDisabledException extends LocationException {
  LocationDisabledException(
      [String message = 'Геолокация отключена на устройстве'])
      : super(message);
}

// ═══════════════════════════════════════════════════════════════
//                       IMAGE EXCEPTIONS
// ═══════════════════════════════════════════════════════════════

/// Исключение при работе с изображением
class ImageException extends AppException {
  ImageException([String message = 'Ошибка при работе с изображением'])
      : super(message);
}

/// Изображение слишком большое
class ImageTooLargeException extends ImageException {
  ImageTooLargeException(
      [String message = 'Размер изображения превышает допустимый'])
      : super(message);
}

/// Неподдерживаемый формат изображения
class UnsupportedImageFormatException extends ImageException {
  UnsupportedImageFormatException(
      [String message = 'Неподдерживаемый формат изображения'])
      : super(message);
}

// ═══════════════════════════════════════════════════════════════
//                      GENERAL EXCEPTIONS
// ═══════════════════════════════════════════════════════════════

/// Ошибка парсинга данных
class ParsingException extends AppException {
  ParsingException([String message = 'Ошибка обработки данных']) : super(message);
}

/// Неизвестная ошибка
class UnknownException extends AppException {
  UnknownException([String message = 'Неизвестная ошибка']) : super(message);
}
