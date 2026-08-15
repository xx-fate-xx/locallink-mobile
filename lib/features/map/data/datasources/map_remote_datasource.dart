import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/constants/api_constants.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import '../models/map_marker_model.dart';
import 'map_hive_datasource.dart';

/// Удалённый источник данных для карты.
/// Для job-маркеров использует только реальный backend API.
/// Для остальных типов пока оставляет fallback на локальную Hive БД.
class MapRemoteDataSource {
  final DioClient _dioClient;
  final MapHiveDataSource _hiveDataSource;
  final Map<MarkerType, _CachedMarkers> _typeCache =
      <MarkerType, _CachedMarkers>{};
  final Map<MarkerType, Future<List<MapMarkerModel>>> _inFlightByType =
      <MarkerType, Future<List<MapMarkerModel>>>{};
  // Generation counter per type: incremented on invalidation so stale
  // in-flight completions can detect they are outdated and skip cache writes.
  final Map<MarkerType, int> _generation = <MarkerType, int>{};

  static const Duration _typeCacheTtl = Duration(seconds: 45);

  /// Сбросить кэш для конкретных типов (или для всех если [types] не передан).
  /// Также сбрасывает in-flight запросы, чтобы следующий вызов [getMarkersByType]
  /// инициировал новый запрос (например, с обновлённым Accept-Language).
  void invalidateCache([Iterable<MarkerType>? types]) {
    if (types == null) {
      _typeCache.clear();
      _inFlightByType.clear();
      for (final t in MarkerType.values) {
        _generation[t] = (_generation[t] ?? 0) + 1;
      }
    } else {
      for (final t in types) {
        _typeCache.remove(t);
        _inFlightByType.remove(t);
        _generation[t] = (_generation[t] ?? 0) + 1;
      }
    }
  }
  static const int _productsPageSize = 200;
  static const int _maxProductsPages = 25;
  static const int _jobsServicesPageSize = 200;
  static const int _maxJobsServicesPages = 25;

  MapRemoteDataSource(this._dioClient, this._hiveDataSource);

  Future<void> _ensureHiveReady() async {
    await _hiveDataSource.init();
  }

  // ═══════════════════════════════════════════════════════════════
  //                  VIEWPORT-AWARE FETCH (bbox)
  // ═══════════════════════════════════════════════════════════════

