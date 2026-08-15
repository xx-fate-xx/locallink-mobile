import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/location.dart';
import '../entities/map_marker.dart';

import 'package:dio/dio.dart';

/// Абстрактный репозиторий для работы с картой
abstract class MapRepository {
  /// Получить маркеры по типу
  Future<Either<Failure, List<MapMarker>>> getMarkersByType(MarkerType type);

  /// Получить маркеры в радиусе от точки
  Future<Either<Failure, List<MapMarker>>> getMarkersNearby({
    required Location center,
    required double radiusKm,
    MarkerType? type,
  });

  /// Получить маркер по ID
  Future<Either<Failure, MapMarker>> getMarkerById(int id);

  /// Добавить новый маркер
  Future<Either<Failure, MapMarker>> addMarker(MapMarker marker);

  /// Обновить маркер
  Future<Either<Failure, MapMarker>> updateMarker(MapMarker marker);

  /// Удалить маркер
  Future<Either<Failure, void>> deleteMarker(int id);

  /// Получить текущую локацию пользователя
  Future<Either<Failure, Location>> getCurrentLocation();

  /// Сохранить последнюю известную локацию
  Future<Either<Failure, void>> saveLastLocation(Location location);

  /// Получить последнюю сохранённую локацию
  Future<Either<Failure, Location?>> getLastLocation();

  /// Поиск маркеров по запросу
  Future<Either<Failure, List<MapMarker>>> searchMarkers(String query);

  /// Получить список ID избранных маркеров
  List<int> getFavoriteMarkerIds();

  /// Добавить маркер в избранное
  Future<void> addToFavorites(int markerId);

  /// Удалить маркер из избранного
  Future<void> removeFromFavorites(int markerId);

  /// Получить лёгкие пины для текущего viewport (bbox-запрос к backend).
  Future<Either<Failure, List<MapMarker>>> getMarkersByViewport({
    required double swLat,
    required double swLon,
    required double neLat,
    required double neLon,
    required double zoom,
    required Set<MarkerType> types,
    double? priceFrom,
    double? priceTo,
    List<String> jobTypes = const [],
    List<String> listingTypes = const [],
    CancelToken? cancelToken,
  });

  /// Инвалидировать кеш удалённых данных
  void invalidateCache(Iterable<MarkerType> types);

  /// Семантический поиск маркеров
  Future<List<MapMarker>> semanticSearchMarkers(
    String query,
    double lat,
    double lng, {
    int limit = 10,
  });
}
