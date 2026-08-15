import 'package:flutter/material.dart';

// ═══════════════════════════════════════════════════════════════
//                      STRING EXTENSIONS
// ═══════════════════════════════════════════════════════════════

extension StringExtensions on String {
  /// Первая буква заглавная
  String capitalize() {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1).toLowerCase()}';
  }

  /// Проверка на валидный email
  bool get isValidEmail {
    return RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
        .hasMatch(this);
  }

  /// Проверка на валидный номер телефона
  bool get isValidPhone {
    final digitsOnly = replaceAll(RegExp(r'\D'), '');
    return digitsOnly.length >= 9 && digitsOnly.length <= 15;
  }

  /// Удалить все пробелы
  String get removeSpaces => replaceAll(' ', '');

  /// Только цифры
  String get digitsOnly => replaceAll(RegExp(r'\D'), '');

  /// Проверка на пустоту (включая пробелы)
  bool get isEmptyOrWhitespace => trim().isEmpty;

  /// Безопасный парсинг в int
  int? get toIntOrNull => int.tryParse(this);

  /// Безопасный парсинг в double
  double? get toDoubleOrNull => double.tryParse(this);
}

// ═══════════════════════════════════════════════════════════════
//                    DATETIME EXTENSIONS
// ═══════════════════════════════════════════════════════════════

extension DateTimeExtensions on DateTime {
  /// Начало дня (00:00:00)
  DateTime get startOfDay => DateTime(year, month, day);

  /// Конец дня (23:59:59)
  DateTime get endOfDay => DateTime(year, month, day, 23, 59, 59);

  /// Проверка на сегодня
  bool get isToday {
    final now = DateTime.now();
    return year == now.year && month == now.month && day == now.day;
  }

  /// Проверка на вчера
  bool get isYesterday {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return year == yesterday.year &&
        month == yesterday.month &&
        day == yesterday.day;
  }

  /// Проверка на эту неделю
  bool get isThisWeek {
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    return isAfter(startOfWeek.startOfDay) && isBefore(now.endOfDay);
  }

  /// Проверка на этот месяц
  bool get isThisMonth {
    final now = DateTime.now();
    return year == now.year && month == now.month;
  }

  /// Проверка на этот год
  bool get isThisYear {
    final now = DateTime.now();
    return year == now.year;
  }

  /// Разница в днях с текущей датой
  int get daysFromNow => DateTime.now().difference(this).inDays;
}

// ═══════════════════════════════════════════════════════════════
//                    BUILDCONTEXT EXTENSIONS
// ═══════════════════════════════════════════════════════════════

extension BuildContextExtensions on BuildContext {
  /// Быстрый доступ к Theme
  ThemeData get theme => Theme.of(this);

  /// Быстрый доступ к TextTheme
  TextTheme get textTheme => theme.textTheme;

  /// Быстрый доступ к ColorScheme
  ColorScheme get colorScheme => theme.colorScheme;

  /// Размер экрана
  Size get screenSize => MediaQuery.of(this).size;

  /// Ширина экрана
  double get screenWidth => screenSize.width;

  /// Высота экрана
  double get screenHeight => screenSize.height;

  /// Проверка на темную тему
  bool get isDarkMode => theme.brightness == Brightness.dark;

  /// Padding (учитывает safe area)
  EdgeInsets get padding => MediaQuery.of(this).padding;

  /// ViewInsets (учитывает клавиатуру)
  EdgeInsets get viewInsets => MediaQuery.of(this).viewInsets;

  /// Показать SnackBar
  void showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Показать ErrorSnackBar
  void showErrorSnackBar(String message) {
    showSnackBar(message, isError: true);
  }

  /// Скрыть клавиатуру
  void hideKeyboard() {
    FocusScope.of(this).unfocus();
  }

  /// Проверка на маленький экран
  bool get isSmallScreen => screenWidth < 600;

  /// Проверка на средний экран
  bool get isMediumScreen => screenWidth >= 600 && screenWidth < 900;

  /// Проверка на большой экран
  bool get isLargeScreen => screenWidth >= 900;
}

// ═══════════════════════════════════════════════════════════════
//                      LIST EXTENSIONS
// ═══════════════════════════════════════════════════════════════

extension ListExtensions<T> on List<T> {
  /// Безопасное получение элемента по индексу
  T? elementAtOrNull(int index) {
    if (index >= 0 && index < length) {
      return this[index];
    }
    return null;
  }

  /// Разделить список на части
  List<List<T>> chunk(int size) {
    final chunks = <List<T>>[];
    for (var i = 0; i < length; i += size) {
      chunks.add(sublist(i, i + size > length ? length : i + size));
    }
    return chunks;
  }
}

// ═══════════════════════════════════════════════════════════════
//                      NUM EXTENSIONS
// ═══════════════════════════════════════════════════════════════

extension NumExtensions on num {
  /// Проверка на положительное число
  bool get isPositive => this > 0;

  /// Проверка на отрицательное число
  bool get isNegative => this < 0;

  /// Проверка на ноль
  bool get isZero => this == 0;

  /// Ограничить значение в диапазоне
  num clampValue(num min, num max) {
    if (this < min) return min;
    if (this > max) return max;
    return this;
  }
}

// ═══════════════════════════════════════════════════════════════
//                    DURATION EXTENSIONS
// ═══════════════════════════════════════════════════════════════

extension DurationExtensions on Duration {
  /// Форматирование в строку (1:30:45)
  String get formattedTime {
    final hours = inHours;
    final minutes = inMinutes.remainder(60);
    final seconds = inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
  }
}
