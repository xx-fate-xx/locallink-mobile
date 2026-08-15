import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/errors/exceptions.dart';
import '../models/location_model.dart';
import '../models/map_marker_model.dart';

/// Локальный источник данных для карты
class MapLocalDataSource {
  final SharedPreferences _prefs;

  // Keys
  static const String _lastLocationKey = 'map_last_location';
  static const String _cachedMarkersKey = 'map_cached_markers';
  static const String _cacheTimestampKey = 'map_cache_timestamp';
  static const String _favoriteMarkersKey = 'map_favorite_markers';
  static const String _selectedMapRegionKey = 'map_selected_region';
  static const String _mapProviderModeKey = 'map_provider_mode';
  static const String _combinationSchematicProviderKey = 'map_combination_schematic';

  // Cache duration
  static const Duration cacheDuration = Duration(hours: 1);

  MapLocalDataSource(this._prefs);

  // ═══════════════════════════════════════════════════════════════
  //                         LOCATION
  // ═══════════════════════════════════════════════════════════════

  /// Сохранить последнюю известную локацию
  Future<void> saveLastLocation(LocationModel location) async {
    try {
      final json = jsonEncode(location.toJson());
      await _prefs.setString(_lastLocationKey, json);
    } catch (e) {
      throw CacheException('Ошибка сохранения локации: $e');
    }
  }

  /// Получить последнюю известную локацию
  LocationModel? getLastLocation() {
    try {
      final json = _prefs.getString(_lastLocationKey);
      if (json == null) return null;

      final map = jsonDecode(json) as Map<String, dynamic>;
      return LocationModel.fromJson(map);
    } catch (e) {
      return null;
    }
  }

  /// Удалить сохранённую локацию
  Future<void> clearLastLocation() async {
    await _prefs.remove(_lastLocationKey);
  }

  // ═══════════════════════════════════════════════════════════════
  //                         MARKERS CACHE
  // ═══════════════════════════════════════════════════════════════

  /// Сохранить маркеры в кеш
  Future<void> cacheMarkers(String type, List<MapMarkerModel> markers) async {
    try {
      final key = '${_cachedMarkersKey}_$type';
      final timestampKey = '${_cacheTimestampKey}_$type';

      final jsonList = markers.map((m) => m.toJson()).toList();
      await _prefs.setString(key, jsonEncode(jsonList));
      await _prefs.setInt(timestampKey, DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      throw CacheException('Ошибка кеширования маркеров: $e');
    }
  }

  /// Получить маркеры из кеша
  List<MapMarkerModel>? getCachedMarkers(String type) {
    try {
      final key = '${_cachedMarkersKey}_$type';
      final timestampKey = '${_cacheTimestampKey}_$type';

      // Проверяем валидность кеша
      final timestamp = _prefs.getInt(timestampKey);
      if (timestamp == null) return null;

      final cacheTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
      if (DateTime.now().difference(cacheTime) > cacheDuration) {
        // Кеш устарел
        return null;
      }

      final json = _prefs.getString(key);
      if (json == null) return null;

      final list = jsonDecode(json) as List;
      return list
          .map((item) => MapMarkerModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      return null;
    }
  }

  /// Очистить кеш маркеров
  Future<void> clearMarkersCache([String? type]) async {
    if (type != null) {
      await _prefs.remove('${_cachedMarkersKey}_$type');
      await _prefs.remove('${_cacheTimestampKey}_$type');
    } else {
      // Очистить весь кеш маркеров
      final keys = _prefs.getKeys().where(
        (key) =>
            key.startsWith(_cachedMarkersKey) ||
            key.startsWith(_cacheTimestampKey),
      );
      for (final key in keys) {
        await _prefs.remove(key);
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //                         FAVORITES
  // ═══════════════════════════════════════════════════════════════

  /// Получить избранные маркеры (IDs)
  List<int> getFavoriteMarkerIds() {
    try {
      final json = _prefs.getString(_favoriteMarkersKey);
      if (json == null) return [];

      final list = jsonDecode(json) as List;
      return list.cast<int>();
    } catch (e) {
      return [];
    }
  }

  /// Добавить в избранное
  Future<void> addToFavorites(int markerId) async {
    final favorites = getFavoriteMarkerIds();
    if (!favorites.contains(markerId)) {
      favorites.add(markerId);
      await _prefs.setString(_favoriteMarkersKey, jsonEncode(favorites));
    }
  }

  /// Удалить из избранного
  Future<void> removeFromFavorites(int markerId) async {
    final favorites = getFavoriteMarkerIds();
    favorites.remove(markerId);
    await _prefs.setString(_favoriteMarkersKey, jsonEncode(favorites));
  }

  /// Проверить в избранном ли маркер
  bool isFavorite(int markerId) {
    return getFavoriteMarkerIds().contains(markerId);
  }

  // ═══════════════════════════════════════════════════════════════
  //                     SELECTED MAP REGION
  // ═══════════════════════════════════════════════════════════════

  /// Сохранить выбранный регион карты
  Future<void> saveSelectedMapRegion(String region) async {
    try {
      await _prefs.setString(_selectedMapRegionKey, region);
    } catch (e) {
      throw CacheException('Ошибка сохранения выбранной карты: $e');
    }
  }

  /// Получить выбранный регион карты
  String? getSelectedMapRegion() {
    try {
      return _prefs.getString(_selectedMapRegionKey);
    } catch (e) {
      return null;
    }
  }

  /// Очистить выбранный регион карты
  Future<void> clearSelectedMapRegion() async {
    await _prefs.remove(_selectedMapRegionKey);
  }

  // ═══════════════════════════════════════════════════════════════
  //                   MAP PROVIDER MODE
  // ═══════════════════════════════════════════════════════════════

  Future<void> saveMapProviderMode(String mode) async {
    await _prefs.setString(_mapProviderModeKey, mode);
  }

  String? getMapProviderMode() => _prefs.getString(_mapProviderModeKey);

  Future<void> saveCombinationSchematicProvider(String provider) async {
    await _prefs.setString(_combinationSchematicProviderKey, provider);
  }

  String? getCombinationSchematicProvider() =>
      _prefs.getString(_combinationSchematicProviderKey);
}
