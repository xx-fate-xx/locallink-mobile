import 'package:flutter/foundation.dart';

import '../entities/location.dart';
import '../entities/search_result.dart';
import '../../data/datasources/geocoder_datasource.dart';
import '../../data/models/search_result_model.dart';

/// Application-сервис геокодинга.
///
/// Инкапсулирует всю логику, которая не принадлежит ни datasource
/// (I/O + кеш), ни BLoC (state management):
///
/// * [search] — suggest-запрос с ранжированием по расположению
/// * [resolvePlace] — разрешение координат выбранного места
///   (обрабатывает случай, когда координаты уже известны)
///
/// BLoC становится тонким: `emit(state(await service.search(...)))`.
///
/// Datasource-слой (через DI) уже содержит:
/// * [CachingGeocoderDatasource] — LRU suggest + session resolve кеш
/// * [ResilientGeocoderDatasource] — Yandex primary / Google fallback
/// * [YandexSuggestDatasource] + [GoogleGeocoderDatasource] — HTTP
///
/// Сервис не владеет транспортом — он только оркестрирует результаты.
class GeocoderService {
  final GeocoderDatasource _datasource;

  const GeocoderService(this._datasource);

  // ---------------------------------------------------------------------------
  // search
  // ---------------------------------------------------------------------------

  /// Возвращает список suggest-результатов, ранжированных по близости
  /// к [preferredLocation].
  ///
  /// Пустой запрос → пустой список (без HTTP-вызова).
  Future<List<SearchResultModel>> search(
    String query, {
    Location? preferredLocation,
  }) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return const [];

    try {
      final results = await _datasource.searchPlaces(
        normalized,
        preferredLocation: preferredLocation,
      );
      return _rank(
        query: normalized,
        places: results,
        preferredLocation: preferredLocation,
      );
    } catch (e) {
      debugPrint('⚠️ GeocoderService.search failed: $e');
      return const [];
    }
  }

  // ---------------------------------------------------------------------------
  // resolvePlace
  // ---------------------------------------------------------------------------

  /// Возвращает точные координаты выбранного [place].
  ///
  /// * Если у места нет [SearchResult.resolveKey] — координаты уже известны,
  ///   возвращает [SearchResult.location] без HTTP-вызова.
  /// * Иначе делегирует [GeocoderDatasource.resolvePlace], который
  ///   проверит session-кеш перед запросом.
  /// * При ошибке возвращает `null`; BLoC обрабатывает молча.
  Future<Location?> resolvePlace(SearchResult place) async {
    final key = place.resolveKey;
    if (key == null) {
      // Координаты уже известны (маркер приложения или legacy result)
      return place.location;
    }

    try {
      return await _datasource.resolvePlace(key);
    } catch (e) {
      debugPrint('⚠️ GeocoderService.resolvePlace failed: $e');
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // ranking (внутренний)
  // ---------------------------------------------------------------------------

  /// Ранжирует результаты по текстовому совпадению + близости к пользователю.
  ///
  /// Suggest API (Yandex/Google) уже возвращает релевантные результаты,
  /// но не знает о текущей позиции пользователя — ранжирование исправляет это.
  ///
  /// Результаты с нулевыми координатами (ещё не разрешены) пропускают
  /// distance-scoring, чтобы не получить искусственный штраф.
  List<SearchResultModel> _rank({
    required String query,
    required List<SearchResultModel> places,
    required Location? preferredLocation,
  }) {
    if (places.isEmpty) return places;

    final lq = query.toLowerCase();
    final scored = places.map((place) {
      final haystack = '${place.name} ${place.description}'.toLowerCase();
      var score = 0.0;

      // Text match bonus
      if (haystack.startsWith(lq)) score += 130;
      if (haystack.contains(lq)) score += 90;

      // Distance bias (skip for unresolved suggest results)
      if (preferredLocation != null) {
        final isUnresolved =
            place.location.latitude == 0 && place.location.longitude == 0;
        if (!isUnresolved) {
          final km = preferredLocation.distanceTo(place.location);
          if (km <= 5) {
            score += 240;
          } else if (km <= 30) {
            score += 180;
          } else if (km <= 120) {
            score += 120;
          } else if (km <= 500) {
            score += 40;
          } else {
            score -= 60;
          }
        }
      }

      return (place: place, score: score);
    }).toList(growable: false);

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((e) => e.place).toList(growable: false);
  }
}