  /// Fetch lightweight pins for the visible map viewport.
  ///
  /// Returns only id/type/lat/lon/title/price/image_url — enough for
  /// rendering pins on the map without downloading full listing details.
  ///
  /// Falls back to empty list on transport failure so the existing
  /// full-type cache remains visible.
  Future<List<MapMarkerModel>> getMarkersByViewport({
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
    final typeStrings = types
        .where((t) => t != MarkerType.poputi)
        .map((t) => t.value)
        .toList();

    if (typeStrings.isEmpty) return const [];

    final queryParams = <String, dynamic>{
      'sw_lat': swLat,
      'sw_lon': swLon,
      'ne_lat': neLat,
      'ne_lon': neLon,
      'zoom': zoom,
      'types[]': typeStrings,
      if (priceFrom != null) 'price_from': priceFrom,
      if (priceTo != null)   'price_to':   priceTo,
      if (jobTypes.isNotEmpty)     'job_types[]':     jobTypes,
      if (listingTypes.isNotEmpty) 'listing_types[]': listingTypes,
    };

    // First attempt: normal Dio JSON decoding (fastest path).
    // If dart:io's gzip filter fails on a large response (FormatException:
    // Filter error, bad data), we fall through to the plain-text fallback.
    List<dynamic>? items;
    try {
      final response = await _dioClient.dio.get<dynamic>(
        ApiConstants.mapPins,
        queryParameters: queryParams,
        options: Options(
          extra: {DioClient.requestSourceKey: 'map.viewport'},
        ),
        cancelToken: cancelToken,
      );
      final rawData = response.data;
      if (rawData is List) {
        items = rawData;
      } else if (rawData is Map) {
        items = _extractListFromMapPayload(rawData) ?? const [];
      } else {
        items = const [];
      }
    } on DioException catch (e) {
      // Hard network failures (no route / timeout) → silent empty so the
      // existing pin cache stays visible.
      final isOffline = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      if (isOffline) return const [];

      // For gzip / format errors (DioExceptionType.unknown wrapping
      // FormatException), fall through to the plain-text retry below.
      // Any other DioException is re-thrown.
      //
      // Note: dart:io wraps the FormatException at different nesting levels
      // depending on version, so we check both the typed field and toString.
      final errStr = (e.error?.toString() ?? '').toLowerCase();
      final isGzipError = e.type == DioExceptionType.unknown &&
          (e.error is FormatException ||
              errStr.contains('filter error') ||
              errStr.contains('bad data'));
      if (!isGzipError) rethrow;
    } catch (_) {
      // Unexpected parse error — try plain fallback.
    }

    // Second attempt: request raw bytes and decode manually. This bypasses
    // dart:io's streaming gzip filter that occasionally corrupts large
    // responses (the full body is buffered before decompression).
    if (items == null) {
      final plainResponse = await _dioClient.dio.get<dynamic>(
        ApiConstants.mapPins,
        queryParameters: queryParams,
        options: Options(
          responseType: ResponseType.plain,
          extra: {DioClient.requestSourceKey: 'map.viewport'},
        ),
        cancelToken: cancelToken,
      );
      final raw = plainResponse.data;
      if (raw is List) {
        items = raw;
      } else if (raw is Map) {
        items = _extractListFromMapPayload(raw) ?? const [];
      } else if (raw is String) {
        final decoded = _safeDecodeJsonData(raw);
        if (decoded is List) {
          items = decoded;
        } else if (decoded is Map) {
          items = _extractListFromMapPayload(decoded) ?? const [];
        } else {
          items = const [];
        }
      } else {
        items = const [];
      }
    }

    // Parse in isolate to avoid blocking the UI thread
    return compute(_parseViewportPins, items);
  }

  // ═══════════════════════════════════════════════════════════════
  //               ZONE HEAT-MAP (low-zoom view)
  // ═══════════════════════════════════════════════════════════════

  /// Fetch pre-computed zone polygons from the backend.
  ///
  /// The server groups ALL active listings by a grid whose cell size equals
  /// [cellSize] degrees, merges adjacent cells with ST_ClusterDBSCAN, and
  /// returns a ST_ConcaveHull+ST_Buffer polygon per cluster.
  ///
  /// Returns a list of [MapZone] objects, or empty on transport failure.
  Future<List<MapZone>> getMapZones({
    required double swLat,
    required double swLon,
    required double neLat,
    required double neLon,
    required double zoom,
    required double cellSize,
  }) async {
    final queryParams = <String, dynamic>{
      'sw_lat': swLat,
      'sw_lon': swLon,
      'ne_lat': neLat,
      'ne_lon': neLon,
      'zoom':   zoom,
      'cell':   cellSize,
    };

    try {
      final response = await _dioClient.dio.get<dynamic>(
        ApiConstants.mapZones,
        queryParameters: queryParams,
        options: Options(extra: {DioClient.requestSourceKey: 'map.zones'}),
      );
      final data = response.data;
      final list = data is List ? data : <dynamic>[];
      return list
          .whereType<Map<String, dynamic>>()
          .map(MapZone.fromJson)
          .toList();
    } on DioException catch (e) {
      final offline = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      if (offline) return const [];
      // Gzip stream errors (connection closed mid-stream or decompressor
      // failure) — return empty silently; the zone fetch will retry on the
      // next camera-idle event.
      final errStr = (e.error?.toString() ?? '').toLowerCase();
      final isGzipError = e.type == DioExceptionType.unknown &&
          (e.error is FormatException ||
              errStr.contains('filter error') ||
              errStr.contains('bad data'));
      if (isGzipError) return const [];
      rethrow;
    } catch (_) {
      return const [];
    }
  }

  /// Fetches the weighted density grid from `/api/map/heatmap`.
  ///
  /// Returns a list of [MapHeatPoint] objects, or empty on failure.
  /// Unlike the zones endpoint, no polygon computation is done server-side —
  /// the Flutter [HeatmapTileProvider] handles all KDE rendering.
  Future<List<MapHeatPoint>> getMapHeatmap({
    required double swLat,
    required double swLon,
    required double neLat,
    required double neLon,
    required double zoom,
  }) async {
    try {
      final response = await _dioClient.dio.get<dynamic>(
        ApiConstants.mapHeatmap,
        queryParameters: {
          'sw_lat': swLat,
          'sw_lon': swLon,
          'ne_lat': neLat,
          'ne_lon': neLon,
          'zoom':   zoom,
        },
        options: Options(extra: {DioClient.requestSourceKey: 'map.heatmap'}),
      );
      final data = response.data;
      final list = data is List ? data : <dynamic>[];
      return list
          .whereType<Map<String, dynamic>>()
          .map(MapHeatPoint.fromJson)
          .toList();
    } on DioException catch (e) {
      final offline = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      if (offline) return const [];
      rethrow;
    } catch (_) {
      return const [];
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //                      MARKERS
  // ═══════════════════════════════════════════════════════════════

  /// Получить маркеры по типу
  Future<List<MapMarkerModel>> getMarkersByType(MarkerType type) async {
    final cached = _typeCache[type];
    final now = DateTime.now();
    if (cached != null && now.difference(cached.fetchedAt) < _typeCacheTtl) {
      return cached.markers;
    }

    final inFlight = _inFlightByType[type];
    if (inFlight != null) {
      return inFlight;
    }

    final gen = _generation[type] ?? 0;
    late final Future<List<MapMarkerModel>> request;
    request = _getMarkersByTypeInternal(type)
        .then((markers) {
          // Only write to cache if this request belongs to the current generation.
          // If invalidateCache was called while this request was in-flight, the
          // generation will have been incremented and we skip the stale write.
          if ((_generation[type] ?? 0) == gen) {
            _typeCache[type] = _CachedMarkers(
              fetchedAt: DateTime.now(),
              markers: markers,
            );
          }
          return markers;
        })
        .whenComplete(() {
          _inFlightByType.remove(type);
        });

    _inFlightByType[type] = request;
    return request;
  }

  Future<List<MapMarkerModel>> _getMarkersByTypeInternal(
    MarkerType type,
  ) async {
    switch (type) {
      case MarkerType.job:
        return _fetchJobMarkersFromApi();
      case MarkerType.note:
        return _fetchFeatureMarkersFromApi(
          endpoint: ApiConstants.mapNotes,
          markerType: MarkerType.note,
          fallbackToHive: true,
        );
      case MarkerType.request:
        return _fetchFeatureMarkersFromApi(
          endpoint: ApiConstants.mapRequests,
          markerType: MarkerType.request,
          fallbackToHive: false,
        );
      case MarkerType.product:
        return _fetchMarketMarkersFromApi();
      case MarkerType.service:
        return _fetchServiceMarkersFromApi();
      case MarkerType.poputi:
        await Future.delayed(const Duration(milliseconds: 120));
        await _ensureHiveReady();
        return _hiveDataSource.getMarkersByType(type);
      case MarkerType.events:
        return _fetchFeatureMarkersFromApi(
          endpoint: ApiConstants.mapEvents,
          markerType: MarkerType.events,
          fallbackToHive: true,
        );
    }
  }

  /// Получить маркеры поблизости
  Future<List<MapMarkerModel>> getMarkersNearby({
    required Location center,
    required double radiusKm,
    MarkerType? type,
  }) async {
    try {
      if (type != null) {
        final byType = await getMarkersByType(type);
        return byType
            .where((marker) {
              final distance = center.distanceTo(marker.location);
              return distance <= radiusKm;
            })
            .toList(growable: false);
      }

      final all = await _fetchAllSupportedMarkersFromApi();
      final nearby = all
          .where((marker) {
            final distance = center.distanceTo(marker.location);
            return distance <= radiusKm;
          })
          .toList(growable: false);
      if (nearby.isNotEmpty) {
        return nearby;
      }
    } catch (_) {
      // fallback ниже
    }

    await Future.delayed(const Duration(milliseconds: 120));
    await _ensureHiveReady();
    return _hiveDataSource.getMarkersNearby(
      center: center,
      radiusKm: radiusKm,
      type: type,
    );
  }

  /// Получить маркер по ID
  Future<MapMarkerModel> getMarkerById(int id) async {
    await Future.delayed(const Duration(milliseconds: 100));
    await _ensureHiveReady();
    final marker = _hiveDataSource.getMarkerById(id);
    if (marker == null) {
      throw NotFoundException('Маркер с ID $id не найден');
    }
    return marker;
  }

  /// Добавить маркер
  Future<MapMarkerModel> addMarker(MapMarkerModel marker) async {
    final endpoint = _createEndpointForType(marker.type);
    final payload = marker.toJson();
    final rawImage = marker.imageUrl?.trim();

    final bool shouldUploadFile =
        rawImage != null &&
        rawImage.isNotEmpty &&
        _looksLikeLocalFilePath(rawImage) &&
        await File(rawImage).exists();

    if (shouldUploadFile) {
      payload.remove('image_url');
      final isActiveRaw = payload['is_active'];
      if (isActiveRaw is bool) {
        payload['is_active'] = isActiveRaw ? 1 : 0;
      }
      final formData = FormData.fromMap({
        ...payload,
        'image': await MultipartFile.fromFile(rawImage),
      });

      final response = await _dioClient.post(
        endpoint,
        data: formData,
        options: DioClient.withRequestSource(
          source: 'map.markers.create.${marker.type.value}',
        ),
      );

      final data = response.data;
      if (data is Map<String, dynamic>) {
        return MapMarkerModel.fromJson(data);
      }

      if (data is Map) {
        return MapMarkerModel.fromJson(
          data.map((key, value) => MapEntry(key.toString(), value)),
        );
      }

      throw ServerException('Invalid marker create response payload');
    }

    final response = await _dioClient.post(
      endpoint,
      data: payload,
      options: DioClient.withRequestSource(
        source: 'map.markers.create.${marker.type.value}',
      ),
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      return MapMarkerModel.fromJson(data);
    }

    if (data is Map) {
      return MapMarkerModel.fromJson(
        data.map((key, value) => MapEntry(key.toString(), value)),
      );
    }

    throw ServerException('Invalid marker create response payload');
  }

  bool _looksLikeLocalFilePath(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return false;
    }

    if (normalized.startsWith('http://') || normalized.startsWith('https://')) {
      return false;
    }

    if (normalized.startsWith('file://')) {
      return true;
    }

    if (normalized.startsWith('/') || normalized.startsWith('\\')) {
      return true;
    }

    final windowsDrive = RegExp(r'^[a-zA-Z]:[\\/]');
    return windowsDrive.hasMatch(normalized);
  }

  /// Semantic (AI vector) search across all 6 listing tables.
  ///
  /// Calls `GET /api/search/semantic?q=...&lat=...&lng=...&limit=10`.
  /// The server generates/caches the query embedding and returns the closest
  /// markers sorted by geographic proximity to [lat]/[lng].
  ///
  /// Returns an empty list on any error so callers can fall back gracefully.
  Future<List<MapMarker>> semanticSearchMarkers(
    String query,
    double lat,
    double lng, {
    int limit = 10,
  }) async {
    try {
      final data = await _getListFromApi(
        ApiConstants.semanticSearch,
        queryParameters: {
          'q': query,
          'lat': lat,
          'lng': lng,
          'limit': limit,
        },
      );

      final markers = <MapMarker>[];
      for (final raw in data) {
        if (raw is! Map<String, dynamic>) continue;

        final location = _extractLocation(raw);
        final id = int.tryParse((raw['id'] ?? '').toString());
        if (location == null || id == null) continue;

        final rawType = (raw['type'] ?? '').toString().trim();
        final markerType = MarkerType.fromString(rawType.isEmpty ? 'job' : rawType);

        markers.add(
          MapMarkerModel(
            id: id,
            type: markerType,
            title: (raw['title'] ?? '').toString().trim().isEmpty
                ? '${markerType.label} #$id'
                : (raw['title'] ?? '').toString().trim(),
            description: (raw['description'] ?? '').toString().trim(),
            location: location,
            price: _toDouble(raw['price']),
            category: (raw['category'] ?? '').toString(),
            imageUrl: _extractImageUrl(raw),
            authorName: (raw['author_name'] ?? '').toString(),
            authorAvatar: (raw['author_avatar'] ?? '').toString().isEmpty
                ? null
                : (raw['author_avatar']).toString(),
            authorId: raw['author_id'] is int
                ? raw['author_id'] as int
                : int.tryParse((raw['author_id'] ?? raw['owner_id'] ?? '').toString()),
            createdAt: DateTime.tryParse((raw['created_at'] ?? '').toString()),
            expiresAt: DateTime.tryParse((raw['expires_at'] ?? '').toString()),
            isActive: _toBool(raw['is_active']) ?? true,
          ),
        );
      }
      return markers;
    } catch (_) {
      return const [];
    }
  }

  /// Поиск маркеров
  Future<List<MapMarkerModel>> searchMarkers(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return const [];
    }

    try {
      final all = await _fetchAllSupportedMarkersFromApi();
      final results = all
          .where((marker) {
            final haystack =
                '${marker.title} ${marker.description} ${marker.category ?? ''} ${marker.authorName ?? ''}'
                    .toLowerCase();
            return haystack.contains(normalized);
          })
          .toList(growable: false);
      if (results.isNotEmpty) {
        return results;
      }
    } catch (_) {
      // ignore API error; fallback below
    }

    await Future.delayed(const Duration(milliseconds: 120));
    await _ensureHiveReady();
    return _hiveDataSource.searchMarkers(query);
  }

  Future<List<MapMarkerModel>> _fetchAllSupportedMarkersFromApi() async {
    final responses = await Future.wait<List<MapMarkerModel>>([
      _fetchJobMarkersFromApi(),
      _fetchMarketMarkersFromApi(),
      _fetchServiceMarkersFromApi(),
      _fetchFeatureMarkersFromApi(
        endpoint: ApiConstants.mapNotes,
        markerType: MarkerType.note,
        fallbackToHive: true,
      ),
      _fetchFeatureMarkersFromApi(
        endpoint: ApiConstants.mapRequests,
        markerType: MarkerType.request,
        fallbackToHive: false,
      ),
      _fetchFeatureMarkersFromApi(
        endpoint: ApiConstants.mapEvents,
        markerType: MarkerType.events,
        fallbackToHive: true,
      ),
    ]);

    final merged = <MapMarkerModel>[];
    for (final items in responses) {
      merged.addAll(items);
    }
    return merged;
  }

  Future<List<MapMarkerModel>> _fetchJobMarkersFromApi() async {
    final data = await _fetchPaginatedListFromApi(
      ApiConstants.jobs,
      pageSize: _jobsServicesPageSize,
      maxPages: _maxJobsServicesPages,
      extraQueryParameters: {'includeMine': true},
    );

    final markers = <MapMarkerModel>[];
    var skippedInvalidMap = 0;
    var skippedInvalidCoords = 0;
    var skippedInvalidId = 0;

    for (final raw in data) {
      if (raw is! Map<String, dynamic>) {
        skippedInvalidMap++;
        continue;
      }

      final location = _extractLocation(raw);
      if (location == null) {
        skippedInvalidCoords++;
        continue;
      }

      final idString = (raw['id'] ?? '').toString();
      final id = int.tryParse(idString);
      if (id == null) {
        skippedInvalidId++;
        continue;
      }

      final title = (raw['title'] ?? '').toString().trim();
      final description =
          ((raw['shortDescription'] ?? raw['description']) ?? '')
              .toString()
              .trim();
      final imageUrl = _extractImageUrl(raw);
      final imageUrls = _extractAllImageUrls(raw);

      markers.add(
        MapMarkerModel(
          id: id,
          type: MarkerType.job,
          title: title.isEmpty ? 'Job #$id' : title,
          description: description,
          location: location,
          price: _toDouble(raw['price']),
          category: _firstNonEmpty([raw['aiBadgeLabel'], raw['categoryName'], raw['categoryId']]),
            imageUrl: imageUrl,
          imageUrls: imageUrls,
          authorName: (raw['ownerName'] ?? '').toString(),
          authorAvatar: (raw['ownerAvatarUrl'] ?? '').toString().isEmpty
              ? null
              : (raw['ownerAvatarUrl']).toString(),
          authorId: raw['ownerId'] is int
              ? raw['ownerId'] as int
              : int.tryParse((raw['ownerId'] ?? '').toString()),
          createdAt: DateTime.tryParse((raw['createdAt'] ?? '').toString()),
          isActive:
              (raw['status'] ?? 'ACTIVE').toString().toUpperCase() == 'ACTIVE',
          originalTitle: raw['originalTitle'] as String?,
          originalDescription: raw['originalDescription'] as String?,
          originalLanguage: raw['originalLanguage'] as String?,
          showOriginal: raw['showOriginal'] as bool? ?? false,
          locationType: (raw['locationType'] as String?) ?? 'static',
          isMine: raw['isMine'] as bool? ?? false,
          liveIsPaused: raw['liveIsPaused'] as bool? ?? false,
        ),
      );
    }

    // ignore: avoid_print
    debugPrint(
      '[MapRemote] jobs raw=${data.length} mapped=${markers.length} '
      'skipped={map:$skippedInvalidMap,coords:$skippedInvalidCoords,id:$skippedInvalidId}',
    );

    return markers;
  }

  Future<List<MapMarkerModel>> _fetchMarketMarkersFromApi() async {
    final data = await _fetchPaginatedListFromApi(
      ApiConstants.products,
      pageSize: _productsPageSize,
      maxPages: _maxProductsPages,
    );

    final markers = <MapMarkerModel>[];
    var skippedInvalidMap = 0;
    var skippedInvalidCoords = 0;
    var skippedInvalidId = 0;

    for (final raw in data) {
      if (raw is! Map<String, dynamic>) {
        skippedInvalidMap++;
        continue;
      }

      final location = _extractLocation(raw);
      if (location == null) {
        skippedInvalidCoords++;
        continue;
      }

      final id = int.tryParse((raw['id'] ?? '').toString());
      if (id == null) {
        skippedInvalidId++;
        continue;
      }

      final title = (raw['title'] ?? '').toString().trim();
      final description = (raw['description'] ?? '').toString().trim();
      final imageUrl = _extractImageUrl(raw);
      final imageUrls = _extractAllImageUrls(raw);

      markers.add(
        MapMarkerModel(
          id: id,
          type: MarkerType.product,
          title: title.isEmpty ? 'Product #$id' : title,
          description: description,
          location: location,
          price: _toDouble(raw['price']),
          category: _firstNonEmpty([raw['aiBadge'], raw['ai_badge'], raw['badge'], raw['categoryName'], raw['categoryId']]),
          imageUrl: imageUrl,
          imageUrls: imageUrls,
          authorName: (raw['ownerName'] ?? '').toString(),
          authorAvatar: (raw['ownerAvatarUrl'] ?? '').toString().isEmpty
              ? null
              : (raw['ownerAvatarUrl']).toString(),
          authorId: raw['ownerId'] is int
              ? raw['ownerId'] as int
              : int.tryParse((raw['ownerId'] ?? '').toString()),
          createdAt: DateTime.tryParse((raw['createdAt'] ?? '').toString()),
          isActive:
              (raw['status'] ?? 'ACTIVE').toString().toUpperCase() == 'ACTIVE',
          listingType: (raw['listingType'] ?? '').toString().isEmpty
              ? 'sell'
              : (raw['listingType']).toString(),
          originalTitle: raw['originalTitle'] as String?,
          originalDescription: raw['originalDescription'] as String?,
          originalLanguage: raw['originalLanguage'] as String?,
          showOriginal: raw['showOriginal'] as bool? ?? false,
          locationType: (raw['locationType'] as String?) ?? 'static',
          isMine: raw['isMine'] as bool? ?? false,
          liveIsPaused: raw['liveIsPaused'] as bool? ?? false,
        ),
      );
    }

    // Diagnostic line for runtime verification of dropped market records.
    // ignore: avoid_print
    debugPrint(
      '[MapRemote] products raw=${data.length} mapped=${markers.length} '
      'skipped={map:$skippedInvalidMap,coords:$skippedInvalidCoords,id:$skippedInvalidId}',
    );

    return markers;
  }

  Future<List<MapMarkerModel>> _fetchFeatureMarkersFromApi({
    required String endpoint,
    required MarkerType markerType,
    required bool fallbackToHive,
  }) async {
    try {
      final data = await _getListFromApi(
        endpoint,
        queryParameters: {'activeOnly': true, 'limit': 300},
      );

      final markers = <MapMarkerModel>[];
      for (final raw in data) {
        if (raw is! Map<String, dynamic>) {
          continue;
        }

        final location = _extractLocation(raw);
        final id = int.tryParse((raw['id'] ?? '').toString());
        if (location == null || id == null) {
          continue;
        }

        final rawType = (raw['type'] ?? '').toString().trim();
        final effectiveType = rawType.isEmpty
            ? markerType
            : MarkerType.fromString(rawType);

        markers.add(
          MapMarkerModel(
            id: id,
            type: effectiveType,
            title: (raw['title'] ?? '').toString().trim().isEmpty
                ? '${effectiveType.label} #$id'
                : (raw['title'] ?? '').toString().trim(),
            description: (raw['description'] ?? '').toString().trim(),
            location: location,
            price: _toDouble(raw['price']),
            category: (raw['category'] ?? '').toString(),
            imageUrl: _extractImageUrl(raw),
            authorName: (raw['author_name'] ?? '').toString(),
            authorAvatar: (raw['author_avatar'] ?? '').toString().isEmpty
                ? null
                : (raw['author_avatar']).toString(),
            authorId: raw['author_id'] is int
                ? raw['author_id'] as int
                : int.tryParse((raw['author_id'] ?? '').toString()),
            createdAt: DateTime.tryParse((raw['created_at'] ?? '').toString()),
            expiresAt: DateTime.tryParse((raw['expires_at'] ?? '').toString()),
            isActive: _toBool(raw['is_active']) ?? true,
            showOriginal: raw['showOriginal'] as bool? ?? false,
            originalTitle: raw['originalTitle'] as String?,
            originalDescription: raw['originalDescription'] as String?,
            originalLanguage: raw['originalLanguage'] as String?,
            titleTranslations: null,
            descriptionTranslations: null,
          ),
        );
      }

      return markers;
    } catch (_) {
      if (!fallbackToHive) {
        rethrow;
      }
      await Future.delayed(const Duration(milliseconds: 120));
      await _ensureHiveReady();
      return _hiveDataSource.getMarkersByType(markerType);
    }
  }

  String _createEndpointForType(MarkerType type) {
    switch (type) {
      case MarkerType.note:
        return ApiConstants.mapNotes;
      case MarkerType.request:
        return ApiConstants.mapRequests;
      case MarkerType.events:
        return ApiConstants.mapEvents;
      case MarkerType.job:
      case MarkerType.poputi:
      case MarkerType.product:
      case MarkerType.service:
        throw ValidationException(
          'Creating this marker type is not supported from map composer.',
        );
    }
  }

  Future<List<MapMarkerModel>> _fetchServiceMarkersFromApi() async {
    final data = await _fetchPaginatedListFromApi(
      ApiConstants.services,
      pageSize: _jobsServicesPageSize,
      maxPages: _maxJobsServicesPages,
    );

    final markers = <MapMarkerModel>[];
    for (final raw in data) {
      if (raw is! Map<String, dynamic>) continue;

      final location = _extractLocation(raw);
      if (location == null) {
        continue;
      }

      final id = int.tryParse((raw['id'] ?? '').toString());
      if (id == null) continue;

      final title = (raw['title'] ?? '').toString().trim();
      final description = (raw['description'] ?? '').toString().trim();
      final imageUrl = _extractImageUrl(raw);
      final imageUrls = _extractAllImageUrls(raw);

      markers.add(
        MapMarkerModel(
          id: id,
          type: MarkerType.service,
          title: title.isEmpty ? 'Service #$id' : title,
          description: description,
          location: location,
          price: _toDouble(raw['price']),
          category: _firstNonEmpty([raw['aiBadge'], raw['aiBadgeLabel'], raw['categoryName'], raw['categoryId']]),
          imageUrl: imageUrl,
          imageUrls: imageUrls,
          authorName: (raw['ownerName'] ?? '').toString(),
          authorAvatar: (raw['ownerAvatarUrl'] ?? '').toString().isEmpty
              ? null
              : (raw['ownerAvatarUrl']).toString(),
          authorId: raw['ownerId'] is int
              ? raw['ownerId'] as int
              : int.tryParse((raw['ownerId'] ?? '').toString()),
          createdAt: DateTime.tryParse((raw['createdAt'] ?? '').toString()),
          isActive: (raw['status'] ?? 'ACTIVE').toString().toUpperCase() == 'ACTIVE',
          originalTitle: raw['originalTitle'] as String?,
          originalDescription: raw['originalDescription'] as String?,
          originalLanguage: raw['originalLanguage'] as String?,
          showOriginal: raw['showOriginal'] as bool? ?? false,
          locationType: (raw['locationType'] as String?) ?? 'static',
          isMine: raw['isMine'] as bool? ?? false,
          liveIsPaused: raw['liveIsPaused'] as bool? ?? false,
        ),
      );
    }

    return markers;
  }

  /// Returns the first non-empty string from [values], or empty string if none.
  static String _firstNonEmpty(List<Object?> values) {
    for (final v in values) {
      final s = (v ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  String? _extractImageUrl(Map<String, dynamic> raw) {
    for (final key in const [
      'image_url',
      'imageUrl',
      'cover_image',
      'coverImage',
      'thumbnail_url',
      'thumbnailUrl',
      'photo_url',
      'photoUrl',
      'photo',
    ]) {
      final direct = _extractUrlFromUnknown(raw[key]);
      if (direct != null) {
        return direct;
      }
    }

    final media = raw['images'] ?? raw['photos'] ?? raw['attachments'] ?? raw['media'];
    return _extractUrlFromUnknown(media);
  }

  /// Extracts all image URLs from a raw API map entry (e.g. the full `images` array).
  List<String> _extractAllImageUrls(Map<String, dynamic> raw) {
    final media = raw['images'] ?? raw['photos'] ?? raw['attachments'] ?? raw['media'];
    if (media is! List) {
      // Single-image sources — just wrap the primary URL if present.
      final single = _extractImageUrl(raw);
      return single != null ? [single] : const [];
    }
    final urls = <String>[];
    for (final item in media) {
      final url = _extractUrlFromUnknown(item);
      if (url != null) urls.add(url);
    }
    return urls;
  }

  String? _extractUrlFromUnknown(Object? value) {
    if (value == null) {
      return null;
    }

    if (value is String) {
      final normalized = value.trim();
      if (normalized.isEmpty) {
        return null;
      }
      return _normalizeRemoteUrl(normalized);
    }

    if (value is List) {
      for (final item in value) {
        final extracted = _extractUrlFromUnknown(item);
        if (extracted != null) {
          return extracted;
        }
      }
      return null;
    }

    if (value is Map) {
      for (final key in const [
        'url',
        'image_url',
        'imageUrl',
        'src',
        'path',
        'photo',
        'thumbnail_url',
        'thumbnailUrl',
      ]) {
        final extracted = _extractUrlFromUnknown(value[key]);
        if (extracted != null) {
          return extracted;
        }
      }
    }

    return null;
  }

  String _normalizeRemoteUrl(String raw) {
    final value = raw.trim();
    if (value.isEmpty) {
      return value;
    }

    final parsed = Uri.tryParse(value);
    if (parsed != null && parsed.hasScheme) {
      return value;
    }

    final baseOrigin = DioClient.currentBaseOrigin;
    final baseUri = Uri.parse(baseOrigin);

    if (value.startsWith('//')) {
      return '${baseUri.scheme}:$value';
    }

    if (value.startsWith('/')) {
      return '$baseOrigin$value';
    }

    return '$baseOrigin/$value';
  }

  Future<List<dynamic>> _fetchPaginatedListFromApi(
    String endpoint, {
    required int pageSize,
    required int maxPages,
    Map<String, dynamic>? extraQueryParameters,
  }) async {
    final merged = <dynamic>[];
    final seenIds = <String>{};

    var offset = 0;
    for (var page = 0; page < maxPages; page++) {
      final pageParams = <String, dynamic>{
        'limit': pageSize,
        'offset': offset,
        if (extraQueryParameters != null) ...extraQueryParameters,
      };
      final pageItems = await _getListFromApi(
        endpoint,
        queryParameters: pageParams,
      );

      if (pageItems.isEmpty) {
        break;
      }

      for (var i = 0; i < pageItems.length; i++) {
        final item = pageItems[i];
        final dedupKey = _resolveApiItemDedupKey(item, offset + i);
        if (!seenIds.add(dedupKey)) {
          continue;
        }
        merged.add(item);
      }

      if (pageItems.length < pageSize) {
        break;
      }

      offset += pageSize;
    }

    return merged;
  }

  String _resolveApiItemDedupKey(dynamic item, int fallbackIndex) {
    if (item is Map) {
      final id = item['id'];
      if (id != null) {
        final normalized = id.toString().trim();
        if (normalized.isNotEmpty) {
          return normalized;
        }
      }
    }

    return 'fallback_$fallbackIndex';
  }

  Future<List<dynamic>> _getListFromApi(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final requestSource = _resolveRequestSource(endpoint);

    // First try strict JSON decoding by Dio to avoid losing items in string recovery.
    try {
      final strictResponse = await _dioClient.dio.get<dynamic>(
        endpoint,
        queryParameters: queryParameters,
        options: DioClient.withRequestSource(source: requestSource),
      );
      final strictData = strictResponse.data;
      if (strictData is List) {
        return strictData;
      }
      if (strictData is Map) {
        final extracted = _extractListFromMapPayload(strictData);
        if (extracted != null) {
          return extracted;
        }
      }
    } on DioException catch (error) {
      final isTransportFailure =
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          // DioExceptionType.unknown wraps lower-level HttpException errors
          // such as "Connection closed while receiving data". These are network
          // transport issues — retrying with ResponseType.plain won't help and
          // only adds a duplicate request before the retry interceptor fires.
          (error.type == DioExceptionType.unknown &&
              _isConnectionClosedError(error));

      // For transport failures, a second plain-response attempt only duplicates
      // the same failing network call and increases startup lag.
      if (isTransportFailure) {
        rethrow;
      }

      // Fall through to lenient plain parsing below for payload/format issues.
    } catch (_) {
      // Fall through to lenient plain parsing below.
    }

    final response = await _dioClient.dio.get<dynamic>(
      endpoint,
      queryParameters: queryParameters,
      options: DioClient.withRequestSource(
        options: Options(responseType: ResponseType.plain),
        source: requestSource,
      ),
    );

    final data = response.data;
    if (data is List) {
      return data;
    }

    if (data is Map) {
      final extracted = _extractListFromMapPayload(data);
      if (extracted != null) {
        return extracted;
      }
      throw ServerException('Invalid map payload for $endpoint');
    }

    if (data is String) {
      final parsed = _safeDecodeJsonData(data);
      if (parsed is List) {
        return parsed;
      }
      if (parsed is Map) {
        final extracted = _extractListFromMapPayload(parsed);
        if (extracted != null) {
          return extracted;
        }
      }
      final recovered = _recoverListPayload(data);
      if (recovered != null) {
        return recovered;
      }
      throw ServerException('Invalid JSON payload for $endpoint');
    }

    throw ServerException(
      'Unexpected response payload type for $endpoint: ${data.runtimeType}',
    );
  }

  /// Returns true when a [DioException] with type [DioExceptionType.unknown]
  /// is actually a TCP-level connection drop (e.g. "Connection closed while
  /// receiving data"). These should be treated like transport failures so we
  /// don't fall through to the lenient plain-parsing path and make a redundant
  /// second request before the retry interceptor fires.
  bool _isConnectionClosedError(DioException error) {
    final msg = (error.message ?? '').toLowerCase();
    final inner = (error.error?.toString() ?? '').toLowerCase();
    const signatures = [
      'connection closed',
      'connection reset',
      'broken pipe',
      'software caused connection abort',
      'connection forcibly closed',
      // Dart zlib/gzip decoder errors when the server closes the connection
      // mid-stream before the compressed body is complete:
      'filter error',
      'bad data',
      'unexpected end of data',
    ];
    return signatures.any((s) => msg.contains(s) || inner.contains(s));
  }

  dynamic _safeDecodeJsonData(String raw) {
    final body = raw.trim();
    if (body.isEmpty) {
      return const <dynamic>[];
    }

    final candidates = <String>{body};
    final extracted = _extractJsonEnvelope(body);
    if (extracted != null && extracted.isNotEmpty) {
      candidates.add(extracted);
    }

    final autoClosed = _autoCloseJson(body);
    if (autoClosed != null && autoClosed.isNotEmpty) {
      candidates.add(autoClosed);
    }

    if (extracted != null && extracted.isNotEmpty) {
      final extractedClosed = _autoCloseJson(extracted);
      if (extractedClosed != null && extractedClosed.isNotEmpty) {
        candidates.add(extractedClosed);
      }
    }

    final escaped = <String>{
      for (final candidate in candidates) _escapeInvalidUnicode(candidate),
    };
    candidates.addAll(escaped);

    FormatException? lastError;
    for (final candidate in candidates) {
      try {
        return jsonDecode(candidate);
      } on FormatException catch (error) {
        lastError = error;
      }
    }

    if (lastError != null) {
      return null;
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return null;
    }

    return decoded;
  }

  String _resolveRequestSource(String endpoint) {
    if (endpoint == ApiConstants.jobs) {
      return 'map.markers.jobs';
    }
    if (endpoint == ApiConstants.products) {
      return 'map.markers.products';
    }
    if (endpoint == ApiConstants.services) {
      return 'map.markers.services';
    }
    if (endpoint == ApiConstants.mapNotes) {
      return 'map.markers.notes';
    }
    if (endpoint == ApiConstants.mapRequests) {
      return 'map.markers.requests';
    }
    if (endpoint == ApiConstants.mapEvents) {
      return 'map.markers.events';
    }

    return 'map.markers.other';
  }

  String _escapeInvalidUnicode(String input) {
    return input
        .replaceAllMapped(RegExp(r'\\u(?![0-9a-fA-F]{4})'), (_) => r'\\u')
        .replaceAllMapped(RegExp(r'\\(?!["\\/bfnrtu])'), (_) => r'\\');
  }

  String? _extractJsonEnvelope(String input) {
    final firstList = input.indexOf('[');
    final lastList = input.lastIndexOf(']');
    if (firstList >= 0 && lastList > firstList) {
      return input.substring(firstList, lastList + 1).trim();
    }

    final firstObj = input.indexOf('{');
    final lastObj = input.lastIndexOf('}');
    if (firstObj >= 0 && lastObj > firstObj) {
      return input.substring(firstObj, lastObj + 1).trim();
    }

    return null;
  }

  String? _autoCloseJson(String input) {
    final startList = input.indexOf('[');
    final startObj = input.indexOf('{');

    int start;
    if (startList < 0 && startObj < 0) {
      return null;
    } else if (startList < 0) {
      start = startObj;
    } else if (startObj < 0) {
      start = startList;
    } else {
      start = startList < startObj ? startList : startObj;
    }

    final source = input.substring(start);
    final stack = <String>[];
    final buffer = StringBuffer();
    var inString = false;
    var escaped = false;

    for (var i = 0; i < source.length; i++) {
      final char = source[i];
      buffer.write(char);

      if (inString) {
        if (escaped) {
          escaped = false;
          continue;
        }
        if (char == r'\\') {
          escaped = true;
          continue;
        }
        if (char == '"') {
          inString = false;
        }
        continue;
      }

      if (char == '"') {
        inString = true;
        continue;
      }

      if (char == '{') {
        stack.add('}');
      } else if (char == '[') {
        stack.add(']');
      } else if (char == '}' || char == ']') {
        if (stack.isNotEmpty && stack.last == char) {
          stack.removeLast();
        }
      }
    }

    if (inString) {
      buffer.write('"');
    }

    for (var i = stack.length - 1; i >= 0; i--) {
      buffer.write(stack[i]);
    }

    return buffer.toString().trim();
  }

  List<dynamic>? _recoverListPayload(String raw) {
    final attempts = <String>{raw.trim()};
    final envelope = _extractJsonEnvelope(raw);
    if (envelope != null && envelope.isNotEmpty) {
      attempts.add(envelope.trim());
    }

    final autoClosed = _autoCloseJson(raw);
    if (autoClosed != null && autoClosed.isNotEmpty) {
      attempts.add(autoClosed.trim());
    }

    for (final candidate in attempts) {
      try {
        final decoded = _safeDecodeJsonData(candidate);
        if (decoded is List) {
          return decoded;
        }
        if (decoded is Map) {
          final extracted = _extractListFromMapPayload(decoded);
          if (extracted != null) {
            return extracted;
          }
        }
      } catch (_) {
        // Continue with object-level recovery.
      }

      final recoveredItems = _recoverObjectsFromArray(candidate);
      if (recoveredItems != null) {
        return recoveredItems;
      }
    }

    return null;
  }

  List<dynamic>? _recoverObjectsFromArray(String input) {
    final start = input.indexOf('[');
    if (start < 0) {
      return null;
    }

    final source = input.substring(start);
    final objects = <dynamic>[];

    var inString = false;
    var escaped = false;
    var objectDepth = 0;
    var listDepth = 0;
    StringBuffer? currentObject;

    for (var i = 0; i < source.length; i++) {
      final ch = source[i];

      if (currentObject != null) {
        currentObject.write(ch);
      }

      if (inString) {
        if (escaped) {
          escaped = false;
          continue;
        }
        if (ch == r'\\') {
          escaped = true;
          continue;
        }
        if (ch == '"') {
          inString = false;
        }
        continue;
      }

      if (ch == '"') {
        inString = true;
        continue;
      }

      if (ch == '[') {
        listDepth++;
      } else if (ch == ']') {
        listDepth--;
        if (listDepth <= 0) {
          break;
        }
      }

      if (listDepth < 1) {
        continue;
      }

      if (ch == '{') {
        objectDepth++;
        if (objectDepth == 1) {
          currentObject = StringBuffer()..write('{');
        }
        continue;
      }

      if (ch == '}') {
        if (objectDepth > 0) {
          objectDepth--;
          if (objectDepth == 0 && currentObject != null) {
            final objectText = currentObject.toString();
            currentObject = null;
            try {
              final normalized = _escapeInvalidUnicode(objectText);
              final decoded = jsonDecode(normalized);
              if (decoded is Map) {
                objects.add(Map<String, dynamic>.from(decoded));
              }
            } catch (_) {
              // Skip malformed object and continue.
            }
          }
        }
      }
    }

    if (objects.isNotEmpty) {
      return objects;
    }

    if (source.contains('[]')) {
      return const <dynamic>[];
    }

    return null;
  }

  List<dynamic>? _extractListFromMapPayload(Map<dynamic, dynamic> payload) {
    final knownKeys = <String>['data', 'items', 'results', 'products'];
    for (final key in knownKeys) {
      final value = payload[key];
      if (value is List) {
        return value;
      }
    }

    final normalized = Map<String, dynamic>.from(
      payload.map((key, value) => MapEntry(key.toString(), value)),
    );
    final numericEntries = normalized.entries.where(
      (entry) => int.tryParse(entry.key) != null,
    );
    if (numericEntries.isNotEmpty) {
      final sorted = numericEntries.toList()
        ..sort((a, b) => int.parse(a.key).compareTo(int.parse(b.key)));
      return sorted.map((entry) => entry.value).toList(growable: false);
    }

    return null;
  }

  double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();

    final raw = value.toString().trim();
    if (raw.isEmpty) return null;

    final direct = double.tryParse(raw);
    if (direct != null) {
      return direct;
    }

    var normalized = raw.replaceAll('\u00A0', '').replaceAll(' ', '');
    if (normalized.isEmpty) return null;

    final hasComma = normalized.contains(',');
    final hasDot = normalized.contains('.');

    if (hasComma && !hasDot) {
      // Locale decimal comma, e.g. 41,2723252
      return double.tryParse(normalized.replaceAll(',', '.'));
    }

    if (hasComma && hasDot) {
      // Keep only the last decimal separator, remove grouping separators.
      final lastComma = normalized.lastIndexOf(',');
      final lastDot = normalized.lastIndexOf('.');
      if (lastComma > lastDot) {
        normalized = normalized.replaceAll('.', '').replaceAll(',', '.');
      } else {
        normalized = normalized.replaceAll(',', '');
      }
    }

    return double.tryParse(normalized);
  }

  bool? _toBool(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    final normalized = value.toString().trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') return true;
    if (normalized == 'false' || normalized == '0') return false;
    return null;
  }

  Location? _extractLocation(Map<String, dynamic> raw) {
    final latitude = _firstCoordinate(raw, const [
      'latitude',
      'lat',
      'location_lat',
    ]);
    final longitude = _firstCoordinate(raw, const [
      'longitude',
      'lng',
      'lon',
      'location_lng',
    ]);

    if (latitude != null && longitude != null) {
      return Location(latitude: latitude, longitude: longitude);
    }

    final locationNode = raw['location'];
    if (locationNode is Map) {
      final locationMap = Map<String, dynamic>.from(
        locationNode.map((key, value) => MapEntry(key.toString(), value)),
      );
      final nestedLat = _firstCoordinate(locationMap, const [
        'latitude',
        'lat',
        'y',
      ]);
      final nestedLon = _firstCoordinate(locationMap, const [
        'longitude',
        'lng',
        'lon',
        'x',
      ]);
      if (nestedLat != null && nestedLon != null) {
        return Location(latitude: nestedLat, longitude: nestedLon);
      }
    }

    final coordinatesNode = raw['coordinates'];
    if (coordinatesNode is Map) {
      final coordinatesMap = Map<String, dynamic>.from(
        coordinatesNode.map((key, value) => MapEntry(key.toString(), value)),
      );
      final coordLat = _firstCoordinate(coordinatesMap, const [
        'latitude',
        'lat',
        'y',
      ]);
      final coordLon = _firstCoordinate(coordinatesMap, const [
        'longitude',
        'lng',
        'lon',
        'x',
      ]);
      if (coordLat != null && coordLon != null) {
        return Location(latitude: coordLat, longitude: coordLon);
      }
    }

    if (coordinatesNode is List && coordinatesNode.length >= 2) {
      final first = _toDouble(coordinatesNode[0]);
      final second = _toDouble(coordinatesNode[1]);
      if (first != null && second != null) {
        // GeoJSON convention is [lon, lat].
        return Location(latitude: second, longitude: first);
      }
    }

    return null;
  }

  double? _firstCoordinate(Map<String, dynamic> raw, List<String> keys) {
    for (final key in keys) {
      final value = raw[key];
      final parsed = _toDouble(value);
      if (parsed != null) {
        return parsed;
      }
    }
    return null;
  }
}

class _CachedMarkers {
  final DateTime fetchedAt;
  final List<MapMarkerModel> markers;

  const _CachedMarkers({required this.fetchedAt, required this.markers});
}

/// A single heat-map zone returned by GET /api/map/zones.
///
/// [count] is the average pins-per-cell for the merged density cluster.
/// [tier]  is the contour level (1 = body; 2 = mid-ring; 3 = hot core).
///         Stage 1 always returns tier 1. Stage 2 adds tiers 2 and 3 for
///         layered opacity effect.
/// [points] is a list of (longitude, latitude) pairs forming the ring
/// (not closed — Flutter's Polygon widget closes it automatically).
class MapZone {
  final int count;
  final int tier;
  final List<(double lon, double lat)> points;

  const MapZone({required this.count, this.tier = 1, required this.points});

  factory MapZone.fromJson(Map<String, dynamic> json) {
    final count = (json['count'] as num?)?.toInt() ?? 0;
    final tier  = (json['tier']  as num?)?.toInt() ?? 1;
    final rawCoords = json['coordinates'];
    final points = <(double, double)>[];
    if (rawCoords is List) {
      for (final pt in rawCoords) {
        if (pt is List && pt.length >= 2) {
          final lon = (pt[0] as num).toDouble();
          final lat = (pt[1] as num).toDouble();
          points.add((lon, lat));
        }
      }
    }
    return MapZone(count: count, tier: tier, points: points);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  MapHeatPoint — single weighted density point for heatmap tile rendering
// ─────────────────────────────────────────────────────────────────────────────

/// A single grid-cell centroid returned by `/api/map/heatmap`.
///
/// [lat] / [lon] are the cell centroid coordinates.
/// [weight] is the raw pin count in that cell — used as the KDE kernel
/// amplitude in [HeatmapTileProvider].
class MapHeatPoint {
  final double lat;
  final double lon;
  final int    weight;

  const MapHeatPoint({
    required this.lat,
    required this.lon,
    required this.weight,
  });

  factory MapHeatPoint.fromJson(Map<String, dynamic> json) => MapHeatPoint(
    lat:    (json['lat']    as num).toDouble(),
    lon:    (json['lon']    as num).toDouble(),
    weight: (json['weight'] as num).toInt(),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Top-level isolate function for compute() — must be outside any class.
// ─────────────────────────────────────────────────────────────────────────────

/// Parses the lightweight viewport-pins JSON array into [MapMarkerModel] list.
/// Runs in a background isolate via [compute].
List<MapMarkerModel> _parseViewportPins(List<dynamic> items) {
  final result = <MapMarkerModel>[];
  for (final raw in items) {
    if (raw is! Map<String, dynamic>) continue;

    final idRaw = raw['id'];
    final id = idRaw is int ? idRaw : int.tryParse((idRaw ?? '').toString());
    if (id == null) continue;

    final lat = (raw['latitude'] as num?)?.toDouble();
    final lon = (raw['longitude'] as num?)?.toDouble();
    if (lat == null || lon == null) continue;

    final typeStr = (raw['type'] ?? '').toString();
    final type = MarkerType.fromString(typeStr);
    final title = (raw['title'] ?? '').toString().trim();
    final imageUrl = raw['image_url'] as String?;

    result.add(
      MapMarkerModel(
        id: id,
        type: type,
        title: title.isEmpty ? '${type.label} #$id' : title,
        description: '',
        location: Location(latitude: lat, longitude: lon),
        price: (raw['price'] as num?)?.toDouble(),
        category: (raw['category'] ?? '').toString(),
        imageUrl: imageUrl?.isEmpty == true ? null : imageUrl,
        locationType: (raw['location_type'] ?? 'static').toString(),
        liveIsPaused: raw['live_is_paused'] as bool? ?? false,
        listingType: (raw['listing_type'] ?? '').toString(),
        isActive: raw['is_active'] as bool? ?? true,
        authorId: raw['author_id'] is int
            ? raw['author_id'] as int
            : int.tryParse((raw['author_id'] ?? '').toString()),
        authorName: (raw['author_name'] ?? '').toString().trim().isEmpty
            ? null
            : (raw['author_name'] as String).trim(),
        authorAvatar: (raw['author_avatar'] ?? '').toString().isEmpty
            ? null
            : raw['author_avatar'] as String?,
      ),
    );
  }
  return result;
}

