/// Типизированный ключ для разрешения координат выбранного места.
///
/// Sealed class — каждый провайдер хранит свой формат идентификатора.
/// Это позволяет [ResilientGeocoderDatasource] диспатчить по типу
/// без if/else hell и без потери точности (нет downgrade до geocoding).
///
/// [cacheKey] — уникальная строка для кеширования результата resolvePlace.
sealed class PlaceResolveKey {
  const PlaceResolveKey();

  /// Уникальный строковый ключ для [CachingGeocoderDatasource].
  String get cacheKey;
}

/// Ключ для Yandex: полный текст адреса, возвращаемый Suggest API.
/// Разрешается через Yandex Geocoder API.
class YandexAddressKey extends PlaceResolveKey {
  /// Полный текст адреса, например "Авиагородок 7а, Ташкент"
  final String address;

  /// URI объекта из Yandex Suggest (например `ymapsbm1://geo?data=...`).
  ///
  /// Если передать `geocode=<uri>` в Geocoder вместо текста адреса,
  /// он вернёт координаты конкретного объекта (дома), а не результат
  /// текстового поиска. Это единственный надёжный способ house-level precision.
  final String? uri;

  /// Координаты пользователя в момент suggest-запроса.
  ///
  /// Используются как fallback когда uri недоступен: ll + spn + rspn=1
  /// ограничивают bbox Geocoder, чтобы найти дом рядом с пользователем.
  final double? preferredLat;
  final double? preferredLon;

  const YandexAddressKey(
    this.address, {
    this.uri,
    this.preferredLat,
    this.preferredLon,
  });

  @override
  String get cacheKey {
    // URI уникален — используем его напрямую.
    if (uri != null && uri!.isNotEmpty) return 'yandex-uri:$uri';
    // Fallback: адрес + локация (1 знак ≈ 11 км).
    if (preferredLat != null && preferredLon != null) {
      final lat = preferredLat!.toStringAsFixed(1);
      final lon = preferredLon!.toStringAsFixed(1);
      return 'yandex:$address@$lat,$lon';
    }
    return 'yandex:$address';
  }

  @override
  String toString() => 'YandexAddressKey($address, uri=$uri)';
}

/// Ключ для Google: place_id из Places Autocomplete.
/// Разрешается через Google Place Details API (house-level precision).
class GooglePlaceKey extends PlaceResolveKey {
  /// Уникальный идентификатор места из Google Places API.
  final String placeId;

  /// Полный текст адреса (для fallback-логирования).
  final String description;

  const GooglePlaceKey({required this.placeId, required this.description});

  @override
  String get cacheKey => 'google:$placeId';

  @override
  String toString() => 'GooglePlaceKey($placeId)';
}

/// Ключ для OpenStreetMap Nominatim: прямо содержит известную геопозицию.
class NominatimPlaceKey extends PlaceResolveKey {
  final double lat;
  final double lon;
  final String name;

  const NominatimPlaceKey({
    required this.lat,
    required this.lon,
    required this.name,
  });

  @override
  String get cacheKey => 'osm:$lat,$lon';

  @override
  String toString() => 'NominatimPlaceKey($name @ $lat,$lon)';
}
