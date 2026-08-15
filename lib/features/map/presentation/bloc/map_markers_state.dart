import 'package:equatable/equatable.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import '../../domain/entities/search_result.dart';

/// Индивидуальный фильтр по типу маркера (sub-type + цена + радиус)
class MapTypeFilter {
  final Set<String> subTypes;
  final double? priceFrom;
  final double? priceTo;
  final double? radiusKm;

  const MapTypeFilter({
    this.subTypes = const {},
    this.priceFrom,
    this.priceTo,
    this.radiusKm,
  });

  bool get hasAny =>
      subTypes.isNotEmpty ||
      priceFrom != null ||
      priceTo != null ||
      radiusKm != null;

  bool get hasPrice => priceFrom != null || priceTo != null;
  bool get hasRadius => radiusKm != null;
}

/// ������ �������� ��������
enum MarkersStatus { initial, loading, loaded, error, searching }

/// ��������� �������� �� �����
class MapMarkersState extends Equatable {
  /// ������� ��� ��������
  final MarkerType selectedType;

  /// ��������� ���� �������� (��� ��������������� ��������)
  final Set<MarkerType> selectedTypes;

  /// ������ ��������
  final List<MapMarker> markers;

  /// ���������� ������ (�������)
  final List<MapMarker> searchResults;

  /// ���������� ������ (����� �� Yandex)
  final List<SearchResult> searchPlaces;

  /// AI ���������� ��� �������� �������
  final List<String> searchAiSuggestions;

  /// ��������� ������ (��� ������ �������)
  final MapMarker? selectedMarker;

  /// ������ ��������
  final MarkersStatus status;

  /// ��������� �� ������
  final String? errorMessage;

  /// ������ ������
  final String searchQuery;

  /// ��������� ID
  final Set<int> favoriteIds;

  /// Детальные фильтры по типам (sub-types + цена + радиус)
  final Map<MarkerType, MapTypeFilter> detailFilters;

  /// Глобальный фильтр цены — от
  final double? globalPriceFrom;

  /// Глобальный фильтр цены — до
  final double? globalPriceTo;

  /// Глобальный фильтр радиуса (км), null = не задан
  final double? globalRadiusKm;

  /// Текущая позиция пользователя (для фильтра радиуса)
  final Location? userLocation;

  /// Координаты разрешённого места (из suggest) — UI читает в BlocListener.
  final Location? resolvedPlaceLocation;

  /// Live marker positions received via WebSocket. Key = '{type}_{id}'.
  /// Stored separately so polling refreshes don't clobber them.
  final Map<String, ({double lat, double lng})> livePositions;

  /// Whether active search query is filtering listing pins on the map
  final bool isMarkerSearchActive;

  const MapMarkersState({
    this.selectedType = MarkerType.job,
    this.selectedTypes = const {MarkerType.job},
    this.markers = const [],
    this.searchResults = const [],
    this.searchPlaces = const [],
    this.searchAiSuggestions = const [],
    this.selectedMarker,
    this.status = MarkersStatus.initial,
    this.errorMessage,
    this.searchQuery = '',
    this.favoriteIds = const {},
    this.detailFilters = const <MarkerType, MapTypeFilter>{},
    this.globalPriceFrom,
    this.globalPriceTo,
    this.globalRadiusKm,
    this.userLocation,
    this.resolvedPlaceLocation,
    this.livePositions = const {},
    this.isMarkerSearchActive = false,
  });

  ///  
  factory MapMarkersState.initial() => const MapMarkersState();

  ///   
  bool get isLoading => status == MarkersStatus.loading;

  ///   
  bool get isSearching =>
      status == MarkersStatus.searching || searchQuery.isNotEmpty;

