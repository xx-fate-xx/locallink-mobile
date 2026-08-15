import 'package:locallink/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import '../constants/app_constants.dart';

/// Класс с форматтерами для отображения данных
class Formatters {
  Formatters._();

  // ═══════════════════════════════════════════════════════════════
  //                          DATE & TIME
  // ═══════════════════════════════════════════════════════════════

  /// Форматирование даты (01.02.2024)
  static String date(DateTime dateTime) {
    return DateFormat(AppConstants.dateFormat).format(dateTime);
  }

  /// Форматирование времени (14:30)
  static String time(DateTime dateTime) {
    return DateFormat(AppConstants.timeFormat).format(dateTime);
  }

  /// Форматирование даты и времени (01.02.2024 14:30)
  static String dateTime(DateTime dateTime) {
    return DateFormat(AppConstants.dateTimeFormat).format(dateTime);
  }

  /// Относительное время (5 минут назад, вчера, 2 дня назад)
  static String relativeTime(DateTime dateTime, AppLocalizations l10n) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return l10n.timeJustNow;
    } else if (difference.inMinutes < 60) {
      return l10n.timeMinutesAgo(difference.inMinutes);
    } else if (difference.inHours < 24) {
      return l10n.timeHoursAgo(difference.inHours);
    } else if (difference.inDays == 1) {
      return l10n.timeYesterday;
    } else if (difference.inDays < 7) {
      return l10n.timeDaysAgo(difference.inDays);
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return l10n.timeWeeksAgo(weeks);
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return l10n.timeMonthsAgo(months);
    } else {
      final years = (difference.inDays / 365).floor();
      return l10n.timeYearsAgo(years);
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //                            MONEY
  // ═══════════════════════════════════════════════════════════════

  /// Форматирование цены (1 000 000 сум)
  static String price(num amount, {String? currency}) {
    final formatter = NumberFormat('#,###', 'ru_RU');
    final formattedAmount = formatter.format(amount);
    final currencySymbol = currency ?? AppConstants.currencySymbol;
    return '$formattedAmount $currencySymbol';
  }

  /// Компактное форматирование больших чисел (1.5M, 2K)
  static String compactNumber(num number) {
    if (number < 1000) return number.toString();
    if (number < 1000000) return '${(number / 1000).toStringAsFixed(1)}K';
    if (number < 1000000000) return '${(number / 1000000).toStringAsFixed(1)}M';
    return '${(number / 1000000000).toStringAsFixed(1)}B';
  }

  // ═══════════════════════════════════════════════════════════════
  //                          DISTANCE
  // ═══════════════════════════════════════════════════════════════

  /// Форматирование расстояния
  static String distance(double distanceInKm) {
    if (distanceInKm < 1) {
      final meters = (distanceInKm * 1000).round();
      return '$meters м';
    } else if (distanceInKm < 10) {
      return '${distanceInKm.toStringAsFixed(1)} км';
    } else {
      return '${distanceInKm.round()} км';
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //                          PHONE
  // ═══════════════════════════════════════════════════════════════

  /// Форматирование номера телефона (+998 90 123 45 67)
  static String phone(String phone) {
    // Удаляем все символы кроме цифр
    final digitsOnly = phone.replaceAll(RegExp(r'\D'), '');

    // Если номер начинается с 998 (Узбекистан)
    if (digitsOnly.startsWith('998') && digitsOnly.length == 12) {
      return '+${digitsOnly.substring(0, 3)} ${digitsOnly.substring(3, 5)} ${digitsOnly.substring(5, 8)} ${digitsOnly.substring(8, 10)} ${digitsOnly.substring(10)}';
    }

    // Общий формат
    if (digitsOnly.length >= 10) {
      return '+${digitsOnly.substring(0, digitsOnly.length - 10)} ${digitsOnly.substring(digitsOnly.length - 10)}';
    }

    return phone;
  }

  // ═══════════════════════════════════════════════════════════════
  //                        FILE SIZE
  // ═══════════════════════════════════════════════════════════════

  /// Форматирование размера файла (1.5 MB, 256 KB)
  static String fileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  // ═══════════════════════════════════════════════════════════════
  //                          TEXT
  // ═══════════════════════════════════════════════════════════════

  /// Обрезать текст с многоточием
  static String truncate(String text, int maxLength) {
    if (text.length <= maxLength) return text;
    return '${text.substring(0, maxLength)}...';
  }

  /// Первая буква заглавная
  static String capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1).toLowerCase();
  }

  /// Каждое слово с заглавной буквы
  static String capitalizeWords(String text) {
    return text.split(' ').map((word) => capitalize(word)).join(' ');
  }

  // ═══════════════════════════════════════════════════════════════
  //                      HELPER METHODS
  // ═══════════════════════════════════════════════════════════════
}
