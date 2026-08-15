import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/dio_client.dart';

class AppSettingsService extends ChangeNotifier {
  static const String _themeModeKey = 'app_theme_mode';
  static const String _languageCodeKey = 'app_language_code';
  static const String _autoTranslateListingsKey = 'app_auto_translate_listings';
  static const String _alwaysSchematicMapKey = 'app_always_schematic_map';
  static const String _schematicMiniMapsKey = 'app_schematic_mini_maps';

  static const List<String> _supportedLanguages = ['ru', 'uz', 'en'];
  static const String _fallbackLanguage = 'en';

  final SharedPreferences _prefs;
  final DioClient _dioClient;

  ThemeMode _themeMode = ThemeMode.system;
  String _languageCode = _fallbackLanguage;
  bool _isInitialized = false;

  AppSettingsService({
    required SharedPreferences prefs,
    required DioClient dioClient,
  }) : _prefs = prefs,
       _dioClient = dioClient;

  ThemeMode get themeMode => _themeMode;
  String get languageCode => _languageCode;
  bool get isInitialized => _isInitialized;
  bool get autoTranslateListings =>
      _prefs.getBool(_autoTranslateListingsKey) ?? true;
  bool get alwaysSchematicMap =>
      _prefs.getBool(_alwaysSchematicMapKey) ?? false;
  bool get schematicMiniMaps =>
      _prefs.getBool(_schematicMiniMapsKey) ?? false;

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    _themeMode = _themeModeFromStorage(_prefs.getString(_themeModeKey));
    _languageCode = _prefs.getString(_languageCodeKey) ?? resolveSystemLanguage();
    _dioClient.setLanguage(_languageCode);

    _isInitialized = true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) {
      return;
    }

    _themeMode = mode;
    await _prefs.setString(_themeModeKey, _themeModeToStorage(mode));
    notifyListeners();
  }

  Future<void> setLanguageCode(String languageCode) async {
    if (_languageCode == languageCode) {
      return;
    }

    _languageCode = languageCode;
    await _prefs.setString(_languageCodeKey, languageCode);
    _dioClient.setLanguage(languageCode);
    notifyListeners();
  }

  Future<void> setAutoTranslateListings(bool value) async {
    if (_prefs.getBool(_autoTranslateListingsKey) == value) {
      return;
    }
    await _prefs.setBool(_autoTranslateListingsKey, value);
    notifyListeners();
  }

  Future<void> setAlwaysSchematicMap(bool value) async {
    if (_prefs.getBool(_alwaysSchematicMapKey) == value) return;
    await _prefs.setBool(_alwaysSchematicMapKey, value);
    notifyListeners();
  }

  Future<void> setSchematicMiniMaps(bool value) async {
    if (_prefs.getBool(_schematicMiniMapsKey) == value) return;
    await _prefs.setBool(_schematicMiniMapsKey, value);
    notifyListeners();
  }

  /// Определяет язык системы. Если язык устройства не поддерживается
  /// (не ru/uz/en), возвращает 'en' по умолчанию.
  static String resolveSystemLanguage() {
    final systemLanguage =
        PlatformDispatcher.instance.locale.languageCode.toLowerCase();
    if (_supportedLanguages.contains(systemLanguage)) {
      return systemLanguage;
    }
    return _fallbackLanguage;
  }

  ThemeMode _themeModeFromStorage(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  String _themeModeToStorage(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}