  /// Фильтрует маркеры для отображения (с учётом детальных и глобальных фильтров)
  List<MapMarker> get displayMarkers {
    final List<MapMarker> source;
    if (searchQuery.trim().isNotEmpty && isMarkerSearchActive) {
      source = searchResults;
    } else {
      source = markers;
    }
    List<MapMarker> result = source;

    // ── per-type sub-type filters ─────────────────────────────────────
    final anySubTypes = detailFilters.values.any((f) => f.subTypes.isNotEmpty);
    if (anySubTypes) {
      result = result
          .where((marker) {
            final typeFilter = detailFilters[marker.type];
            if (typeFilter == null || typeFilter.subTypes.isEmpty) return true;

            final normalizedFilters = typeFilter.subTypes
                .map((token) => token.toLowerCase().trim())
                .where((token) => token.isNotEmpty)
                .toSet();
            if (normalizedFilters.isEmpty) return true;

            if (marker.type == MarkerType.product) {
              final listingType = (marker.listingType ?? 'sell')
                  .toLowerCase()
                  .trim();
              return normalizedFilters.contains(listingType);
            }

            final haystack =
                '${marker.title} ${marker.description} ${marker.category ?? ''}'
                    .toLowerCase();
            final category = marker.category?.toLowerCase().trim();

            for (final token in normalizedFilters) {
              if (category != null && category.isNotEmpty) {
                if (category == token ||
                    category.contains(token) ||
                    token.contains(category)) {
                  return true;
                }
              }
              if (haystack.contains(token)) return true;
            }
            return false;
          })
          .toList(growable: false);
    }

    // ── price filter: per-type individual, с fallback на global ──────
    final anyTypeHasPrice = detailFilters.values.any((f) => f.hasPrice);
    if (anyTypeHasPrice || globalPriceFrom != null || globalPriceTo != null) {
      result = result
          .where((marker) {
            final typeFilter = detailFilters[marker.type];
            final double? from;
            final double? to;
            if (typeFilter != null && typeFilter.hasPrice) {
              from = typeFilter.priceFrom;
              to = typeFilter.priceTo;
            } else {
              from = globalPriceFrom;
              to = globalPriceTo;
            }
            if (from == null && to == null) return true;
            final price = marker.price;
            if (price == null) return true;
            if (from != null && price < from) return false;
            if (to != null && price > to) return false;
            return true;
          })
          .toList(growable: false);
    }

    // ── radius filter: per-type individual, с fallback на global ─────
    final anyTypeHasRadius = detailFilters.values.any((f) => f.hasRadius);
    if ((anyTypeHasRadius || globalRadiusKm != null) && userLocation != null) {
      result = result
          .where((marker) {
            final typeFilter = detailFilters[marker.type];
            final double? radiusKm;
            if (typeFilter != null && typeFilter.hasRadius) {
              radiusKm = typeFilter.radiusKm;
            } else {
              radiusKm = globalRadiusKm;
            }
            if (radiusKm == null) return true;
            final distKm = marker.location.distanceTo(userLocation!) / 1000.0;
            return distKm <= radiusKm;
          })
          .toList(growable: false);
    }

    return result;
  }

  /// ���������� ��������
  int get markersCount => displayMarkers.length;

  /// �������� ����������
  bool isFavorite(int markerId) => favoriteIds.contains(markerId);

  /// ����������� � �����������
  MapMarkersState copyWith({
    MarkerType? selectedType,
    Set<MarkerType>? selectedTypes,
    List<MapMarker>? markers,
    List<MapMarker>? searchResults,
    List<SearchResult>? searchPlaces,
    List<String>? searchAiSuggestions,
    MapMarker? selectedMarker,
    MarkersStatus? status,
    String? errorMessage,
    String? searchQuery,
    Set<int>? favoriteIds,
    Map<MarkerType, MapTypeFilter>? detailFilters,
    double? globalPriceFrom,
    double? globalPriceTo,
    double? globalRadiusKm,
    Location? userLocation,
    bool clearGlobalPriceFrom = false,
    bool clearGlobalPriceTo = false,
    bool clearGlobalRadiusKm = false,
    bool clearSelectedMarker = false,
    bool clearError = false,
    bool clearSearch = false,
    Location? resolvedPlaceLocation,
    bool clearResolvedPlace = false,
    Map<String, ({double lat, double lng})>? livePositions,
    bool? isMarkerSearchActive,
  }) {
    return MapMarkersState(
      selectedType: selectedType ?? this.selectedType,
      selectedTypes: selectedTypes ?? this.selectedTypes,
      markers: markers ?? this.markers,
      searchResults: clearSearch
          ? const []
          : (searchResults ?? this.searchResults),
      searchPlaces: clearSearch
          ? const []
          : (searchPlaces ?? this.searchPlaces),
      searchAiSuggestions: clearSearch
          ? const []
          : (searchAiSuggestions ?? this.searchAiSuggestions),
      selectedMarker: clearSelectedMarker
          ? null
          : (selectedMarker ?? this.selectedMarker),
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      searchQuery: clearSearch ? '' : (searchQuery ?? this.searchQuery),
      favoriteIds: favoriteIds ?? this.favoriteIds,
      detailFilters: detailFilters ?? this.detailFilters,
      globalPriceFrom: clearGlobalPriceFrom
          ? null
          : (globalPriceFrom ?? this.globalPriceFrom),
      globalPriceTo: clearGlobalPriceTo
          ? null
          : (globalPriceTo ?? this.globalPriceTo),
      globalRadiusKm: clearGlobalRadiusKm
          ? null
          : (globalRadiusKm ?? this.globalRadiusKm),
      userLocation: userLocation ?? this.userLocation,
      resolvedPlaceLocation: clearResolvedPlace
          ? null
          : (resolvedPlaceLocation ?? this.resolvedPlaceLocation),
      livePositions: livePositions ?? this.livePositions,
      isMarkerSearchActive: clearSearch
          ? false
          : (isMarkerSearchActive ?? this.isMarkerSearchActive),
    );
  }

  @override
  List<Object?> get props => [
    selectedType,
    selectedTypes,
    markers,
    searchResults,
    searchPlaces,
    searchAiSuggestions,
    selectedMarker,
    status,
    errorMessage,
    searchQuery,
    favoriteIds,
    detailFilters,
    globalPriceFrom,
    globalPriceTo,
    globalRadiusKm,
    userLocation,
    resolvedPlaceLocation,
    livePositions,
    isMarkerSearchActive,
  ];
}
