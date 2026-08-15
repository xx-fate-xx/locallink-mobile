import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/constants/api_constants.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/place_resolve_key.dart';
import '../models/search_result_model.dart';
import 'geocoder_datasource.dart';

/// РСЃС‚РѕС‡РЅРёРє РґР°РЅРЅС‹С… РґР»СЏ РїРѕРёСЃРєР° РјРµСЃС‚ С‡РµСЂРµР· Google Places Autocomplete + Place Details
///
/// Pipeline:
///   searchPlaces в†’ Autocomplete (С‚РѕР»СЊРєРѕ С‚РµРєСЃС‚, place_id СЃРѕС…СЂР°РЅСЏРµС‚СЃСЏ РєР°Рє [GooglePlaceKey])
///   resolvePlace  в†’ Place Details (house-level precision, РѕРґРёРЅ Р·Р°РїСЂРѕСЃ РїСЂРё РІС‹Р±РѕСЂРµ)
///
/// РџСЂРёРЅРёРјР°РµС‚ С‚РѕР»СЊРєРѕ [GooglePlaceKey]. Р§СѓР¶РёРµ РєР»СЋС‡Рё в†’ null.
class GoogleGeocoderDatasource implements GeocoderDatasource {
  CancelToken? _activeSearchCancelToken;
  late final Dio _placesDio;

  GoogleGeocoderDatasource() {
    _placesDio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.googlePlacesBaseUrl,
        connectTimeout: const Duration(milliseconds: 2500),
        receiveTimeout: const Duration(milliseconds: 2500),
      ),
    );
  }

  @override
  Future<List<SearchResultModel>> searchPlaces(
    String query, {
    int results = 5,
    Location? preferredLocation,
  }) async {
    if (query.trim().isEmpty) return [];

    try {
      final locationParam = preferredLocation == null
          ? null
          : '${preferredLocation.latitude},${preferredLocation.longitude}';

      if (preferredLocation == null) {
        debugPrint(
          '\u26a0\ufe0f Google Autocomplete: no location, results will be GLOBAL!',
        );
      } else {
        debugPrint(
          '\ud83d\udccd Google Autocomplete bias: '
          'lat=${preferredLocation.latitude}, lon=${preferredLocation.longitude}',
        );
      }

      _activeSearchCancelToken?.cancel('New search request started');
      final cancelToken = CancelToken();
      _activeSearchCancelToken = cancelToken;

      final response = await _placesDio.get(
        '/autocomplete/json',
        queryParameters: {
          'input': query,
          'key': ApiConstants.googleMapsApiKey,
          'language': 'ru',
          // strictbounds=true + location + radius — жёсткое ограничение по радиусу.
          // В отличие от locationbias (мягкий bias), strictbounds=true
          // не возвращает результаты за пределами круга.
          // radius 80 000 м = 80 км — покрывает весь город с пригородами.
          if (locationParam != null) 'location': locationParam,
          if (locationParam != null) 'radius': 80000,
        },
        cancelToken: cancelToken,
      );

      if (response.statusCode != 200 || response.data == null) return [];

      final data = response.data as Map<String, dynamic>;
      final status = data['status'] as String?;
      if (status != 'OK' && status != 'ZERO_RESULTS') {
        debugPrint('вљ пёЏ Google Autocomplete status: $status');
        return [];
      }

      final predictions =
          (data['predictions'] as List<dynamic>? ?? []).take(results);

      final models = predictions.map((p) {
        final structured =
            p['structured_formatting'] as Map<String, dynamic>?;
        final name =
            structured?['main_text'] as String? ??
            p['description'] as String? ??
            '';
        final description = structured?['secondary_text'] as String? ?? '';
        final placeId = p['place_id'] as String? ?? '';
        final fullDescription = p['description'] as String? ?? name;

        return SearchResultModel(
          name: name,
          description: description,
          location: const Location(latitude: 0, longitude: 0),
          resolveKey: GooglePlaceKey(
            placeId: placeId,
            description: fullDescription,
          ),
        );
      }).toList(growable: false);

      debugPrint(
        'рџ”Ќ Google Autocomplete: ${models.length} suggestions for "$query"',
      );
      return models;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        return [];
      }
      final statusCode = e.response?.statusCode;
      final body = e.response?.data;
      debugPrint('❌ Google Autocomplete DioError [Status: $statusCode]: ${e.message} | Body: $body');
      return [];
    } catch (e) {
      debugPrint('❌ Google Autocomplete unexpected error: $e');
      return [];
    }
  }

  /// Р Р°Р·СЂРµС€Р°РµС‚ С‚РѕР»СЊРєРѕ [GooglePlaceKey] С‡РµСЂРµР· Place Details API.
  /// House-level precision, РЅРµ Geocoding API.
  @override
  Future<Location?> resolvePlace(PlaceResolveKey key) async {
    if (key is! GooglePlaceKey) return null;
    if (key.placeId.isEmpty) return null;

    try {
      final response = await _placesDio.get(
        '/details/json',
        queryParameters: {
          'place_id': key.placeId,
          'key': ApiConstants.googleMapsApiKey,
          'fields': 'geometry',
          'language': 'ru',
        },
      );

      if (response.statusCode != 200 || response.data == null) return null;

      final data = response.data as Map<String, dynamic>;
      final loc =
          data['result']?['geometry']?['location'] as Map<String, dynamic>?;
      if (loc == null) return null;

      return Location(
        latitude: (loc['lat'] as num?)?.toDouble() ?? 0.0,
        longitude: (loc['lng'] as num?)?.toDouble() ?? 0.0,
      );
    } on DioException catch (e) {
      debugPrint('вќЊ Google resolvePlace error: ${e.message}');
      return null;
    } catch (e) {
      debugPrint('\u274c Google resolvePlace unexpected error: $e');
      return null;
    }
  }

}
