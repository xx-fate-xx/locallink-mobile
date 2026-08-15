import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dio/dio.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import '../../../../core/utils/search_normalizer.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import '../../domain/entities/search_result.dart';
import '../../domain/usecases/get_map_markers_usecase.dart';
import '../../domain/services/geocoder_service.dart';
import '../../data/models/search_result_model.dart';
import '../../domain/repositories/map_repository.dart';
import 'map_markers_event.dart';
import 'map_markers_state.dart';

/// BLoC для управления маркерами на карте.
///
/// Геокодинг делегируется [GeocoderService], который инкапсулирует:
/// кеширование, fallback между провайдерами и ранжирование результатов.
class MapMarkersBloc extends Bloc<MapMarkersEvent, MapMarkersState> {
  final GetMapMarkersUseCase _getMapMarkersUseCase;
  final MapRepository _mapRepository;
  final GeocoderService _geocoderService;
  bool _refreshInFlight = false;
  bool _typesLoadInFlight = false;
  Set<MarkerType>? _pendingTypesRequest;
  DateTime? _lastRefreshCompletedAt;
  DateTime? _transportFailureCooldownUntil;
  /// When a force-refresh is requested while another refresh is in-flight,
  /// this flag ensures we retry as soon as the current one finishes.
  bool _pendingForceRefresh = false;
  static const Duration _minRefreshGap = Duration(seconds: 8);
  static const Duration _transportFailureCooldown = Duration(seconds: 18);
  final Map<MarkerType, List<MapMarker>> _markersByTypeCache =
      <MarkerType, List<MapMarker>>{};

  /// Last bbox that was actually sent to the server — used to suppress
  /// duplicate viewport fetches when the camera barely moves (e.g. after a
  /// redraw triggered by adding new markers).
  ({double swLat, double swLon, double neLat, double neLon})? _lastFetchedBbox;

  /// Minimum shift (in degrees) in any bbox edge before we re-fetch.
  /// ~0.005° ≈ 500m at Tashkent latitude — enough to ignore redraw jitter.
  static const double _bboxJitterThreshold = 0.005;

  /// Zoom level of the last viewport fetch — used to select the correct
  /// server-side pin count cap (LOW_ZOOM_CAP vs HIGH_ZOOM_CAP) on refresh.
  double _lastFetchedZoom = 12.0;

  /// Token for cancelling the previous viewport fetch when panning quickly.
  CancelToken? _viewportCancelToken;

  /// Maximum markers kept per type in the viewport cache.
  /// Prevents unbounded memory growth when the user pans across many areas.
  static const int _maxMarkersPerTypeCache = 5000;

  /// Maximum total markers held in [MapMarkersState.markers].
  static const int _maxStateMarkers = 10000;

  /// Minimum number of local-filter hits that will suppress the remote
  /// semantic search call (avoids unnecessary API round-trip).
  static const int _semanticSkipThreshold = 3;

  static const bool _verboseLogs = bool.fromEnvironment(
    'MAP_VERBOSE_LOGS',
    defaultValue: false,
  );

  static void _log(String message) {
    if (!kDebugMode || !_verboseLogs) {
      return;
    }
    debugPrint(message);
  }

  bool _isTransportFailureMessage(String? message) {
    final value = (message ?? '').toLowerCase();
    if (value.isEmpty) {
      return false;
    }

    return value.contains('connection refused') ||
        value.contains('dioexceptiontype.connectionerror') ||
        value.contains('socketexception') ||
        value.contains('connection error') ||
        value.contains('failed host lookup') ||
        value.contains('network is unreachable') ||
        value.contains('timed out');
  }

  bool _isTransportFailureCooldownActive() {
    final until = _transportFailureCooldownUntil;
    if (until == null) {
      return false;
    }

    return DateTime.now().isBefore(until);
  }

  void _markTransportFailureCooldown() {
    _transportFailureCooldownUntil = DateTime.now().add(
      _transportFailureCooldown,
    );
  }

