import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// Простой логгер для приложения
/// Использует logger пакет в debug режиме
class AppLogger {
  static const bool _chatVerboseLogsEnabled = false;

  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 5,
      lineLength: 80,
      colors: true,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
    ),
    level: kDebugMode ? Level.debug : Level.warning,
  );

  /// Debug log (только в debug режиме)
  static void d(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    if (kDebugMode) {
      _logger.d(message, error: error, stackTrace: stackTrace);
    }
  }

  static bool get isDebug => kDebugMode;

  static bool get isChatVerboseEnabled => kDebugMode && _chatVerboseLogsEnabled;

  /// Info log
  static void i(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    _logger.i(message, error: error, stackTrace: stackTrace);
  }

  /// Warning log
  static void w(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    _logger.w(message, error: error, stackTrace: stackTrace);
  }

  /// Error log
  static void e(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    _logger.e(message, error: error, stackTrace: stackTrace);
  }

  /// Fatal error log
  static void f(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    _logger.f(message, error: error, stackTrace: stackTrace);
  }

  /// Network request log
  static void request(String method, String url, {dynamic data}) {
    if (kDebugMode) {
      _logger.d('🌐 $method $url${data != null ? '\nData: $data' : ''}');
    }
  }

  /// Network response log
  static void response(int statusCode, String url, {dynamic data}) {
    if (kDebugMode) {
      final emoji = statusCode >= 200 && statusCode < 300 ? '✅' : '❌';
      _logger.d('$emoji [$statusCode] $url${data != null ? '\nData: $data' : ''}');
    }
  }
}
