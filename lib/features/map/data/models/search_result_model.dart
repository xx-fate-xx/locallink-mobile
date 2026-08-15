import '../../domain/entities/location.dart';
import '../../domain/entities/place_resolve_key.dart';
import '../../domain/entities/search_result.dart';

/// Data model для результатов поиска
/// 
/// Поддерживает парсинг из:
/// - Yandex Geocoder API
/// - Google Places API
/// - Google Geocoding API
class SearchResultModel extends SearchResult {
  const SearchResultModel({
    required super.name,
    required super.description,
    required super.location,
    super.isMarker,
    super.markerId,
    super.markerType,
    PlaceResolveKey? resolveKey,
  }) : super(resolveKey: resolveKey);

  // ═══════════════════════════════════════════════════════════════
  //                    YANDEX GEOCODER PARSING
  // ═══════════════════════════════════════════════════════════════

  /// Создать из ответа Yandex Geocoder API
  ///
  /// Структура ответа Yandex Geocoder:
  /// response.GeoObjectCollection.featureMember[].GeoObject
  ///   .name — краткое название
  ///   .description — адрес/описание
  ///   .Point.pos — координаты "longitude latitude"
  factory SearchResultModel.fromYandexGeoObject(
    Map<String, dynamic> geoObject,
  ) {
    final name = geoObject['name'] as String? ?? '';
    final description = geoObject['description'] as String? ?? '';

    // Координаты в формате "longitude latitude"
    final pos = geoObject['Point']?['pos'] as String? ?? '0 0';
    final parts = pos.split(' ');
    final longitude = double.tryParse(parts[0]) ?? 0.0;
    final latitude = double.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0.0;

    return SearchResultModel(
      name: name,
      description: description,
      location: Location(latitude: latitude, longitude: longitude),
      isMarker: false,
    );
  }

  /// Парсить весь ответ Yandex Geocoder API
  static List<SearchResultModel> fromYandexResponse(Map<String, dynamic> json) {
    try {
      final collection =
          json['response']?['GeoObjectCollection'] as Map<String, dynamic>?;
      if (collection == null) return [];

      final featureMembers =
          collection['featureMember'] as List<dynamic>? ?? [];

      return featureMembers.map((member) {
        final geoObject = member['GeoObject'] as Map<String, dynamic>;
        return SearchResultModel.fromYandexGeoObject(geoObject);
      }).toList();
    } catch (e) {
      return [];
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //                    GOOGLE PLACES PARSING
  // ═══════════════════════════════════════════════════════════════

  /// Создать из результата Google Places API
  ///
  /// Структура ответа Google Places:
  /// {
  ///   "name": "Place Name",
  ///   "formatted_address": "Full Address",
  ///   "geometry": {
  ///     "location": { "lat": 41.299, "lng": 69.240 }
  ///   }
  /// }
  factory SearchResultModel.fromGooglePlace(Map<String, dynamic> place) {
    final name = place['name'] as String? ?? '';
    final address = place['formatted_address'] as String? ?? 
                    place['vicinity'] as String? ?? '';
    
    final geometry = place['geometry'] as Map<String, dynamic>?;
    final locationData = geometry?['location'] as Map<String, dynamic>?;
    
    final latitude = (locationData?['lat'] as num?)?.toDouble() ?? 0.0;
    final longitude = (locationData?['lng'] as num?)?.toDouble() ?? 0.0;

    return SearchResultModel(
      name: name,
      description: address,
      location: Location(latitude: latitude, longitude: longitude),
      isMarker: false,
    );
  }

  /// Парсить весь ответ Google Places API
  static List<SearchResultModel> fromGooglePlacesResponse(
    Map<String, dynamic> json,
  ) {
    try {
      final results = json['results'] as List<dynamic>? ?? [];
      
      return results.map((place) {
        return SearchResultModel.fromGooglePlace(place as Map<String, dynamic>);
      }).toList();
    } catch (e) {
      return [];
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //                        MARKER CONVERSION
  // ═══════════════════════════════════════════════════════════════

  /// Создать из маркера приложения (для унифицированного отображения в поиске)
  factory SearchResultModel.fromMarker({
    required int id,
    required String title,
    required String description,
    required Location location,
    required String type,
  }) {
    return SearchResultModel(
      name: title,
      description: description,
      location: location,
      isMarker: true,
      markerId: id,
      markerType: type,
    );
  }
}