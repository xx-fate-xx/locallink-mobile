import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/constants/api_constants.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/place_resolve_key.dart';
import '../models/search_result_model.dart';
import 'geocoder_datasource.dart';

/// РСЃС‚РѕС‡РЅРёРє РґР°РЅРЅС‹С… РґР»СЏ РїРѕРёСЃРєР° РјРµСЃС‚ С‡РµСЂРµР· Yandex Suggest + Geocoder API
///
/// Pipeline:
///   searchPlaces в†’ Yandex Suggest (С‚РѕР»СЊРєРѕ С‚РµРєСЃС‚, Р±РµР· РіРµРѕРєРѕРґРёРЅРіР°)
///   resolvePlace  в†’ Yandex Geocoder (РѕРґРёРЅ Р·Р°РїСЂРѕСЃ РїСЂРё РІС‹Р±РѕСЂРµ)
///
/// РџСЂРёРЅРёРјР°РµС‚ С‚РѕР»СЊРєРѕ [YandexAddressKey]. Р§СѓР¶РёРµ РєР»СЋС‡Рё в†’ null.
class YandexSuggestDatasource implements GeocoderDatasource {
  CancelToken? _activeSearchCancelToken;
  late final Dio _suggestDio;
  late final Dio _geocoderDio;

  YandexSuggestDatasource() {
    _suggestDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(milliseconds: 2500),
        receiveTimeout: const Duration(milliseconds: 2500),
      ),
    );
    _geocoderDio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.yandexGeocoderBaseUrl,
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
      final params = <String, dynamic>{
        'text': query,
        'lang': 'ru_RU',
        'apikey': ApiConstants.yandexSuggestApiKey,
        'results': results,
        // Без types — чтобы не фильтровать дома/улицы в Узбекистане
      };

      if (preferredLocation != null) {
        final ll =
            '${preferredLocation.longitude},${preferredLocation.latitude}';
        params['ll'] = ll;
        params['ull'] = ll;
        debugPrint(
          '📍 Yandex Suggest location bias: '
          'lat=${preferredLocation.latitude}, lon=${preferredLocation.longitude}',
        );
      } else {
        debugPrint('\u26a0\ufe0f Yandex Suggest: no preferredLocation, results will be global!');
      }

      _activeSearchCancelToken?.cancel('New search request started');
      final cancelToken = CancelToken();
      _activeSearchCancelToken = cancelToken;

      final response = await _suggestDio.get(
        ApiConstants.yandexSuggestBaseUrl,
        queryParameters: params,
        cancelToken: cancelToken,
      );

      if (response.statusCode != 200 || response.data == null) return [];

      final data = response.data as Map<String, dynamic>;
      final suggestResults =
          (data['results'] as List<dynamic>? ?? []).take(results);

      // RAW LOG: покажет реальную структуру ответа Yandex Suggest
      if ((data['results'] as List<dynamic>?)?.isNotEmpty == true) {
        debugPrint('🔬 Yandex Suggest raw[0]: ${(data['results'] as List)[0]}');
      }

      final models = suggestResults.map((r) {
        final title =
            (r['title'] as Map<String, dynamic>?)?['text'] as String? ?? '';
        final subtitle =
            (r['subtitle'] as Map<String, dynamic>?)?['text'] as String? ?? '';
        final fullAddress =
            subtitle.isNotEmpty ? '$title, $subtitle' : title;

        // Yandex Suggest v1 возвращает поле `point` {lat, lon} для точных объектов
        // (дома с номером). Если оно есть — используем координаты напрямую,
        // resolve не нужен. Это гарантирует house-level precision без доп. запроса.
        final point = r['point'] as Map<String, dynamic>?;
        final pointLat = (point?['lat'] as num?)?.toDouble();
        final pointLon = (point?['lon'] as num?)?.toDouble();

        final hasPoint =
            pointLat != null && pointLon != null &&
            (pointLat != 0.0 || pointLon != 0.0);

        if (hasPoint) {
          debugPrint('📍 Yandex Suggest: exact coords for "$fullAddress" → $pointLat,$pointLon');
          return SearchResultModel(
            name: title,
            description: subtitle,
            location: Location(latitude: pointLat, longitude: pointLon),
            resolveKey: null, // координаты уже известны, resolve не нужен
          );
        }

        // Нет точных координат — используем URI/адрес для последующего resolve.
        // Для геокодирования по тексту используем только чистую адресную часть:
        // subtitle у бизнесов имеет формат "Категория · Улица, дом", берём
        // только часть после " · ". Если разделителя нет — используем subtitle
        // целиком, а если subtitle пустой — только title.
        final String geocoderAddress;
        if (subtitle.contains(' · ')) {
          final addressPart = subtitle.substring(subtitle.indexOf(' · ') + 3).trim();
          geocoderAddress = addressPart.isNotEmpty ? addressPart : title;
        } else if (subtitle.isNotEmpty) {
          geocoderAddress = '$title, $subtitle';
        } else {
          geocoderAddress = title;
        }

        final uri = r['uri'] as String?;
        return SearchResultModel(
          name: title,
          description: subtitle,
          location: const Location(latitude: 0, longitude: 0),
          resolveKey: YandexAddressKey(
            geocoderAddress,
            uri: uri,
            preferredLat: preferredLocation?.latitude,
            preferredLon: preferredLocation?.longitude,
          ),
        );
      }).toList(growable: false);

      debugPrint('\ud83d\udccc Yandex Suggest: ${models.length} suggestions for "$query"');
      if (models.isEmpty) {
        debugPrint('\u26a0\ufe0f Yandex Suggest: EMPTY result, Google fallback will be used');
      }
      return models;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        return [];
      }
      final statusCode = e.response?.statusCode;
      final body = e.response?.data;
      debugPrint('❌ Yandex Suggest DioError [Status: $statusCode]: ${e.message} | Body: $body');
      return [];
    } catch (e) {
      debugPrint('❌ Yandex Suggest unexpected error: $e');
      return [];
    }
  }

  /// Р Р°Р·СЂРµС€Р°РµС‚ С‚РѕР»СЊРєРѕ [YandexAddressKey].
  /// Р”Р»СЏ С‡СѓР¶РёС… РєР»СЋС‡РµР№ РІРѕР·РІСЂР°С‰Р°РµС‚ null Р±РµР· Р·Р°РїСЂРѕСЃР°.
  @override
  Future<Location?> resolvePlace(PlaceResolveKey key) async {
    if (key is! YandexAddressKey) return null;

    try {
      final params = <String, dynamic>{
        'apikey': ApiConstants.yandexGeocoderApiKey,
        'format': 'json',
        'lang': 'ru_RU',
        'results': 1,
      };

      // Если есть URI — используем его: Geocoder вернёт точные координаты
      // конкретного объекта (дома), а не текстовый поиск по адресу.
      // Если URI нет — fallback на текст с bbox-ограничением.
      if (key.uri != null && key.uri!.isNotEmpty) {
        params['geocode'] = key.uri;
        debugPrint('📍 Yandex resolve by URI: ${key.uri}');
      } else {
        params['geocode'] = key.address;
        debugPrint('📍 Yandex resolve by address: ${key.address}');
        if (key.preferredLat != null && key.preferredLon != null) {
          params['ll'] = '${key.preferredLon},${key.preferredLat}';
          params['spn'] = '1.0,1.0';
          params['rspn'] = 1;
        }
      }

      final response = await _geocoderDio.get(
        '',
        queryParameters: params,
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
      debugPrint('вќЊ Yandex resolvePlace error: ${e.message}');
      return null;
    } catch (e) {
      debugPrint('вќЊ Yandex resolvePlace unexpected error: $e');
      return null;
    }
  }
}
