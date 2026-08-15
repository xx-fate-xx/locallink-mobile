import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/constants/api_constants.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/place_resolve_key.dart';
import '../models/search_result_model.dart';
import 'geocoder_datasource.dart';

/// Источник данных для поиска мест через Yandex Geocoder HTTP API
/// 
/// Используется для постсоветских стран (Россия, Узбекистан, Казахстан и др.)
class YandexGeocoderDatasource implements GeocoderDatasource {
  late final Dio _dio;

  YandexGeocoderDatasource() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.yandexGeocoderBaseUrl,
        connectTimeout: const Duration(milliseconds: 2500),
        receiveTimeout: const Duration(milliseconds: 2500),
      ),
    );
  }

  /// Поиск мест по текстовому запросу
  ///
  /// Возвращает список результатов из Yandex Geocoder.
  /// [query] — текст для поиска (адрес, название места)
  /// [results] — максимальное количество результатов (по умолчанию 5)
  @override
  Future<List<SearchResultModel>> searchPlaces(
    String query, {
    int results = 5,
    Location? preferredLocation,
  }) async {
    if (query.trim().isEmpty) return [];

    try {
      final response = await _dio.get(
        '',
        queryParameters: {
          'apikey': ApiConstants.yandexGeocoderApiKey,
          'geocode': query,
          'format': 'json',
          'lang': 'ru_RU',
          'results': results,
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        return SearchResultModel.fromYandexResponse(data);
      }

      return [];
    } on DioException catch (e) {
      debugPrint('❌ Yandex Geocoder error: ${e.message}');
      return [];
    } catch (e) {
      debugPrint('❌ Yandex Geocoder unexpected error: $e');
      return [];
    }
  }

  @override
  Future<Location?> resolvePlace(PlaceResolveKey key) async {
    if (key is! YandexAddressKey) return null;
    if (key.address.trim().isEmpty) return null;
    try {
      final response = await _dio.get(
        '',
        queryParameters: {
          'apikey': ApiConstants.yandexGeocoderApiKey,
          'geocode': key.address,
          'format': 'json',
          'lang': 'ru_RU',
          'results': 1,
        },
      );

      if (response.statusCode != 200 || response.data == null) return null;

      final data = response.data as Map<String, dynamic>;
      final members =
          data['response']?['GeoObjectCollection']?['featureMember']
              as List<dynamic>?;

      if (members == null || members.isEmpty) return null;

      final pos = members[0]['GeoObject']?['Point']?['pos'] as String?;
      if (pos == null) return null;

      final parts = pos.split(' ');
      if (parts.length < 2) return null;

      return Location(
        latitude: double.tryParse(parts[1]) ?? 0.0,
        longitude: double.tryParse(parts[0]) ?? 0.0,
      );
    } on DioException catch (e) {
      debugPrint('❌ Yandex Geocoder resolvePlace error: ${e.message}');
      return null;
    } catch (e) {
      debugPrint('❌ Yandex Geocoder resolvePlace unexpected error: $e');
      return null;
    }
  }
}