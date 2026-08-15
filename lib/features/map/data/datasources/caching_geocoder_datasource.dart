import 'package:flutter/foundation.dart';

import '../../domain/entities/location.dart';
import '../../domain/entities/place_resolve_key.dart';
import '../models/search_result_model.dart';
import 'geocoder_datasource.dart';

/// Декоратор над [GeocoderDatasource], добавляющий сессионный кеш.
///
/// ## Зачем нужен кеш
///
/// Пользователь часто повторяет запросы:
/// * backspace/retap в поиске → те же suggest-запросы
/// * повторное открытие карты → те же адреса разрешаются заново
///
/// Без кеша каждый такой случай — отдельный HTTP-запрос, лишняя латентность
/// и лишний расход квоты API.
///
/// ## Стратегия
///
/// * **suggest-кеш**: LRU-like, не более [_kMaxSearchCacheSize] записей.
///   Ключ — нормализованный запрос (trim + lowercase).
/// * **resolve-кеш**: сессионный, без ограничения (место одно и то же
///   не меняет координаты внутри сессии).
///   Ключ — [PlaceResolveKey.cacheKey] (уникален по провайдеру + id).
///
/// ## Thread safety
///
/// Dart runtime — однопоточный; дополнительная синхронизация не нужна.
class CachingGeocoderDatasource implements GeocoderDatasource {
  final GeocoderDatasource _inner;

  /// Максимальное число закешированных поисковых запросов.
  static const int _kMaxSearchCacheSize = 50;

  /// Кеш suggest-результатов: normalizedQuery → results.
  final _searchCache = <String, List<SearchResultModel>>{};

  /// Порядок вставки для LRU-eviction.
  final _searchCacheOrder = <String>[];

  /// Кеш разрешённых координат: PlaceResolveKey.cacheKey → Location.
  final _resolveCache = <String, Location>{};

  CachingGeocoderDatasource(this._inner);

  // ---------------------------------------------------------------------------
  // searchPlaces
  // ---------------------------------------------------------------------------

  @override
  Future<List<SearchResultModel>> searchPlaces(
    String query, {
    int results = 5,
    Location? preferredLocation,
  }) async {
    // Ключ кеша включает округлённую локацию (1 знак ≈ 11 км):
    // запросы «Авиагородок» из Ташкента и Москвы — разные ключи.
    final cacheKey = _buildSearchCacheKey(query, preferredLocation);

    final cached = _searchCache[cacheKey];
    if (cached != null) {
      debugPrint('🗄️ suggest cache hit: "$cacheKey"');
      return cached;
    }

    final fresh = await _inner.searchPlaces(
      query,
      results: results,
      preferredLocation: preferredLocation,
    );

    if (fresh.isNotEmpty) {
      _putSearchCache(cacheKey, fresh);
    }

    return fresh;
  }

  // ---------------------------------------------------------------------------
  // resolvePlace
  // ---------------------------------------------------------------------------

  @override
  Future<Location?> resolvePlace(PlaceResolveKey key) async {
    final cacheKey = key.cacheKey;

    final cached = _resolveCache[cacheKey];
    if (cached != null) {
      debugPrint('🗄️ resolve cache hit: "$cacheKey"');
      return cached;
    }

    final location = await _inner.resolvePlace(key);

    if (location != null) {
      _resolveCache[cacheKey] = location;
    }

    return location;
  }

  // ---------------------------------------------------------------------------
  // helpers
  // ---------------------------------------------------------------------------

  /// Нормализует поисковый запрос для стабильного ключа кеша.
  String _normalizeQuery(String query) => query.trim().toLowerCase();

  /// Строит ключ suggest-кеша с учётом локации (округлённой до 1 знака).
  ///
  /// Точность 0.1° ≈ 11 км — достаточно, чтобы запросы из разных городов
  /// не смешивались, но запросы из соседних кварталов давали один результат.
  String _buildSearchCacheKey(String query, Location? location) {
    final base = _normalizeQuery(query);
    if (location == null) return base;
    final lat = location.latitude.toStringAsFixed(1);
    final lon = location.longitude.toStringAsFixed(1);
    return '$base@$lat,$lon';
  }

  /// Добавляет запись в suggest-кеш с LRU-eviction при превышении лимита.
  void _putSearchCache(String key, List<SearchResultModel> value) {
    if (_searchCacheOrder.length >= _kMaxSearchCacheSize) {
      final oldest = _searchCacheOrder.removeAt(0);
      _searchCache.remove(oldest);
    }
    _searchCache[key] = value;
    _searchCacheOrder.add(key);
  }
}
