import 'package:equatable/equatable.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import '../../domain/entities/search_result.dart';
import 'map_markers_state.dart' show MapTypeFilter;

/// События маркеров на карте
abstract class MapMarkersEvent extends Equatable {
  const MapMarkersEvent();

  @override
  List<Object?> get props => [];
}

/// Загрузка маркеров по типу
class MapMarkersLoadRequested extends MapMarkersEvent {
  final MarkerType type;

  const MapMarkersLoadRequested(this.type);

  @override
  List<Object?> get props => [type];
}

/// Смена типа маркеров (переключение таба)
class MapMarkersTypeChanged extends MapMarkersEvent {
  final MarkerType type;

  const MapMarkersTypeChanged(this.type);

  @override
  List<Object?> get props => [type];
}

/// Смена нескольких типов маркеров (комбинированный фильтр)
class MapMarkersTypesChanged extends MapMarkersEvent {
  final Set<MarkerType> types;

  const MapMarkersTypesChanged(this.types);

  @override
  List<Object?> get props => [types];
}

/// Смена детальных фильтров по категориям
class MapMarkersDetailFiltersChanged extends MapMarkersEvent {
  final Map<MarkerType, MapTypeFilter> filters;

  const MapMarkersDetailFiltersChanged(this.filters);

  @override
  List<Object?> get props => [filters];
}

/// Глобальный фильтр цен + радиус
class MapMarkersGlobalFilterChanged extends MapMarkersEvent {
  final double? priceFrom;
  final double? priceTo;
  final double? radiusKm;
  final Location? userLocation;

  const MapMarkersGlobalFilterChanged({
    this.priceFrom,
    this.priceTo,
    this.radiusKm,
    this.userLocation,
  });

  @override
  List<Object?> get props => [priceFrom, priceTo, radiusKm, userLocation];
}

/// Выбор маркера (клик)
class MapMarkerSelected extends MapMarkersEvent {
  final int markerId;
  final MarkerType? markerType;

  const MapMarkerSelected(this.markerId, {this.markerType});

  @override
  List<Object?> get props => [markerId, markerType];
}

/// Снятие выделения с маркера
class MapMarkerDeselected extends MapMarkersEvent {
  const MapMarkerDeselected();
}

/// Обновление маркеров (pull-to-refresh).
///
/// [force] — если true, обход throttle (_minRefreshGap) и
/// постановка в очередь если refresh сейчас in-flight.
/// Используется при смене языка.
class MapMarkersRefreshRequested extends MapMarkersEvent {
  final bool force;
  const MapMarkersRefreshRequested({this.force = false});
}

/// Поиск маркеров
class MapMarkersSearchRequested extends MapMarkersEvent {
  final String query;
  final bool productsAndServicesOnly;
  final bool includeGeocoderPlaces;
  final bool includeMarkerMatches;
  final bool includeAiSuggestions;
  final Location? preferredLocation;

  const MapMarkersSearchRequested(
    this.query, {
    this.productsAndServicesOnly = false,
    this.includeGeocoderPlaces = true,
    this.includeMarkerMatches = true,
    this.includeAiSuggestions = true,
    this.preferredLocation,
  });

  @override
  List<Object?> get props => [
    query,
    productsAndServicesOnly,
    includeGeocoderPlaces,
    includeMarkerMatches,
    includeAiSuggestions,
    preferredLocation,
  ];
}

/// Очистка поиска
class MapMarkersSearchCleared extends MapMarkersEvent {
  const MapMarkersSearchCleared();
}

/// Добавление маркера в избранное
class MapMarkerFavoriteToggled extends MapMarkersEvent {
  final int markerId;

  const MapMarkerFavoriteToggled(this.markerId);

  @override
  List<Object?> get props => [markerId];
}

/// Выбор места из результатов поиска.
///
/// BLoC самостоятельно решает: если у места есть [resolveKey] —
/// вызывает [GeocoderDatasource.resolvePlace] и эмитит
/// [MapMarkersState.resolvedPlaceLocation]. Если координаты уже известны —
/// сразу эмитит их. UI знает только о «выборе», не о «разрешении».
class SearchPlaceSelected extends MapMarkersEvent {
  final SearchResult place;

  const SearchPlaceSelected(this.place);

  @override
  List<Object?> get props => [place];
}

/// Уведомляет BLoC о том, что UI уже обработал [MapMarkersState.resolvedPlaceLocation]
/// и его нужно сбросить, чтобы повторные rebuild не двигали камеру снова.
class MapMarkersResolvedPlaceConsumed extends MapMarkersEvent {
  const MapMarkersResolvedPlaceConsumed();
}

/// Live-marker position updated via WebSocket.
/// [key] = '{type}_{id}', e.g. 'job_42'
class LiveMarkerPositionUpdated extends MapMarkersEvent {
  final String key;
  final double lat;
  final double lng;

  const LiveMarkerPositionUpdated({
    required this.key,
    required this.lat,
    required this.lng,
  });

  @override
  List<Object?> get props => [key, lat, lng];
}

/// Live-tracking status changed via WebSocket (paused / resumed / expired / stopped).
class LiveTrackingStatusUpdated extends MapMarkersEvent {
  final String key; // '{type}_{id}'
  final String status; // 'paused' | 'resumed' | 'expired' | 'stopped'

  const LiveTrackingStatusUpdated({required this.key, required this.status});

  @override
  List<Object?> get props => [key, status];
}

/// Camera idle — fetch pins for the current visible bbox from the backend.
///
/// Fired by the map widget after camera stops moving (debounced ~400 ms).
/// The BLoC responds by calling [MapRepository.getMarkersByViewport] and
/// merging the result into the existing markers list (dedup by id+type).
class MapMarkersViewportChanged extends MapMarkersEvent {
  final double swLat;
  final double swLon;
  final double neLat;
  final double neLon;
  final double zoom;

  const MapMarkersViewportChanged({
    required this.swLat,
    required this.swLon,
    required this.neLat,
    required this.neLon,
    required this.zoom,
  });

  @override
  List<Object?> get props => [swLat, swLon, neLat, neLon, zoom];
}
