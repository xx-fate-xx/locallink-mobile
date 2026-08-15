import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    hide MarkerType;
import 'package:flutter/material.dart';
import 'package:locallink/shared/widgets/app_confirm_dialog.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as google;
// removed duplicate MapRegion import; use MapRegion from LocationService
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;
import 'package:get_it/get_it.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import '../bloc/map_bloc.dart';
import '../bloc/map_event.dart';
import '../bloc/map_state.dart';
import '../bloc/map_markers_bloc.dart';
import '../bloc/map_markers_event.dart';
import '../bloc/map_markers_state.dart';
import '../../utils/map_marker_generator.dart';
import '../../data/datasources/map_remote_datasource.dart';
import '../../data/services/location_service.dart';
import '../../data/services/map_preference_service.dart';
import '../state/map_startup_gate.dart';
import '../../../../app/settings/app_settings_service.dart';
import 'heatmap_tile_provider.dart';

const bool _mapVerboseLogs = bool.fromEnvironment(
  'MAP_VERBOSE_LOGS',
  defaultValue: false,
);

void debugPrint(Object? message, {int? wrapWidth}) {
  if (!foundation.kDebugMode || !_mapVerboseLogs) {
    return;
  }
  foundation.debugPrint(message?.toString(), wrapWidth: wrapWidth);
}

class ExternalMapPoint {
  final String id;
  final String title;
  final String type;
  final Location location;
  final bool isCurrent;
  final String? description;
  final String? imageUrl;
  final double? price;
  final String? currency;
  final String? authorName;
  final String? authorAvatar;

  const ExternalMapPoint({
    required this.id,
    required this.title,
    required this.type,
    required this.location,
    this.isCurrent = false,
    this.description,
    this.imageUrl,
    this.price,
    this.currency,
    this.authorName,
    this.authorAvatar,
  });
}

enum MapViewMode { standard, hybrid, satellite }

enum ExternalRouteMode { driving, walking, transit }

class ExternalRouteCandidate {
  final List<Location> points;
  final String? distanceLabel;
  final String? durationLabel;
  final String source;

  const ExternalRouteCandidate({
    required this.points,
    required this.source,
    this.distanceLabel,
    this.durationLabel,
  });
}
// --- Блок логики кластеризации (Обычный, синхронный) ---

// --- Блок базовой логики (Работает синхронно, как раньше) ---

class _MapCluster {
  final String id;
  final double latitude;
  final double longitude;
  final int count;
  final List<MapMarker> members;
  const _MapCluster({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.count,
    required this.members,
  });
}

class _MutableCluster {
  final List<MapMarker> members;
  double sumLat;
  double sumLon;
  _MutableCluster(double lat, double lon, MapMarker first)
    : members = [first],
      sumLat = lat,
      sumLon = lon;
}

class MapContainer extends StatefulWidget {
  final Function(MapMarker marker)? onMarkerTap;
  final Function(Location location)? onMapTap;
  final Function(Location location)? onMapLongPress;
  final VoidCallback? onUserCameraInteraction;
  final Location? externalRouteTarget;
  final List<ExternalMapPoint> externalPoints;
  final bool externalPointsOnly;
  final MapViewMode mapViewMode;
  final ExternalRouteMode externalRouteMode;
  final int? selectedMarkerId;
  final MarkerType? selectedMarkerType;
  final bool isJourneyModeActive;
  final double? journeyHeadingDegrees;
  final ValueChanged<List<ExternalRouteCandidate>>?
  onExternalRouteCandidatesChanged;

  const MapContainer({
    super.key,
    this.onMarkerTap,
    this.onMapTap,
    this.onMapLongPress,
    this.onUserCameraInteraction,
    this.externalRouteTarget,
    this.externalPoints = const [],
    this.externalPointsOnly = false,
    this.mapViewMode = MapViewMode.hybrid,
    this.externalRouteMode = ExternalRouteMode.driving,
    this.selectedMarkerId,
    this.selectedMarkerType,
    this.isJourneyModeActive = false,
    this.journeyHeadingDegrees,
    this.onExternalRouteCandidatesChanged,
  });

  @override
  State<MapContainer> createState() => MapContainerState();
}

class MapContainerState extends State<MapContainer> {
  static bool _googleRendererInitAttempted = false;

  /// Initializes the Google Maps Android renderer lazily on first map open
  /// instead of blocking main() before runApp().
  static Future<void> _initGoogleMapsRenderer() async {
    if (_googleRendererInitAttempted) return;
    _googleRendererInitAttempted = true;
    final impl = GoogleMapsFlutterPlatform.instance;
    if (impl is GoogleMapsFlutterAndroid) {
      try {
        await impl.initializeWithRenderer(AndroidMapRenderer.latest);
      } catch (_) {
        // Device doesn't support LATEST renderer — falls back to LEGACY automatically.
      }
    }
  }

  static const bool _dynamicPinBucketScalingEnabled = true;
  // After the O(n²) clustering was replaced with O(n) grid-based clustering,
  // the rendered-object count (clusters + lone pins) stays well below this
  // even with 1000+ source markers. Raising the limit to 1500 ensures the
  // bucket scaling is never incorrectly suppressed for large datasets.
  static const int _dynamicScalingSafeMarkerCount = 1500;
  static const int _startupWarmupMarkerCap = 24;
  static const Duration _zoomBucketDebounce = Duration(milliseconds: 160);
  static const Duration _programmaticMoveScalingLock = Duration(
    milliseconds: 220,
  );
  static const int _yandexClusterThreshold = 320;

  /// Zoom threshold below which zone heat-map polygons replace cluster markers.
  static const double _zoneMaxZoom = 15.0;
  static const List<int> _pinWidths = <int>[18, 22, 28, 36];
  static const Map<String, String> _pinAssetByType = <String, String>{
    'job': 'assets/pins/jobs_pin.png',
    'poputi': 'assets/pins/notes_pin.png',
    'events': 'assets/pins/events_pin.png',
    'service': 'assets/pins/services_pin.png',
    'product': 'assets/pins/market_sell_pin.png',
    'product_buy': 'assets/pins/market_buy_pin.png',
    'product_free': 'assets/pins/market_free_pin.png',
    'response': 'assets/pins/responds_pin.png',
    'proposal': 'assets/pins/proposals_pin.png',
    'question': 'assets/pins/questions_pin.png',
    'request': 'assets/pins/requests_pin.png',
    'requests': 'assets/pins/requests_pin.png',
    'note': 'assets/pins/notes_pin.png',
    'notes': 'assets/pins/notes_pin.png',
  };
  static const Set<String> _startupPinTypes = <String>{
    'job',
    'product',
    'product_buy',
    'product_free',
    'service',
  };
  static const List<int> _transparentMarkerPng = <int>[
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    0,
    0,
    0,
    13,
    73,
    72,
    68,
    82,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    1,
    8,
    6,
    0,
    0,
    0,
    31,
    21,
    196,
    137,
    0,
    0,
    0,
    11,
    73,
    68,
    65,
    84,
    120,
    156,
    99,
    0,
    1,
    0,
    0,
    5,
    0,
    1,
    13,
    10,
    45,
    180,
    0,
    0,
    0,
    0,
    73,
    69,
    78,
    68,
    174,
    66,
    96,
    130,
  ];

  // Контроллеры карт
  google.GoogleMapController? _googleController;
  yandex.YandexMapController? _yandexController;

  bool _isDisposed = false;

  // Pulse animation ticker for live markers (fires every 100ms)
  Timer? _livePulseTicker;

  // ── Live marker smooth animation ────────────────────────────────────────────
  static const Duration _liveMarkerAnimDuration = Duration(milliseconds: 2800);

  /// Current rendered (animated) positions used for rendering.
  final Map<String, ({double lat, double lng})> _liveRendered = {};

  /// Active animations: from → to with start timestamp.
  final Map<
    String,
    ({
      double fromLat,
      double fromLng,
      double toLat,
      double toLng,
      DateTime start,
    })
  >
  _liveAnims = {};

  /// Velocity of last real update per key: displacement (dLat, dLng) over one update cycle.
  final Map<String, ({double dLat, double dLng})> _liveVelocity = {};

  /// Last confirmed real position from WebSocket (not predicted/interpolated).
  final Map<String, ({double lat, double lng})> _liveReal = {};

  /// Keys currently in prediction drift (extrapolating beyond last known position).
  final Set<String> _livePredicting = {};

  /// Keys currently in return animation (drifted prediction is snapping back to real pos).
  final Set<String> _liveReturning = {};

  // Circle caching
  int? _cachedGoogleCirclesSignature;
  Set<google.Circle> _cachedGoogleCircles = const {};
  // Zone polygon caching — kept for Yandex fallback path (unused on Google)
  List<MapZone> _cachedZoneList = const [];
  Set<google.Polygon> _cachedZonePolygons = const {};
  // ────────────────────────────────────────────────────────────────────────────

  bool get isReady => _googleController != null || _yandexController != null;

  // Кеш иконок
  final Map<String, Uint8List> _markerIcons = {};
  final Map<String, Uint8List> _pinBytesCache = {};
  final Map<int, Map<String, Uint8List>> _markerBytesByBucket = {};
  final Map<int, Map<String, google.BitmapDescriptor>> _googleIconsByBucket =
      {};
  final Map<int, Map<String, google.BitmapDescriptor>>
  _googleSelectedIconsByBucket = {};
  final Map<int, Map<String, yandex.BitmapDescriptor>> _yandexIconsByBucket =
      {};
  final Map<int, Set<String>> _markerTypeBuildInFlightByBucket = {};
  final Set<String> _pendingLazyMarkerTypes = <String>{};
  bool _isLazyMarkerTypeQueueRunning = false;
  Uint8List? _userLocationIcon;
  Uint8List? _userHeadingArrowIcon;
  bool _iconsLoaded = false;

  // Google маркеры
  google.BitmapDescriptor? _googleUserLocationIcon;
  google.BitmapDescriptor? _googleUserHeadingArrowIcon;
  final Map<String, google.BitmapDescriptor> _googleMarkerIcons = {};
  google.BitmapDescriptor? _googleCurrentListingLabelIcon;
  yandex.BitmapDescriptor? _yandexUserLocationIcon;
  yandex.BitmapDescriptor? _yandexUserHeadingArrowIcon;
  yandex.BitmapDescriptor? _yandexCurrentListingLabelIcon;
  final Map<String, yandex.BitmapDescriptor> _yandexMarkerIcons = {};
  final Map<int, yandex.BitmapDescriptor> _yandexClusterIcons = {};
  final Map<int, google.BitmapDescriptor> _googleClusterIcons = {};
  final Set<int> _clusterIconBuildInFlight = <int>{};
  int _lazyClusterIconBuildCount = 0;
  int _lazyClusterIconBuildTotalMs = 0;
  final Set<String> _expandedTightClusterIds = <String>{};
  final Set<String> _expandedCoarseClusterSignatures = <String>{};
  final Map<String, double> _tightClusterExpandProgress = <String, double>{};
  final Map<String, Timer> _tightClusterAnimationTimers = <String, Timer>{};
  double _currentMapZoom = 14.0;
  int _activeMarkerZoomBucket = 1;
  bool _isApplyingMarkerBucket = false;
  double _devicePixelRatio = 1.0;
  bool _pendingClusterRebuild = false;
  int? _pendingMarkerZoomBucket;
  Timer? _zoomBucketDebounceTimer;
  Timer? _viewportFetchDebounceTimer;
  Timer? _iconsLoadWatchdogTimer;
  int _dynamicScalingSuspendDepth = 0;
  DateTime? _lastUserCameraInteractionEmitAt;
  DateTime? _suppressUserInteractionUntil;
  Location? _lastIdleCameraCenter;
  int _lastRenderedMarkerCount = 0;
  int _markerIconRevision = 0;
  // Per-type icon version. Incremented only for the specific type that finished
  // lazy-loading, so only that type's cached google.Marker objects are
  // invalidated instead of the entire set (which was causing HWUI floods when
  // one lazy load invalidated 200+ cached markers simultaneously).
  final Map<String, int> _markerTypeIconVersion = {};
  // Monotonically incremented whenever a live-marker animated position changes.
  // Included in the Google-marker set-level signature so that live animation
  // ticks correctly invalidate the signature cache and move the live markers on
  // the map.  Without this the signature could match even when _liveRendered
  // had updated, causing the cached (stale) Set<google.Marker> to be returned
  // and live markers to appear frozen on Google Maps.
  int _liveRenderedVersion = 0;
  bool _isGoogleCameraMoving = false;
  int? _cachedGoogleMarkersSignature;
  Set<google.Marker> _cachedGoogleMarkers = const <google.Marker>{};

  /// ValueNotifier bypass for Google Map markers.
  /// Updated directly from cached state during onCameraMove to avoid the
  /// full BLoC → build pipeline on every frame. The ValueListenableBuilder
  /// in _buildGoogleMap renders these markers at 60fps during panning.
  final ValueNotifier<Set<google.Marker>> _bypassGoogleMarkersNotifier =
      ValueNotifier<Set<google.Marker>>(const <google.Marker>{});
  /// Fingerprint of marker data last pushed into [_bypassGoogleMarkersNotifier].
  /// Lets Bloc rebuilds (pin fetch after zone exit) refresh markers without a pan.
  int _bypassMarkersSourceHash = 0;

  // Per-marker Google object cache.
  // Maps a marker key (e.g. 'marker_job_42') to the last google.Marker object
  // created for it, plus a hash of the fields that affect the native object:
  // position, icon identity (zoom bucket + type + per-type version), selected state.
  // When rebuilding the marker set, we reuse the same Dart object for markers
  // that have not changed. The Google Maps Flutter plugin uses reference
  // equality when diffing old vs new markers, so reusing the same object
  // means 0 native updateMarker calls for unchanged markers → 0 HWUI icon
  // re-decodes for those markers.
  final Map<String, google.Marker> _googleMarkerObjectCache = {};
  final Map<String, int> _googleMarkerObjectCacheHash = {};

  // ── _cullToViewport result cache ────────────────────────────────────────────
  // _cullToViewport is O(n) where n = all displayMarkers (up to 8 000+).
  // It was called on EVERY _buildGoogleMarkers invocation, including the
  // 10 Hz live-animation ticks and 1 Hz GPS rebuilds, causing ~80 000 marker
  // inspections/second on the UI thread and Davey frames.
  // Cache the result: recompute only when the source list reference, the
  // selected marker, or the renderer bbox actually changes.
  List<MapMarker>? _cachedGoogleCulledMarkers;
  List<MapMarker>? _cachedGoogleCulledSource;
  MapMarker? _cachedGoogleCulledSelectedMarker;
  ({double swLat, double swLon, double neLat, double neLon})?
  _cachedGoogleCulledBbox;

  // Cached user-location google.Marker — recreated only when position,
  // icon identity, heading or journey-mode flag changes.  Prevents a
  // BitmapFactory decode on every GPS / setState cycle.
  google.Marker? _cachedUserLocationMarker;
  int? _cachedUserLocationMarkerHash;

  /// Computes a cheap hash for a single rendered marker.
  /// Does NOT include the global _markerIconRevision so that a lazy load for
  /// one pin type doesn't invalidate cached objects for all other types.
  /// Instead, iconKey must encode: zoom bucket + type + selected + per-type
  /// version (see _markerTypeIconVersion).
  int _markerObjectHash({
    required double lat,
    required double lng,
    required String iconKey,
    required bool isSelected,
    required int zIndex,
  }) {
    return Object.hash(
      (lat * 1e5).round(),
      (lng * 1e5).round(),
      iconKey,
      isSelected,
      zIndex,
    );
  }

  /// Returns cached google.Marker if unchanged, otherwise creates & caches.
  google.Marker _getOrCreateGoogleMarker({
    required String key,
    required google.Marker Function() create,
    required int hash,
  }) {
    final cachedHash = _googleMarkerObjectCacheHash[key];
    final cachedMarker = _googleMarkerObjectCache[key];
    if (cachedHash == hash && cachedMarker != null) {
      return cachedMarker;
    }
    final marker = create();
    _googleMarkerObjectCache[key] = marker;
    _googleMarkerObjectCacheHash[key] = hash;
    return marker;
  }

  /// Returns the culled-to-viewport marker list for Google Maps rendering,
  /// recomputing only when the source list reference, selected marker, or
  /// renderer bbox changes.  This avoids O(n) work on every 10 Hz live-
  /// animation setState or 1 Hz GPS rebuild when nothing visible has changed.
  List<MapMarker> _getCulledMarkersForGoogle(
    List<MapMarker> source,
    MapMarker? selectedMarker,
  ) {
    // Compare selected marker by id+type (not full Equatable) so metadata-only
    // refreshes of the same logical marker don't bust the cache.
    final sameSelected =
        _cachedGoogleCulledSelectedMarker?.id == selectedMarker?.id &&
        _cachedGoogleCulledSelectedMarker?.type == selectedMarker?.type;
    if (_cachedGoogleCulledMarkers != null &&
        identical(_cachedGoogleCulledSource, source) &&
        sameSelected &&
        _cachedGoogleCulledBbox == _rendererBbox) {
      return _cachedGoogleCulledMarkers!;
    }
    _cachedGoogleCulledSource = source;
    _cachedGoogleCulledSelectedMarker = selectedMarker;
    _cachedGoogleCulledBbox = _rendererBbox;
    _cachedGoogleCulledMarkers = _cullToViewport(source, selectedMarker);
    return _cachedGoogleCulledMarkers!;
  }

  // Content-hash-based cache for the Yandex base placemark list.
  // Using a hash of marker IDs instead of reference equality means the cache
  // hits even when _cullToViewport returns a new List object containing the
  // exact same markers. This is the primary fix for HWUI image decoding
  // floods: without it every pan rebuilds 100-400 PlacemarkMapObjects and the
  // Yandex SDK re-uploads all pin icons to the GPU.
  int _cachedYandexPlacemarkHash = 0;
  bool _cachedYandexPlacemarkLite = false;
  int _cachedYandexPlacemarkIconRevision = -1;
  List<yandex.PlacemarkMapObject> _cachedYandexBasePlacemarks =
      const <yandex.PlacemarkMapObject>[];
  Location? _cameraCenter;

  // Visible bbox used for render-side marker culling. Keeps only on-screen
  // markers in the clustering / placemark pipeline so 1000+ cached markers
  // don't freeze the UI when zoomed in (e.g. zoom 18 "my location").
  // Updated on camera idle and in _dispatchViewportChanged.
  ({double swLat, double swLon, double neLat, double neLon})? _rendererBbox;

  // Batched icon-revision setState.
  // Multiple lazy icon completions (cluster icons, uncommon pin types) that
  // arrive in the same microtask queue are coalesced into a single setState
  // on the next frame, avoiding a setState storm that would rebuild the full
  // Yandex map object tree multiple times per second.
  bool _iconRevisionSetStatePending = false;

  // Сервисы
  late final LocationService _locationService;
  late final MapPreferenceService _mapPreferenceService;
  StreamSubscription<DetectedRegionChangedEvent>? _detectedRegionSubscription;

  // Текущий выбранный регион
  MapRegion _selectedRegion = MapRegion.postSoviet;

