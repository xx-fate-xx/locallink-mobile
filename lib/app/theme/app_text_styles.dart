import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Текстовые стили приложения
class AppTextStyles {
  AppTextStyles._();

  // ═══════════════════════════════════════════════════════════════
  //                         HEADINGS
  // ═══════════════════════════════════════════════════════════════

  /// H1 - Главные заголовки (32px, Bold)
  static const TextStyle h1 = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.bold,
    height: 1.2,
    letterSpacing: -0.5,
  );

  /// H2 - Подзаголовки (28px, Bold)
  static const TextStyle h2 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.bold,
    height: 1.2,
    letterSpacing: -0.5,
  );

  /// H3 - Секции (24px, SemiBold)
  static const TextStyle h3 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: -0.3,
  );

  /// H4 - Подсекции (20px, SemiBold)
  static const TextStyle h4 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: -0.2,
  );

  /// H5 - Маленькие заголовки (18px, SemiBold)
  static const TextStyle h5 = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  /// H6 - Самые маленькие заголовки (16px, SemiBold)
  static const TextStyle h6 = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  // ═══════════════════════════════════════════════════════════════
  //                         BODY TEXT
  // ═══════════════════════════════════════════════════════════════

  /// Основной текст - большой (16px, Regular)
  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  /// Основной текст - средний (14px, Regular)
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  /// Основной текст - маленький (12px, Regular)
  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  // ═══════════════════════════════════════════════════════════════
  //                         LABELS
  // ═══════════════════════════════════════════════════════════════

  /// Лейблы - большие (14px, Medium)
  static const TextStyle labelLarge = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.4,
  );

  /// Лейблы - средние (12px, Medium)
  static const TextStyle labelMedium = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.4,
  );

  /// Лейблы - маленькие (10px, Medium)
  static const TextStyle labelSmall = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0.5,
  );

  // ═══════════════════════════════════════════════════════════════
  //                         BUTTONS
  // ═══════════════════════════════════════════════════════════════

  /// Текст кнопки - большой (16px, SemiBold)
  static const TextStyle buttonLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0.5,
  );

  /// Текст кнопки - средний (14px, SemiBold)
  static const TextStyle buttonMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0.5,
  );

  /// Текст кнопки - маленький (12px, SemiBold)
  static const TextStyle buttonSmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0.5,
  );

  // ═══════════════════════════════════════════════════════════════
  //                         CAPTIONS
  // ═══════════════════════════════════════════════════════════════

  /// Подпись (11px, Regular)
  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.3,
  );

  /// Подпись жирная (11px, Medium)
  static const TextStyle captionBold = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );

  // ═══════════════════════════════════════════════════════════════
  //                      SPECIAL STYLES
  // ═══════════════════════════════════════════════════════════════

  /// Цена - большая (24px, Bold)
  static const TextStyle priceLarge = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    height: 1.2,
  );

  /// Цена - средняя (18px, Bold)
  static const TextStyle priceMedium = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    height: 1.2,
  );

  /// Цена - маленькая (14px, SemiBold)
  static const TextStyle priceSmall = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  /// Перечеркнутая цена (14px, Regular, strikethrough)
  static const TextStyle priceStrikethrough = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.2,
    decoration: TextDecoration.lineThrough,
  );

  /// Табы (14px, SemiBold)
  static const TextStyle tab = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  /// Верхний индекс (например, для бейджей)
  static const TextStyle overline = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 1.2,
  );

  /// Моноширинный (для кодов, ID)
  static const TextStyle monospace = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    fontFamily: 'monospace',
    height: 1.4,
  );

  // ═══════════════════════════════════════════════════════════════
  //                     HELPER METHODS
  // ═══════════════════════════════════════════════════════════════

  /// Создать TextTheme для светлой темы
  static TextTheme lightTextTheme() {
    return TextTheme(
      // Display
      displayLarge: h1.copyWith(color: AppColors.textPrimaryLight),
      displayMedium: h2.copyWith(color: AppColors.textPrimaryLight),
      displaySmall: h3.copyWith(color: AppColors.textPrimaryLight),

      // Headline
      headlineLarge: h3.copyWith(color: AppColors.textPrimaryLight),
      headlineMedium: h4.copyWith(color: AppColors.textPrimaryLight),
      headlineSmall: h5.copyWith(color: AppColors.textPrimaryLight),

      // Title
      titleLarge: h4.copyWith(color: AppColors.textPrimaryLight),
      titleMedium: h5.copyWith(color: AppColors.textPrimaryLight),
      titleSmall: h6.copyWith(color: AppColors.textPrimaryLight),

      // Body
      bodyLarge: bodyLarge.copyWith(color: AppColors.textPrimaryLight),
      bodyMedium: bodyMedium.copyWith(color: AppColors.textPrimaryLight),
      bodySmall: bodySmall.copyWith(color: AppColors.textSecondaryLight),

      // Label
      labelLarge: labelLarge.copyWith(color: AppColors.textSecondaryLight),
      labelMedium: labelMedium.copyWith(color: AppColors.textSecondaryLight),
      labelSmall: labelSmall.copyWith(color: AppColors.textTertiaryLight),
    );
  }

  /// Создать TextTheme для темной темы
  static TextTheme darkTextTheme() {
    return TextTheme(
      // Display
      displayLarge: h1.copyWith(color: AppColors.textPrimaryDark),
      displayMedium: h2.copyWith(color: AppColors.textPrimaryDark),
      displaySmall: h3.copyWith(color: AppColors.textPrimaryDark),

      // Headline
      headlineLarge: h3.copyWith(color: AppColors.textPrimaryDark),
      headlineMedium: h4.copyWith(color: AppColors.textPrimaryDark),
      headlineSmall: h5.copyWith(color: AppColors.textPrimaryDark),

      // Title
      titleLarge: h4.copyWith(color: AppColors.textPrimaryDark),
      titleMedium: h5.copyWith(color: AppColors.textPrimaryDark),
      titleSmall: h6.copyWith(color: AppColors.textPrimaryDark),

      // Body
      bodyLarge: bodyLarge.copyWith(color: AppColors.textPrimaryDark),
      bodyMedium: bodyMedium.copyWith(color: AppColors.textPrimaryDark),
      bodySmall: bodySmall.copyWith(color: AppColors.textSecondaryDark),

      // Label
      labelLarge: labelLarge.copyWith(color: AppColors.textSecondaryDark),
      labelMedium: labelMedium.copyWith(color: AppColors.textSecondaryDark),
      labelSmall: labelSmall.copyWith(color: AppColors.textTertiaryDark),
    );
  }
}
