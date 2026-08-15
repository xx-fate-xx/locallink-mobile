import '../../domain/entities/location.dart';
import '../../domain/entities/place_resolve_key.dart';
import '../models/search_result_model.dart';

/// Абстрактный интерфейс для геокодинга
///
/// Используется для поиска мест на карте.
/// Реализации: YandexSuggestDatasource, GoogleGeocoderDatasource
abstract class GeocoderDatasource {
  /// Поиск мест по текстовому запросу.
  ///
  /// Возвращает список подсказок (текст + [PlaceResolveKey]).
  /// Координаты в результатах равны Location(0, 0) —
  /// вызови [resolvePlace] после выбора пользователем.
  Future<List<SearchResultModel>> searchPlaces(
    String query, {
    int results = 5,
    Location? preferredLocation,
  });

  /// Получить точные координаты выбранного места.
  ///
  /// [key] — типизированный ключ из [SearchResult.resolveKey].
  /// Каждая реализация обрабатывает только свой тип ключа и возвращает
  /// null для чужих ключей.
  Future<Location?> resolvePlace(PlaceResolveKey key);
}