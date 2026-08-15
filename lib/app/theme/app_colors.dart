import 'package:flutter/material.dart';

/// Цветовая палитра приложения
class AppColors {
  AppColors._();

  // Modern Minimalist palette
  static const Color brandBlue = Color(0xFF3473B1);
  static const Color deepCharcoal = Color(0xFF2B2F36);

  // ═══════════════════════════════════════════════════════════════
  //                         PRIMARY COLORS
  // ═══════════════════════════════════════════════════════════════

  static const Color primary = brandBlue;
  static const Color primaryDark = Color(0xFF2C6297);
  static const Color primaryLight = Color(0xFF5D8EC1);

  static const Color secondary = deepCharcoal;
  static const Color secondaryDark = Color(0xFF23272E);
  static const Color secondaryLight = Color(0xFF4A505A);

  // ═══════════════════════════════════════════════════════════════
  //                        SEMANTIC COLORS
  // ═══════════════════════════════════════════════════════════════

  static const Color success = primaryLight;
  static const Color warning = primaryDark;
  static const Color error = Color(0xFFA83B50);
  static const Color info = brandBlue;

  // ═══════════════════════════════════════════════════════════════
  //                        NEUTRAL COLORS
  // ═══════════════════════════════════════════════════════════════

  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);

  static const Color grey50 = Color(0xFFF9FAFB);
  static const Color grey100 = Color(0xFFF3F4F6);
  static const Color grey200 = Color(0xFFE5E7EB);
  static const Color grey300 = Color(0xFFD1D5DB);
  static const Color grey400 = Color(0xFF9CA3AF);
  static const Color grey500 = Color(0xFF6B7280);
  static const Color grey600 = Color(0xFF4B5563);
  static const Color grey700 = Color(0xFF374151);
  static const Color grey800 = Color(0xFF1F2937);
  static const Color grey900 = Color(0xFF111827);

  // ═══════════════════════════════════════════════════════════════
  //                        BACKGROUND COLORS
  // ═══════════════════════════════════════════════════════════════

  /// Light mode
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color cardLight = Color(0xFFFFFFFF);

  /// Dark mode
  static const Color backgroundDark = Color(0xFF0F172A);
  static const Color surfaceDark = Color(0xFF1E293B);
  static const Color cardDark = Color(0xFF334155);

  // ═══════════════════════════════════════════════════════════════
  //                        TEXT COLORS
  // ═══════════════════════════════════════════════════════════════

  /// Light mode
  static const Color textPrimaryLight = deepCharcoal;
  static const Color textSecondaryLight = Color(0xFF4A505A);
  static const Color textTertiaryLight = Color(0xFF6A717C);

  /// Dark mode
  static const Color textPrimaryDark = Color(0xFFF9FAFB);
  static const Color textSecondaryDark = Color(0xFFD1D5DB);
  static const Color textTertiaryDark = Color(0xFF9CA3AF);

  // ═══════════════════════════════════════════════════════════════
  //                      FEATURE SPECIFIC COLORS
  // ═══════════════════════════════════════════════════════════════

  /// Jobs colors
  static const Color jobsEmergency = Color(0xFFEF4444); // Красный
  static const Color jobsDaily = brandBlue;
  static const Color jobsShortTerm = primaryLight;
  static const Color jobsLongTerm = primaryDark;

  /// Market colors
  static const Color marketSell = primaryLight;
  static const Color marketBuy = brandBlue;
  static const Color marketFree = primaryDark;

  /// Map marker colors
  static const Color markerJob = brandBlue;
  static const Color markerProduct = primaryLight;
  static const Color markerService = primaryDark;

  // ═══════════════════════════════════════════════════════════════
  //                        DIVIDER & BORDER
  // ═══════════════════════════════════════════════════════════════

  static const Color dividerLight = Color(0xFFE5E7EB);
  static const Color dividerDark = Color(0xFF374151);

  static const Color borderLight = Color(0xFFD1D5DB);
  static const Color borderDark = Color(0xFF4B5563);

  // ═══════════════════════════════════════════════════════════════
  //                           SHADOWS
  // ═══════════════════════════════════════════════════════════════

  static const Color shadowLight = Color(0x1A000000); // 10% opacity
  static const Color shadowDark = Color(0x33000000); // 20% opacity

  // ═══════════════════════════════════════════════════════════════
  //                         SOCIAL COLORS
  // ═══════════════════════════════════════════════════════════════

  static const Color facebook = Color(0xFF1877F2);
  static const Color google = Color(0xFFDB4437);
  static const Color apple = Color(0xFF000000);
}
