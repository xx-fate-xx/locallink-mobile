import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Адаптивные шрифты с поддержкой кириллицы (русский язык).
///
/// Переключение выполняется по языковому коду, установленному через
/// [setLanguageCode]. Вызывайте его при каждой смене языка в приложении.
///
/// Карта замен (оригинал → кириллический аналог):
///   coiny        → comfortaa     (округлый дисплейный)
///   iceberg      → exo2          (геометрический, технический)
///   sora         → manrope       (геометрический гротеск)
///   imFellDwPica → ptSerif       (серифный)
///   imFellDwPicaSc → ptSerif     (серифный, вместо Small Caps)
///   copse        → ptSans        (слэб-серифный → гуманистический гротеск)
///   inder        → ptSans        (гуманистический гротеск)
///   spaceMono    → jetBrainsMono (моноширинный)
///   almarai      → nunito        (гротеск)
///   fingerPaint  → comfortaa     (рукописный стиль)
///   carme        → manrope
///   balsamiqSans → без замены    (уже имеет кириллицу)
///   sourceSerif4 → без замены    (уже имеет кириллицу)
class AdaptiveFonts {
  AdaptiveFonts._();

  // ── Locale state ─────────────────────────────────────────────────────────

  static String _languageCode = 'en';

  /// Вызывать при каждой смене языка в приложении.
  static void setLanguageCode(String code) {
    _languageCode = code;
  }

  static bool get _ru => _languageCode == 'ru';

  // ── helpers ──────────────────────────────────────────────────────────────

  static final RegExp _cyrillicRegex = RegExp(r'[\u0400-\u04FF]');

  static bool hasCyrillic(String value) {
    if (value.isEmpty) return false;
    return _cyrillicRegex.hasMatch(value);
  }

  // ── coiny → comfortaa ────────────────────────────────────────────────────
  static TextStyle coinyLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.comfortaa(
        fontSize: fontSize,
        fontWeight: fontWeight ?? FontWeight.w900,
        height: height,
        letterSpacing: 0.1,
        color: color,
      );
    }
    return GoogleFonts.coiny(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
    );
  }

  // ── iceberg → exo2 ───────────────────────────────────────────────────────
  static TextStyle icebergLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
    double? letterSpacing,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.exo2(
        fontSize: fontSize,
        fontWeight: fontWeight ?? FontWeight.w700,
        height: height,
        color: color,
        letterSpacing: letterSpacing,
      );
    }
    return GoogleFonts.iceberg(
      fontSize: fontSize,
      fontWeight: fontWeight ?? FontWeight.bold,
      height: height,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  // ── sora → manrope ───────────────────────────────────────────────────────
  static TextStyle soraLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
    double? letterSpacing,
    TextDecoration? decoration,
    Color? decorationColor,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.manrope(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        color: color,
        letterSpacing: letterSpacing,
        decoration: decoration,
        decorationColor: decorationColor,
      );
    }
    return GoogleFonts.sora(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
      letterSpacing: letterSpacing,
      decoration: decoration,
      decorationColor: decorationColor,
    );
  }

  // ── imFellDwPica → ptSerif ───────────────────────────────────────────────
  static TextStyle imFellDwPicaLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    Color? decorationColor,
    double? letterSpacing,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.ptSerif(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        color: color,
        fontStyle: fontStyle,
        decoration: decoration,
        decorationColor: decorationColor,
        letterSpacing: letterSpacing,
      );
    }
    return GoogleFonts.imFellDwPica(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
      fontStyle: fontStyle,
      decoration: decoration,
      decorationColor: decorationColor,
      letterSpacing: letterSpacing,
    );
  }

  // ── imFellDwPicaSc → ptSerif ─────────────────────────────────────────────
  static TextStyle imFellDwPicaScLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
    FontStyle? fontStyle,
    double? letterSpacing,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.ptSerif(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        color: color,
        fontStyle: fontStyle,
        letterSpacing: letterSpacing,
      );
    }
    return GoogleFonts.imFellDwPicaSc(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
      fontStyle: fontStyle,
      letterSpacing: letterSpacing,
    );
  }

  // ── copse → ptSans ───────────────────────────────────────────────────────
  static TextStyle copseLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.ptSans(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        color: color,
      );
    }
    return GoogleFonts.copse(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
    );
  }

  // ── inder → ptSans ───────────────────────────────────────────────────────
  static TextStyle inderLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.ptSans(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        color: color,
      );
    }
    return GoogleFonts.inder(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
    );
  }

  // ── spaceMono → jetBrainsMono ────────────────────────────────────────────
  static TextStyle spaceMonoLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
    double? letterSpacing,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.jetBrainsMono(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        color: color,
        letterSpacing: letterSpacing,
      );
    }
    return GoogleFonts.spaceMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  // ── almarai → nunito ─────────────────────────────────────────────────────
  static TextStyle almaraiLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.nunito(
        fontSize: fontSize,
        fontWeight: fontWeight ?? FontWeight.w700,
        height: height,
        color: color,
      );
    }
    return GoogleFonts.almarai(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
    );
  }

  // ── fingerPaint → comfortaa ──────────────────────────────────────────────
  static TextStyle fingerPaintLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.comfortaa(
        fontSize: fontSize,
        fontWeight: fontWeight ?? FontWeight.w700,
        height: height,
        color: color,
      );
    }
    return GoogleFonts.fingerPaint(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
    );
  }

  // ── carme → manrope ──────────────────────────────────────────────────────
  static TextStyle carmeLike({
    String? text,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
  }) {
    if (_ru || (text != null && hasCyrillic(text))) {
      return GoogleFonts.manrope(
        fontSize: fontSize,
        fontWeight: fontWeight ?? FontWeight.w500,
        height: height,
        letterSpacing: 0.1,
        color: color,
      );
    }
    return GoogleFonts.carme(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      color: color,
    );
  }
}
