import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/network_info.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import '../../domain/repositories/map_repository.dart';
import '../datasources/map_local_datasource.dart';
import '../datasources/map_remote_datasource.dart';
import '../models/location_model.dart';
import '../models/map_marker_model.dart';

/// Реализация репозитория карты
class MapRepositoryImpl implements MapRepository {
  final MapRemoteDataSource remoteDataSource;
  final MapLocalDataSource localDataSource;
  final NetworkInfo networkInfo;

  MapRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
    required this.networkInfo,
  });

  // ═══════════════════════════════════════════════════════════════
  //                          MARKERS
  // ═══════════════════════════════════════════════════════════════

  @override
  Future<Either<Failure, List<MapMarker>>> getMarkersByType(
    MarkerType type,
  ) async {
    // Временно убираем проверку сети и кеширование,
    // так как теперь используем локальную Hive БД как основной источник
    try {
      final markers = await remoteDataSource.getMarkersByType(type);
      return Right(markers.map((m) => m.toEntity()).toList());
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<MapMarker>>> getMarkersNearby({
    required Location center,
    required double radiusKm,
    MarkerType? type,
  }) async {
    try {
      final markers = await remoteDataSource.getMarkersNearby(
        center: center,
        radiusKm: radiusKm,
        type: type,
      );
      return Right(markers.map((m) => m.toEntity()).toList());
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, MapMarker>> getMarkerById(int id) async {
    try {
      final marker = await remoteDataSource.getMarkerById(id);
      return Right(marker.toEntity());
    } on NotFoundException catch (e) {
      return Left(NotFoundFailure(e.message));
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, MapMarker>> addMarker(MapMarker marker) async {
    try {
      final model = MapMarkerModel.fromEntity(marker);
      final result = await remoteDataSource.addMarker(model);
      return Right(result.toEntity());
    } on ValidationException catch (e) {
      return Left(ValidationFailure(e.message, errors: e.errors));
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, MapMarker>> updateMarker(MapMarker marker) async {
    // TODO: Реализовать когда будет API / Hive Update
    return Left(ServerFailure('Не реализовано'));
  }

  @override
  Future<Either<Failure, void>> deleteMarker(int id) async {
    // TODO: Реализовать когда будет API / Hive Delete
    return Left(ServerFailure('Не реализовано'));
  }

  @override
  Future<Either<Failure, List<MapMarker>>> searchMarkers(String query) async {
    if (query.trim().isEmpty) {
      return const Right([]);
    }
    try {
      final markers = await remoteDataSource.searchMarkers(query);
      return Right(markers.map((m) => m.toEntity()).toList());
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }

  @override
  List<int> getFavoriteMarkerIds() => localDataSource.getFavoriteMarkerIds();

  @override
  Future<void> addToFavorites(int markerId) =>
      localDataSource.addToFavorites(markerId);

  @override
  Future<void> removeFromFavorites(int markerId) =>
      localDataSource.removeFromFavorites(markerId);

  @override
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
  }) async {
    try {
      final markers = await remoteDataSource.getMarkersByViewport(
        swLat: swLat,
        swLon: swLon,
        neLat: neLat,
        neLon: neLon,
        zoom: zoom,
        types: types,
        priceFrom: priceFrom,
        priceTo: priceTo,
        jobTypes: jobTypes,
        listingTypes: listingTypes,
        cancelToken: cancelToken,
      );
      return Right(markers.map((m) => m.toEntity()).toList());
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) {
        return const Left(ServerFailure('cancel'));
      }
      return Left(ServerFailure(e.message ?? e.toString()));
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }

  @override
  void invalidateCache(Iterable<MarkerType> types) =>
      remoteDataSource.invalidateCache(types);

  @override
  Future<List<MapMarker>> semanticSearchMarkers(
    String query,
    double lat,
    double lng, {
    int limit = 10,
  }) =>
      remoteDataSource.semanticSearchMarkers(query, lat, lng, limit: limit);

  // ═══════════════════════════════════════════════════════════════
  //                          LOCATION
  // ═══════════════════════════════════════════════════════════════

  @override
  Future<Either<Failure, Location>> getCurrentLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        return const Left(
          LocationPermissionFailure(
            'Доступ к геолокации запрещён. Разрешите в настройках приложения.',
          ),
        );
      }

      if (permission == LocationPermission.denied) {
        return const Left(
          LocationPermissionFailure('Разрешение на геолокацию не получено'),
        );
      }

      // Проверяем включена ли геолокация
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const Left(
          LocationDisabledFailure('Геолокация отключена на устройстве'),
        );
      }

      // Получаем позицию
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 15),
      );

      final location = Location(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        altitude: position.altitude,
        speed: position.speed,
        timestamp: position.timestamp,
      );

      return Right(location);
    } on LocationServiceDisabledException {
      return const Left(LocationDisabledFailure());
    } on PermissionDeniedException {
      return const Left(LocationPermissionFailure());
    } catch (e) {
      return Left(LocationFailure('Ошибка геолокации: $e'));
    }
  }

  @override
  Future<Either<Failure, void>> saveLastLocation(Location location) async {
    try {
      final model = LocationModel.fromEntity(location);
      await localDataSource.saveLastLocation(model);
      return const Right(null);
    } on CacheException catch (e) {
      return Left(CacheFailure(e.message));
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Location?>> getLastLocation() async {
    try {
      final model = localDataSource.getLastLocation();
      return Right(model?.toEntity());
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }
}
