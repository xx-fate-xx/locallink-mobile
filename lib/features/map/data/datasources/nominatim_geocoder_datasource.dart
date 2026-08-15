import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/location.dart';
import '../../domain/entities/place_resolve_key.dart';
import '../models/search_result_model.dart';
import 'geocoder_datasource.dart';

/// Free fallback geocoder using OpenStreetMap (Nominatim API).
///
/// Requirement: Nominatim Usage Policy requires a custom User-Agent header.
class NominatimGeocoderDatasource implements GeocoderDatasource {
  CancelToken? _activeSearchCancelToken;
  late final Dio _dio;

  NominatimGeocoderDatasource() {
    _dio = Dio(
      BaseOptions(
        baseUrl: 'https://nominatim.openstreetmap.org',
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
        headers: {
          'User-Agent': 'LocalLinkApp/1.0',
          'Accept-Language': 'ru,en',
        },
      ),
    );
  }

  @override
  Future<List<SearchResultModel>> searchPlaces(
    String query, {
    int results = 5,
    Location? preferredLocation,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final queryParams = <String, dynamic>{
        'q': trimmed,
        'format': 'json',
        'addressdetails': 1,
        'limit': results,
      };

      if (preferredLocation != null) {
        // Soft viewbox bias around user location (~50km)
        final lat = preferredLocation.latitude;
        final lon = preferredLocation.longitude;
        const delta = 0.5;
        queryParams['viewbox'] = '${lon - delta},${lat + delta},${lon + delta},${lat - delta}';
        queryParams['bounded'] = 0; // Soft bias, allow global results
      }

      debugPrint('🔍 OpenStreetMap (Nominatim) search: "$trimmed"');

      _activeSearchCancelToken?.cancel('New search request started');
      final cancelToken = CancelToken();
      _activeSearchCancelToken = cancelToken;

      final response = await _dio.get(
        '/search',
        queryParameters: queryParams,
        cancelToken: cancelToken,
      );

      if (response.statusCode != 200 || response.data == null) {
        debugPrint('⚠️ Nominatim status code: ${response.statusCode}');
        return const [];
      }

      final dataList = response.data as List<dynamic>? ?? [];
      final resultsList = <SearchResultModel>[];

      for (final item in dataList) {
        final map = item as Map<String, dynamic>;
        final latStr = map['lat'] as String?;
        final lonStr = map['lon'] as String?;
        if (latStr == null || lonStr == null) continue;

        final lat = double.tryParse(latStr);
        final lon = double.tryParse(lonStr);
        if (lat == null || lon == null) continue;

        final displayName = map['display_name'] as String? ?? '';
        final name = (map['name'] as String?)?.trim() ??
            (displayName.split(',').first.trim());
        if (name.isEmpty) continue;

        final location = Location(latitude: lat, longitude: lon);
        final resolveKey = NominatimPlaceKey(lat: lat, lon: lon, name: name);

        resultsList.add(
          SearchResultModel(
            name: name,
            description: displayName,
            location: location,
            resolveKey: resolveKey,
          ),
        );
      }

      debugPrint('✅ OpenStreetMap (Nominatim) found ${resultsList.length} places');
      return resultsList;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        return const [];
      }
      debugPrint('❌ OpenStreetMap (Nominatim) failed: $e');
      return const [];
    } catch (e) {
      debugPrint('❌ OpenStreetMap (Nominatim) failed: $e');
      return const [];
    }
  }

  @override
  Future<Location?> resolvePlace(PlaceResolveKey key) async {
    if (key is NominatimPlaceKey) {
      return Location(latitude: key.lat, longitude: key.lon);
    }
    return null;
  }
}