  /// Compute effective backend filter params from current state.
  /// Global price is used unless a per-type individual filter overrides it.
  /// For subtype filters (jobTypes, listingTypes) we aggregate across active types.
  ({
    double? priceFrom,
    double? priceTo,
    List<String> jobTypes,
    List<String> listingTypes,
  }) _effectiveBackendFilters() {
    // Effective global price — will be overridden per-type on backend is not
    // yet possible in a single request, so we send the most-inclusive range
    // (min of all per-type froms, max of all per-type tos, or global fallback).
    double? priceFrom = state.globalPriceFrom;
    double? priceTo   = state.globalPriceTo;

    for (final f in state.detailFilters.values) {
      if (f.hasPrice) {
        // If any type has a wider range, widen global so backend doesn't exclude it.
        if (f.priceFrom != null && (priceFrom == null || f.priceFrom! < priceFrom!)) {
          priceFrom = f.priceFrom;
        }
        if (f.priceTo != null && (priceTo == null || f.priceTo! > priceTo!)) {
          priceTo = f.priceTo;
        }
        // If a type explicitly has no price filter, we must not restrict it.
        if (f.priceFrom == null && f.priceTo == null) {
          priceFrom = null;
          priceTo = null;
          break;
        }
      }
    }

    final jobFilter = state.detailFilters[MarkerType.job];
    final productFilter = state.detailFilters[MarkerType.product];

    return (
      priceFrom: priceFrom,
      priceTo: priceTo,
      jobTypes: jobFilter?.subTypes.toList() ?? const [],
      listingTypes: productFilter?.subTypes.toList() ?? const [],
    );
  }

  MapMarkersBloc({
    required GetMapMarkersUseCase getMapMarkersUseCase,
    required MapRepository mapRepository,
    required GeocoderService geocoderService,
  }) : _getMapMarkersUseCase = getMapMarkersUseCase,
       _mapRepository = mapRepository,
       _geocoderService = geocoderService,
       super(MapMarkersState.initial()) {

    on<MapMarkersLoadRequested>(_onLoadRequested);
    on<MapMarkersTypeChanged>(_onTypeChanged);
    on<MapMarkersTypesChanged>(_onTypesChanged);
    on<MapMarkersDetailFiltersChanged>(_onDetailFiltersChanged);
    on<MapMarkersGlobalFilterChanged>(_onGlobalFilterChanged);
    on<MapMarkerSelected>(_onMarkerSelected);
    on<MapMarkerDeselected>(_onMarkerDeselected);
    on<MapMarkersRefreshRequested>(_onRefreshRequested);
    on<MapMarkersSearchRequested>(
      _onSearchRequested,
      transformer: restartable(),
    );
    on<MapMarkersSearchCleared>(_onSearchCleared);
    on<MapMarkerFavoriteToggled>(_onFavoriteToggled);
    on<SearchPlaceSelected>(_onSearchPlaceSelected);
    on<MapMarkersResolvedPlaceConsumed>(
      (_, emit) => emit(state.copyWith(clearResolvedPlace: true)),
    );
    on<LiveMarkerPositionUpdated>(_onLiveMarkerPositionUpdated);
    on<LiveTrackingStatusUpdated>(_onLiveTrackingStatusUpdated);
    on<MapMarkersViewportChanged>(_onViewportChanged);

    // Загружаем избранные при старте
    _loadFavorites();
  }