  Location? _externalRouteTarget;
  ExternalRouteMode _externalRouteMode = ExternalRouteMode.driving;
  final Dio _routingDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 8),
    ),
  );
  List<Location> _externalRoutePoints = const [];
  List<ExternalRouteCandidate> _externalRouteCandidates =
      const <ExternalRouteCandidate>[];
  int _selectedExternalRouteIndex = 0;
  String? _externalRouteKey;
  bool _isExternalRouteLoading = false;
  DateTime? _lastExternalRouteAttemptAt;

  bool get _isGoogleRendererActive {
    // If "always schematic" is on, treat everything as schematic mode
    final alwaysSchematic =
        GetIt.instance<AppSettingsService>().alwaysSchematicMap;
    final mode = alwaysSchematic ? MapViewMode.standard : widget.mapViewMode;
    // Satellite and hybrid always render via Google Maps
    if (mode != MapViewMode.standard) return true;
    // Schematic mode: respect user's provider preference
    final schematic = _mapPreferenceService.schematicProvider;
    switch (schematic) {
      case SchematicMapProvider.yandex:
        return false;
      case SchematicMapProvider.google:
        return true;
      case SchematicMapProvider.auto:
        return _selectedRegion == MapRegion.western;
    }
  }

  MapViewMode get _effectiveMapViewMode {
    return widget.mapViewMode;
  }

  bool get _isStartupWarmupActive => !mapStartupAnimationGate.value;
  bool get _isBackgroundThrottleActive => mapBackgroundThrottleGate.value;
  bool get _isRenderThrottleActive =>
      _isStartupWarmupActive || _isBackgroundThrottleActive;

  void _onRenderThrottleGateChanged() {
    if (!mounted || _isDisposed) {
      return;
    }
    setState(() {});
  }

  void _onSchematicProviderChanged() {
    if (!mounted || _isDisposed) return;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _initGoogleMapsRenderer();
    mapStartupAnimationGate.addListener(_onRenderThrottleGateChanged);
    mapBackgroundThrottleGate.addListener(_onRenderThrottleGateChanged);

    // Получаем сервисы из DI
    _locationService = GetIt.instance<LocationService>();
    _mapPreferenceService = GetIt.instance<MapPreferenceService>();
    _mapPreferenceService.addListener(_onSchematicProviderChanged);
    GetIt.instance<AppSettingsService>().addListener(
      _onSchematicProviderChanged,
    );
    _externalRouteTarget = widget.externalRouteTarget;
    _externalRouteMode = widget.externalRouteMode;

    // Инициализируем MapPreferenceService
    _initializeMapPreferences();
  }

  int _maxRenderableMarkersForZoom(double zoom) {
    if (zoom < 10.5) return 18;
    if (zoom < 12.5) return 28;
    if (zoom < 14.5) return 42;
    if (zoom < 16.0) return 64;
    return 96;
  }

  int _maxGoogleMarkersForZoom(double zoom, {required bool moving}) {
    if (moving) {
      if (zoom < 12.0) return 44;
      if (zoom < 13.8) return 60;
      if (zoom < 15.4) return 80;
      return 110;
    }

    if (zoom < 12.0) return 72;
    if (zoom < 13.8) return 96;
    if (zoom < 15.4) return 130;
    return 180;
  }

  bool _shouldUseLiteYandexRendering(int totalPoints) {
    return _selectedRegion == MapRegion.postSoviet && totalPoints >= 40;
  }

  String _markerSetSignature(List<MapMarker> markers) {
    final sorted = markers.map((m) => '${m.type.value}:${m.id}').toList()
      ..sort();
    return sorted.join('|');
  }

  void _expandTightClusterAnimated(String clusterId) {
    if (_isDisposed) return;
    if (_expandedTightClusterIds.contains(clusterId) &&
        (_tightClusterExpandProgress[clusterId] ?? 1.0) >= 0.999) {
      return;
    }

    _tightClusterAnimationTimers.remove(clusterId)?.cancel();

    if (mounted) {
      setState(() {
        _expandedTightClusterIds.add(clusterId);
        _tightClusterExpandProgress[clusterId] = 0.0;
      });
    } else {
      _expandedTightClusterIds.add(clusterId);
      _tightClusterExpandProgress[clusterId] = 0.0;
    }

    const totalFrames = 7;
    var frame = 0;
    final timer = Timer.periodic(const Duration(milliseconds: 32), (t) {
      if (_isDisposed || !mounted) {
        t.cancel();
        _tightClusterAnimationTimers.remove(clusterId);
        return;
      }

      frame += 1;
      final double p = frame / totalFrames;
      final progress = 1.0 - math.pow(1.0 - p, 3).toDouble();
      setState(() {
        _tightClusterExpandProgress[clusterId] = progress;
      });

      if (frame >= totalFrames) {
        t.cancel();
        _tightClusterAnimationTimers.remove(clusterId);
        if (_isDisposed || !mounted) return;
        setState(() {
          _tightClusterExpandProgress[clusterId] = 1.0;
        });
      }
    });

    _tightClusterAnimationTimers[clusterId] = timer;
  }

  void _collapseAllExpandedTightClusters() {
    for (final timer in _tightClusterAnimationTimers.values) {
      timer.cancel();
    }
    _tightClusterAnimationTimers.clear();

    if (_expandedTightClusterIds.isEmpty &&
        _expandedCoarseClusterSignatures.isEmpty &&
        _tightClusterExpandProgress.isEmpty) {
      return;
    }

    if (mounted) {
      setState(() {
        _expandedTightClusterIds.clear();
        _expandedCoarseClusterSignatures.clear();
        _tightClusterExpandProgress.clear();
      });
    } else {
      _expandedTightClusterIds.clear();
      _expandedCoarseClusterSignatures.clear();
      _tightClusterExpandProgress.clear();
    }
  }

  double _clusterCellSizeForZoom(double zoom) {
    if (zoom >= 18.0) return 0;
    if (zoom >= 16.5) return 0.0010;
    if (zoom >= 15.5) return 0.0018;
    if (zoom >= 15.0) return 0.0024;
    if (zoom >= 14.0) return 0.0038;
    if (zoom >= 13.0) return 0.013;
    return 1.0;
  }

  int _minClusterSize(double zoom) {
    if (zoom < 11.0) return 2;
    if (zoom < 13.0) return 3;
    return 5;
  }

  List<Object> _clusterMarkersForRenderer(
    List<MapMarker> source,
    MapMarker? selectedMarker,
  ) {
    if (source.isEmpty) return const <Object>[];
    final cellSize = _clusterCellSizeForZoom(_currentMapZoom);
    if (cellSize <= 0) return source;

    final grid = <String, _MutableCluster>{};
    for (final marker in source) {
      if (selectedMarker != null &&
          marker.id == selectedMarker.id &&
          marker.type == selectedMarker.type)
        continue;

      final col = (marker.longitude / cellSize).floor();
      final row = (marker.latitude / cellSize).floor();
      final key = '${col}_$row';

      final cell = grid[key];
      if (cell == null) {
        grid[key] = _MutableCluster(marker.latitude, marker.longitude, marker);
      } else {
        cell.members.add(marker);
        cell.sumLat += marker.latitude;
        cell.sumLon += marker.longitude;
      }
    }

    final result = <Object>[];
    final minSize = _minClusterSize(_currentMapZoom);
    for (final entry in grid.entries) {
      final c = entry.value;
      if (c.members.length < minSize) {
        result.addAll(c.members);
      } else {
        result.add(
          _MapCluster(
            id: entry.key,
            latitude: c.sumLat / c.members.length,
            longitude: c.sumLon / c.members.length,
            count: c.members.length,
            members: List<MapMarker>.unmodifiable(c.members),
          ),
        );
      }
    }
    if (selectedMarker != null) result.add(selectedMarker);
    return result;
  }

  /// Minimum number of markers in a grid cell to form a cluster.
  /// At low zoom levels, even 2 nearby pins should merge — otherwise hundreds
  /// of lone pins appear beside large clusters at city/region scale.

  // ── Heatmap TileOverlay ──────────────────────────────────────────────────────
  // At zoom < _zoneMaxZoom the map shows a smooth KDE heatmap TileOverlay
  // instead of individual cluster markers.
  //
  // Double-buffered to eliminate flicker: we keep two overlay slots (A and B).
  // A new provider is built into the INACTIVE slot while the current slot stays
  // visible. Once the build completes, the new slot becomes current and the old
  // one is cleared after a short delay. The user always sees the previous
  // heatmap until the new one is ready — no blank screen gap.

  static const _kZoneFetchDebounce = Duration(milliseconds: 200);

  static const google.TileOverlayId _heatOverlayIdA = google.TileOverlayId(
    'heatmap_kde_a',
  );
  static const google.TileOverlayId _heatOverlayIdB = google.TileOverlayId(
    'heatmap_kde_b',
  );

  // Heatmap fetch state
  List<MapHeatPoint> _fetchedHeatPoints = const [];
  List<MapHeatPoint> _lastFetchedHeatPoints =
      const []; // cached for parallel pre-render
  int _heatGeneration = 0;
  // Camera position at the time of the last completed fetch — used to detect
  // whether the camera actually moved between fetches. Compared against
  // _cameraCenter to guard against the spurious onCameraIdle events that
  // Google Maps emits whenever tile overlays are updated via setState.
  double? _lastFetchLat, _lastFetchLon;
  int? _lastFetchZoomInt;
  // True while _doFetchHeatmap is executing (between start and try-finally).
  // _scheduleZoneFetch ignores new requests during this window and instead
  // sets _heatmapRefetchPending so exactly one re-check is scheduled when the
  // current render finishes.
  bool _heatmapFetchInProgress = false;
  bool _heatmapRefetchPending = false;
  google.TileOverlay? _heatOverlayA;
  google.TileOverlay? _heatOverlayB;
  bool _heatUseA = true; // which slot to write next (alternates)
  bool _currentHeatIsA = false; // which slot is currently shown to the user
  Timer? _heatFetchDebounce;
  /// Zone enter/exit is often detected mid-gesture (`isFinished: false`).
  /// Apply the switch on the next camera-idle so pins/heat aren't left blank.
  bool? _pendingZoneModeIsActive;

  bool get _isZoneModeActive =>
      _isGoogleRendererActive && _currentMapZoom < _zoneMaxZoom;

  /// Applies heat ↔ markers handoff after crossing [_zoneMaxZoom].
  ///
  /// Without this, zooming past the threshold can leave both layers blank:
  /// heat is suppressed and listing markers stay stale until a pan.
  void _applyZoneModeTransition({required bool enteredZone}) {
    if (_isDisposed || !mounted) return;

    if (enteredZone) {
      // Markers off, heat on.
      _updateBypassMarkers(force: true);
      _scheduleZoneFetch();
      setState(() {});
      return;
    }

    // Heat off, markers on — always clear overlays (even if heat never loaded).
    _fetchedHeatPoints = const [];
    _heatOverlayA = null;
    _heatOverlayB = null;
    _currentHeatIsA = false;
    _lastFetchLat = null; // reset so zone re-entry always fetches
    _heatmapFetchInProgress = false;
    _heatmapRefetchPending = false;
    _heatFetchDebounce?.cancel();
    _scheduleViewportFetch();
    _updateBypassMarkers(force: true);
    setState(() {});
  }

  /// Schedules a debounced heatmap data fetch.
  /// Call on camera-idle when zone mode is active.
  void _scheduleZoneFetch() {
    if (!_isZoneModeActive) return;
    if (_heatmapFetchInProgress) {
      // A render cycle is already running. Don't pile on — just flag that
      // a re-check is needed once the current render completes.  The
      // same-position guard in _doFetchHeatmap will skip it if the camera
      // hasn't actually moved (handles the spurious idle from tile updates).
      _heatmapRefetchPending = true;
      return;
    }
    _heatFetchDebounce?.cancel();
    _heatFetchDebounce = Timer(_kZoneFetchDebounce, _doFetchHeatmap);
  }

  Future<void> _doFetchHeatmap() async {
    if (!_isZoneModeActive || _isDisposed) return;
    if (_heatmapFetchInProgress) return; // reentrance guard

    final bbox = _rendererBbox;
    if (bbox == null) return;

    final zoom = _currentMapZoom;
    final center = _cameraCenter;

    // Skip if the camera position and tile-zoom integer haven't changed since
    // the last completed fetch.  Google Maps fires spurious onCameraIdle
    // events whenever tile overlays are updated via setState; comparing the
    // camera centre (not the derived _rendererBbox, which can shift slightly
    // due to repeated estimate calls) reliably detects zero-movement idles.
    if (center != null && _lastFetchLat != null) {
      final sameZoom = zoom.floor() == _lastFetchZoomInt;
      final dLat = (center.latitude - _lastFetchLat!).abs();
      final dLon = (center.longitude - _lastFetchLon!).abs();
      if (sameZoom && dLat < 0.005 && dLon < 0.005) {
        debugPrint(
          '[Heat🔁] SKIP fetch – same position '
          'dLat=${dLat.toStringAsFixed(6)} dLon=${dLon.toStringAsFixed(6)} '
          'gen=$_heatGeneration',
        );
        return;
      }
    }

    _heatmapFetchInProgress = true;
    _heatmapRefetchPending = false;
    _lastFetchLat = center?.latitude;
    _lastFetchLon = center?.longitude;
    _lastFetchZoomInt = zoom.floor();

    final generation = ++_heatGeneration;
    if (foundation.kDebugMode)
      debugPrint(
        '[Heat🚀] START fetch gen=$generation zoom=${zoom.toStringAsFixed(2)}',
      );

    try {
      // ── Parallel phase ──────────────────────────────────────────────────────
      // Fire both the API request AND a pre-render of the PREVIOUS points at
      // the same time. The old-data render (~800ms) overlaps with the network
      // round-trip (~500ms), so the user sees a stale-but-immediate heatmap
      // while the fresh one is being computed.
      final ds = GetIt.instance<MapRemoteDataSource>();

      final apiFuture = ds.getMapHeatmap(
        swLat: bbox.swLat,
        swLon: bbox.swLon,
        neLat: bbox.neLat,
        neLon: bbox.neLon,
        zoom: zoom,
      );

      // Build with stale points in the background (no await yet).
      final oldPoints = _lastFetchedHeatPoints;
      final oldBuildFuture = oldPoints.isNotEmpty
          ? HeatmapTileProvider.buildAsync(
              points: oldPoints,
              swLat: bbox.swLat,
              swLon: bbox.swLon,
              neLat: bbox.neLat,
              neLon: bbox.neLon,
              // Google Maps requests tiles at floor(cameraZoom); round()
              // creates a dead band at *.5–*.99 where every getTile misses.
              zoom: zoom.floor(),
            )
          : null;

      // Wait for API first (usually finishes before the build).
      final newPoints = await apiFuture;
      if (foundation.kDebugMode)
        debugPrint(
          '[Heat📦] points=${newPoints.length} gen=$generation '
          'cancelled=${generation != _heatGeneration}',
        );
      if (generation != _heatGeneration || _isDisposed || !mounted) return;

      _lastFetchedHeatPoints = newPoints;

      // If the old pre-render is already done (or finishes now), show it
      // immediately so the viewport isn't blank while we build with fresh data.
      if (oldBuildFuture != null) {
        final oldProvider = await oldBuildFuture;
        if (generation != _heatGeneration || _isDisposed || !mounted) return;
        if (oldProvider != null) {
          if (foundation.kDebugMode)
            debugPrint('[Heat⚡] SHOW stale overlay gen=$generation');
          _applyHeatmapProvider(oldProvider, generation, points: oldPoints);
        }
      }

      if (generation != _heatGeneration || _isDisposed || !mounted) return;

      // ── Fresh render ────────────────────────────────────────────────────────
      final newProvider = await HeatmapTileProvider.buildAsync(
        points: newPoints,
        swLat: bbox.swLat,
        swLon: bbox.swLon,
        neLat: bbox.neLat,
        neLon: bbox.neLon,
        // Must match Google tile zoom = floor(cameraZoom).
        zoom: zoom.floor(),
      );

      if (foundation.kDebugMode)
        debugPrint(
          '[Heat🏗️] build DONE gen=$generation '
          'cancelled=${generation != _heatGeneration} '
          'providerNull=${newProvider == null}',
        );

      if (generation != _heatGeneration || _isDisposed || !mounted) return;
      if (newProvider == null) return;

      _applyHeatmapProvider(newProvider, generation, points: newPoints);
    } catch (e, st) {
      debugPrint('[Heatmap] fetch ERROR: $e\n$st');
    } finally {
      // Release the in-progress lock so _scheduleZoneFetch works again.
      // Do this only when this generation is still the live one (i.e. it
      // wasn't superseded by a newer fetch triggered by a real camera move).
      if (generation == _heatGeneration) {
        _heatmapFetchInProgress = false;
        // If a camera-idle fired while we were rendering, schedule exactly one
        // re-check. The same-position guard above will immediately skip it if
        // the camera hasn't actually moved.
        if (_heatmapRefetchPending &&
            _isZoneModeActive &&
            mounted &&
            !_isDisposed) {
          _heatmapRefetchPending = false;
          _scheduleZoneFetch();
        }
      } else {
        // A newer generation took over — clear the flag so that gen does its
        // own cleanup in its own finally block.
        _heatmapFetchInProgress = false;
      }
    }
  }

  /// Writes [provider] into the inactive double-buffer slot and schedules
  /// cleanup of the old slot after 500 ms.
  ///
  /// Safe to call multiple times per generation: each call atomically captures
  /// [_liveSlot] so cleanup always targets the slot that was OLD at the time
  /// of the write — never the slot that was just written.
  /// Writes [provider] into the next double-buffer slot (A or B, alternating).
  ///
  /// We NEVER remove the old slot — removing an overlay from the set causes
  /// Google Maps to briefly invalidate tiles for surviving overlays, producing
  /// a visible flash. Instead, the old slot's provider is naturally overwritten
  /// on the generation after next (A→B→A→B…). Both slots stay in the
  /// tileOverlays set at all times once populated.
  void _applyHeatmapProvider(
    HeatmapTileProvider provider,
    int generation, {
    List<MapHeatPoint>? points,
  }) {
    if (generation != _heatGeneration || _isDisposed || !mounted) return;

    final bool writingToB = _heatUseA;

    final newOverlay = google.TileOverlay(
      tileOverlayId: writingToB ? _heatOverlayIdB : _heatOverlayIdA,
      tileProvider: provider,
      transparency: 0.0,
      fadeIn: false,
      zIndex: 1,
    );

    if (foundation.kDebugMode)
      debugPrint(
        '[Heat✅] SET overlay gen=$generation slot=${writingToB ? "B" : "A"} '
        'isVisible=$_isZoneModeActive',
      );

    setState(() {
      if (points != null) _fetchedHeatPoints = points;
      if (writingToB) {
        _heatOverlayB = newOverlay;
      } else {
        _heatOverlayA = newOverlay;
      }
      _heatUseA = !writingToB;
      _currentHeatIsA =
          !writingToB; // this slot is now the one shown to the user
    });

    // Google Maps caches tile images per overlay ID. When we reuse the same
    // overlay ID with a new TileProvider (e.g. A→stale→A→fresh), the platform
    // calls updateTileOverlay but does NOT automatically invalidate the tile
    // image cache — so the old cached tiles keep showing. We must explicitly
    // clear the cache so the new provider's getTile() is called.
    //
    // clearTileCache must run AFTER the frame where the overlay update is
    // sent to the platform, hence the post-frame callback.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed || !mounted) return;
      _googleController?.clearTileCache(newOverlay.tileOverlayId);
    });
  }

  /// Builds the [TileOverlay] set to pass into [GoogleMap.tileOverlays].
  ///
  /// Both slots are always included when non-null so Google Maps never sees
  /// an overlay disappear mid-transition. Transparency hides them when zone
  /// mode is inactive; the set membership stays stable.
  Set<google.TileOverlay> _buildTileOverlays() {
    final isVisible = _isZoneModeActive;
    if (foundation.kDebugMode)
      debugPrint(
        '[Heat🖼️] buildOverlays isVisible=$isVisible '
        'A=${_heatOverlayA != null} B=${_heatOverlayB != null} '
        'zoom=${_currentMapZoom.toStringAsFixed(2)}',
      );
    final result = <google.TileOverlay>{};

    // Only the current slot is shown; the inactive slot is kept in the set
    // (to avoid the platform flash that occurs when an overlay is removed)
    // but rendered fully transparent so it never doubles up with the live one.
    void addSlot(google.TileOverlay? overlay, {required bool isSlotA}) {
      if (overlay == null) return;
      final bool isCurrent = isSlotA == _currentHeatIsA;
      result.add(
        overlay.copyWith(
          transparencyParam: (isVisible && isCurrent) ? 0.0 : 1.0,
        ),
      );
    }

    addSlot(_heatOverlayA, isSlotA: true);
    addSlot(_heatOverlayB, isSlotA: false);
    return result;
  }

  /// Legacy polygon builder kept so Yandex/fallback code paths don't break.
  /// On Google Maps the heatmap TileOverlay replaces this entirely.
  Set<google.Polygon> _buildZonePolygons(MapMarkersState markersState) {
    // Polygons are no longer used for the density overlay on Google Maps.
    // The heatmap TileOverlay (_buildTileOverlays) handles that layer.
    return const {};
  }

  Future<void> _focusClusterOnMap(
    _MapCluster cluster, {
    bool tightExpandable = false,
  }) async {
    if (_isDisposed) return;

    final locations = cluster.members
        .map((marker) => marker.location)
        .toList(growable: false);

    if (tightExpandable) {
      _expandTightClusterAnimated(cluster.id);

      if (locations.isEmpty) {
        await moveToLocation(
          Location(latitude: cluster.latitude, longitude: cluster.longitude),
          zoom: (_currentMapZoom + 1.6).clamp(11.0, 20.0),
        );
        return;
      }

      if (locations.length == 1) {
        await moveToLocation(
          locations.first,
          zoom: (_currentMapZoom + 1.8).clamp(14.0, 20.0),
        );
        return;
      }

      await fitLocations(locations);
      return;
    }

    // Coarse cluster: zoom to fit all members so the cluster naturally breaks.
    if (locations.isEmpty) {
      await moveToLocation(
        Location(latitude: cluster.latitude, longitude: cluster.longitude),
        zoom: (_currentMapZoom + 1.6).clamp(11.0, 20.0),
      );
      return;
    }

    if (locations.length == 1) {
      await moveToLocation(
        locations.first,
        zoom: (_currentMapZoom + 1.8).clamp(14.0, 20.0),
      );
      return;
    }

    // Fit all members into view — the resulting zoom will be high enough that
    // the cluster breaks apart naturally without any span/breakZoom arithmetic.
    // Set flag so _handleZoomChanged forces a rebuild when camera settles.
    _pendingClusterRebuild = true;
    await fitLocations(locations);
  }

  /// Quantizes a cluster count to one of 8 fixed icon buckets.
  /// Having a fixed small set means we render at most 8 unique cluster PNGs
  /// instead of one per unique count (which could be 40+ at mid-zoom).
  /// Each bucket N renders the label "N" on the cluster badge:
  ///   2, 5, 10, 25, 50, 100, 200, 500+
  int _clusterIconKey(int count) {
    if (count <= 1) return 1;
    if (count <= 4) return 2;
    if (count <= 9) return 5;
    if (count <= 19) return 10;
    if (count <= 39) return 25;
    if (count <= 74) return 50;
    if (count <= 149) return 100;
    if (count <= 349) return 200;
    return 500;
  }

  Future<void> _warmupClusterIcons() async {
    // Keep startup smooth: warm only very common buckets, build the rest lazily.
    // Warm up all 8 fixed cluster icon buckets at startup so that lazy loads
    // never happen during normal use. With only 8 unique icons the total render
    // time is ~200ms and eliminates all HWUI "Image decoding dropped" spam.
    const buckets = <int>[2, 5, 10, 25, 50, 100, 200, 500];
    final yandexDescriptors = <int, yandex.BitmapDescriptor>{};
    final googleDescriptors = <int, google.BitmapDescriptor>{};
    for (final bucket in buckets) {
      if (_isDisposed) {
        return;
      }

      final bytes = await MapMarkerGenerator.generateClusterIcon(
        count: bucket,
        color: const Color(0xFF3473B1),
        cacheKey: 'cluster_bucket_$bucket',
        pixelRatio: _devicePixelRatio,
      );
      yandexDescriptors[bucket] = yandex.BitmapDescriptor.fromBytes(bytes);
      googleDescriptors[bucket] = google.BitmapDescriptor.bytes(
        bytes,
        imagePixelRatio: _devicePixelRatio,
      );
    }

    if (!mounted || _isDisposed) return;

    _yandexClusterIcons
      ..clear()
      ..addAll(yandexDescriptors);
    _googleClusterIcons
      ..clear()
      ..addAll(googleDescriptors);
  }

  Future<void> _ensureClusterIconAvailable(int bucket) async {
    if (_isDisposed) return;
    if (_yandexClusterIcons.containsKey(bucket) &&
        _googleClusterIcons.containsKey(bucket)) {
      return;
    }
    if (_clusterIconBuildInFlight.contains(bucket)) {
      return;
    }

    _clusterIconBuildInFlight.add(bucket);
    final timer = Stopwatch()..start();
    try {
      final bytes = await MapMarkerGenerator.generateClusterIcon(
        count: bucket,
        color: const Color(0xFF3473B1),
        cacheKey: 'cluster_bucket_$bucket',
        pixelRatio: _devicePixelRatio,
      );

      if (_isDisposed) return;

      _yandexClusterIcons[bucket] = yandex.BitmapDescriptor.fromBytes(bytes);
      _googleClusterIcons[bucket] = google.BitmapDescriptor.bytes(
        bytes,
        imagePixelRatio: _devicePixelRatio,
      );

      if (mounted) {
        _markerIconRevision += 1;
        _scheduleIconRevisionSetState();
      }

      if (foundation.kDebugMode) {
        _lazyClusterIconBuildCount += 1;
        _lazyClusterIconBuildTotalMs += timer.elapsedMilliseconds;
        final avg = (_lazyClusterIconBuildTotalMs / _lazyClusterIconBuildCount)
            .round();
        foundation.debugPrint(
          '🧪 MapPerf: lazy cluster icon bucket=$bucket '
          't=${timer.elapsedMilliseconds}ms '
          'count=$_lazyClusterIconBuildCount avg=${avg}ms',
        );
      }
    } catch (_) {
      // Best-effort lazy icon generation.
    } finally {
      _clusterIconBuildInFlight.remove(bucket);
    }
  }

  /// Culls [source] to markers within the current visible bbox (plus margin).
  /// The [selectedMarker] is always kept even if outside the viewport.
  /// Returns [source] unchanged when the bbox is unknown or the list is small.
  List<MapMarker> _cullToViewport(
    List<MapMarker> source,
    MapMarker? selectedMarker,
  ) {
    final bbox = _rendererBbox;
    if (bbox == null || source.length <= 50) return source;

    final selectedId = selectedMarker?.id;
    final selectedType = selectedMarker?.type;
    MapMarker? selectedOutside;
    final result = <MapMarker>[];

    for (final m in source) {
      if (m.latitude >= bbox.swLat &&
          m.latitude <= bbox.neLat &&
          m.longitude >= bbox.swLon &&
          m.longitude <= bbox.neLon) {
        result.add(m);
      } else if (selectedId != null &&
          m.id == selectedId &&
          m.type == selectedType) {
        selectedOutside = m;
      }
    }
    if (selectedOutside != null &&
        !result.any((m) => m.id == selectedId && m.type == selectedType)) {
      result.add(selectedOutside);
    }
    return result;
  }

  void _updateBypassMarkers({bool force = false}) {
    if (!mounted || _isDisposed) return;

    final markersState = context.read<MapMarkersBloc>().state;
    final mapState = context.read<MapBloc>().state;

    // Allow empty rebuilds when forced (zone-mode enter/exit) so listing
    // markers are stripped or restored without requiring a pan.
    if (markersState.displayMarkers.isEmpty && !force) return;

    final culled = _cullToViewport(
      markersState.displayMarkers,
      _resolveEffectiveSelectedMarker(markersState),
    );
    final clusters = _clusterMarkersForRenderer(
      culled,
      _resolveEffectiveSelectedMarker(markersState),
    );

    _bypassMarkersSourceHash = _markersSourceHash(markersState);
    _bypassGoogleMarkersNotifier.value = _buildGoogleMarkers(
      markersState,
      mapState,
      precomputedCulled: culled,
      precomputedClusters: clusters,
    );
  }

  List<MapMarker> _visibleMarkersForRendering(
    List<MapMarker> source,
    MapMarker? selectedMarker,
    MapState mapState,
  ) {
    if (source.isEmpty) {
      return const <MapMarker>[];
    }

    // Viewport culling: with 1000+ cached markers, limit the pipeline to only
    // on-screen pins. This prevents jank when zoomed in (e.g. zoom 18 after
    // pressing "my location") where no clustering is applied and all markers
    // would otherwise become individual PlacemarkMapObjects.
    final culled = _cullToViewport(source, selectedMarker);

    if (_isRenderThrottleActive && culled.length > _startupWarmupMarkerCap) {
      final anchor =
          _cameraCenter ?? mapState.currentLocation ?? culled.first.location;

      final selectedId = selectedMarker?.id;
      final ranked = List<MapMarker>.from(culled)
        ..sort((a, b) {
          int rank(MapMarker marker) {
            if (selectedId != null && marker.id == selectedId) {
              return 0;
            }
            if (_startupPinTypes.contains(marker.pinAssetKey)) {
              return 1;
            }
            return 2;
          }

          final rankA = rank(a);
          final rankB = rank(b);
          if (rankA != rankB) {
            return rankA.compareTo(rankB);
          }

          final dxA = a.latitude - anchor.latitude;
          final dyA = a.longitude - anchor.longitude;
          final dxB = b.latitude - anchor.latitude;
          final dyB = b.longitude - anchor.longitude;
          final distA = dxA * dxA + dyA * dyA;
          final distB = dxB * dxB + dyB * dyB;
          return distA.compareTo(distB);
        });

      return ranked.take(_startupWarmupMarkerCap).toList(growable: false);
    }

    return culled;
  }

  /// Инициализировать предпочтения карты
  Future<void> _initializeMapPreferences() async {
    await _mapPreferenceService.initialize();

    // Если это первый запуск (нет сохраненного выбора)
    if (_mapPreferenceService.selectedRegion == null) {
      // Устанавливаем начальный выбор на основе определенного региона
      final initialRegion = _locationService.detectedRegion;
      final regionName = initialRegion == MapRegion.postSoviet
          ? 'postSoviet'
          : 'western';
      await _mapPreferenceService.setInitialRegion(regionName);

      // Синхронизируем с LocationService
      _locationService.setSelectedRegion(initialRegion);

      if (mounted) {
        setState(() {
          _selectedRegion = initialRegion;
        });
      }

      debugPrint('✅ MapContainer: First launch initialized');
    } else {
      // Восстанавливаем сохраненный выбор
      final savedRegion = _mapPreferenceService.selectedRegion;
      final selectedRegion = savedRegion == 'postSoviet'
          ? MapRegion.postSoviet
          : MapRegion.western;

      // 🔴 КЛЮЧЕВОЙ МОМЕНТ: Синхронизируем LocationService с сохраненным выбором!
      _locationService.setSelectedRegion(selectedRegion);

      if (mounted) {
        setState(() {
          _selectedRegion = selectedRegion;
        });
      }

      debugPrint(
        '✅ MapContainer: Restored from storage - synchronized with LocationService',
      );

      // 🔥 ПРОВЕРКА: Может ли регион измениться пока приложение было закрыто?
      if (_locationService.currentLocation != null) {
        final currentDetectedRegion = _locationService.detectedRegion;

        debugPrint('');
        debugPrint(
          '═══════════════════════════════════════════════════════════',
        );
        debugPrint('🔍 Проверка регионов на момент загрузки:');
        debugPrint(
          '   Выбранный из БД: ${selectedRegion == MapRegion.postSoviet ? "Yandex (postSoviet)" : "Google (western)"}',
        );
        debugPrint(
          '   Определённый сейчас: ${currentDetectedRegion == MapRegion.postSoviet ? "Yandex (postSoviet)" : "Google (western)"}',
        );
        debugPrint('   Совпадают: ${selectedRegion == currentDetectedRegion}');
        debugPrint(
          '═══════════════════════════════════════════════════════════',
        );
        debugPrint('');

        // Если регион изменился пока приложение было закрыто
        if (currentDetectedRegion != selectedRegion) {
          debugPrint('');
          debugPrint(
            '═══════════════════════════════════════════════════════════',
          );
          debugPrint(
            '🚨 ВНИМАНИЕ! Регион изменился пока приложение было закрыто!',
          );
          debugPrint(
            '   Было: ${selectedRegion == MapRegion.postSoviet ? "Yandex" : "Google"}',
          );
          debugPrint(
            '   Стало: ${currentDetectedRegion == MapRegion.postSoviet ? "Yandex" : "Google"}',
          );
          debugPrint(
            '   Текущая позиция: ${_locationService.currentLocation!.latitude}, ${_locationService.currentLocation!.longitude}',
          );
          debugPrint(
            '═══════════════════════════════════════════════════════════',
          );
          debugPrint('');

          // Показать диалог на следующем frame чтобы UI успел создаться
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_isDisposed) {
              debugPrint('📢 Показываю диалог - регион изменился в офлайне');
              final event = DetectedRegionChangedEvent(
                newRegion: currentDetectedRegion,
                previousRegion: selectedRegion,
                location: _locationService.currentLocation!,
              );
              _showMapSwitchDialog(event);
            }
          });
        }
      }
    }

    // ⚠️ НЕ слушаем regionStream - это вызовет автоматическое переключение!
    // Карта переключается ТОЛЬКО после подтверждения пользователя в диалоге.

    debugPrint('');
    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('📢 MapContainer: ПОДПИСЫВАЮСЬ на detectedRegionStream...');
    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('');

    // Подписываемся на события изменения определенного региона
    // Это когда пользователь переехал в другую страну
    _detectedRegionSubscription = _locationService.detectedRegionStream.listen(
      (event) {
        debugPrint('');
        debugPrint(
          '═══════════════════════════════════════════════════════════',
        );
        debugPrint('🎯 СЛУШАТЕЛЬ ВЫЗВАН! Событие получено в MapContainer');
        debugPrint('   mounted: $mounted');
        debugPrint('   _isDisposed: $_isDisposed');
        debugPrint(
          '═══════════════════════════════════════════════════════════',
        );
        debugPrint('');

        if (!mounted) {
          debugPrint('❌ Widget не mounted - пропускаю');
          return;
        }

        if (_isDisposed) {
          debugPrint('❌ Widget disposed - пропускаю');
          return;
        }

        debugPrint('');
        debugPrint(
          '═══════════════════════════════════════════════════════════',
        );
        debugPrint('🔔 СОБЫТИЕ: Обнаружена смена региона!');
        debugPrint(
          '   Текущая позиция: ${event.location.latitude}, ${event.location.longitude}',
        );
        debugPrint(
          '   Определенный регион: ${event.newRegion == MapRegion.postSoviet ? "Yandex" : "Google"}',
        );
        debugPrint(
          '   Выбранный регион (в памяти): ${_selectedRegion == MapRegion.postSoviet ? "Yandex" : "Google"}',
        );
        debugPrint(
          '   Нужен диалог: ${event.shouldPromptSwitch(_selectedRegion)}',
        );
        debugPrint(
          '═══════════════════════════════════════════════════════════',
        );
        debugPrint('');

        // Если пользователь явно выбрал провайдер — не предлагаем авто-переключение
        if (_mapPreferenceService.schematicProvider !=
            SchematicMapProvider.auto) {
          debugPrint(
            'ℹ️ Schematic provider is fixed — пропускаю авто-переключение',
          );
          return;
        }

        // Проверяем, отличается ли определенный регион от выбранного
        if (event.shouldPromptSwitch(_selectedRegion)) {
          debugPrint('✅ Условие выполнено! Вызываю _showMapSwitchDialog()...');
          _showMapSwitchDialog(event);
        } else {
          debugPrint('ℹ️ Условие НЕ выполнено - диалог не нужен');
          debugPrint('   shouldPromptSwitch вернул: false');
        }
      },
      onError: (error, stackTrace) {
        debugPrint('❌ ОШИБКА в слушателе detectedRegionStream: $error');
        debugPrint('$stackTrace');
      },
    );

    // Если локация уже есть - используем её
    if (_locationService.currentLocation != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<MapBloc>().add(
            MapLocationReceived(_locationService.currentLocation!),
          );
        }
      });
    }

    _loadIcons();
  }

  /// Показать диалог предложения переключения карты
  void _showMapSwitchDialog(DetectedRegionChangedEvent event) {
    debugPrint('');
    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('📞 _showMapSwitchDialog() ВЫЗВАНА!');
    debugPrint('   mounted: $mounted');
    debugPrint('   _isDisposed: $_isDisposed');
    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('');

    if (!mounted || _isDisposed) {
      debugPrint('❌ Не могу показать диалог - widget не mounted или disposed');
      return;
    }

    final newMapName = event.newRegion == MapRegion.postSoviet
        ? 'Яндекс Карты'
        : 'Google Maps';
    final currentMapName = _selectedRegion == MapRegion.postSoviet
        ? 'Яндекс Карты'
        : 'Google Maps';

    debugPrint('🎯 Строю диалог: с $currentMapName на $newMapName');

    // Используем Future.microtask чтобы убедиться что widget построен
    Future.microtask(() {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════════════════════');
      debugPrint('🎪 showDialog() вызывается!');
      debugPrint('   mounted: $mounted');
      debugPrint('   _isDisposed: $_isDisposed');
      debugPrint('═══════════════════════════════════════════════════════════');
      debugPrint('');

      if (!mounted || _isDisposed) {
        debugPrint('❌ Widget удален до показа диалога');
        return;
      }

      debugPrint('✅ ДИАЛОГ ПОКАЗЫВАЕТСЯ НА ЭКРАНЕ!');
      AppConfirmDialog.show(
        context: context,
        icon: Icons.map_outlined,
        title: 'Переключить карту?',
        body:
            'Вы переместились в регион, где рекомендуется использовать $newMapName вместо $currentMapName.\n\nПереключиться на $newMapName?',
        cancelLabel: 'Остаться',
        confirmLabel: 'Переключиться',
      ).then((confirmed) {
        if (confirmed) {
          debugPrint('👤 User chose: Переключиться на $newMapName');
          _switchToRegion(event.newRegion);
        } else {
          debugPrint('👤 User chose: Остаться на $currentMapName');
        }
      });
    });
  }

  /// Переключиться на другой регион карты
  Future<void> _switchToRegion(MapRegion newRegion) async {
    debugPrint('');
    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('🔄 _switchToRegion() ВЫЗВАНА!');
    debugPrint(
      '   Переключаюсь на: ${newRegion == MapRegion.postSoviet ? "Yandex (postSoviet)" : "Google (western)"}',
    );
    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('');

    final regionName = newRegion == MapRegion.postSoviet
        ? 'postSoviet'
        : 'western';

    debugPrint('💾 Сохраняю выбор в MapPreferenceService: $regionName');
    // Сохраняем выбор в MapPreferenceService
    await _mapPreferenceService.setRegion(regionName);
    debugPrint('✅ MapPreferenceService обновлен');

    debugPrint('📢 Уведомляю LocationService');
    // Уведомляем LocationService о изменении выбранного региона
    _locationService.setSelectedRegion(newRegion);
    debugPrint('✅ LocationService обновлен');

    if (mounted) {
      setState(() {
        _selectedRegion = newRegion;
      });

      debugPrint(
        'UI обновлен и готов переключиться на ${newRegion == MapRegion.postSoviet ? "Yandex" : "Google"}',
      );
    } else {
      debugPrint('⚠️ Widget не mounted - не обновляю UI');
    }
  }

  Future<void> _loadIcons() async {
    if (_iconsLoaded &&
        _markerIcons.isNotEmpty &&
        _googleMarkerIcons.isNotEmpty &&
        _yandexMarkerIcons.isNotEmpty) {
      return;
    }

    final loadIconsTimer = Stopwatch()..start();
    _iconsLoadWatchdogTimer?.cancel();
    _iconsLoadWatchdogTimer = Timer(const Duration(seconds: 7), () {
      if (!mounted || _isDisposed || _iconsLoaded) {
        return;
      }

      debugPrint(
        '⚠️ MapContainer: icon loading watchdog fired, unblocking map',
      );
      setState(() {
        _iconsLoaded = true;
      });
    });

    try {
      if (_isDisposed || !mounted) {
        return;
      }

      // Capture DPR once before any awaits so all icon renders use the same ratio.
      _devicePixelRatio = WidgetsBinding
          .instance
          .platformDispatcher
          .views
          .first
          .devicePixelRatio;
      // Capture l10n before any awaits.
      final currentListingLabel = AppLocalizations.of(
        context,
      )!.serviceCurrentListingTitle;

      _markerIcons.clear();
      _googleMarkerIcons.clear();
      _yandexMarkerIcons.clear();

      final initialBucket = _zoomBucketFor(_currentMapZoom);
      await _applyPinZoomBucket(
        initialBucket,
        shouldSetState: false,
        force: true,
      );

      if (_isDisposed || !mounted) {
        return;
      }

      _userLocationIcon = await MapMarkerGenerator.generateUserLocationIcon(
        pixelRatio: _devicePixelRatio,
      );
      _userHeadingArrowIcon =
          await MapMarkerGenerator.generateUserHeadingArrowIcon(
            pixelRatio: _devicePixelRatio,
          );

      if (_isDisposed || !mounted) {
        return;
      }

      if (_userLocationIcon != null) {
        _yandexUserLocationIcon = yandex.BitmapDescriptor.fromBytes(
          _userLocationIcon!,
        );
      }
      if (_userHeadingArrowIcon != null) {
        _yandexUserHeadingArrowIcon = yandex.BitmapDescriptor.fromBytes(
          _userHeadingArrowIcon!,
        );
      }

      await _warmupClusterIcons();

      if (_isDisposed || !mounted) {
        return;
      }

      // Prewarm remaining zoom buckets in background to avoid first-zoom stutter.
      final isAndroidDebug =
          foundation.kDebugMode &&
          foundation.defaultTargetPlatform == TargetPlatform.android;
      if (!isAndroidDebug) {
        unawaited(_warmupAllPinBuckets());
      }

      // Всегда готовим Google-иконки, т.к. гибрид/спутник рендерятся через Google.
      if (_userLocationIcon != null) {
        _googleUserLocationIcon = google.BitmapDescriptor.bytes(
          _userLocationIcon!,
          imagePixelRatio: _devicePixelRatio,
        );
      }
      if (_userHeadingArrowIcon != null) {
        _googleUserHeadingArrowIcon = google.BitmapDescriptor.bytes(
          _userHeadingArrowIcon!,
          imagePixelRatio: _devicePixelRatio,
        );
      }

      // Current listing label icon for similar-listings map mode.
      try {
        final labelBytes = await MapMarkerGenerator.generateCurrentListingLabel(
          text: currentListingLabel,
          pixelRatio: _devicePixelRatio,
        );
        if (!_isDisposed) {
          _googleCurrentListingLabelIcon = google.BitmapDescriptor.bytes(
            labelBytes,
            imagePixelRatio: _devicePixelRatio,
          );
          _yandexCurrentListingLabelIcon = yandex.BitmapDescriptor.fromBytes(
            labelBytes,
          );
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _iconsLoaded = true;
        });
      }

      if (foundation.kDebugMode) {
        final avgLazy = _lazyClusterIconBuildCount == 0
            ? 0
            : (_lazyClusterIconBuildTotalMs / _lazyClusterIconBuildCount)
                  .round();
        foundation.debugPrint(
          '🧪 MapPerf: loadIcons done '
          't=${loadIconsTimer.elapsedMilliseconds}ms '
          'clusterWarmup=${_yandexClusterIcons.length} '
          'activePinBucket=$_activeMarkerZoomBucket '
          'lazyBuilds=$_lazyClusterIconBuildCount lazyAvg=${avgLazy}ms',
        );
      }
    } catch (e) {
      debugPrint('Error loading marker icons: $e');
      try {
        // Emergency fallback to avoid infinite loading screen when
        // asset decode/generation fails on specific devices.
        final fallbackBytes = await MapMarkerGenerator.generateClusterIcon(
          count: 1,
          color: const Color(0xFF3473B1),
          cacheKey: 'emergency_marker_fallback_v1',
          pixelRatio: _devicePixelRatio,
        );

        final fallbackGoogle = google.BitmapDescriptor.bytes(
          fallbackBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final fallbackYandex = yandex.BitmapDescriptor.fromBytes(fallbackBytes);

        for (final type in _pinAssetByType.keys) {
          _googleMarkerIcons[type] = fallbackGoogle;
          _yandexMarkerIcons[type] = fallbackYandex;
        }

        _googleUserLocationIcon = fallbackGoogle;
        _googleUserHeadingArrowIcon = fallbackGoogle;
        _yandexUserLocationIcon = fallbackYandex;
        _yandexUserHeadingArrowIcon = fallbackYandex;
      } catch (fallbackError) {
        debugPrint('Emergency icon fallback failed: $fallbackError');
      }

      if (mounted) {
        setState(() {
          _iconsLoaded = true;
        });
      } else {
        _iconsLoaded = true;
      }

      if (foundation.kDebugMode) {
        foundation.debugPrint(
          '🧪 MapPerf: loadIcons fallback '
          't=${loadIconsTimer.elapsedMilliseconds}ms',
        );
      }
    } finally {
      _iconsLoadWatchdogTimer?.cancel();
      _iconsLoadWatchdogTimer = null;
    }
  }

  Future<Uint8List> _loadResizedPngAsset(
    String assetPath, {
    required int targetWidth,
  }) async {
    // Render at physical pixels for HiDPI quality; cache key uses physical size.
    final physicalWidth = (targetWidth * _devicePixelRatio).round();
    final cacheKey = '$assetPath|$physicalWidth';
    final cached = _pinBytesCache[cacheKey];
    if (cached != null) {
      return cached;
    }

    final byteData = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(
      byteData.buffer.asUint8List(),
      targetWidth: physicalWidth,
    );

    late final Uint8List bytes;
    try {
      final frame = await codec.getNextFrame();
      try {
        final resizedByteData = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        bytes = resizedByteData!.buffer.asUint8List();
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }

    _pinBytesCache[cacheKey] = bytes;
    return bytes;
  }

  Future<void> _warmupAllPinBuckets() async {
    for (var bucket = 0; bucket < _pinWidths.length; bucket++) {
      if (_isDisposed) return;
      await _ensureBucketCached(bucket);
    }
  }

  int _zoomBucketFor(double zoom) {
    if (zoom < 12.5) return 0;
    if (zoom < 14.5) return 1;
    if (zoom < 16.5) return 2;
    return 3;
  }

  int _zoomBucketWithHysteresis(double zoom, int currentBucket) {
    final isAndroidDebug =
        foundation.kDebugMode &&
        foundation.defaultTargetPlatform == TargetPlatform.android;

    switch (currentBucket) {
      case 0:
        return zoom >= 12.8 ? 1 : 0;
      case 1:
        if (zoom < 12.2) return 0;
        if (zoom >= 14.8) return 2;
        return 1;
      case 2:
        if (zoom < 14.2) return 1;
        if (zoom >= (isAndroidDebug ? 17.9 : 16.8)) return 3;
        return 2;
      case 3:
      default:
        return zoom < (isAndroidDebug ? 16.0 : 16.2) ? 2 : 3;
    }
  }

  bool get _isDynamicScalingSuspended => _dynamicScalingSuspendDepth > 0;

  void _emitUserCameraInteractionIfNeeded() {
    if (_isProgrammaticCameraMoveActive()) {
      return;
    }

    final now = DateTime.now();
    final last = _lastUserCameraInteractionEmitAt;
    if (last != null &&
        now.difference(last) < const Duration(milliseconds: 16)) {
      return;
    }
    _lastUserCameraInteractionEmitAt = now;
    widget.onUserCameraInteraction?.call();
  }

  bool _isProgrammaticCameraMoveActive() {
    final until = _suppressUserInteractionUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  void _suppressUserInteractionForProgrammaticMove({required bool animated}) {
    final now = DateTime.now();
    final duration = animated
        ? const Duration(milliseconds: 900)
        : const Duration(milliseconds: 260);
    _suppressUserInteractionUntil = now.add(duration);
  }

  bool _canApplyDynamicScalingNow() {
    if (!_dynamicPinBucketScalingEnabled) return false;
    if (_isDynamicScalingSuspended) return false;
    if (_lastRenderedMarkerCount > _dynamicScalingSafeMarkerCount) return false;
    return true;
  }

  void _scheduleZoomBucketApply(int bucket) {
    _pendingMarkerZoomBucket = bucket;
    _zoomBucketDebounceTimer?.cancel();
    _zoomBucketDebounceTimer = Timer(_zoomBucketDebounce, () {
      final targetBucket = _pendingMarkerZoomBucket;
      _pendingMarkerZoomBucket = null;
      if (targetBucket == null) return;
      if (!_canApplyDynamicScalingNow()) return;
      if (targetBucket == _activeMarkerZoomBucket) return;
      unawaited(_applyPinZoomBucket(targetBucket));
    });
  }

  Future<void> _runWithDynamicScalingLock(
    Future<void> Function() action,
  ) async {
    if (!_dynamicPinBucketScalingEnabled) {
      await action();
      return;
    }

    _dynamicScalingSuspendDepth += 1;
    _zoomBucketDebounceTimer?.cancel();
    _pendingMarkerZoomBucket = null;

    try {
      await action();
    } finally {
      Future<void>.delayed(_programmaticMoveScalingLock, () async {
        if (_isDisposed) return;
        if (_dynamicScalingSuspendDepth > 0) {
          _dynamicScalingSuspendDepth -= 1;
        }
        if (!_canApplyDynamicScalingNow()) return;
        final target = _zoomBucketWithHysteresis(
          _currentMapZoom,
          _activeMarkerZoomBucket,
        );
        if (target != _activeMarkerZoomBucket) {
          await _applyPinZoomBucket(target);
        }
      });
    }
  }

  void _handleZoomChanged(double zoom, {bool isFinished = false}) {
    final bool wasZoneMode = _isZoneModeActive;
    _currentMapZoom = zoom;
    final bool isZoneMode = _isZoneModeActive;
    if (wasZoneMode != isZoneMode) {
      // Defer work until camera idle — mid-gesture transitions would otherwise
      // be lost (zoom already updated, so idle wouldn't see the edge again).
      _pendingZoneModeIsActive = isZoneMode;
      if (foundation.kDebugMode)
        debugPrint(
          '[Heat🔀] zoneModeActive changed → $isZoneMode '
          'zoom=${zoom.toStringAsFixed(2)} threshold=$_zoneMaxZoom '
          'finished=$isFinished',
        );
    }

    if (isFinished && _pendingZoneModeIsActive != null) {
      final enteredZone = _pendingZoneModeIsActive!;
      _pendingZoneModeIsActive = null;
      _applyZoneModeTransition(enteredZone: enteredZone);
    }

    if (zoom < 14.9) {
      _collapseAllExpandedTightClusters();
    }

    // After a cluster-tap animation ends, force a full rebuild so clusters
    // are recomputed at the new zoom (bucket might not have changed).
    if (isFinished && _pendingClusterRebuild && mounted && !_isDisposed) {
      _pendingClusterRebuild = false;
      setState(() {});
    }

    // Keep Google hybrid/satellite zooming smooth: don't rebuild marker icons
    // while fingers are moving; apply bucket only when camera settles.
    if (_isGoogleRendererActive && !isFinished) {
      return;
    }

    if (!_canApplyDynamicScalingNow()) {
      return;
    }

    final nextBucket = _zoomBucketWithHysteresis(zoom, _activeMarkerZoomBucket);
    if (nextBucket == _activeMarkerZoomBucket) {
      return;
    }

    if (_isGoogleRendererActive) {
      // Google map has onCameraMove without finished flag, so apply via debounce.
      _scheduleZoomBucketApply(nextBucket);
      return;
    }

    if (!_isGoogleRendererActive) {
      _pendingMarkerZoomBucket = nextBucket;
      if (isFinished) {
        _scheduleZoomBucketApply(nextBucket);
      }
      return;
    }

    if (nextBucket != _activeMarkerZoomBucket) {
      _scheduleZoomBucketApply(nextBucket);
    }
  }

  /// Schedule a viewport-aware pin fetch with a 400ms debounce so we don't
  /// hammer the server while the user is actively panning/zooming.
  void _scheduleViewportFetch() {
    // In zone mode we show backend polygons, not individual pins.
    // Skip the pins fetch entirely — it's a large request that the PHP dev
    // server frequently drops, and the data is not used anyway.
    if (_isZoneModeActive) return;
    _viewportFetchDebounceTimer?.cancel();
    _viewportFetchDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      _dispatchViewportChanged();
    });
  }

  /// Coalesces multiple icon-completion callbacks into a single setState on
  /// the next frame. Call this instead of setState when only `_markerIconRevision`
  /// changes (lazy cluster icons, lazy pin-type icons).
  void _scheduleIconRevisionSetState() {
    if (_iconRevisionSetStatePending || _isDisposed) return;
    _iconRevisionSetStatePending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _iconRevisionSetStatePending = false;
      if (mounted && !_isDisposed) setState(() {});
    });
  }

  Future<void> _dispatchViewportChanged() async {
    if (_isDisposed || !mounted) return;
    try {
      if (!_isGoogleRendererActive) {
        final controller = _yandexController;
        if (controller == null) return;
        final region = await controller.getVisibleRegion();
        if (!mounted) return;
        final swLat = region.bottomLeft.latitude;
        final swLon = region.bottomLeft.longitude;
        final neLat = region.topRight.latitude;
        final neLon = region.topRight.longitude;
        _updateRendererBbox(
          swLat: swLat,
          swLon: swLon,
          neLat: neLat,
          neLon: neLon,
        );
        context.read<MapMarkersBloc>().add(
          MapMarkersViewportChanged(
            swLat: swLat,
            swLon: swLon,
            neLat: neLat,
            neLon: neLon,
            zoom: _currentMapZoom,
          ),
        );
      } else {
        final controller = _googleController;
        if (controller == null) return;
        final bounds = await controller.getVisibleRegion();
        if (!mounted) return;
        final swLat = bounds.southwest.latitude;
        final swLon = bounds.southwest.longitude;
        final neLat = bounds.northeast.latitude;
        final neLon = bounds.northeast.longitude;
        _updateRendererBbox(
          swLat: swLat,
          swLon: swLon,
          neLat: neLat,
          neLon: neLon,
        );
        context.read<MapMarkersBloc>().add(
          MapMarkersViewportChanged(
            swLat: swLat,
            swLon: swLon,
            neLat: neLat,
            neLon: neLon,
            zoom: _currentMapZoom,
          ),
        );
      }
    } catch (_) {
      // Silently ignore — map may be in transition
    }
  }

  /// Updates [_rendererBbox] with a margin so markers near the viewport edge
  /// are not culled prematurely (prevents pin pop-in during panning).
  ///
  /// Margin is 200% of the viewport span on each side (total bbox = 5× the
  /// visible viewport), which matches the generous estimate produced by
  /// [_updateRendererBboxFromCameraEstimate] (4.0× half-extents ≈ 5× span).
  /// Using a smaller margin (e.g. 50%) caused visible pins near the viewport
  /// edge to disappear on camera-idle when switching from the estimate to the
  /// precise SDK bounds.
  void _updateRendererBbox({
    required double swLat,
    required double swLon,
    required double neLat,
    required double neLon,
  }) {
    _rendererBbox = (swLat: swLat, swLon: swLon, neLat: neLat, neLon: neLon);
  }

  /// Estimates the renderer bbox from camera centre + zoom level when the
  /// precise async SDK bounds are not yet available (e.g. immediately after
  /// a programmatic camera move). Uses a conservative over-estimate so that
  /// pins near the edge are never culled too aggressively.
  void _updateRendererBboxFromCameraEstimate(Location center, double zoom) {
    // At zoom 10 a typical phone shows ≈ 0.60° lat × 1.0° lon.
    // Each additional zoom level halves both spans.
    // Multiply by 4.0 (up from 2.5) for an extra-generous lead on all sides
    // during fast panning — prevents pins from vanishing before the precise
    // SDK bounds arrive on the next onCameraIdle.
    final halfLat = (0.30 / math.pow(2.0, zoom - 10.0)) * 4.0;
    final halfLon = halfLat * 1.8;
    _rendererBbox = (
      swLat: center.latitude - halfLat,
      swLon: center.longitude - halfLon,
      neLat: center.latitude + halfLat,
      neLon: center.longitude + halfLon,
    );
  }

  Future<void> _applyPinZoomBucket(
    int bucket, {
    bool shouldSetState = true,
    bool force = false,
  }) async {
    if (_isApplyingMarkerBucket ||
        (!force && bucket == _activeMarkerZoomBucket)) {
      return;
    }

    _isApplyingMarkerBucket = true;
    try {
      await _ensureBucketCached(bucket);

      final resolvedIcons =
          _markerBytesByBucket[bucket] ?? const <String, Uint8List>{};
      final refreshedYandexBitmaps =
          _yandexIconsByBucket[bucket] ??
          const <String, yandex.BitmapDescriptor>{};
      final refreshedGoogleBitmaps =
          _googleIconsByBucket[bucket] ??
          const <String, google.BitmapDescriptor>{};

      if (!mounted || _isDisposed) return;

      if (shouldSetState) {
        setState(() {
          _activeMarkerZoomBucket = bucket;
          _markerIconRevision += 1;
          // addAll (without clear) overwrites matching keys with the new
          // bucket's sizes while keeping any types not yet loaded for this
          // bucket. Old icon objects remain in memory temporarily but that is
          // acceptable — there are at most 15 pin types × 4 buckets = 60
          // entries total. Clearing before addAll caused a one-frame window
          // where icons were null, triggering a full Yandex placemark rebuild.
          _markerIcons.addAll(resolvedIcons);
          _yandexMarkerIcons.addAll(refreshedYandexBitmaps);
          _googleMarkerIcons.addAll(refreshedGoogleBitmaps);
          // Do NOT clear _cachedGoogleCulledMarkers here: the cull result
          // (which markers are inside the viewport bbox) is unaffected by icon
          // size. The _markerIconRevision++ above already invalidates the
          // set-level signature, so the per-marker object cache will be rebuilt
          // on the next _buildGoogleMarkers call without an extra O(n) cull
          // pass over 8000+ cached markers.
          _cachedUserLocationMarkerHash = null;
        });
      } else {
        _activeMarkerZoomBucket = bucket;
        _markerIconRevision += 1;
        _markerIcons.addAll(resolvedIcons);
        _yandexMarkerIcons.addAll(refreshedYandexBitmaps);
        _googleMarkerIcons.addAll(refreshedGoogleBitmaps);
        _cachedUserLocationMarkerHash = null;
      }
    } catch (_) {
      // Ignore transient PNG decode errors.
    } finally {
      _isApplyingMarkerBucket = false;
    }
  }

  Future<void> _ensureBucketCached(int bucket) async {
    if (_markerBytesByBucket.containsKey(bucket) &&
        _googleIconsByBucket.containsKey(bucket) &&
        _yandexIconsByBucket.containsKey(bucket)) {
      return;
    }

    final width = _pinWidths[bucket];
    final bytesMap = <String, Uint8List>{};
    final googleMap = <String, google.BitmapDescriptor>{};
    final selectedGoogleMap = <String, google.BitmapDescriptor>{};
    final yandexMap = <String, yandex.BitmapDescriptor>{};

    for (final entry in _pinAssetByType.entries) {
      if (!_startupPinTypes.contains(entry.key)) {
        continue;
      }

      final bytes = await _loadResizedPngAsset(entry.value, targetWidth: width);
      final selectedWidth = (width * 1.6).round();
      final selectedBytes = await _loadResizedPngAsset(
        entry.value,
        targetWidth: selectedWidth,
      );
      bytesMap[entry.key] = bytes;
      googleMap[entry.key] = google.BitmapDescriptor.bytes(
        bytes,
        imagePixelRatio: _devicePixelRatio,
      );
      selectedGoogleMap[entry.key] = google.BitmapDescriptor.bytes(
        selectedBytes,
        imagePixelRatio: _devicePixelRatio,
      );
      yandexMap[entry.key] = yandex.BitmapDescriptor.fromBytes(bytes);
    }

    _markerBytesByBucket[bucket] = bytesMap;
    _googleIconsByBucket[bucket] = googleMap;
    _googleSelectedIconsByBucket[bucket] = selectedGoogleMap;
    _yandexIconsByBucket[bucket] = yandexMap;
  }

  Future<void> _ensureMarkerTypeAvailable({
    required int bucket,
    required String type,
  }) async {
    final assetPath = _pinAssetByType[type];
    if (assetPath == null) {
      return;
    }

    await _ensureBucketCached(bucket);

    final googleMap = _googleIconsByBucket[bucket];
    final yandexMap = _yandexIconsByBucket[bucket];
    final bytesMap = _markerBytesByBucket[bucket];
    if (googleMap == null || yandexMap == null || bytesMap == null) {
      return;
    }
    if (googleMap.containsKey(type) &&
        yandexMap.containsKey(type) &&
        bytesMap.containsKey(type)) {
      return;
    }

    final inFlight = _markerTypeBuildInFlightByBucket.putIfAbsent(
      bucket,
      () => <String>{},
    );
    if (inFlight.contains(type)) {
      return;
    }
    inFlight.add(type);

    try {
      final width = _pinWidths[bucket];
      final bytes = await _loadResizedPngAsset(assetPath, targetWidth: width);
      final selectedWidth = (width * 1.6).round();
      final selectedBytes = await _loadResizedPngAsset(
        assetPath,
        targetWidth: selectedWidth,
      );
      if (_isDisposed) {
        return;
      }

      bytesMap[type] = bytes;
      final googleIcon = google.BitmapDescriptor.bytes(
        bytes,
        imagePixelRatio: _devicePixelRatio,
      );
      final selectedGoogleIcon = google.BitmapDescriptor.bytes(
        selectedBytes,
        imagePixelRatio: _devicePixelRatio,
      );
      googleMap[type] = googleIcon;
      _googleSelectedIconsByBucket[bucket]?[type] = selectedGoogleIcon;
      yandexMap[type] = yandex.BitmapDescriptor.fromBytes(bytes);

      if (!mounted) {
        return;
      }

      // Обновляем активный набор, только если догружали текущий zoom-bucket.
      // Mutate the icon maps directly (no clear needed — addAll/index assignment
      // are atomic in Dart's single-threaded model) then schedule a batched
      // setState so that several consecutive lazy-type completions only cause
      // one rebuild instead of one per type.
      if (bucket == _activeMarkerZoomBucket) {
        _markerIcons[type] = bytes;
        _googleMarkerIcons[type] = googleIcon;
        _yandexMarkerIcons[type] = yandexMap[type]!;
        // Increment the per-type version so only markers of this type lose
        // their cached google.Marker object. Keeps _markerIconRevision for
        // Yandex placemark cache invalidation.
        _markerTypeIconVersion[type] = (_markerTypeIconVersion[type] ?? 0) + 1;
        _markerIconRevision += 1;
        _scheduleIconRevisionSetState();
      }
    } catch (_) {
      // Best-effort lazy load for uncommon marker types.
    } finally {
      inFlight.remove(type);
    }
  }

  void _enqueueLazyMarkerTypeLoad(String type) {
    if (_isDisposed) {
      return;
    }

    if (_pinAssetByType[type] == null || _googleMarkerIcons.containsKey(type)) {
      return;
    }

    _pendingLazyMarkerTypes.add(type);
    if (_isLazyMarkerTypeQueueRunning) {
      return;
    }

    unawaited(_drainLazyMarkerTypeQueue());
  }

  Future<void> _drainLazyMarkerTypeQueue() async {
    if (_isLazyMarkerTypeQueueRunning) {
      return;
    }

    _isLazyMarkerTypeQueueRunning = true;
    try {
      while (_pendingLazyMarkerTypes.isNotEmpty && !_isDisposed) {
        final type = _pendingLazyMarkerTypes.first;
        _pendingLazyMarkerTypes.remove(type);

        await _ensureMarkerTypeAvailable(
          bucket: _activeMarkerZoomBucket,
          type: type,
        );

        if (_isDisposed) {
          return;
        }

        await Future<void>.delayed(const Duration(milliseconds: 18));
      }
    } finally {
      _isLazyMarkerTypeQueueRunning = false;
      if (_pendingLazyMarkerTypes.isNotEmpty && !_isDisposed) {
        unawaited(_drainLazyMarkerTypeQueue());
      }
    }
  }

  double _yandexScaleForMainMarker(bool isSelected) {
    final logicalScale = isSelected ? 1.6 : 1.0;
    return logicalScale / _devicePixelRatio;
  }

  double _yandexScaleForExternalPoint(String type) {
    final logicalScale = type == 'job' ? 1.03 : 0.93;
    return logicalScale / _devicePixelRatio;
  }

  double _yandexScaleForRouteTarget() {
    return 1.08 / _devicePixelRatio;
  }

  @override
  void dispose() {
    _isDisposed = true;
    mapStartupAnimationGate.removeListener(_onRenderThrottleGateChanged);
    mapBackgroundThrottleGate.removeListener(_onRenderThrottleGateChanged);
    for (final timer in _tightClusterAnimationTimers.values) {
      timer.cancel();
    }
    _tightClusterAnimationTimers.clear();
    _zoomBucketDebounceTimer?.cancel();
    _viewportFetchDebounceTimer?.cancel();
    _iconsLoadWatchdogTimer?.cancel();
    _mapPreferenceService.removeListener(_onSchematicProviderChanged);
    GetIt.instance<AppSettingsService>().removeListener(
      _onSchematicProviderChanged,
    );
    _detectedRegionSubscription?.cancel();
    _livePulseTicker?.cancel();
    _googleController = null;
    _yandexController = null;
    _googleMarkerObjectCache.clear();
    _googleMarkerObjectCacheHash.clear();
    _cachedGoogleCulledMarkers = null;
    _cachedGoogleCulledSource = null;
    _cachedUserLocationMarker = null;
    _cachedUserLocationMarkerHash = null;
    _bypassGoogleMarkersNotifier.dispose();
    super.dispose();
  }

  google.BitmapDescriptor _googleFallbackCustomIcon({String? preferredType}) {
    if (preferredType != null) {
      final preferred = _googleMarkerIcons[preferredType];
      if (preferred != null) {
        return preferred;
      }
    }

    final primary = _googleMarkerIcons['job'];
    if (primary != null) {
      return primary;
    }

    return google.BitmapDescriptor.bytes(
      Uint8List.fromList(_transparentMarkerPng),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //                    PUBLIC API
  // ═══════════════════════════════════════════════════════════════

  /// Called from the map page when live markers appear or disappear.
  /// Manages the pulse animation ticker accordingly.
  void notifyLiveMarkersPresent(bool hasLive) {
    if (_isDisposed) return;
    if (hasLive && _livePulseTicker == null) {
      _livePulseTicker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted || _isDisposed) return;
        final changed = _advanceLiveAnimations();
        if (changed) setState(() {});
        // Auto-stop when nothing left to animate — restarts via pushLivePosition.
        if (_liveAnims.isEmpty &&
            _livePredicting.isEmpty &&
            _liveReturning.isEmpty) {
          _livePulseTicker?.cancel();
          _livePulseTicker = null;
        }
      });
    } else if (!hasLive) {
      _livePulseTicker?.cancel();
      _livePulseTicker = null;
    }
  }

  /// Called by map_page when a WebSocket live-location event arrives.
  /// Starts a smooth animation from the current rendered position to [lat]/[lng].
  void pushLivePosition(String key, double lat, double lng) {
    if (_isDisposed) return;
    final current = _liveRendered[key];
    if (current == null) {
      // First position for this marker – render immediately, no animation.
      _liveRendered[key] = (lat: lat, lng: lng);
      _liveReal[key] = (lat: lat, lng: lng);
    } else {
      // Real data arrived — cancel any prediction drift / return animation for this key.
      _livePredicting.remove(key);
      _liveReturning.remove(key);
      // Store confirmed real position (used to return if user stops).
      _liveReal[key] = (lat: lat, lng: lng);
      // Record velocity: displacement from current rendered to new target.
      _liveVelocity[key] = (dLat: lat - current.lat, dLng: lng - current.lng);
      _liveAnims[key] = (
        fromLat: current.lat,
        fromLng: current.lng,
        toLat: lat,
        toLng: lng,
        start: DateTime.now(),
      );
    }
    // Ensure the ticker is running (in case live markers are present but
    // notifyLiveMarkersPresent was not called yet for this session).
    if (_livePulseTicker == null && mounted) {
      _livePulseTicker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted || _isDisposed) return;
        final changed = _advanceLiveAnimations();
        if (changed) setState(() {});
        if (_liveAnims.isEmpty &&
            _livePredicting.isEmpty &&
            _liveReturning.isEmpty) {
          _livePulseTicker?.cancel();
          _livePulseTicker = null;
        }
      });
    }
  }

  /// Clears all live animation state for [key] (called when tracking is paused/stopped/expired).
  /// The marker will snap back to its DB position on next render.
  void clearLivePosition(String key) {
    if (_isDisposed) return;
    _liveRendered.remove(key);
    _liveReal.remove(key);
    _liveAnims.remove(key);
    _liveVelocity.remove(key);
    _livePredicting.remove(key);
    _liveReturning.remove(key);
    if (mounted) setState(() {});
  }

  /// Advances all active live-marker animations by one step.
  /// Returns true if any rendered position actually changed (caller should setState).
  bool _advanceLiveAnimations() {
    if (_liveAnims.isEmpty) return false;
    bool anyChanged = false;
    final now = DateTime.now();
    final completed = <String>[];
    // Prediction animations to start after the forEach (avoid concurrent modification).
    final predictStart =
        <
          String,
          ({double fromLat, double fromLng, double toLat, double toLng})
        >{};
    // Return animations to start after the forEach.
    final returnStart =
        <
          String,
          ({double fromLat, double fromLng, double toLat, double toLng})
        >{};

    _liveAnims.forEach((key, anim) {
      final elapsed = now.difference(anim.start).inMilliseconds;
      double t = elapsed / _liveMarkerAnimDuration.inMilliseconds;
      t = t.clamp(0.0, 1.0);
      // Ease-out curve: decelerate towards target (same for real + prediction + return)
      final curve = 1.0 - (1.0 - t) * (1.0 - t);
      final newPos = (
        lat: _lerpDouble(anim.fromLat, anim.toLat, curve),
        lng: _lerpDouble(anim.fromLng, anim.toLng, curve),
      );
      if (_liveRendered[key] != newPos) {
        _liveRendered[key] = newPos;
        anyChanged = true;
      }
      if (t >= 1.0) {
        completed.add(key);
        if (_liveReturning.contains(key)) {
          // Return animation finished — snap exactly to real position, done.
          final real = _liveReal[key];
          if (real != null && _liveRendered[key] != real) {
            _liveRendered[key] = real;
            anyChanged = true;
          }
        } else if (_livePredicting.contains(key)) {
          // Prediction drift finished — no new real update arrived — return to real position.
          final real = _liveReal[key];
          final cur = _liveRendered[key]!;
          if (real != null &&
              ((cur.lat - real.lat).abs() > 1e-9 ||
                  (cur.lng - real.lng).abs() > 1e-9)) {
            returnStart[key] = (
              fromLat: cur.lat,
              fromLng: cur.lng,
              toLat: real.lat,
              toLng: real.lng,
            );
          }
        } else {
          // Real animation completed — start prediction drift.
          final v = _liveVelocity[key];
          if (v != null && (v.dLat.abs() > 1e-8 || v.dLng.abs() > 1e-8)) {
            final cur = _liveRendered[key]!;
            // Drift 35% of the last displacement — subtle forward continuation.
            predictStart[key] = (
              fromLat: cur.lat,
              fromLng: cur.lng,
              toLat: cur.lat + v.dLat * 0.35,
              toLng: cur.lng + v.dLng * 0.35,
            );
          }
        }
      }
    });

    for (final key in completed) {
      _liveAnims.remove(key);
      _livePredicting.remove(key);
      _liveReturning.remove(key);
    }

    // Apply return animations (safe — forEach is done).
    returnStart.forEach((key, pos) {
      _liveReturning.add(key);
      _liveAnims[key] = (
        fromLat: pos.fromLat,
        fromLng: pos.fromLng,
        toLat: pos.toLat,
        toLng: pos.toLng,
        start: DateTime.now(),
      );
    });

    // Apply prediction starts (only if no return is queued).
    predictStart.forEach((key, pos) {
      if (!_liveReturning.contains(key)) {
        _livePredicting.add(key);
        _liveAnims[key] = (
          fromLat: pos.fromLat,
          fromLng: pos.fromLng,
          toLat: pos.toLat,
          toLng: pos.toLng,
          start: DateTime.now(),
        );
      }
    });

    final liveChanged =
        anyChanged || returnStart.isNotEmpty || predictStart.isNotEmpty;
    if (liveChanged) _liveRenderedVersion++;
    return liveChanged;
  }

  static double _lerpDouble(double a, double b, double t) => a + (b - a) * t;

  double get currentZoom => _currentMapZoom;

  Location? get currentCameraCenter => _cameraCenter;

  /// Переместить камеру к локации
  Future<void> moveToLocation(Location location, {double? zoom}) async {
    if (_isDisposed) return;

    final targetZoom = zoom ?? 15.0;

    _cameraCenter = location;
    _currentMapZoom = targetZoom;

    await _runWithDynamicScalingLock(() async {
      if (_isGoogleRendererActive) {
        await _moveGoogleCamera(location, targetZoom);
      } else {
        await _moveYandexCamera(location, targetZoom);
      }
    });
  }

  Future<void> setZoomKeepingCenter(
    double zoom, {
    Location? fallbackCenter,
  }) async {
    if (_isDisposed) return;
    final center = _cameraCenter ?? fallbackCenter;
    if (center == null) return;
    await moveToLocation(center, zoom: zoom);
  }

  Future<void> activateJourneyPerspective({
    required Location from,
    required Location to,
    double? headingDegrees,
    bool animated = true,
  }) async {
    if (_isDisposed) return;

    final heading =
        _normalizeHeadingDegrees(headingDegrees) ?? _bearingBetween(from, to);
    const minJourneyZoom = 20.6;
    final targetZoom = math.max(_currentMapZoom, minJourneyZoom);

    await _runWithDynamicScalingLock(() async {
      if (_isGoogleRendererActive) {
        await _moveGoogleCamera(
          from,
          targetZoom,
          animated: animated,
          tilt: 58.0,
          bearing: heading,
        );
      } else {
        await _moveYandexCamera(
          from,
          targetZoom,
          animated: animated,
          tilt: 48.0,
          azimuth: heading,
        );
      }
    });
  }

  Future<void> fitLocations(List<Location> locations) async {
    if (locations.isEmpty || _isDisposed) return;

    if (locations.length == 1) {
      await moveToLocation(locations.first, zoom: 16.0);
      return;
    }

    double minLat = locations.first.latitude;
    double maxLat = locations.first.latitude;
    double minLon = locations.first.longitude;
    double maxLon = locations.first.longitude;

    for (final location in locations) {
      if (location.latitude < minLat) minLat = location.latitude;
      if (location.latitude > maxLat) maxLat = location.latitude;
      if (location.longitude < minLon) minLon = location.longitude;
      if (location.longitude > maxLon) maxLon = location.longitude;
    }

    final latPadding = (maxLat - minLat).abs() * 0.20 + 0.0012;
    final lonPadding = (maxLon - minLon).abs() * 0.20 + 0.0012;

    minLat -= latPadding;
    maxLat += latPadding;
    minLon -= lonPadding;
    maxLon += lonPadding;

    await _runWithDynamicScalingLock(() async {
      if (_isGoogleRendererActive) {
        await _fitGoogleBounds(minLat, maxLat, minLon, maxLon);
      } else {
        await _fitYandexBounds(minLat, maxLat, minLon, maxLon);
      }
    });
  }

  void setExternalRouteTarget(Location? target) {
    if (_isDisposed) return;
    final changed =
        _externalRouteTarget?.latitude != target?.latitude ||
        _externalRouteTarget?.longitude != target?.longitude;
    if (mounted) {
      setState(() {
        _externalRouteTarget = target;
        if (target == null) {
          _externalRoutePoints = const [];
          _externalRouteCandidates = const <ExternalRouteCandidate>[];
          _selectedExternalRouteIndex = 0;
          _externalRouteKey = null;
        }
      });
    } else {
      _externalRouteTarget = target;
      if (target == null) {
        _externalRoutePoints = const [];
        _externalRouteCandidates = const <ExternalRouteCandidate>[];
        _selectedExternalRouteIndex = 0;
        _externalRouteKey = null;
      }
    }

    if (target == null) {
      widget.onExternalRouteCandidatesChanged?.call(
        const <ExternalRouteCandidate>[],
      );
    }

    if (changed) {
      final mapState = context.read<MapBloc>().state;
      _ensureExternalRouteLoaded(mapState);
    }
  }

  void setExternalRouteMode(ExternalRouteMode mode) {
    if (_isDisposed || _externalRouteMode == mode) {
      return;
    }

    if (mounted) {
      setState(() {
        _externalRouteMode = mode;
        _externalRoutePoints = const [];
        _externalRouteCandidates = const <ExternalRouteCandidate>[];
        _selectedExternalRouteIndex = 0;
        _externalRouteKey = null;
      });
    } else {
      _externalRouteMode = mode;
      _externalRoutePoints = const [];
      _externalRouteCandidates = const <ExternalRouteCandidate>[];
      _selectedExternalRouteIndex = 0;
      _externalRouteKey = null;
    }

    widget.onExternalRouteCandidatesChanged?.call(
      const <ExternalRouteCandidate>[],
    );

    _ensureExternalRouteLoaded(context.read<MapBloc>().state);
  }

  void setSelectedExternalRouteIndex(int index) {
    if (_isDisposed || index < 0 || index >= _externalRouteCandidates.length) {
      return;
    }
    if (_selectedExternalRouteIndex == index) {
      return;
    }

    if (mounted) {
      setState(() {
        _selectedExternalRouteIndex = index;
        _externalRoutePoints = _externalRouteCandidates[index].points;
      });
    } else {
      _selectedExternalRouteIndex = index;
      _externalRoutePoints = _externalRouteCandidates[index].points;
    }
  }

  Future<void> _ensureExternalRouteLoaded(MapState mapState) async {
    final target = _externalRouteTarget;
    final from = mapState.currentLocation;

    if (target == null || from == null || !mapState.hasLocation) {
      if (_externalRoutePoints.isNotEmpty && mounted) {
        setState(() {
          _externalRoutePoints = const [];
          _externalRouteCandidates = const <ExternalRouteCandidate>[];
          _selectedExternalRouteIndex = 0;
          _externalRouteKey = null;
        });
      }
      widget.onExternalRouteCandidatesChanged?.call(
        const <ExternalRouteCandidate>[],
      );
      return;
    }

    final routeKey =
        '${_externalRouteMode.name}:${from.latitude.toStringAsFixed(5)},${from.longitude.toStringAsFixed(5)}->${target.latitude.toStringAsFixed(5)},${target.longitude.toStringAsFixed(5)}';

    if (_externalRouteKey == routeKey || _isExternalRouteLoading) {
      return;
    }

    final now = DateTime.now();
    if (_lastExternalRouteAttemptAt != null &&
        now.difference(_lastExternalRouteAttemptAt!) <
            const Duration(seconds: 4)) {
      return;
    }
    _lastExternalRouteAttemptAt = now;

    _isExternalRouteLoading = true;
    try {
      final candidates = await _fetchExternalRoadRouteCandidates(
        from: from,
        to: target,
      );
      if (!mounted || _isDisposed) return;
      final resolvedCandidates = candidates.isNotEmpty
          ? candidates
          : <ExternalRouteCandidate>[
              ExternalRouteCandidate(
                points: <Location>[from, target],
                source: 'fallback',
                distanceLabel: _formatDistanceLabel(
                  _estimateDistanceMeters(<Location>[from, target]),
                ),
                durationLabel: _estimateDurationLabel(
                  _estimateDistanceMeters(<Location>[from, target]),
                  _externalRouteMode,
                ),
              ),
            ];
      final selectedPoints = resolvedCandidates.first.points;
      final isFallbackDirectLine = _isDirectFallbackLine(
        selectedPoints,
        from,
        target,
      );
      setState(() {
        _externalRouteCandidates = List<ExternalRouteCandidate>.unmodifiable(
          resolvedCandidates,
        );
        _selectedExternalRouteIndex = 0;
        _externalRoutePoints = selectedPoints.length >= 2
            ? selectedPoints
            : <Location>[from, target];
        _externalRouteKey = isFallbackDirectLine ? null : routeKey;
      });
      widget.onExternalRouteCandidatesChanged?.call(_externalRouteCandidates);
    } catch (_) {
      if (!mounted || _isDisposed) return;
      final fallback = ExternalRouteCandidate(
        points: <Location>[from, target],
        source: 'fallback',
        distanceLabel: _formatDistanceLabel(
          _estimateDistanceMeters(<Location>[from, target]),
        ),
        durationLabel: _estimateDurationLabel(
          _estimateDistanceMeters(<Location>[from, target]),
          _externalRouteMode,
        ),
      );
      setState(() {
        _externalRoutePoints = <Location>[from, target];
        _externalRouteCandidates = <ExternalRouteCandidate>[fallback];
        _selectedExternalRouteIndex = 0;
        _externalRouteKey = null;
      });
      widget.onExternalRouteCandidatesChanged?.call(_externalRouteCandidates);
    } finally {
      _isExternalRouteLoading = false;
    }
  }

  bool _isDirectFallbackLine(
    List<Location> points,
    Location from,
    Location to,
  ) {
    if (points.length != 2) return false;
    const epsilon = 0.00001;
    final start = points.first;
    final end = points.last;

    final startIsFrom =
        (start.latitude - from.latitude).abs() < epsilon &&
        (start.longitude - from.longitude).abs() < epsilon;
    final endIsTo =
        (end.latitude - to.latitude).abs() < epsilon &&
        (end.longitude - to.longitude).abs() < epsilon;

    return startIsFrom && endIsTo;
  }

  void _scheduleExternalRouteLoadIfNeeded(MapState mapState) {
    final target = _externalRouteTarget;
    if (target == null || !mapState.hasLocation) return;
    if (_externalRouteKey != null || _isExternalRouteLoading) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isDisposed) return;
      _ensureExternalRouteLoaded(mapState);
    });
  }

  Future<List<ExternalRouteCandidate>> _fetchExternalRoadRouteCandidates({
    required Location from,
    required Location to,
  }) async {
    if (_externalRouteMode == ExternalRouteMode.driving &&
        _selectedRegion == MapRegion.postSoviet) {
      final yandexRoutes = await _fetchYandexDrivingRouteCandidates(
        from: from,
        to: to,
      );
      if (yandexRoutes.isNotEmpty) {
        return yandexRoutes;
      }
    }

    final googleRoutes = await _fetchGoogleDirectionsRouteCandidates(
      from: from,
      to: to,
      mode: _externalRouteMode,
    );
    if (googleRoutes.isNotEmpty) {
      return googleRoutes;
    }

    if (_externalRouteMode == ExternalRouteMode.transit) {
      final directDistance = _estimateDistanceMeters(<Location>[from, to]);
      return <ExternalRouteCandidate>[
        ExternalRouteCandidate(
          points: <Location>[from, to],
          source: 'fallback',
          distanceLabel: _formatDistanceLabel(directDistance),
          durationLabel: _estimateDurationLabel(
            directDistance,
            _externalRouteMode,
          ),
        ),
      ];
    }

    final osrmRoutes = await _fetchOsrmRouteCandidates(
      from: from,
      to: to,
      mode: _externalRouteMode,
    );
    if (osrmRoutes.isNotEmpty) {
      return osrmRoutes;
    }

    final directDistance = _estimateDistanceMeters(<Location>[from, to]);
    return <ExternalRouteCandidate>[
      ExternalRouteCandidate(
        points: <Location>[from, to],
        source: 'fallback',
        distanceLabel: _formatDistanceLabel(directDistance),
        durationLabel: _estimateDurationLabel(
          directDistance,
          _externalRouteMode,
        ),
      ),
    ];
  }

  Future<List<ExternalRouteCandidate>> _fetchYandexDrivingRouteCandidates({
    required Location from,
    required Location to,
  }) async {
    yandex.DrivingSession? session;
    try {
      final request = await yandex.YandexDriving.requestRoutes(
        points: [
          yandex.RequestPoint(
            point: yandex.Point(
              latitude: from.latitude,
              longitude: from.longitude,
            ),
            requestPointType: yandex.RequestPointType.wayPoint,
          ),
          yandex.RequestPoint(
            point: yandex.Point(latitude: to.latitude, longitude: to.longitude),
            requestPointType: yandex.RequestPointType.wayPoint,
          ),
        ],
        drivingOptions: yandex.DrivingOptions(
          routesCount: 3,
          departureTime: DateTime.now().toUtc(),
        ),
      );

      session = request.$1;
      final result = await request.$2.timeout(const Duration(seconds: 9));
      final routes = result.routes;
      if (routes == null || routes.isEmpty)
        return const <ExternalRouteCandidate>[];

      final candidates = <ExternalRouteCandidate>[];
      for (final route in routes.take(3)) {
        final points = route.geometry.points
            .map((p) => Location(latitude: p.latitude, longitude: p.longitude))
            .toList(growable: false);
        final optimized = _optimizeRouteLocations(points, maxPoints: 1400);
        if (optimized.length < 2) {
          continue;
        }
        final distance = _estimateDistanceMeters(optimized);
        candidates.add(
          ExternalRouteCandidate(
            points: optimized,
            source: 'yandex',
            distanceLabel: _formatDistanceLabel(distance),
            durationLabel: _estimateDurationLabel(distance, _externalRouteMode),
          ),
        );
      }

      return candidates;
    } catch (_) {
      return const <ExternalRouteCandidate>[];
    } finally {
      if (session != null) {
        try {
          await session.close();
        } catch (_) {}
      }
    }
  }

  Future<List<ExternalRouteCandidate>> _fetchGoogleDirectionsRouteCandidates({
    required Location from,
    required Location to,
    required ExternalRouteMode mode,
  }) async {
    final googleMode = switch (mode) {
      ExternalRouteMode.driving => 'driving',
      ExternalRouteMode.walking => 'walking',
      ExternalRouteMode.transit => 'transit',
    };

    final queryParameters = <String, dynamic>{
      'origin': '${from.latitude},${from.longitude}',
      'destination': '${to.latitude},${to.longitude}',
      'mode': googleMode,
      'key': ApiConstants.googleMapsApiKey,
      'alternatives': 'true',
    };

    if (mode == ExternalRouteMode.driving) {
      queryParameters['departure_time'] = 'now';
      queryParameters['traffic_model'] = 'best_guess';
    }

    try {
      final response = await _routingDio.get<Map<String, dynamic>>(
        'https://maps.googleapis.com/maps/api/directions/json',
        queryParameters: queryParameters,
      );

      final data = response.data;
      if (data == null) return const <ExternalRouteCandidate>[];
      final routes = data['routes'];
      if (routes is! List || routes.isEmpty) {
        return const <ExternalRouteCandidate>[];
      }

      final candidates = <ExternalRouteCandidate>[];
      for (final route in routes.take(3)) {
        if (route is! Map<String, dynamic>) {
          continue;
        }
        final detailed = _decodeGoogleDetailedRoute(route);
        List<Location> routePoints = detailed;
        if (routePoints.length < 2) {
          final overview = route['overview_polyline'];
          if (overview is! Map<String, dynamic>) {
            continue;
          }
          final encoded = overview['points'];
          if (encoded is! String || encoded.isEmpty) {
            continue;
          }
          routePoints = _decodeGooglePolyline(encoded);
        }

        final optimized = _optimizeRouteLocations(routePoints, maxPoints: 1400);
        if (optimized.length < 2) {
          continue;
        }

        String? distanceLabel;
        String? durationLabel;
        final legs = route['legs'];
        if (legs is List && legs.isNotEmpty) {
          final leg = legs.first;
          if (leg is Map<String, dynamic>) {
            final distance = leg['distance'];
            if (distance is Map<String, dynamic>) {
              distanceLabel = distance['text'] as String?;
            }

            if (mode == ExternalRouteMode.driving) {
              final durationInTraffic = leg['duration_in_traffic'];
              if (durationInTraffic is Map<String, dynamic>) {
                durationLabel = durationInTraffic['text'] as String?;
              }
            }
            durationLabel ??=
                (leg['duration'] as Map<String, dynamic>?)?['text'] as String?;
          }
        }

        final fallbackDistance = _estimateDistanceMeters(optimized);
        candidates.add(
          ExternalRouteCandidate(
            points: optimized,
            source: 'google',
            distanceLabel:
                distanceLabel ?? _formatDistanceLabel(fallbackDistance),
            durationLabel:
                durationLabel ?? _estimateDurationLabel(fallbackDistance, mode),
          ),
        );
      }

      return candidates;
    } catch (_) {
      return const <ExternalRouteCandidate>[];
    }
  }

  Future<List<ExternalRouteCandidate>> _fetchOsrmRouteCandidates({
    required Location from,
    required Location to,
    required ExternalRouteMode mode,
  }) async {
    final profile = switch (mode) {
      ExternalRouteMode.driving => 'driving',
      ExternalRouteMode.walking => 'walking',
      ExternalRouteMode.transit => 'driving',
    };

    final response = await _routingDio.get<Map<String, dynamic>>(
      'https://router.project-osrm.org/route/v1/$profile/${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
      queryParameters: {
        'overview': 'full',
        'geometries': 'geojson',
        'alternatives': 'true',
      },
    );

    final data = response.data;
    if (data == null) return const <ExternalRouteCandidate>[];
    final routes = data['routes'];
    if (routes is! List || routes.isEmpty) {
      return const <ExternalRouteCandidate>[];
    }

    final candidates = <ExternalRouteCandidate>[];
    for (final route in routes.take(3)) {
      if (route is! Map<String, dynamic>) {
        continue;
      }

      final geometry = route['geometry'];
      if (geometry is! Map<String, dynamic>) {
        continue;
      }
      final coordinates = geometry['coordinates'];
      if (coordinates is! List) {
        continue;
      }

      final points = <Location>[];
      for (final coordinate in coordinates) {
        if (coordinate is! List || coordinate.length < 2) {
          continue;
        }
        final lon = (coordinate[0] as num?)?.toDouble();
        final lat = (coordinate[1] as num?)?.toDouble();
        if (lat == null || lon == null) {
          continue;
        }
        points.add(Location(latitude: lat, longitude: lon));
      }

      final optimized = _optimizeRouteLocations(points, maxPoints: 1400);
      if (optimized.length < 2) {
        continue;
      }

      final distanceMeters =
          (route['distance'] as num?)?.toDouble() ??
          _estimateDistanceMeters(optimized);
      final durationSeconds = (route['duration'] as num?)?.toDouble();

      candidates.add(
        ExternalRouteCandidate(
          points: optimized,
          source: 'osrm',
          distanceLabel: _formatDistanceLabel(distanceMeters),
          durationLabel: durationSeconds != null
              ? _formatDurationLabel(Duration(seconds: durationSeconds.round()))
              : _estimateDurationLabel(distanceMeters, mode),
        ),
      );
    }

    return candidates;
  }

  double _estimateDistanceMeters(List<Location> points) {
    if (points.length < 2) {
      return 0;
    }

    double total = 0;
    for (int i = 1; i < points.length; i++) {
      total += points[i - 1].distanceTo(points[i]) * 1000;
    }
    return total;
  }

  String _formatDistanceLabel(double meters) {
    if (meters < 950) {
      return '${meters.round()} m';
    }
    final km = meters / 1000;
    final precision = km < 10 ? 1 : 0;
    return '${km.toStringAsFixed(precision)} km';
  }

  String _estimateDurationLabel(double meters, ExternalRouteMode mode) {
    final speedKmh = switch (mode) {
      ExternalRouteMode.driving => 42.0,
      ExternalRouteMode.walking => 5.0,
      ExternalRouteMode.transit => 24.0,
    };
    final hours = (meters / 1000) / speedKmh;
    final duration = Duration(minutes: (hours * 60).round().clamp(1, 24 * 60));
    return _formatDurationLabel(duration);
  }

  String _formatDurationLabel(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);

    if (hours <= 0) {
      return '${duration.inMinutes} min';
    }
    if (minutes == 0) {
      return '$hours h';
    }
    return '$hours h $minutes min';
  }

  List<Location> _decodeGooglePolyline(String encoded) {
    final points = <Location>[];
    int index = 0;
    int lat = 0;
    int lon = 0;

    while (index < encoded.length) {
      int shift = 0;
      int result = 0;
      int byte;

      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);

      final dLat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dLat;

      shift = 0;
      result = 0;

      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);

      final dLon = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lon += dLon;

      points.add(Location(latitude: lat / 1e5, longitude: lon / 1e5));
    }

    return points;
  }

  double _bearingBetween(Location from, Location to) {
    final fromLat = from.latitude * math.pi / 180.0;
    final toLat = to.latitude * math.pi / 180.0;
    final deltaLon = (to.longitude - from.longitude) * math.pi / 180.0;

    final y = math.sin(deltaLon) * math.cos(toLat);
    final x =
        math.cos(fromLat) * math.sin(toLat) -
        math.sin(fromLat) * math.cos(toLat) * math.cos(deltaLon);
    final angle = math.atan2(y, x) * 180.0 / math.pi;
    return (angle + 360.0) % 360.0;
  }

  double? _normalizeHeadingDegrees(double? heading) {
    if (heading == null || heading.isNaN || !heading.isFinite) {
      return null;
    }

    final normalized = heading % 360.0;
    return normalized < 0 ? normalized + 360.0 : normalized;
  }

  bool _isSameLocation(Location a, Location b, {double epsilon = 0.000001}) {
    return (a.latitude - b.latitude).abs() < epsilon &&
        (a.longitude - b.longitude).abs() < epsilon;
  }

  List<Location> _decodeGoogleDetailedRoute(Map<String, dynamic> route) {
    final legs = route['legs'];
    if (legs is! List || legs.isEmpty) {
      return const <Location>[];
    }

    final points = <Location>[];
    for (final leg in legs) {
      if (leg is! Map<String, dynamic>) {
        continue;
      }

      final steps = leg['steps'];
      if (steps is! List || steps.isEmpty) {
        continue;
      }

      for (final step in steps) {
        if (step is! Map<String, dynamic>) {
          continue;
        }

        final polyline = step['polyline'];
        if (polyline is! Map<String, dynamic>) {
          continue;
        }

        final encoded = polyline['points'];
        if (encoded is! String || encoded.isEmpty) {
          continue;
        }

        final decodedStep = _decodeGooglePolyline(encoded);
        if (decodedStep.isEmpty) {
          continue;
        }

        if (points.isNotEmpty &&
            _isSameLocation(points.last, decodedStep.first)) {
          points.addAll(decodedStep.skip(1));
        } else {
          points.addAll(decodedStep);
        }
      }
    }

    return points;
  }

  List<Location> _optimizeRouteLocations(
    List<Location> input, {
    int maxPoints = 240,
  }) {
    if (input.length <= maxPoints || maxPoints < 2) {
      return input;
    }

    final output = <Location>[];
    final ratio = (input.length - 1) / (maxPoints - 1);
    for (int i = 0; i < maxPoints; i++) {
      final index = (i * ratio).round().clamp(0, input.length - 1);
      final point = input[index];
      if (output.isEmpty || output.last != point) {
        output.add(point);
      }
    }

    if (output.isEmpty || output.last != input.last) {
      output.add(input.last);
    }

    return output;
  }

  /// Вписать маркеры в видимую область
  Future<void> fitMarkers(List<MapMarker> markers) async {
    if (markers.isEmpty || _isDisposed) return;

    final markersToFit = markers.take(3).toList();

    if (markersToFit.length == 1) {
      await moveToLocation(markersToFit[0].location, zoom: 16.0);
      return;
    }

    // Находим границы
    double minLat = markersToFit[0].latitude;
    double maxLat = markersToFit[0].latitude;
    double minLon = markersToFit[0].longitude;
    double maxLon = markersToFit[0].longitude;

    for (var marker in markersToFit) {
      if (marker.latitude < minLat) minLat = marker.latitude;
      if (marker.latitude > maxLat) maxLat = marker.latitude;
      if (marker.longitude < minLon) minLon = marker.longitude;
      if (marker.longitude > maxLon) maxLon = marker.longitude;
    }

    // Добавляем padding
    final latPadding = (maxLat - minLat) * 0.15;
    final lonPadding = (maxLon - minLon) * 0.15;

    minLat -= latPadding;
    maxLat += latPadding;
    minLon -= lonPadding;
    maxLon += lonPadding;

    await _runWithDynamicScalingLock(() async {
      if (_isGoogleRendererActive) {
        await _fitGoogleBounds(minLat, maxLat, minLon, maxLon);
      } else {
        await _fitYandexBounds(minLat, maxLat, minLon, maxLon);
      }
    });
  }

  // ═══════════════════════════════════════════════════════════════
  //                    GOOGLE MAPS METHODS
  // ═══════════════════════════════════════════════════════════════

  Future<void> _moveGoogleCamera(
    Location location,
    double zoom, {
    bool animated = true,
    double tilt = 0.0,
    double bearing = 0.0,
  }) async {
    if (_googleController == null) return;

    try {
      _suppressUserInteractionForProgrammaticMove(animated: animated);
      final update = google.CameraUpdate.newCameraPosition(
        google.CameraPosition(
          target: google.LatLng(location.latitude, location.longitude),
          zoom: zoom,
          tilt: tilt,
          bearing: bearing,
        ),
      );

      if (animated) {
        await _googleController!.animateCamera(update);
      } else {
        await _googleController!.moveCamera(update);
      }
    } catch (e) {
      debugPrint('Error moving Google camera: $e');
    }
  }

  Future<void> _fitGoogleBounds(
    double minLat,
    double maxLat,
    double minLon,
    double maxLon,
  ) async {
    if (_googleController == null) return;

    final bounds = google.LatLngBounds(
      southwest: google.LatLng(minLat, minLon),
      northeast: google.LatLng(maxLat, maxLon),
    );

    try {
      await _googleController!.animateCamera(
        google.CameraUpdate.newLatLngBounds(bounds, 50),
      );
    } catch (e) {
      debugPrint('Error fitting Google bounds: $e');
    }
  }

  Future<void> _restoreCameraAfterMapCreated({
    required bool googleEngine,
    required MapState mapState,
    required MapMarkersState markersState,
  }) async {
    final savedCenter = _cameraCenter;
    final savedZoom = _currentMapZoom;

    // When switching map engines, restore the exact camera first to avoid
    // visible jump caused by automatic fit-to-markers.
    if (savedCenter != null) {
      if (_isDisposed) return;
      if (googleEngine) {
        await _moveGoogleCamera(savedCenter, savedZoom, animated: false);
      } else {
        await _moveYandexCamera(savedCenter, savedZoom, animated: false);
      }
      _scheduleViewportFetch();
      return;
    }

    // First render fallback behavior.
    if (widget.externalPoints.isNotEmpty) {
      await Future.delayed(const Duration(milliseconds: 420));
      if (!_isDisposed) {
        await fitLocations(
          widget.externalPoints
              .map((item) => item.location)
              .toList(growable: false),
        );
      }
      _scheduleViewportFetch();
      return;
    }

    if (foundation.kDebugMode &&
        (mapState.hasLocation || markersState.markers.isNotEmpty)) {
      debugPrint(
        'MapContainer: using stable fallback camera on first render; waiting for fresh location bootstrap',
      );
    }

    // Avoid trusting cached location or fitting unknown marker sets on first
    // render (can jump far away, e.g. to ocean). Keep a stable city view and
    // let MapPage apply fresh location-driven framing.
    const fallbackCity = Location(latitude: 41.2995, longitude: 69.2401);
    if (_isDisposed) return;
    if (googleEngine) {
      await _moveGoogleCamera(fallbackCity, 11.8, animated: false);
    } else {
      await _moveYandexCamera(fallbackCity, 11.8, animated: false);
    }
    _scheduleViewportFetch();
  }

  Set<google.Marker> _buildGoogleMarkers(
    MapMarkersState markersState,
    MapState mapState, {
    List<MapMarker>? precomputedCulled,
    List<Object>? precomputedClusters,
  }) {
    final effectiveSelectedMarker = _resolveEffectiveSelectedMarker(
      markersState,
    );

    final culledMarkers =
        precomputedCulled ??
        _getCulledMarkersForGoogle(
          markersState.displayMarkers,
          effectiveSelectedMarker,
        );

    final signature = _googleMarkersBuildSignature(
      culledMarkers,
      mapState,
      effectiveSelectedMarker,
    );
    final cachedSignature = _cachedGoogleMarkersSignature;
    if (cachedSignature != null && cachedSignature == signature) {
      return _cachedGoogleMarkers;
    }

    final markers = <google.Marker>{};
    final clusteredObjects =
        precomputedClusters ??
        _clusterMarkersForRenderer(culledMarkers, effectiveSelectedMarker);
    _lastRenderedMarkerCount = clusteredObjects.length;

    // User location marker — cached to avoid BitmapFactory re-decode on
    // every GPS update.  A new native Marker is only sent when position,
    // icon identity, heading or journey-mode actually changes.
    if (mapState.hasLocation && _googleUserLocationIcon != null) {
      final heading =
          _normalizeHeadingDegrees(widget.journeyHeadingDegrees) ?? 0.0;
      final useJourneyArrow =
          widget.isJourneyModeActive && _googleUserHeadingArrowIcon != null;
      final lat = mapState.currentLocation!.latitude;
      final lng = mapState.currentLocation!.longitude;
      final ulHash = Object.hash(
        (lat * 1e6).round(),
        (lng * 1e6).round(),
        useJourneyArrow,
        useJourneyArrow ? (heading * 10).round() : 0,
      );
      if (_cachedUserLocationMarkerHash != ulHash ||
          _cachedUserLocationMarker == null) {
        _cachedUserLocationMarker = google.Marker(
          markerId: const google.MarkerId('user_location'),
          position: google.LatLng(lat, lng),
          icon: useJourneyArrow
              ? _googleUserHeadingArrowIcon!
              : _googleUserLocationIcon!,
          anchor: const Offset(0.5, 0.5),
          flat: useJourneyArrow,
          rotation: useJourneyArrow ? heading : 0.0,
          zIndexInt: 2000,
        );
        _cachedUserLocationMarkerHash = ulHash;
      }
      markers.add(_cachedUserLocationMarker!);
    }

    if (!widget.externalPointsOnly && !_isZoneModeActive) {
      // App markers
      for (final item in clusteredObjects) {
        if (item is MapMarker) {
          final marker = item;
          final isSelected =
              effectiveSelectedMarker?.id == marker.id &&
              effectiveSelectedMarker?.type == marker.type;
          if (_googleMarkerIcons[marker.pinAssetKey] == null) {
            _enqueueLazyMarkerTypeLoad(marker.pinAssetKey);
          }

          final selectedIcon =
              _googleSelectedIconsByBucket[_activeMarkerZoomBucket]?[marker
                  .pinAssetKey];
          final icon = isSelected
              ? (selectedIcon ?? _googleMarkerIcons[marker.pinAssetKey])
              : _googleMarkerIcons[marker.pinAssetKey];

          final liveKey = '${marker.type.value}_${marker.id}';
          final livePos = _liveRendered[liveKey];
          final isLiveActive =
              marker.locationType == 'live' && !marker.liveIsPaused;
          final effectiveLat = (isLiveActive && livePos != null)
              ? livePos.lat
              : marker.latitude;
          final effectiveLng = (isLiveActive && livePos != null)
              ? livePos.lng
              : marker.longitude;

          final markerKey = 'marker_${marker.pinAssetKey}_${marker.id}';
          final zIndex = isSelected ? 360 : 300;
          // iconKey encodes bucket + type + selected + per-type version so the
          // cache misses only for the specific type that reloaded, not all types.
          final typeVer = _markerTypeIconVersion[marker.pinAssetKey] ?? 0;
          final iconKey =
              '${_activeMarkerZoomBucket}_${marker.pinAssetKey}_${isSelected ? 1 : 0}_$typeVer';
          final mHash = _markerObjectHash(
            lat: effectiveLat,
            lng: effectiveLng,
            iconKey: iconKey,
            isSelected: isSelected,
            zIndex: zIndex,
          );

          markers.add(
            _getOrCreateGoogleMarker(
              key: markerKey,
              hash: mHash,
              create: () => google.Marker(
                markerId: google.MarkerId(markerKey),
                position: google.LatLng(effectiveLat, effectiveLng),
                icon:
                    icon ??
                    _googleFallbackCustomIcon(
                      preferredType: marker.pinAssetKey,
                    ),
                anchor: const Offset(0.5, 1.0),
                zIndexInt: isSelected ? 360 : 300,
                onTap: () {
                  debugPrint(
                    '🔵 Google Marker tapped: ${marker.id} - ${marker.title}',
                  );
                  context.read<MapMarkersBloc>().add(
                    MapMarkerSelected(marker.id, markerType: marker.type),
                  );
                  widget.onMarkerTap?.call(marker);
                },
              ),
            ),
          );
          continue;
        }

        if (item is _MapCluster) {
          final bucket = _clusterIconKey(item.count);
          final icon = _googleClusterIcons[bucket];
          if (icon == null) {
            unawaited(_ensureClusterIconAvailable(bucket));
          }
          final isTightCluster = item.id.startsWith('tight_');
          final clusterKey = 'cluster_${item.id}_${_activeMarkerZoomBucket}';
          final cHash = _markerObjectHash(
            lat: item.latitude,
            lng: item.longitude,
            iconKey: 'cluster_$bucket',
            isSelected: false,
            zIndex: 260,
          );

          markers.add(
            _getOrCreateGoogleMarker(
              key: clusterKey,
              hash: cHash,
              create: () => google.Marker(
                markerId: google.MarkerId(clusterKey),
                position: google.LatLng(item.latitude, item.longitude),
                icon: icon ?? _googleFallbackCustomIcon(preferredType: 'job'),
                anchor: const Offset(0.5, 0.5),
                zIndexInt: 260,
                onTap: () {
                  unawaited(
                    _focusClusterOnMap(item, tightExpandable: isTightCluster),
                  );
                },
              ),
            ),
          );
        }
      }
    }

    for (final point in widget.externalPoints) {
      final externalMarker = _mapMarkerFromExternalPoint(point);
      final isExternalSelected =
          widget.selectedMarkerId != null &&
          widget.selectedMarkerId == _externalMarkerNumericId(point.id);
      final selectedIcon =
          _googleSelectedIconsByBucket[_activeMarkerZoomBucket]?[point.type];
      final normalIcon = _googleExternalPointIcon(point.type);
      markers.add(
        google.Marker(
          markerId: google.MarkerId('external_${point.id}'),
          position: google.LatLng(
            point.location.latitude,
            point.location.longitude,
          ),
          icon: isExternalSelected ? (selectedIcon ?? normalIcon) : normalIcon,
          anchor: const Offset(0.5, 1.0),
          zIndexInt: isExternalSelected
              ? 360
              : (point.isCurrent ? 280 : (point.type == 'job' ? 220 : 200)),
          onTap: () {
            widget.onMarkerTap?.call(externalMarker);
          },
        ),
      );

      if (point.isCurrent && _googleCurrentListingLabelIcon != null) {
        const latOffset = 0.00034;
        markers.add(
          google.Marker(
            markerId: google.MarkerId('external_label_${point.id}'),
            position: google.LatLng(
              point.location.latitude + latOffset,
              point.location.longitude,
            ),
            icon: _googleCurrentListingLabelIcon!,
            anchor: const Offset(0.5, 1.0),
            zIndexInt: 290,
            consumeTapEvents: false,
          ),
        );
      }
    }

    final target = _externalRouteTarget;
    if (target != null) {
      markers.add(
        google.Marker(
          markerId: const google.MarkerId('external_route_target'),
          position: google.LatLng(target.latitude, target.longitude),
          icon: _googleFallbackCustomIcon(preferredType: 'proposal'),
          anchor: const Offset(0.5, 1.0),
          zIndexInt: 120,
        ),
      );
    }

    _cachedGoogleMarkersSignature = signature;
    _cachedGoogleMarkers = markers;

    // Evict stale entries from the per-marker object cache to prevent
    // unbounded growth when markers leave the viewport.
    if (_googleMarkerObjectCache.isNotEmpty) {
      final currentKeys = markers.map((m) => m.markerId.value).toSet();
      _googleMarkerObjectCache.removeWhere((k, _) => !currentKeys.contains(k));
      _googleMarkerObjectCacheHash.removeWhere(
        (k, _) => !currentKeys.contains(k),
      );
    }

    return markers;
  }

  int _googleMarkersBuildSignature(
    List<MapMarker> culledMarkers,
    MapState mapState,
    MapMarker? selectedMarker,
  ) {
    var hash = Object.hash(
      _markerIconRevision,
      _activeMarkerZoomBucket,
      _isZoneModeActive,
      widget.externalPointsOnly,
      widget.mapViewMode,
      selectedMarker?.id,
      selectedMarker?.type,
      selectedMarker == null ? null : (selectedMarker.latitude * 1e5).round(),
      selectedMarker == null ? null : (selectedMarker.longitude * 1e5).round(),
      _externalRouteTarget == null
          ? null
          : (_externalRouteTarget!.latitude * 1e5).round(),
      _externalRouteTarget == null
          ? null
          : (_externalRouteTarget!.longitude * 1e5).round(),
    );

    final userLocation = mapState.currentLocation;
    hash = Object.hash(
      hash,
      mapState.hasLocation,
      userLocation == null ? null : (userLocation.latitude * 1e6).round(),
      userLocation == null ? null : (userLocation.longitude * 1e6).round(),
    );

    // Hash only the culled (viewport-visible) markers — not the full 1000+
    // list. This reduces the per-frame work from O(1000) to O(~200) and also
    // prevents off-screen pin changes from invalidating the cached marker set.
    // Sort by (type, id) before hashing so that different API response orderings
    // of the same visible marker set produce the same signature (prevents false
    // cache misses when the server returns markers in non-deterministic order).
    final sortedForHash = List<MapMarker>.of(culledMarkers)
      ..sort((a, b) {
        final typeComp = a.type.toString().compareTo(b.type.toString());
        return typeComp != 0 ? typeComp : a.id.compareTo(b.id);
      });
    for (final marker in sortedForHash) {
      hash = Object.hash(
        hash,
        marker.id,
        marker.type,
        (marker.latitude * 1e5).round(),
        (marker.longitude * 1e5).round(),
      );
    }

    for (final point in widget.externalPoints) {
      hash = Object.hash(
        hash,
        point.id,
        point.type,
        (point.location.latitude * 1e5).round(),
        (point.location.longitude * 1e5).round(),
      );
    }

    // Live-marker animated positions change at 10 Hz. Include the version
    // counter so the signature misses whenever any live position advances,
    // allowing the per-marker cache to update only the moving markers while
    // returning cached google.Marker objects for all static markers.
    hash = Object.hash(hash, _liveRenderedVersion);

    return hash;
  }

  MapMarker? _resolveEffectiveSelectedMarker(MapMarkersState markersState) {
    final selectedId = widget.selectedMarkerId;
    if (selectedId == null) {
      return markersState.selectedMarker;
    }

    final selectedType = widget.selectedMarkerType;
    final selectedFromState = markersState.selectedMarker;
    if (selectedFromState != null &&
        selectedFromState.id == selectedId &&
        (selectedType == null || selectedFromState.type == selectedType)) {
      return selectedFromState;
    }

    // Prefer exact id+type match to avoid selecting wrong marker
    // when multiple types share the same numeric id.
    for (final marker in markersState.displayMarkers) {
      if (marker.id == selectedId &&
          (selectedType == null || marker.type == selectedType)) {
        return marker;
      }
    }

    // Fallback: id-only match (type unknown)
    if (selectedType == null) {
      for (final marker in markersState.displayMarkers) {
        if (marker.id == selectedId) {
          return marker;
        }
      }
    }

    return null;
  }

  google.BitmapDescriptor _googleExternalPointIcon(String type) {
    final generated = _googleMarkerIcons[type];
    if (generated != null) {
      return generated;
    }

    return _googleFallbackCustomIcon(preferredType: type);
  }

  MarkerType _externalMarkerType(String rawType) {
    final normalized = rawType.trim().toLowerCase();
    switch (normalized) {
      case 'product':
        return MarkerType.product;
      case 'service':
        return MarkerType.service;
      case 'job':
        return MarkerType.job;
      case 'response':
      case 'proposal':
      case 'comment':
      case 'question':
      case 'request':
      case 'requests':
        return MarkerType.request;
      case 'note':
      case 'notes':
        return MarkerType.note;
      case 'events':
      case 'event':
        return MarkerType.events;
      default:
        return MarkerType.job;
    }
  }

  int _externalMarkerNumericId(String rawId) {
    final direct = int.tryParse(rawId.trim());
    if (direct != null) {
      return direct;
    }

    final match = RegExp(r'(\d+)$').firstMatch(rawId.trim());
    if (match != null) {
      final parsed = int.tryParse(match.group(1) ?? '');
      if (parsed != null) {
        return parsed;
      }
    }

    return rawId.hashCode.abs();
  }

  MapMarker _mapMarkerFromExternalPoint(ExternalMapPoint point) {
    return MapMarker(
      id: _externalMarkerNumericId(point.id),
      type: _externalMarkerType(point.type),
      title: point.title,
      description: point.description ?? '',
      location: point.location,
      category: point.type,
      imageUrl: point.imageUrl,
      price: point.price,
      authorName: point.authorName,
      authorAvatar: point.authorAvatar,
    );
  }

  Set<google.Polyline> _buildGoogleRoutePolyline(MapState mapState) {
    final target = _externalRouteTarget;
    if (target == null || !mapState.hasLocation) {
      return const <google.Polyline>{};
    }

    final candidates = _externalRouteCandidates;
    if (candidates.isEmpty) {
      final routePoints = _externalRoutePoints.isNotEmpty
          ? _externalRoutePoints
          : <Location>[mapState.currentLocation!, target];
      return {
        google.Polyline(
          polylineId: const google.PolylineId('external_route_line'),
          points: routePoints
              .map((p) => google.LatLng(p.latitude, p.longitude))
              .toList(growable: false),
          color: const Color(0xFF3473B1),
          width: 5,
        ),
      };
    }

    final polylines = <google.Polyline>{};
    for (int i = 0; i < candidates.length; i++) {
      final routePoints = candidates[i].points;
      if (routePoints.length < 2) {
        continue;
      }

      final isSelected = i == _selectedExternalRouteIndex;
      polylines.add(
        google.Polyline(
          polylineId: google.PolylineId('external_route_line_$i'),
          points: routePoints
              .map((p) => google.LatLng(p.latitude, p.longitude))
              .toList(growable: false),
          color: isSelected ? const Color(0xFF3473B1) : const Color(0xFF8FA7C1),
          width: isSelected ? 6 : 4,
          zIndex: isSelected ? 40 : 20,
        ),
      );
    }

    return polylines;
  }

  Set<google.Circle> _buildGoogleCircles(
    MapMarkersState markersState,
    MapState mapState,
  ) {
    // Signature: quantize pulse time to 200ms buckets + user location + live positions.
    // This prevents creating new Circle objects every 100ms when data hasn't changed.
    final timeBucket = DateTime.now().millisecondsSinceEpoch ~/ 200;
    final userLocation = mapState.currentLocation;
    var circleSig = Object.hash(
      timeBucket,
      mapState.hasLocation,
      userLocation == null ? null : (userLocation.latitude * 1e5).round(),
      userLocation == null ? null : (userLocation.longitude * 1e5).round(),
    );
    for (final marker in markersState.displayMarkers) {
      if (marker.locationType != 'live') continue;
      if (marker.liveIsPaused) continue;
      final liveKey = '${marker.type.value}_${marker.id}';
      final livePos = _liveRendered[liveKey];
      circleSig = Object.hash(
        circleSig,
        liveKey,
        ((livePos?.lat ?? marker.latitude) * 1e5).round(),
        ((livePos?.lng ?? marker.longitude) * 1e5).round(),
      );
    }
    if (circleSig == _cachedGoogleCirclesSignature) return _cachedGoogleCircles;
    _cachedGoogleCirclesSignature = circleSig;

    final circles = <google.Circle>{};

    if (mapState.hasLocation) {
      circles.add(
        google.Circle(
          circleId: const google.CircleId('user_location_circle'),
          center: google.LatLng(
            mapState.currentLocation!.latitude,
            mapState.currentLocation!.longitude,
          ),
          radius: 50,
          fillColor: const Color(0xFF3473B1).withOpacity(0.1),
          strokeColor: const Color(0xFF3473B1).withOpacity(0.3),
          strokeWidth: 1,
        ),
      );
    }

    // Pulsing rings under live markers (skip paused)
    for (final marker in markersState.displayMarkers) {
      if (marker.locationType != 'live') continue;
      if (marker.liveIsPaused) continue; // no pulse for paused markers
      final liveKey = '${marker.type.value}_${marker.id}';
      final livePos = _liveRendered[liveKey];
      final lat = livePos?.lat ?? marker.latitude;
      final lng = livePos?.lng ?? marker.longitude;
      final now = DateTime.now().millisecondsSinceEpoch;
      // Simple oscillating radius: 40–100m cycle
      final phase = (now % 2000) / 2000.0; // 0..1 per 2s
      final pulseRadius = 40.0 + 60.0 * phase;
      final alpha = ((1.0 - phase) * 0.35).clamp(0.0, 1.0);
      circles.add(
        google.Circle(
          circleId: google.CircleId('live_ring_${marker.id}'),
          center: google.LatLng(lat, lng),
          radius: pulseRadius,
          fillColor: const Color(0xFF4CAF50).withOpacity(alpha * 0.25),
          strokeColor: const Color(0xFF4CAF50).withOpacity(alpha),
          strokeWidth: 2,
          zIndex: 250,
        ),
      );
    }

    _cachedGoogleCircles = circles;
    return circles;
  }

  int _markersSourceHash(MapMarkersState markersState) {
    final markers = markersState.displayMarkers;
    return Object.hash(
      markers.length,
      markersState.selectedMarker?.id,
      markersState.selectedMarker?.type,
      markers.isEmpty ? 0 : markers.first.id,
      markers.isEmpty ? 0 : markers.last.id,
      _isZoneModeActive,
    );
  }

  Widget _buildGoogleMap(MapMarkersState markersState, MapState mapState) {
    final sourceHash = _markersSourceHash(markersState);
    final needsSeed = _bypassGoogleMarkersNotifier.value.isEmpty;
    final needsSync = sourceHash != _bypassMarkersSourceHash;
    if (needsSeed || needsSync) {
      _bypassMarkersSourceHash = sourceHash;
      // Defer notifier write out of build to avoid nested rebuild races.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _isDisposed) return;
        _updateBypassMarkers(force: true);
      });
    }

    final seededCenter = _cameraCenter;
    final initialPosition = seededCenter != null
        ? google.LatLng(seededCenter.latitude, seededCenter.longitude)
        : mapState.hasLocation
        ? google.LatLng(
            mapState.currentLocation!.latitude,
            mapState.currentLocation!.longitude,
          )
        : const google.LatLng(41.2995, 69.2401);
    final initialZoom = seededCenter != null ? _currentMapZoom : mapState.zoom;

    return RepaintBoundary(
      child: ValueListenableBuilder<Set<google.Marker>>(
        valueListenable: _bypassGoogleMarkersNotifier,
        builder: (builderContext, bypassMarkers, _) {
          return google.GoogleMap(
            onMapCreated: (controller) async {
              _googleController = controller;
              debugPrint('🗺️ GoogleMap created');

              _ensureExternalRouteLoaded(mapState);
              await _restoreCameraAfterMapCreated(
                googleEngine: true,
                mapState: mapState,
                markersState: markersState,
              );
              // Bootstrap heatmap — onCameraIdle does not fire for the initial
              // camera position, so we trigger zone fetch manually here.
              if (mounted && _isZoneModeActive) {
                final center = _cameraCenter;
                if (center != null && _rendererBbox == null) {
                  _updateRendererBboxFromCameraEstimate(
                    center,
                    _currentMapZoom,
                  );
                }
                _scheduleZoneFetch();
              }
            },
            initialCameraPosition: google.CameraPosition(
              target: initialPosition,
              zoom: initialZoom,
            ),
            mapType: _googleMapTypeFor(_effectiveMapViewMode),
            buildingsEnabled: !_isRenderThrottleActive,
            indoorViewEnabled: !_isRenderThrottleActive,
            markers: bypassMarkers,
            circles: _buildGoogleCircles(markersState, mapState),
            polygons: _buildZonePolygons(markersState),
            tileOverlays: _buildTileOverlays(),
            polylines: _buildGoogleRoutePolyline(mapState),
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            onCameraMove: (position) {
              _cameraCenter = Location(
                latitude: position.target.latitude,
                longitude: position.target.longitude,
              );
              _currentMapZoom = position.zoom;

              _updateRendererBboxFromCameraEstimate(
                _cameraCenter!,
                position.zoom,
              );
            },
            onCameraIdle: () async {
              final prevCenter = _lastIdleCameraCenter;
              final currentCenter = _cameraCenter;
              bool isSignificantMove = true;
              if (prevCenter != null && currentCenter != null) {
                if (prevCenter.distanceTo(currentCenter) <= 0.01) {
                  isSignificantMove = false;
                }
              }
              _lastIdleCameraCenter = currentCenter;

              if (isSignificantMove) {
                _updateBypassMarkers();
              }

              if (foundation.kDebugMode)
                debugPrint(
                  '[Heat🛑] camera IDLE zoom=${_currentMapZoom.toStringAsFixed(2)} '
                  'isZoneMode=$_isZoneModeActive willFetch=${_isZoneModeActive && _isGoogleRendererActive}',
                );
              if (_isGoogleRendererActive && _isGoogleCameraMoving && mounted) {
                setState(() {
                  _isGoogleCameraMoving = false;
                });
              }

              _handleZoomChanged(_currentMapZoom, isFinished: true);

              if (_googleController != null) {
                try {
                  final bounds = await _googleController!.getVisibleRegion();
                  _updateRendererBbox(
                    swLat: bounds.southwest.latitude,
                    swLon: bounds.southwest.longitude,
                    neLat: bounds.northeast.latitude,
                    neLon: bounds.northeast.longitude,
                  );
                } catch (_) {
                  // Ignore error if map is disposed
                }
              } else {
                final center = _cameraCenter;
                if (center != null) {
                  _updateRendererBboxFromCameraEstimate(
                    center,
                    _currentMapZoom,
                  );
                }
              }

              if (isSignificantMove) {
                _scheduleViewportFetch();
              }
              _scheduleZoneFetch();
            },
            onTap: (latLng) {
              debugPrint('🗺️ Google Map tapped');
              _collapseAllExpandedTightClusters();
              final location = Location(
                latitude: latLng.latitude,
                longitude: latLng.longitude,
              );
              context.read<MapBloc>().add(MapTapped(location));
              context.read<MapMarkersBloc>().add(const MapMarkerDeselected());
              widget.onMapTap?.call(location);
            },
            onLongPress: (latLng) {
              final location = Location(
                latitude: latLng.latitude,
                longitude: latLng.longitude,
              );
              context.read<MapBloc>().add(MapLongPressed(location));
              widget.onMapLongPress?.call(location);
            },
          );
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //                    YANDEX MAPS METHODS
  // ═══════════════════════════════════════════════════════════════

  Future<void> _moveYandexCamera(
    Location location,
    double zoom, {
    bool animated = true,
    double tilt = 0.0,
    double azimuth = 0.0,
  }) async {
    if (_yandexController == null) return;

    try {
      _suppressUserInteractionForProgrammaticMove(animated: animated);
      final update = yandex.CameraUpdate.newCameraPosition(
        yandex.CameraPosition(
          target: yandex.Point(
            latitude: location.latitude,
            longitude: location.longitude,
          ),
          zoom: zoom,
          azimuth: azimuth,
          tilt: tilt,
        ),
      );

      if (animated) {
        final zoomDelta = (zoom - _currentMapZoom).abs();
        final isAndroidDebug =
            foundation.kDebugMode &&
            foundation.defaultTargetPlatform == TargetPlatform.android;
        final durationSeconds = isAndroidDebug
            ? (zoomDelta < 0.2 ? 0.14 : 0.18)
            : 0.22;

        await _yandexController!.moveCamera(
          update,
          animation: yandex.MapAnimation(
            type: yandex.MapAnimationType.smooth,
            duration: durationSeconds,
          ),
        );
      } else {
        await _yandexController!.moveCamera(update);
      }
    } catch (e) {
      debugPrint('Error moving Yandex camera: $e');
    }
  }

  Future<void> _fitYandexBounds(
    double minLat,
    double maxLat,
    double minLon,
    double maxLon,
  ) async {
    if (_yandexController == null) return;

    final centerLat = (minLat + maxLat) / 2;
    final centerLon = (minLon + maxLon) / 2;

    // Вычисляем zoom на основе расстояния
    final corner1 = Location(latitude: minLat, longitude: minLon);
    final corner2 = Location(latitude: maxLat, longitude: maxLon);
    final diagonalKm = corner1.distanceTo(corner2);

    double zoom;
    if (diagonalKm < 0.5) {
      zoom = 17.0;
    } else if (diagonalKm < 1.0) {
      zoom = 16.0;
    } else if (diagonalKm < 2.0) {
      zoom = 15.0;
    } else if (diagonalKm < 4.0) {
      zoom = 14.0;
    } else if (diagonalKm < 8.0) {
      zoom = 13.0;
    } else if (diagonalKm < 15.0) {
      zoom = 12.0;
    } else {
      zoom = 11.0;
    }

    try {
      await _yandexController!.moveCamera(
        yandex.CameraUpdate.newCameraPosition(
          yandex.CameraPosition(
            target: yandex.Point(latitude: centerLat, longitude: centerLon),
            zoom: zoom,
          ),
        ),
        animation: const yandex.MapAnimation(
          type: yandex.MapAnimationType.smooth,
          duration: 1.0,
        ),
      );
    } catch (e) {
      debugPrint('Error fitting Yandex bounds: $e');
    }
  }

  yandex.PlacemarkMapObject _createYandexMarkerPlacemark(
    MapMarker marker,
    bool isSelected, {
    bool lite = false,
  }) {
    final icon =
        _yandexMarkerIcons[marker.pinAssetKey] ?? _yandexMarkerIcons['job'];

    return yandex.PlacemarkMapObject(
      mapId: yandex.MapObjectId('marker_${marker.pinAssetKey}_${marker.id}'),
      point: yandex.Point(
        latitude: marker.latitude,
        longitude: marker.longitude,
      ),
      opacity: 1.0,
      consumeTapEvents: true,
      icon: icon != null
          ? yandex.PlacemarkIcon.single(
              yandex.PlacemarkIconStyle(
                image: icon,
                scale: isSelected
                    ? _yandexScaleForMainMarker(true)
                    : lite
                    ? ((_currentMapZoom >= 14 ? 0.76 : 0.68) /
                          _devicePixelRatio)
                    : _yandexScaleForMainMarker(false),
                anchor: const Offset(0.5, 1.0),
              ),
            )
          : null,
      onTap: (yandex.PlacemarkMapObject self, yandex.Point point) {
        debugPrint('🔵 Yandex Marker tapped: ${marker.id} - ${marker.title}');
        context.read<MapMarkersBloc>().add(
          MapMarkerSelected(marker.id, markerType: marker.type),
        );
        widget.onMarkerTap?.call(marker);
      },
    );
  }

  yandex.PlacemarkMapObject? _createYandexSelectedOverlayPlacemark(
    MapMarker? marker, {
    bool lite = false,
  }) {
    if (marker == null) {
      return null;
    }

    final icon =
        _yandexMarkerIcons[marker.pinAssetKey] ?? _yandexMarkerIcons['job'];
    if (icon == null) {
      return null;
    }

    return yandex.PlacemarkMapObject(
      mapId: const yandex.MapObjectId('selected_marker_overlay'),
      point: yandex.Point(
        latitude: marker.latitude,
        longitude: marker.longitude,
      ),
      opacity: 1.0,
      consumeTapEvents: false,
      zIndex: 400,
      icon: yandex.PlacemarkIcon.single(
        yandex.PlacemarkIconStyle(
          image: icon,
          scale: _yandexScaleForMainMarker(true),
          anchor: const Offset(0.5, 1.0),
        ),
      ),
    );
  }

  /// Computes a hash over the marker list that is stable across List instances:
  /// same IDs + types in the same order → same hash.
  int _yandexPlacemarkHashFor(List<MapMarker> markers) {
    var h = markers.length;
    for (final m in markers) {
      h = Object.hash(h, m.id, m.type.index);
    }
    return h;
  }

  List<yandex.PlacemarkMapObject> _getYandexBasePlacemarks(
    List<MapMarker> markers, {
    required bool lite,
  }) {
    final newHash = _yandexPlacemarkHashFor(markers);
    final canReuseCache =
        newHash == _cachedYandexPlacemarkHash &&
        _cachedYandexPlacemarkLite == lite &&
        _cachedYandexPlacemarkIconRevision == _markerIconRevision;

    if (canReuseCache) {
      return _cachedYandexBasePlacemarks;
    }

    final rebuilt = markers
        .map(
          (marker) => _createYandexMarkerPlacemark(marker, false, lite: lite),
        )
        .toList(growable: false);

    _cachedYandexPlacemarkHash = newHash;
    _cachedYandexPlacemarkLite = lite;
    _cachedYandexPlacemarkIconRevision = _markerIconRevision;
    _cachedYandexBasePlacemarks = rebuilt;

    return rebuilt;
  }

  yandex.PlacemarkMapObject _createYandexExternalPointPlacemark(
    ExternalMapPoint point, {
    bool lite = false,
  }) {
    final externalMarker = _mapMarkerFromExternalPoint(point);
    final isExternalSelected =
        widget.selectedMarkerId != null &&
        widget.selectedMarkerId == _externalMarkerNumericId(point.id);
    final icon = lite
        ? _yandexMarkerIcons['job']
        : (_yandexMarkerIcons[point.type] ?? _yandexMarkerIcons['job']);

    final baseScale = lite
        ? ((_currentMapZoom >= 14 ? 0.72 : 0.64) / _devicePixelRatio)
        : _yandexScaleForExternalPoint(point.type);
    final scale = isExternalSelected ? baseScale * 1.6 : baseScale;

    return yandex.PlacemarkMapObject(
      mapId: yandex.MapObjectId('external_${point.id}'),
      point: yandex.Point(
        latitude: point.location.latitude,
        longitude: point.location.longitude,
      ),
      opacity: 1.0,
      icon: icon != null
          ? yandex.PlacemarkIcon.single(
              yandex.PlacemarkIconStyle(
                image: icon,
                scale: scale,
                anchor: const Offset(0.5, 1.0),
              ),
            )
          : null,
      // No text for similar pins; current listing uses a separate label placemark.
      consumeTapEvents: true,
      onTap: (yandex.PlacemarkMapObject self, yandex.Point point) {
        widget.onMarkerTap?.call(externalMarker);
      },
    );
  }

  /// Returns an always-visible label placemark for the "Current listing" pin.
  yandex.PlacemarkMapObject? _createYandexCurrentListingLabelPlacemark(
    ExternalMapPoint point,
  ) {
    final labelIcon = _yandexCurrentListingLabelIcon;
    if (labelIcon == null) return null;

    const latOffset = 0.00034;
    return yandex.PlacemarkMapObject(
      mapId: yandex.MapObjectId('external_label_${point.id}'),
      point: yandex.Point(
        latitude: point.location.latitude + latOffset,
        longitude: point.location.longitude,
      ),
      opacity: 1.0,
      icon: yandex.PlacemarkIcon.single(
        yandex.PlacemarkIconStyle(
          image: labelIcon,
          scale: 1.0 / _devicePixelRatio,
          anchor: const Offset(0.5, 1.0),
        ),
      ),
      consumeTapEvents: false,
    );
  }

  yandex.PlacemarkMapObject _createYandexClusterPlacemark(
    _MapCluster cluster, {
    bool tightExpandable = false,
  }) {
    final bucket = _clusterIconKey(cluster.count);
    final icon = _yandexClusterIcons[bucket] ?? _yandexMarkerIcons['job'];
    if (!_yandexClusterIcons.containsKey(bucket)) {
      unawaited(_ensureClusterIconAvailable(bucket));
    }

    return yandex.PlacemarkMapObject(
      mapId: yandex.MapObjectId(
        'cluster_${cluster.id}_${_activeMarkerZoomBucket}',
      ),
      point: yandex.Point(
        latitude: cluster.latitude,
        longitude: cluster.longitude,
      ),
      opacity: 1.0,
      consumeTapEvents: true,
      icon: icon != null
          ? yandex.PlacemarkIcon.single(
              yandex.PlacemarkIconStyle(
                image: icon,
                scale: 0.88 / _devicePixelRatio,
                anchor: const Offset(0.5, 0.5),
              ),
            )
          : null,
      text: yandex.PlacemarkText(
        text: '${cluster.count}',
        style: const yandex.PlacemarkTextStyle(
          size: 14,
          color: Color(0xFF3473B1),
          outlineColor: Colors.white,
          placement: yandex.TextStylePlacement.bottom,
        ),
      ),
      onTap: (yandex.PlacemarkMapObject self, yandex.Point point) {
        unawaited(
          _focusClusterOnMap(cluster, tightExpandable: tightExpandable),
        );
      },
    );
  }

  Future<yandex.Cluster?> _onYandexClusterAdded(
    yandex.ClusterizedPlacemarkCollection _,
    yandex.Cluster cluster,
  ) async {
    final bucket = _clusterIconKey(cluster.size);
    final icon = _yandexClusterIcons[bucket] ?? _yandexMarkerIcons['job'];
    if (!_yandexClusterIcons.containsKey(bucket)) {
      unawaited(_ensureClusterIconAvailable(bucket));
    }
    if (icon == null) {
      return cluster;
    }

    final appearance = cluster.appearance.copyWith(
      opacity: 1.0,
      icon: yandex.PlacemarkIcon.single(
        yandex.PlacemarkIconStyle(
          image: icon,
          scale: 0.88 / _devicePixelRatio,
          anchor: const Offset(0.5, 0.5),
        ),
      ),
      text: yandex.PlacemarkText(
        text: '${cluster.size}',
        style: const yandex.PlacemarkTextStyle(
          size: 14,
          color: Colors.white,
          outlineColor: Color(0xFF3473B1),
          placement: yandex.TextStylePlacement.center,
        ),
      ),
    );

    return cluster.copyWith(appearance: appearance);
  }

  void _onYandexClusterTap(
    yandex.ClusterizedPlacemarkCollection _,
    yandex.Cluster cluster,
  ) {
    final target = cluster.appearance.point;
    unawaited(
      moveToLocation(
        Location(latitude: target.latitude, longitude: target.longitude),
        zoom: (_currentMapZoom + 1.6).clamp(11.0, 18.0),
      ),
    );
  }

  yandex.PlacemarkMapObject? _createYandexUserLocationPlacemark(
    Location location,
  ) {
    final heading =
        _normalizeHeadingDegrees(widget.journeyHeadingDegrees) ?? 0.0;
    final useJourneyArrow =
        widget.isJourneyModeActive && _yandexUserHeadingArrowIcon != null;
    final icon = useJourneyArrow
        ? _yandexUserHeadingArrowIcon
        : _yandexUserLocationIcon;
    if (icon == null) return null;

    return yandex.PlacemarkMapObject(
      mapId: const yandex.MapObjectId('user_location'),
      point: yandex.Point(
        latitude: location.latitude,
        longitude: location.longitude,
      ),
      opacity: 1.0,
      zIndex: 2000,
      direction: useJourneyArrow ? heading : 0.0,
      icon: yandex.PlacemarkIcon.single(
        yandex.PlacemarkIconStyle(
          image: icon,
          scale: 1.0 / _devicePixelRatio,
          anchor: const Offset(0.5, 0.5),
        ),
      ),
    );
  }

  yandex.PlacemarkMapObject? _createYandexExternalTargetPlacemark() {
    final target = _externalRouteTarget;
    if (target == null) return null;

    final icon = _yandexMarkerIcons['job'];

    return yandex.PlacemarkMapObject(
      mapId: const yandex.MapObjectId('external_route_target'),
      point: yandex.Point(
        latitude: target.latitude,
        longitude: target.longitude,
      ),
      opacity: 1.0,
      icon: icon != null
          ? yandex.PlacemarkIcon.single(
              yandex.PlacemarkIconStyle(
                image: icon,
                scale: _yandexScaleForRouteTarget(),
                anchor: const Offset(0.5, 1.0),
              ),
            )
          : null,
    );
  }

  yandex.PolylineMapObject? _createYandexExternalRoutePolyline(
    MapState mapState,
  ) {
    final target = _externalRouteTarget;
    if (target == null || !mapState.hasLocation) {
      return null;
    }

    final fallbackPoints = _externalRoutePoints.isNotEmpty
        ? _externalRoutePoints
        : <Location>[mapState.currentLocation!, target];
    final candidates = _externalRouteCandidates.isNotEmpty
        ? _externalRouteCandidates
        : <ExternalRouteCandidate>[
            ExternalRouteCandidate(points: fallbackPoints, source: 'fallback'),
          ];
    final selected = _selectedExternalRouteIndex.clamp(
      0,
      candidates.length - 1,
    );
    final points = candidates[selected].points;
    if (points.length < 2) {
      return null;
    }

    return yandex.PolylineMapObject(
      mapId: const yandex.MapObjectId('external_route_line'),
      polyline: yandex.Polyline(
        points: points
            .map(
              (p) => yandex.Point(latitude: p.latitude, longitude: p.longitude),
            )
            .toList(growable: false),
      ),
      strokeColor: const Color(0xFF3473B1),
      strokeWidth: 5,
      outlineColor: Colors.white,
      outlineWidth: 1,
      zIndex: 30,
    );
  }

  yandex.CircleMapObject _createYandexUserLocationCircle(Location location) {
    return yandex.CircleMapObject(
      mapId: const yandex.MapObjectId('user_location_circle'),
      circle: yandex.Circle(
        center: yandex.Point(
          latitude: location.latitude,
          longitude: location.longitude,
        ),
        radius: 50,
      ),
      fillColor: const Color(0xFF3473B1).withOpacity(0.1),
      strokeColor: const Color(0xFF3473B1).withOpacity(0.3),
      strokeWidth: 1,
    );
  }

  Widget _buildYandexMap(MapMarkersState markersState, MapState mapState) {
    final List<yandex.MapObject> mapObjects = [];
    final effectiveSelectedMarker = _resolveEffectiveSelectedMarker(
      markersState,
    );
    final renderMarkers = _visibleMarkersForRendering(
      markersState.displayMarkers,
      effectiveSelectedMarker,
      mapState,
    );
    final clusteredObjects = _clusterMarkersForRenderer(
      renderMarkers,
      effectiveSelectedMarker,
    );
    _lastRenderedMarkerCount = clusteredObjects.length;
    final isAndroidDebug =
        foundation.kDebugMode &&
        foundation.defaultTargetPlatform == TargetPlatform.android;
    final useLiteRendering =
        isAndroidDebug && _shouldUseLiteYandexRendering(renderMarkers.length);

    // Круг и маркер пользователя
    if (mapState.hasLocation) {
      mapObjects.add(
        _createYandexUserLocationCircle(mapState.currentLocation!),
      );
      final userPlacemark = _createYandexUserLocationPlacemark(
        mapState.currentLocation!,
      );
      if (userPlacemark != null) {
        mapObjects.add(userPlacemark);
      }
    }

    final routePolyline = _createYandexExternalRoutePolyline(mapState);
    if (routePolyline != null) {
      mapObjects.add(routePolyline);
    }

    final targetPlacemark = _createYandexExternalTargetPlacemark();
    if (targetPlacemark != null) {
      mapObjects.add(targetPlacemark);
    }

    if (!widget.externalPointsOnly) {
      final markerObjects = clusteredObjects.whereType<MapMarker>().toList(
        growable: false,
      );
      final clusterObjects = clusteredObjects.whereType<_MapCluster>().toList(
        growable: false,
      );

      final placemarks = _getYandexBasePlacemarks(
        markerObjects,
        lite: useLiteRendering,
      );

      if (placemarks.isNotEmpty) {
        mapObjects.addAll(placemarks);
      }

      for (final cluster in clusterObjects) {
        final isTightCluster = cluster.id.startsWith('tight_');
        mapObjects.add(
          _createYandexClusterPlacemark(
            cluster,
            tightExpandable: isTightCluster,
          ),
        );
      }

      final selectedOverlay = _createYandexSelectedOverlayPlacemark(
        markerObjects.any(
              (m) =>
                  m.id == effectiveSelectedMarker?.id &&
                  m.type == effectiveSelectedMarker?.type,
            )
            ? effectiveSelectedMarker
            : null,
        lite: useLiteRendering,
      );
      if (selectedOverlay != null) {
        mapObjects.add(selectedOverlay);
      }
    }

    for (final point in widget.externalPoints) {
      mapObjects.add(
        _createYandexExternalPointPlacemark(point, lite: useLiteRendering),
      );
      if (point.isCurrent) {
        final labelPlacemark = _createYandexCurrentListingLabelPlacemark(point);
        if (labelPlacemark != null) {
          mapObjects.add(labelPlacemark);
        }
      }
    }

    return yandex.YandexMap(
      onMapCreated: (controller) async {
        _yandexController = controller;
        debugPrint('🗺️ YandexMap created');

        _ensureExternalRouteLoaded(mapState);
        await _restoreCameraAfterMapCreated(
          googleEngine: false,
          mapState: mapState,
          markersState: markersState,
        );
      },
      mapType: _yandexMapTypeFor(_effectiveMapViewMode),
      mapObjects: mapObjects,
      nightModeEnabled: false,
      zoomGesturesEnabled: true,
      tiltGesturesEnabled: true,
      rotateGesturesEnabled: true,
      scrollGesturesEnabled: true,
      onCameraPositionChanged: (cameraPosition, _, isFinished) async {
        _cameraCenter = Location(
          latitude: cameraPosition.target.latitude,
          longitude: cameraPosition.target.longitude,
        );
        if (!_isDynamicScalingSuspended) {
          _emitUserCameraInteractionIfNeeded();
        }
        _handleZoomChanged(cameraPosition.zoom, isFinished: isFinished);
        if (isFinished) {
          final prevCenter = _lastIdleCameraCenter;
          final currentCenter = _cameraCenter;
          bool isSignificantMove = true;
          if (prevCenter != null && currentCenter != null) {
            if (prevCenter.distanceTo(currentCenter) <= 0.01) {
              isSignificantMove = false;
            }
          }
          _lastIdleCameraCenter = currentCenter;

          if (_yandexController != null) {
            try {
              final region = await _yandexController!.getVisibleRegion();
              _updateRendererBbox(
                swLat: region.bottomLeft.latitude,
                swLon: region.bottomLeft.longitude,
                neLat: region.topRight.latitude,
                neLon: region.topRight.longitude,
              );
            } catch (_) {
              // Fallback
              _updateRendererBboxFromCameraEstimate(
                _cameraCenter!,
                cameraPosition.zoom,
              );
            }
          } else {
            _updateRendererBboxFromCameraEstimate(
              _cameraCenter!,
              cameraPosition.zoom,
            );
          }

          if (isSignificantMove) {
            _scheduleViewportFetch();
          }
        }
      },
      onMapTap: (point) {
        debugPrint('🗺️ Yandex Map tapped');
        _collapseAllExpandedTightClusters();
        final location = Location(
          latitude: point.latitude,
          longitude: point.longitude,
        );
        context.read<MapBloc>().add(MapTapped(location));
        context.read<MapMarkersBloc>().add(const MapMarkerDeselected());
        widget.onMapTap?.call(location);
      },
      onMapLongTap: (point) {
        final location = Location(
          latitude: point.latitude,
          longitude: point.longitude,
        );
        context.read<MapBloc>().add(MapLongPressed(location));
        widget.onMapLongPress?.call(location);
      },
    );
  }

  google.MapType _googleMapTypeFor(MapViewMode mode) {
    switch (mode) {
      case MapViewMode.standard:
        return google.MapType.normal;
      case MapViewMode.hybrid:
        return google.MapType.hybrid;
      case MapViewMode.satellite:
        return google.MapType.satellite;
    }
  }

  yandex.MapType _yandexMapTypeFor(MapViewMode mode) {
    switch (mode) {
      case MapViewMode.standard:
        return yandex.MapType.vector;
      case MapViewMode.hybrid:
        return yandex.MapType.hybrid;
      case MapViewMode.satellite:
        return yandex.MapType.satellite;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //                        BUILD
  // ═══════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    // Показываем загрузку пока иконки не загружены
    if (!_iconsLoaded) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Загрузка карты...'),
          ],
        ),
      );
    }

    // Слушаем изменения локации от MapBloc
    return BlocListener<MapBloc, MapState>(
      listener: (context, mapState) {
        _ensureExternalRouteLoaded(mapState);
      },
      child: BlocBuilder<MapBloc, MapState>(
        builder: (context, mapState) {
          return BlocBuilder<MapMarkersBloc, MapMarkersState>(
            buildWhen: (previous, current) {
              return previous.markers != current.markers ||
                  previous.displayMarkers != current.displayMarkers ||
                  previous.selectedMarker != current.selectedMarker ||
                  previous.selectedTypes != current.selectedTypes ||
                  previous.detailFilters != current.detailFilters ||
                  previous.isMarkerSearchActive != current.isMarkerSearchActive ||
                  previous.searchResults != current.searchResults ||
                  previous.searchQuery != current.searchQuery;
            },
            builder: (context, markersState) {
              _scheduleExternalRouteLoadIfNeeded(mapState);

              final Widget mapView;
              if (_isGoogleRendererActive) {
                mapView = _buildGoogleMap(markersState, mapState);
              } else {
                mapView = _buildYandexMap(markersState, mapState);
              }

              // Keep an opaque backing layer under platform maps to avoid
              // visual bleed-through from previous composited frames.
              return ClipRect(
                child: ColoredBox(
                  color: const Color(0xFF0F1115),
                  child: RepaintBoundary(child: mapView),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
