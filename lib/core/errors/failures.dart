import 'package:equatable/equatable.dart';

/// Базовый класс для всех Failures
/// Используется в Either<Failure, Data> паттерне
abstract class Failure extends Equatable {
  final String message;

  const Failure(this.message);

  @override
  String toString() => message;

  @override
  List<Object?> get props => [message];
}

// ═══════════════════════════════════════════════════════════════
//                        SERVER FAILURES
// ═══════════════════════════════════════════════════════════════

/// Ошибка сервера (5xx)
class ServerFailure extends Failure {
  const ServerFailure([String message = 'Ошибка сервера']) : super(message);
}

/// Неавторизованный доступ (401)
class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure([String message = 'Требуется авторизация'])
      : super(message);
}

/// Доступ запрещен (403)
class ForbiddenFailure extends Failure {
  const ForbiddenFailure([String message = 'Доступ запрещен']) : super(message);
}

/// Ресурс не найден (404)
class NotFoundFailure extends Failure {
  const NotFoundFailure([String message = 'Данные не найдены']) : super(message);
}

/// Ошибка валидации (422)
class ValidationFailure extends Failure {
  final Map<String, List<String>>? errors;

  const ValidationFailure(
    String message, {
    this.errors,
  }) : super(message);

  @override
  List<Object?> get props => [message, errors];
}

/// Общая ошибка API
class ApiFailure extends Failure {
  final int? statusCode;

  const ApiFailure(
    String message, {
    this.statusCode,
  }) : super(message);

  @override
  List<Object?> get props => [message, statusCode];
}

// ═══════════════════════════════════════════════════════════════
//                       NETWORK FAILURES
// ═══════════════════════════════════════════════════════════════

/// Нет интернет-соединения
class NetworkFailure extends Failure {
  const NetworkFailure([String message = 'Нет подключения к интернету'])
      : super(message);
}

/// Превышено время ожидания
class TimeoutFailure extends Failure {
  const TimeoutFailure([String message = 'Превышено время ожидания запроса'])
      : super(message);
}

// ═══════════════════════════════════════════════════════════════
//                        CACHE FAILURES
// ═══════════════════════════════════════════════════════════════

/// Ошибка кеша
class CacheFailure extends Failure {
  const CacheFailure([String message = 'Ошибка локального хранилища'])
      : super(message);
}

// ═══════════════════════════════════════════════════════════════
//                      LOCATION FAILURES
// ═══════════════════════════════════════════════════════════════

/// Ошибка получения геолокации
class LocationFailure extends Failure {
  const LocationFailure([String message = 'Ошибка получения местоположения'])
      : super(message);
}

/// Разрешение на геолокацию не предоставлено
class LocationPermissionFailure extends Failure {
  const LocationPermissionFailure(
      [String message = 'Доступ к геолокации не предоставлен'])
      : super(message);
}

/// Геолокация отключена на устройстве
class LocationDisabledFailure extends Failure {
  const LocationDisabledFailure(
      [String message = 'Геолокация отключена на устройстве'])
      : super(message);
}

// ═══════════════════════════════════════════════════════════════
//                       IMAGE FAILURES
// ═══════════════════════════════════════════════════════════════

/// Ошибка при работе с изображением
class ImageFailure extends Failure {
  const ImageFailure([String message = 'Ошибка при работе с изображением'])
      : super(message);
}

/// Изображение слишком большое
class ImageTooLargeFailure extends Failure {
  const ImageTooLargeFailure(
      [String message = 'Размер изображения превышает допустимый'])
      : super(message);
}

/// Неподдерживаемый формат изображения
class UnsupportedImageFormatFailure extends Failure {
  const UnsupportedImageFormatFailure(
      [String message = 'Неподдерживаемый формат изображения'])
      : super(message);
}

// ═══════════════════════════════════════════════════════════════
//                      GENERAL FAILURES
// ═══════════════════════════════════════════════════════════════

/// Общая неизвестная ошибка
class UnknownFailure extends Failure {
  const UnknownFailure([String message = 'Неизвестная ошибка']) : super(message);
}

/// Ошибка парсинга данных
class ParsingFailure extends Failure {
  const ParsingFailure([String message = 'Ошибка обработки данных'])
      : super(message);
}
