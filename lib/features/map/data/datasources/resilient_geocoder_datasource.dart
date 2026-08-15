import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/location.dart';
import '../../domain/entities/place_resolve_key.dart';
import '../models/search_result_model.dart';
import 'geocoder_datasource.dart';

/// Geocoder с fallback между двумя провайдерами.
///
/// [searchPlaces] — пробует primary, при пустом ответе или ошибке — fallback.
/// [resolvePlace] — диспатчит по типу ключа: каждый ключ идёт к своему провайдеру.
/// Это гарантирует единый уровень точности (Place API, не Geocoding API),
/// без смешивания форматов координат разных провайдеров.
class ResilientGeocoderDatasource implements GeocoderDatasource {
  final GeocoderDatasource primary;
  final GeocoderDatasource fallback;
  final GeocoderDatasource? tertiary;

  ResilientGeocoderDatasource({
    required this.primary,
    required this.fallback,
    this.tertiary,
  });

  @override
  Future<List<SearchResultModel>> searchPlaces(
    String query, {
    int results = 5,
    Location? preferredLocation,
  }) async {
    debugPrint('[GEOCODER] Запрос отправился: $query');

    final providers = <({String name, String shortName, GeocoderDatasource ds})>[
      (name: 'Primary (Yandex)', shortName: 'Yandex', ds: primary),
      (name: 'Fallback (Google)', shortName: 'Google', ds: fallback),
      if (tertiary != null) (name: 'Tertiary (OSM Nominatim)', shortName: 'OSM', ds: tertiary!),
    ];

    for (final provider in providers) {
      try {
        final res = await provider.ds.searchPlaces(
          query,
          results: results,
          preferredLocation: preferredLocation,
        ).timeout(const Duration(milliseconds: 2500));

        if (res.isNotEmpty) {
          debugPrint('[GEOCODER] Ответил провайдер: ${provider.shortName}');
          debugPrint('[GEOCODER] Результатов найдено: ${res.length}');
          return res;
        } else {
          debugPrint('⚠️ Geocoder ${provider.name} returned 0 results, trying next provider...');
        }
      } catch (error) {
        debugPrint('⚠️ Geocoder ${provider.name} failed with error: $error');

        final isTimeout = error is TimeoutException ||
            (error is DioException &&
                (error.type == DioExceptionType.connectionTimeout ||
                    error.type == DioExceptionType.receiveTimeout ||
                    error.type == DioExceptionType.sendTimeout));

        if (isTimeout && (provider.shortName == 'Yandex' || provider.shortName == 'Google')) {
          debugPrint('[GEOCODER] ${provider.name} did not respond within 2.5s. Switching to OSM Nominatim immediately.');
          if (tertiary != null) {
            try {
              final osmRes = await tertiary!.searchPlaces(
                query,
                results: results,
                preferredLocation: preferredLocation,
              ).timeout(const Duration(milliseconds: 2500));
              debugPrint('[GEOCODER] Ответил провайдер: OSM');
              debugPrint('[GEOCODER] Результатов найдено: ${osmRes.length}');
              return osmRes;
            } catch (osmError) {
              debugPrint('⚠️ Geocoder OSM failed during fast fallback: $osmError');
            }
          }
          break; // break the loop since we did fast fallback to OSM
        }
      }
    }

    debugPrint('[GEOCODER] Результатов найдено: 0');
    return const <SearchResultModel>[];
  }

  @override
  Future<Location?> resolvePlace(PlaceResolveKey key) async {
    final datasource = switch (key) {
      YandexAddressKey() => primary,
      GooglePlaceKey() => fallback,
      NominatimPlaceKey() => tertiary ?? fallback,
    };

    try {
      return await datasource.resolvePlace(key);
    } catch (e) {
      debugPrint('❌ resolvePlace failed for ${key.runtimeType}: $e');
      return null;
    }
  }
}