  void _loadFavorites() {
    final favoriteIds = _mapRepository.getFavoriteMarkerIds();
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(favoriteIds: favoriteIds.toSet()));
  }

  /// Загрузка маркеров
  Future<void> _onLoadRequested(
    MapMarkersLoadRequested event,
    Emitter<MapMarkersState> emit,
  ) async {
    if (_isTransportFailureCooldownActive()) {
      emit(
        state.copyWith(
          status: MarkersStatus.loaded,
          selectedType: event.type,
          selectedTypes: {event.type},
          markers: _collectMarkersFromCache({event.type}),
          errorMessage: 'network_unavailable',
          clearSelectedMarker: true,
          clearSearch: true,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: MarkersStatus.loading,
        selectedType: event.type,
        selectedTypes: {event.type},
        clearSelectedMarker: true,
        clearSearch: true,
      ),
    );

    final result = await _getMapMarkersUseCase(
      GetMapMarkersParams(type: event.type),
    );

    result.fold(
      (failure) {
        _log('❌ Failed to load markers: ${failure.message}');
        if (_isTransportFailureMessage(failure.message)) {
          _markTransportFailureCooldown();
        }
        final fallbackMarkers = _collectMarkersFromCache({event.type});
        if (fallbackMarkers.isNotEmpty) {
          emit(
            state.copyWith(
              status: MarkersStatus.loaded,
              markers: fallbackMarkers,
              errorMessage: failure.message,
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            status: MarkersStatus.error,
            errorMessage: failure.message,
          ),
        );
      },
      (markers) {
        _mergeIntoTypeCache(event.type, markers);
        _log('✅ Loaded ${markers.length} markers of type ${event.type.value}');
        emit(
          state.copyWith(
            status: MarkersStatus.loaded,
            markers: _collectMarkersFromCache({event.type}),
            clearError: true,
          ),
        );
      },
    );
  }

  /// Смена типа маркеров
  Future<void> _onTypeChanged(
    MapMarkersTypeChanged event,
    Emitter<MapMarkersState> emit,
  ) async {
    if (event.type == state.selectedType) return;

    add(MapMarkersLoadRequested(event.type));
  }

  /// Смена нескольких типов маркеров (комбинированный фильтр).
  ///
  /// Architecture: Viewport-only loading.
  /// The previous approach called _getMapMarkersUseCase for each type, which
  /// at 10k pins triggered 150 HTTP requests (3 types × 50 pages of 200).
  /// Now we:
  ///   1. Emit loaded immediately with any viewport-cached data.
  ///   2. Clear _lastFetchedBbox so the next viewport event re-fetches fresh data.
  ///   3. Dispatch MapMarkersViewportChanged with the last known bounds so pins
  ///      appear within one round-trip even when the camera is idle.
  Future<void> _onTypesChanged(
    MapMarkersTypesChanged event,
    Emitter<MapMarkersState> emit,
  ) async {
    // Capture bbox BEFORE clearing so we can trigger an immediate re-fetch.
    final capturedBbox = _lastFetchedBbox;
    _lastFetchedBbox = null; // force fresh viewport fetch after type change

    if (event.types.isEmpty) {
      emit(
        state.copyWith(
          status: MarkersStatus.loaded,
          selectedTypes: const <MarkerType>{},
          markers: const <MapMarker>[],
          clearSelectedMarker: true,
          clearSearch: true,
          clearError: true,
        ),
      );
      return;
    }

    final effectiveCurrentTypes = state.selectedTypes.isNotEmpty
        ? state.selectedTypes
        : {state.selectedType};

    if (state.status == MarkersStatus.loaded &&
        setEquals(effectiveCurrentTypes, event.types)) {
      return;
    }

    if (_isTransportFailureCooldownActive()) {
      emit(
        state.copyWith(
          status: MarkersStatus.loaded,
          selectedType: event.types.first,
          selectedTypes: event.types,
          markers: _collectMarkersFromCache(event.types),
          errorMessage: 'network_unavailable',
          clearSelectedMarker: true,
          clearSearch: true,
        ),
      );
      return;
    }

    final requestedTypes = event.types.toList(growable: false);
    final cachedMarkers = _collectMarkersFromCache(event.types);

    // Emit immediately with whatever is cached — no network round-trip.
    // If cache is empty, shows an empty map briefly until viewport fetch below
    // completes (typically < 500 ms on a normal connection).
    emit(
      state.copyWith(
        status: MarkersStatus.loaded,
        selectedType: requestedTypes.first,
        selectedTypes: event.types,
        markers: cachedMarkers,
        clearSelectedMarker: true,
        clearSearch: true,
        clearError: true,
      ),
    );
    _lastRefreshCompletedAt = DateTime.now();

    // Trigger a viewport re-fetch so type-filtered pins appear within one
    // HTTP round-trip, even if the camera is idle and no move event fires.
    if (capturedBbox != null) {
      add(MapMarkersViewportChanged(
        swLat: capturedBbox.swLat,
        swLon: capturedBbox.swLon,
        neLat: capturedBbox.neLat,
        neLon: capturedBbox.neLon,
        zoom: _lastFetchedZoom,
      ));
    }

    // Flush any pending type-change request that arrived while we were here.
    final pendingTypes = _pendingTypesRequest;
    _pendingTypesRequest = null;
    if (pendingTypes != null && !setEquals(pendingTypes, event.types)) {
      add(MapMarkersTypesChanged(pendingTypes));
    }
  }

  void _onDetailFiltersChanged(
    MapMarkersDetailFiltersChanged event,
    Emitter<MapMarkersState> emit,
  ) {
    emit(state.copyWith(detailFilters: event.filters));
    _refetchCurrentViewport();
  }

  void _onGlobalFilterChanged(
    MapMarkersGlobalFilterChanged event,
    Emitter<MapMarkersState> emit,
  ) {
    emit(state.copyWith(
      globalPriceFrom: event.priceFrom,
      globalPriceTo: event.priceTo,
      globalRadiusKm: event.radiusKm,
      userLocation: event.userLocation,
      clearGlobalPriceFrom: event.priceFrom == null,
      clearGlobalPriceTo: event.priceTo == null,
      clearGlobalRadiusKm: event.radiusKm == null,
    ));
    _refetchCurrentViewport();
  }

  /// Force a viewport re-fetch using the last known bbox (clears bbox cache).
  void _refetchCurrentViewport() {
    final bbox = _lastFetchedBbox;
    if (bbox == null) return;
    _lastFetchedBbox = null; // force re-fetch even if bbox unchanged
    add(MapMarkersViewportChanged(
      swLat: bbox.swLat,
      swLon: bbox.swLon,
      neLat: bbox.neLat,
      neLon: bbox.neLon,
      zoom: _lastFetchedZoom,
    ));
  }

  /// Выбор маркера
  void _onMarkerSelected(
    MapMarkerSelected event,
    Emitter<MapMarkersState> emit,
  ) {
    if (state.markers.isEmpty) {
      return;
    }

    final marker = state.markers.firstWhere(
      (m) =>
          m.id == event.markerId &&
          (event.markerType == null || m.type == event.markerType),
      orElse: () => state.markers.first,
    );

    emit(state.copyWith(selectedMarker: marker));
  }

  /// Снятие выделения
  void _onMarkerDeselected(
    MapMarkerDeselected event,
    Emitter<MapMarkersState> emit,
  ) {
    emit(state.copyWith(clearSelectedMarker: true));
  }

  /// Обновление маркеров — viewport-based refresh.
  ///
  /// Replaces the previous per-type paginated approach (150 HTTP requests at
  /// 10k pins) with a single viewport re-fetch: invalidate cache, then fetch
  /// the same bbox the user is currently looking at.
  Future<void> _onRefreshRequested(
    MapMarkersRefreshRequested event,
    Emitter<MapMarkersState> emit,
  ) async {
    if (_refreshInFlight) {
      if (event.force) {
        _pendingForceRefresh = true;
        _log('⏭️ Force refresh queued: previous refresh still in flight');
      } else {
        _log('⏭️ Skip refresh: previous refresh still in flight');
      }
      return;
    }
    if (_typesLoadInFlight) {
      if (event.force) {
        _pendingForceRefresh = true;
        _log('⏭️ Force refresh queued: types load in flight');
      } else {
        _log('⏭️ Skip refresh: types load in flight');
      }
      return;
    }

    final now = DateTime.now();
    if (_isTransportFailureCooldownActive()) {
      emit(
        state.copyWith(
          status: MarkersStatus.loaded,
          markers: _collectMarkersFromCache(state.selectedTypes),
          errorMessage: 'network_unavailable',
        ),
      );
      _lastRefreshCompletedAt = now;
      return;
    }

    if (!event.force) {
      final lastRefreshAt = _lastRefreshCompletedAt;
      if (lastRefreshAt != null &&
          now.difference(lastRefreshAt) < _minRefreshGap) {
        _log('⏭️ Skip refresh: throttled');
        return;
      }
    }

    _refreshInFlight = true;
    _pendingForceRefresh = false;

    final activeTypes = Set<MarkerType>.unmodifiable(state.selectedTypes);

    if (activeTypes.isEmpty) {
      emit(
        state.copyWith(
          status: MarkersStatus.loaded,
          markers: const <MapMarker>[],
          clearSelectedMarker: true,
          clearSearch: true,
          clearError: true,
        ),
      );
      _refreshInFlight = false;
      _lastRefreshCompletedAt = DateTime.now();
      return;
    }

    // Invalidate type cache so stale markers are evicted.
    _mapRepository.invalidateCache(activeTypes);

    // Capture bbox BEFORE clearing so we can re-fetch the same area.
    final capturedBbox = _lastFetchedBbox;
    final capturedZoom = _lastFetchedZoom;
    _lastFetchedBbox = null; // force re-fetch even if bbox unchanged

    emit(state.copyWith(status: MarkersStatus.loading, clearError: true));

    try {
      if (capturedBbox != null) {
        // Single viewport fetch replaces 150 paginated requests.
        final filters = _effectiveBackendFilters();
        final result = await _mapRepository.getMarkersByViewport(
          swLat: capturedBbox.swLat,
          swLon: capturedBbox.swLon,
          neLat: capturedBbox.neLat,
          neLon: capturedBbox.neLon,
          zoom: capturedZoom,
          types: activeTypes,
          priceFrom: filters.priceFrom,
          priceTo: filters.priceTo,
          jobTypes: filters.jobTypes,
          listingTypes: filters.listingTypes,
        );

        result.fold(
          (failure) {
            _log('⚠️ Viewport refresh failed: ${failure.message}');
            if (_isTransportFailureMessage(failure.message)) {
              _markTransportFailureCooldown();
            }
            final fallback = _collectMarkersFromCache(activeTypes);
            emit(
              state.copyWith(
                status: MarkersStatus.loaded,
                markers: fallback,
                errorMessage: failure.message,
              ),
            );
          },
          (newMarkers) {
            // Restore bbox so the next auto-refresh doesn't hit the else branch below.
            _lastFetchedBbox = capturedBbox;

            // Replace type cache with fresh viewport data.
            for (final type in activeTypes) {
              _markersByTypeCache[type] = newMarkers
                  .where((m) => m.type == type)
                  .toList(growable: false);
            }
            final refreshedMarkers = _collectMarkersFromCache(activeTypes);

            // Re-find selected marker in refreshed data.
            MapMarker? refreshedSelected;
            final selectedMarkerId = state.selectedMarker?.id;
            if (selectedMarkerId != null) {
              for (final marker in refreshedMarkers) {
                if (marker.id == selectedMarkerId) {
                  refreshedSelected = marker;
                  break;
                }
              }
            }

            _debugLoadedCounts(activeTypes, refreshedMarkers.length, null);
            emit(
              state.copyWith(
                status: MarkersStatus.loaded,
                markers: refreshedMarkers,
                selectedMarker: refreshedSelected,
                clearSelectedMarker:
                    selectedMarkerId != null && refreshedSelected == null,
                // Preserve active search results across refresh.
                searchResults: state.searchResults,
                clearError: true,
              ),
            );
          },
        );
      } else {
        // No bbox yet — don't wipe markers. Keep current state and wait for the
        // next camera idle event (MapMarkersViewportChanged) to load viewport pins.
        emit(
          state.copyWith(
            status: MarkersStatus.loaded,
            clearError: true,
          ),
        );
      }
      _lastRefreshCompletedAt = DateTime.now();
    } finally {
      _refreshInFlight = false;
      if (_pendingForceRefresh) {
        _pendingForceRefresh = false;
        add(const MapMarkersRefreshRequested(force: true));
      }
    }
  }

  List<MapMarker> _collectMarkersFromCache(Set<MarkerType> types) {
    final mergedByKey = <String, MapMarker>{};
    for (final type in types) {
      final markers = _markersByTypeCache[type] ?? const <MapMarker>[];
      for (final marker in markers) {
        final key = '${marker.type.value}_${marker.id}';
        mergedByKey[key] = marker;
      }
    }
    return mergedByKey.values.toList(growable: false);
  }

  /// Merge [freshMarkers] into the type cache.
  ///
  /// Fresh markers (from old type endpoints, typically capped at 50) take
  /// precedence for IDs they contain (updated data), but any pins that were
  /// already in the cache from a viewport fetch are preserved — they must not
  /// be evicted just because the per-type endpoint has a lower limit.
  void _mergeIntoTypeCache(MarkerType type, List<MapMarker> freshMarkers) {
    final existing = _markersByTypeCache[type];
    if (existing == null || existing.isEmpty) {
      _markersByTypeCache[type] = freshMarkers;
      return;
    }
    // Build merged map: start with existing (viewport) pins, then overwrite
    // with fresh data (richer fields, up-to-date status).
    final merged = <String, MapMarker>{
      for (final m in existing) '${m.type.value}_${m.id}': m,
    };
    for (final m in freshMarkers) {
      merged['${m.type.value}_${m.id}'] = m;
    }
    _markersByTypeCache[type] = merged.values.toList(growable: false);
  }


  void _debugLoadedCounts(
    Set<MarkerType> activeTypes,
    int total,
    String? error,
  ) {
    if (!kDebugMode) return;

    final details = activeTypes
        .map(
          (type) =>
              '${type.value}:${(_markersByTypeCache[type] ?? const <MapMarker>[]).length}',
        )
        .join(', ');
    debugPrint(
      '[MapMarkers] loaded total=$total types={$details}${error == null ? '' : ' partial_error=$error'}',
    );
  }

  /// Поиск маркеров + мест через Geocoder (Google или Yandex)
  Future<void> _onSearchRequested(
    MapMarkersSearchRequested event,
    Emitter<MapMarkersState> emit,
  ) async {
    final normalizedQuery = event.query.trim();
    if (normalizedQuery.isEmpty) {
      add(const MapMarkersSearchCleared());
      return;
    }

    emit(
      state.copyWith(
        status: MarkersStatus.searching,
        searchQuery: normalizedQuery,
        searchResults: const <MapMarker>[],
        searchPlaces: const <SearchResult>[],
        searchAiSuggestions: const <String>[],
      ),
    );

    // Build the marker pool (used for both search results and AI suggestions)
    final Set<MarkerType> searchedTypes = _markersByTypeCache.keys.toSet();

    final cachedPool = searchedTypes.isEmpty
        ? const <MapMarker>[]
        : _collectMarkersFromCache(searchedTypes);

    final markerPool = cachedPool.isNotEmpty ? cachedPool : state.markers;

    final List<MapMarker> markerResults;
    if (event.includeMarkerMatches) {
      markerResults = _filterMarkersByQuery(markerPool, normalizedQuery);
    } else {
      markerResults = const <MapMarker>[];
    }

    // Emit initial search state with immediate local matches so map pins update fast
    emit(
      state.copyWith(
        status: MarkersStatus.searching,
        searchQuery: normalizedQuery,
        searchResults: markerResults,
        searchPlaces: const <SearchResult>[],
        searchAiSuggestions: const <String>[],
        isMarkerSearchActive: event.includeMarkerMatches,
      ),
    );

    // Fire geocoder + semantic search concurrently.
    // Skip semantic when the local filter already produced enough results —
    // no need for a remote round-trip in that case.
    final bool skipSemantic = markerResults.length >= _semanticSkipThreshold;

    final Future<List<SearchResultModel>> geocoderFuture =
        (!event.productsAndServicesOnly && event.includeGeocoderPlaces)
            ? _geocoderService.search(
                normalizedQuery,
                preferredLocation: event.preferredLocation,
              )
            : Future.value(const <SearchResultModel>[]);

    // Always fire semantic when query is long enough, even without a location.
    // Without coordinates the server sorts by similarity instead of distance.
    // This is important to keep the UI in `searching` state (showing a spinner)
    // until we get a real API response — avoids an instant empty-result flash.
    final Future<List<MapMarker>> semanticFuture = (!skipSemantic &&
            normalizedQuery.length >= 2 &&
            event.includeMarkerMatches)
        ? _mapRepository
            .semanticSearchMarkers(
              normalizedQuery,
              event.preferredLocation?.latitude ?? 0,
              event.preferredLocation?.longitude ?? 0,
            )
            .onError((_, __) => const <MapMarker>[])
        : Future.value(const <MapMarker>[]);

    final geocoderResults = await geocoderFuture;
    final semanticMarkers = await semanticFuture;

    _log(
      '🔍 Geocoder: ${geocoderResults.length} places | '
      'Semantic: ${semanticMarkers.length} markers'
      '${skipSemantic ? " (skipped, local=${markerResults.length})" : ""}',
    );

    // Merge local filter + semantic results, deduplicate by (type, id)
    final mergedById = <String, MapMarker>{};
    for (final m in markerResults) {
      mergedById['${m.type.value}_${m.id}'] = m;
    }
    for (final m in semanticMarkers) {
      mergedById.putIfAbsent('${m.type.value}_${m.id}', () => m);
    }
    final allMarkerResults = mergedById.values.toList(growable: false);

    final aiSuggestions = event.includeAiSuggestions
        ? _buildAiSuggestions(
            query: normalizedQuery,
            markerResults: allMarkerResults,
            placeResults: geocoderResults,
            // Pass allMarkers only when marker search is enabled.
            // In Map-search mode (includeMarkerMatches=false) we don't want
            // the proactive scan to surface pin titles as suggestions.
            allMarkers: event.includeMarkerMatches ? markerPool : const [],
            productsAndServicesOnly: event.productsAndServicesOnly,
          )
        : const <String>[];

    emit(
      state.copyWith(
        status: MarkersStatus.loaded,
        searchResults: allMarkerResults,
        searchPlaces: geocoderResults,
        searchAiSuggestions: aiSuggestions,
        isMarkerSearchActive: event.includeMarkerMatches,
      ),
    );
  }

  List<MapMarker> _filterMarkersByQuery(List<MapMarker> markers, String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <MapMarker>[];
    final qTokens = SearchNormalizer.tokenize(trimmed);
    final rawLower = trimmed.toLowerCase();

    return markers.where((marker) {
      final title = marker.title.toLowerCase();
      final desc = marker.description.toLowerCase();
      final category = (marker.category ?? '').toLowerCase();

      if (title.contains(rawLower) ||
          desc.contains(rawLower) ||
          category.contains(rawLower)) {
        return true;
      }

      if (qTokens.isNotEmpty) {
        final key = SearchNormalizer.toKey(
          '${marker.title} ${marker.description} ${marker.category ?? ''}',
        );
        if (SearchNormalizer.matchesAll(key, qTokens)) {
          return true;
        }
      }
      return false;
    }).toList(growable: false);
  }

  List<String> _buildAiSuggestions({
    required String query,
    required List<MapMarker> markerResults,
    required List<SearchResult> placeResults,
    required bool productsAndServicesOnly,
    List<MapMarker> allMarkers = const [],
  }) {
    if (query.trim().length < 2) return const <String>[];

    final qTokens = SearchNormalizer.tokenize(query);
    if (qTokens.isEmpty) return const <String>[];

    final candidates = <String>{};

    // Add titles/categories from direct marker matches
    for (final marker in markerResults) {
      final title = marker.title.trim();
      if (title.isNotEmpty) candidates.add(title);
      final cat = marker.category?.trim();
      if (cat != null && cat.isNotEmpty) candidates.add(cat);
    }

    // Add names from geocoder results
    for (final place in placeResults) {
      final name = place.name.trim();
      if (name.isNotEmpty) candidates.add(name);
    }

    // No direct hits → proactively scan all markers (handles transliteration,
    // numeric queries like "89", etc.)
    if (candidates.isEmpty && allMarkers.isNotEmpty) {
      for (final marker in allMarkers) {
        final title = marker.title.trim();
        if (title.isEmpty) continue;
        final key = SearchNormalizer.toKey(
          '${marker.title} ${marker.category ?? ''}',
        );
        if (SearchNormalizer.matchesAny(key, qTokens)) {
          candidates.add(title);
          final cat = marker.category?.trim();
          if (cat != null && cat.isNotEmpty) candidates.add(cat);
        }
      }
    }

    if (candidates.isEmpty) return const <String>[];

    // Score and deduplicate
    final queryKey = SearchNormalizer.toKey(query);
    final seen = <String>{};

    final scored = candidates
        .map((c) {
          final key = SearchNormalizer.toKey(c);
          var s = SearchNormalizer.score(key, qTokens);
          // Bonus for direct key-level prefix match
          if (key.startsWith(queryKey)) s += 40;
          // Penalize very long candidates (prefer concise suggestions)
          s -= (c.length - query.trim().length).abs().clamp(0, 30);
          return (text: c, score: s);
        })
        .where((e) => e.score > 0)
        .toList(growable: false)
      ..sort((a, b) => b.score.compareTo(a.score));

    return scored
        .map((e) => e.text)
        .where((text) {
          final k =
              text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
          return k != query.trim().toLowerCase() && seen.add(k);
        })
        .take(4)
        .toList(growable: false);
  }

  /// Очистка поиска
  void _onSearchCleared(
    MapMarkersSearchCleared event,
    Emitter<MapMarkersState> emit,
  ) {
    emit(state.copyWith(clearSearch: true, status: MarkersStatus.loaded));
  }

  /// Выбор места из результатов поиска.
  ///
  /// Если у места есть [resolveKey] (suggest-результат) — разрешает координаты
  /// через [GeocoderDatasource.resolvePlace] и эмитит [resolvedPlaceLocation].
  /// Если координаты уже известны (маркер приложения) — эмитит их сразу.
  /// UI знает только о «выборе», resolve-логика инкапсулирована здесь.
  Future<void> _onSearchPlaceSelected(
    SearchPlaceSelected event,
    Emitter<MapMarkersState> emit,
  ) async {
    emit(state.copyWith(clearSearch: true, status: MarkersStatus.loaded));

    final location = await _geocoderService.resolvePlace(event.place);
    if (location != null) {
      emit(state.copyWith(resolvedPlaceLocation: location));
    }
  }

  /// Переключение избранного
  Future<void> _onFavoriteToggled(
    MapMarkerFavoriteToggled event,
    Emitter<MapMarkersState> emit,
  ) async {
    final newFavorites = Set<int>.from(state.favoriteIds);

    if (newFavorites.contains(event.markerId)) {
      newFavorites.remove(event.markerId);
      await _mapRepository.removeFromFavorites(event.markerId);
    } else {
      newFavorites.add(event.markerId);
      await _mapRepository.addToFavorites(event.markerId);
    }

    emit(state.copyWith(favoriteIds: newFavorites));
  }

  /// Обновление live-позиции маркера (из WebSocket).
  void _onLiveMarkerPositionUpdated(
    LiveMarkerPositionUpdated event,
    Emitter<MapMarkersState> emit,
  ) {
    final updated = Map<String, ({double lat, double lng})>.from(
      state.livePositions,
    )..[event.key] = (lat: event.lat, lng: event.lng);
    emit(state.copyWith(livePositions: updated));
  }

  void _onLiveTrackingStatusUpdated(
    LiveTrackingStatusUpdated event,
    Emitter<MapMarkersState> emit,
  ) {
    final markers = state.markers.map((m) {
      final key = '${m.type.value}_${m.id}';
      if (key != event.key) return m;
      switch (event.status) {
        case 'paused':
          return m.copyWith(liveIsPaused: true);
        case 'resumed':
          return m.copyWith(liveIsPaused: false);
        case 'expired':
        case 'stopped':
          return m.copyWith(locationType: 'static', liveIsPaused: false);
        default:
          return m;
      }
    }).toList();
    emit(state.copyWith(markers: markers));
  }

  /// Handle viewport change — fetch pins for the visible bbox and merge into
  /// the existing markers list (dedup by id+type to avoid duplicates).
  Future<void> _onViewportChanged(
    MapMarkersViewportChanged event,
    Emitter<MapMarkersState> emit,
  ) async {
    // Only run when markers are actively displayed
    if (state.selectedTypes.isEmpty) return;
    if (_isTransportFailureCooldownActive()) return;

    // Skip if bbox is the same (or nearly the same) as last fetch — prevents
    // redundant re-fetches after a map redraw caused by adding new markers.
    final newBbox = (
      swLat: event.swLat,
      swLon: event.swLon,
      neLat: event.neLat,
      neLon: event.neLon,
    );
    if (_lastFetchedBbox != null) {
      final last = _lastFetchedBbox!;
      final maxDelta = [
        (newBbox.swLat - last.swLat).abs(),
        (newBbox.swLon - last.swLon).abs(),
        (newBbox.neLat - last.neLat).abs(),
        (newBbox.neLon - last.neLon).abs(),
      ].reduce((a, b) => a > b ? a : b);
      if (maxDelta < _bboxJitterThreshold) {
        _log('⏭️ Viewport skip: bbox jitter ${maxDelta.toStringAsFixed(4)}° < ${_bboxJitterThreshold}°');
        return;
      }
    }
    _lastFetchedBbox = newBbox;
    _lastFetchedZoom = event.zoom;

    _viewportCancelToken?.cancel('Viewport changed');
    _viewportCancelToken = CancelToken();

    final filters = _effectiveBackendFilters();

    // Watchdog timer: If request takes longer than 3s, reset loading state
    bool isCompleted = false;
    Future.delayed(const Duration(seconds: 3), () {
      if (!isCompleted && !emit.isDone) {
        if (state.status == MarkersStatus.loading) {
          _log('⚠️ Watchdog timeout: Force resetting status to loaded.');
          emit(state.copyWith(status: MarkersStatus.loaded, clearError: true));
        }
      }
    });

    final result = await _mapRepository.getMarkersByViewport(
      swLat: event.swLat,
      swLon: event.swLon,
      neLat: event.neLat,
      neLon: event.neLon,
      zoom: event.zoom,
      types: state.selectedTypes,
      priceFrom: filters.priceFrom,
      priceTo: filters.priceTo,
      jobTypes: filters.jobTypes,
      listingTypes: filters.listingTypes,
      cancelToken: _viewportCancelToken,
    );
    
    isCompleted = true;

    result.fold(
      (failure) {
        if (failure.message == 'cancel') {
          _log('⏭️ Viewport fetch cancelled.');
          if (state.status == MarkersStatus.loading) {
            emit(state.copyWith(status: MarkersStatus.loaded));
          }
          return;
        }
        
        _log('⚠️ Viewport fetch failed: ${failure.message}');
        if (_isTransportFailureMessage(failure.message)) {
          _markTransportFailureCooldown();
        }
      },
      (newMarkers) {
        if (newMarkers.isEmpty) return;

        // Merge: update existing markers with fresh data (e.g. author fields
        // that may have been absent in an earlier viewport fetch), and append
        // any new markers not yet in the state.
        final newByKey = <String, MapMarker>{
          for (final m in newMarkers) '${m.type.value}_${m.id}': m,
        };
        final existingKeys = <String>{};
        final merged = state.markers.map((m) {
          final key = '${m.type.value}_${m.id}';
          existingKeys.add(key);
          return newByKey[key] ?? m;
        }).toList();
        for (final m in newMarkers) {
          final key = '${m.type.value}_${m.id}';
          if (!existingKeys.contains(key)) {
            existingKeys.add(key);
            merged.add(m);
          }
        }
        // Update type cache so a manual refresh doesn't lose viewport pins.
        for (final type in state.selectedTypes) {
          final forType = newMarkers.where((m) => m.type == type).toList();
          if (forType.isNotEmpty) {
            final existing = _markersByTypeCache[type] ?? [];
            final existingById = {for (final m in existing) m.id: m};
            for (final m in forType) {
              existingById[m.id] = m;
            }
            var updated = existingById.values.toList();
            // Cap per-type cache to prevent unbounded growth during extended
            // panning sessions (e.g. user scrolls across the entire city).
            if (updated.length > _maxMarkersPerTypeCache) {
              updated = updated.sublist(updated.length - _maxMarkersPerTypeCache);
            }
            _markersByTypeCache[type] = updated;
          }
        }

        // Cap total state markers so the culling+clustering pipeline never
        // processes a list larger than _maxStateMarkers even after many pans.
        final cappedMerged = merged.length > _maxStateMarkers
            ? merged.sublist(merged.length - _maxStateMarkers)
            : merged;

        emit(state.copyWith(markers: cappedMerged));
        _log('✅ Viewport: +${cappedMerged.length - state.markers.length} new pins (total=${cappedMerged.length})');
        // Treat a successful viewport fetch as a "refresh" for throttle
        // purposes so the auto-refresh timer doesn't fire right after.
        _lastRefreshCompletedAt = DateTime.now();
      },
    );
  }

  @override
  Future<void> close() {
    _viewportCancelToken?.cancel('Bloc closed');
    return super.close();
  }
}
