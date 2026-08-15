import 'package:equatable/equatable.dart';
import 'location.dart';
import 'place_resolve_key.dart';

/// Результат поиска (маркер приложения или место из Geocoder)
class SearchResult extends Equatable {
  /// Название места / маркера
  final String name;

  /// Адрес или описание
  final String description;

  /// Координаты. Может быть Location(0, 0) для suggest-результатов
  /// до момента явного разрешения через [resolveKey].
  final Location location;

  /// true — маркер приложения, false — место из Geocoder
  final bool isMarker;

  /// ID маркера (только если isMarker == true)
  final int? markerId;

  /// Тип маркера (только если isMarker == true)
  final String? markerType;

  /// Ключ для получения точных координат при выборе пользователем.
  /// Для Yandex — [YandexAddressKey] с полным текстом адреса.
  /// Для Google — [GooglePlaceKey] с place_id из Autocomplete.
  /// null — координаты уже известны (маркеры приложения).
  final PlaceResolveKey? resolveKey;

  const SearchResult({
    required this.name,
    required this.description,
    required this.location,
    this.isMarker = false,
    this.markerId,
    this.markerType,
    this.resolveKey,
  });

  @override
  List<Object?> get props => [
    name,
    description,
    location,
    isMarker,
    markerId,
    markerType,
    resolveKey,
  ];
}