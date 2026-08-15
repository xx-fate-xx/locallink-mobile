import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:locallink/shared/utils/adaptive_fonts.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kDebugMode, debugPrint, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/usecases/usecase.dart';

import '../../domain/entities/map_marker.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/search_result.dart';
import '../bloc/map_bloc.dart';
import '../bloc/map_event.dart';
import '../bloc/map_state.dart';
import '../bloc/map_markers_bloc.dart';
import '../bloc/map_markers_event.dart';
import '../bloc/map_markers_state.dart';
import '../state/map_startup_gate.dart';
import '../theme/map_overlay_tokens.dart';
import '../widgets/map_container.dart' hide debugPrint;
import '../widgets/marker_widget.dart';
import '../widgets/map_marker_details_sheet.dart';
import '../widgets/location_picker.dart';
import '../../../main_navigation/presentation/widgets/plus_actions_sheet.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../../../../shared/services/live_markers_service.dart';
import '../../../../shared/services/live_listing_manager.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../jobs/data/datasources/jobs_remote_datasource.dart';
import '../../../jobs/domain/entities/job_type.dart';
import '../../../market/data/datasources/market_remote_datasource.dart';
import '../../../services/data/datasources/services_remote_datasource.dart';

final ValueNotifier<bool> mapRoutePlannerSheetOpen = ValueNotifier<bool>(false);
final ValueNotifier<bool> mapFilterSheetOpen = ValueNotifier<bool>(false);

/// Главная страница карты
class MapPage extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? composeType;
  final List<Map<String, dynamic>> interactionPoints;
  final bool showInteractionPointsOnly;
  /// When set with [focusMarkerId], open that listing card after markers load.
  final String? focusMarkerType;
  final String? focusMarkerId;
  /// `listing` = center + select card (no route). Default/null keeps route behavior for lat/lon.
  final String? focusMode;
  /// Optimistic marker to show immediately after a successful post.
  final MapMarker? initialFocusMarker;

  const MapPage({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.composeType,
    this.interactionPoints = const [],
    this.showInteractionPointsOnly = false,
    this.focusMarkerType,
    this.focusMarkerId,
    this.focusMode,
    this.initialFocusMarker,
  });

  @override
  State<MapPage> createState() => _MapPageState();
}

enum _MapSearchScope { map, productsAndServices }

/// Holds per-chip range/detail-filter values.
class _TypeRangeFilter {
  Set<String> subTypes;
  double? priceFrom;
  double? priceTo;
  double? maxDistanceKm;

  _TypeRangeFilter({
    Set<String>? subTypes,
    this.priceFrom,
    this.priceTo,
    this.maxDistanceKm,
  }) : subTypes = subTypes ?? {};

  bool get hasAny =>
      subTypes.isNotEmpty ||
      priceFrom != null ||
      priceTo != null ||
      maxDistanceKm != null;

  _TypeRangeFilter copyWith({
    Set<String>? subTypes,
    double? priceFrom,
    double? priceTo,
    double? maxDistanceKm,
    bool clearPrice = false,
    bool clearDistance = false,
  }) {
    return _TypeRangeFilter(
      subTypes: subTypes ?? Set<String>.from(this.subTypes),
      priceFrom: clearPrice ? null : (priceFrom ?? this.priceFrom),
      priceTo: clearPrice ? null : (priceTo ?? this.priceTo),
      maxDistanceKm:
          clearDistance ? null : (maxDistanceKm ?? this.maxDistanceKm),
    );
  }
}

class _MapPageState extends State<MapPage> with WidgetsBindingObserver {
  static const bool _forceStandardMapInDebug = bool.fromEnvironment(
    'MAP_DEBUG_FORCE_STANDARD',
    defaultValue: false,
  );

  static const int _nearestPostsForAutoFrame = 3;
  static const Duration _initialBootstrapAnimationDelay = Duration(seconds: 2);
  static const double _cityOverviewZoom = 11.2;
  static const double _maxAutoFrameZoom = 18.6;
  static const Duration _journeyManualCameraTimeout = Duration(seconds: 3);
  static const int _availabilityBootstrapMaxRetries = 10;
  static const Duration _availabilityBootstrapRetryDelay = Duration(
    milliseconds: 260,
  );

  Timer? _autoRefreshTimer;
  Duration? _autoRefreshInterval;
  bool _wasTickerEnabled = false;
  bool _hasInitializedVisibleMap = false;
  bool _isStartupGateOpened = false;
  bool _hasRequestedRefreshForInvalidLocation = false;
  final GlobalKey<MapContainerState> _mapContainerKey = GlobalKey();
  final TextEditingController _searchController = TextEditingController();

  // Live-marker WebSocket service
  late final LiveMarkersService _liveMarkersService;
  StreamSubscription<LiveMarkerUpdate>? _liveMarkersSubscription;
  StreamSubscription<LiveTrackingStatusUpdate>? _liveStatusSubscription;
  final Set<String> _subscribedLiveKeys = {};
  /// Local GPS subscription that feeds own live markers instantly (no server round-trip).
  StreamSubscription<Position>? _ownLiveGpsSubscription;
  /// Keys of isMine live markers — WebSocket pushLivePosition is skipped for these.
  final Set<String> _ownLiveKeys = {};
  Timer? _searchDebounce;
  Timer? _initialBootstrapDelayTimer;
  bool _showClearSearch = false;
  bool _showSearchResults = false;
  _MapSearchScope _searchScope = _MapSearchScope.map;
  bool _initialFocusApplied = false;
  bool _initialRouteFitted = false;
  bool _initialSelectionAttempted = false;
  bool _pendingMarkersAfterLocationGrant = false;
  bool _hasAppliedAvailabilityZoom = false;
  bool _hasRequestedBootstrapMarkersRefresh = false;
  bool _isAvailabilityBootstrapInProgress = false;
  int _availabilityBootstrapRetryCount = 0;
  bool _hasBootstrappedLocationCamera = false;
  bool _initialLocationBootstrapRetryScheduled = false;
  bool _isInitialCameraBootstrapInProgress = false;
  bool _initialCameraBootstrapCompleted = false;
  bool _hasUserCameraInteraction = false;
  Location? _externalRouteTarget;
  MapMarker? _optimisticSelectedMarker;
  MapMarker? _activeRouteMarker;
  ExternalRouteMode _activeRouteMode = ExternalRouteMode.driving;
  List<ExternalRouteCandidate> _activeRouteCandidates =
      const <ExternalRouteCandidate>[];
  int _activeRouteCandidateIndex = 0;
  bool _isJourneyModeActive = false;
  bool _isJourneyActionInProgress = false;
  bool _isRoutePlannerOpening = false;
  bool _showMapSurfaceGuard = true;
  Timer? _mapSurfaceGuardTimer;
  DateTime? _lastJourneyCameraUpdateAt;
  DateTime? _journeyUserControlUntil;
  StreamSubscription<Position>? _journeyPositionSubscription;
  Timer? _journeyRecenterTimer;
  double? _journeyHeadingDegrees;
  Location? _journeyLatestLocation;
  DateTime? _lastJourneyMetricsUiUpdateAt;
  String? _lastHandledSelectedMarkerKey;
  double? _zoomBeforeMarkerFocus;
  Location? _markerFocusAnchor;
  Stopwatch? _tapFlowStopwatch;
  Stopwatch? _closeFlowStopwatch;
  int _tapFlowId = 0;
  // Guards against multiple long-press events queuing up while the UI is
  // temporarily frozen (heavy marker renders). Prevents the plus-actions sheet
  // from opening several times in a row.
  DateTime? _lastLongPressAt;
  int _closeFlowId = 0;
  int _initialBootstrapSequence = 0;
  final Set<String> _warmedMarkerImageUrls = <String>{};
  final Set<String> _warmedMarkerAvatarUrls = <String>{};
  bool _hasPrewarmedMarkerCard = false;
  MapMarker? _cardWarmupMarker;
  bool _hasDeferredInitialCameraFocus = false;
  Timer? _deferredFirstCameraFocusTimer;
  Timer? _deferredCloseRestoreTimer;
  Timer? _deferredMediaEnableTimer;
  bool _needsFirstCardLightMode = true;
  bool _deferSelectedMarkerMedia = false;
  MapViewMode get _initialMapViewMode {
    if (getIt<AppSettingsService>().alwaysSchematicMap) return MapViewMode.standard;
    if (kDebugMode &&
        defaultTargetPlatform == TargetPlatform.android &&
        _forceStandardMapInDebug) return MapViewMode.standard;
    return MapViewMode.hybrid;
  }

  late MapViewMode _mapViewMode = _initialMapViewMode;

  void _traceTap(String message) {
    if (!kDebugMode) return;
    final id = _tapFlowId;
    final elapsed = _tapFlowStopwatch?.elapsedMilliseconds ?? -1;
    debugPrint('[MapTapPerf][$id][${elapsed}ms] $message');
  }

  void _traceClose(String message) {
    if (!kDebugMode) return;
    final id = _closeFlowId;
    final elapsed = _closeFlowStopwatch?.elapsedMilliseconds ?? -1;
    debugPrint('[MapClosePerf][$id][${elapsed}ms] $message');
  }

  // Default types shown when the map first opens (matches bootstrap types).
  // Initializing here prevents _applyMapFilters from dispatching
  // MapMarkersTypesChanged({}) on first load, which would clear the markers
  // that the bootstrap already loaded before the map page opened.
  final Set<MarkerType> _activeFilterTypes = <MarkerType>{
    MarkerType.job,
    MarkerType.product,
    MarkerType.service,
    MarkerType.events,
  };

  /// Per-type range filters: price range + max distance (km).
  final Map<MarkerType, _TypeRangeFilter> _typeRangeFilters = {};

  /// Global filter (price range + radius applied across all marker types).
  _GlobalFilter _globalFilter = const _GlobalFilter();

  List<ExternalMapPoint> _interactionMapPoints() {
    return widget.interactionPoints
        .map((item) {
          final lat = item['lat'];
          final lon = item['lon'];
          if (lat is! num || lon is! num) {
            return null;
          }

          final id = item['id']?.toString() ??
              '${item['type'] ?? 'interaction'}_${lat}_${lon}';
          final isCurrent = item['isCurrent'] == true ||
              id.contains('-current-');

          return ExternalMapPoint(
            id: id,
            title: item['title']?.toString() ?? AppLocalizations.of(context)!.commonInteraction,
            type: item['type']?.toString() ?? 'response',
            location: Location(
              latitude: lat.toDouble(),
              longitude: lon.toDouble(),
            ),
            isCurrent: isCurrent,
            description: item['description']?.toString(),
            imageUrl: item['imageUrl']?.toString(),
            price: (item['price'] as num?)?.toDouble(),
            currency: item['currency']?.toString(),
            authorName: item['authorName']?.toString(),
            authorAvatar: item['authorAvatar']?.toString(),
          );
        })
        .whereType<ExternalMapPoint>()
        .toList(growable: false);
  }

  void _onAlwaysSchematicMapSettingChanged() {
    if (!mounted) return;
    if (getIt<AppSettingsService>().alwaysSchematicMap) {
      setState(() => _mapViewMode = MapViewMode.standard);
    }
  }

  void _cycleMapViewMode() {
    if (getIt<AppSettingsService>().alwaysSchematicMap) return;
    _dismissMarkerCardIfNeeded();
    setState(() {
      _mapViewMode = switch (_mapViewMode) {
        MapViewMode.standard => MapViewMode.hybrid,
        MapViewMode.hybrid => MapViewMode.satellite,
        MapViewMode.satellite => MapViewMode.standard,
      };
    });

    final label = _mapViewModeLabel(context, _mapViewMode);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.mapViewModeSnackbar(label)),
        duration: const Duration(milliseconds: 1200),
      ),
    );
  }

  String _mapViewModeLabel(BuildContext context, MapViewMode mode) {
    final l10n = AppLocalizations.of(context)!;
    return switch (mode) {
      MapViewMode.standard => l10n.mapViewModeMap,
      MapViewMode.hybrid => l10n.mapViewModeHybrid,
      MapViewMode.satellite => l10n.mapViewModeSatellite,
    };
  }

  IconData _mapViewModeIcon(MapViewMode mode) {
    return switch (mode) {
      MapViewMode.standard => Icons.map_outlined,
      MapViewMode.hybrid => Icons.layers_rounded,
      MapViewMode.satellite => Icons.satellite_alt_outlined,
    };
  }

  @override
  void initState() {
    super.initState();
    _isStartupGateOpened = mapStartupAnimationGate.value;
    mapStartupAnimationGate.addListener(_onStartupAnimationGateChanged);
    getIt<AppSettingsService>().addListener(_onAlwaysSchematicMapSettingChanged);
    _armMapSurfaceGuard();
    WidgetsBinding.instance.addObserver(this);
    _searchController.addListener(_onSearchTextChanged);
    _syncExternalRouteTargetFromWidget();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyPostedListingFocusIfNeeded();
    });

    // Live markers WebSocket service
    _liveMarkersService = LiveMarkersService();
    _liveMarkersSubscription = _liveMarkersService.updates.listen((update) {
      if (!mounted) return;
      // For own markers: position is already driven by local GPS (_ownLiveGpsSubscription).
      // Skip pushLivePosition to avoid restarting the animation mid-way (double-animation jitter).
      if (!_ownLiveKeys.contains(update.key)) {
        _mapContainerKey.currentState?.pushLivePosition(
          update.key,
          update.lat,
          update.lng,
        );
      }
      // Always update bloc state for consistency (used in detail sheets etc.)
      context.read<MapMarkersBloc>().add(
        LiveMarkerPositionUpdated(
          key: update.key,
          lat: update.lat,
          lng: update.lng,
        ),
      );
    });

    _liveStatusSubscription = _liveMarkersService.statusUpdates.listen((update) {
      if (!mounted) return;
      // When paused/expired/stopped, clear the animation so pin snaps to DB position.
      if (update.status == 'paused' || update.status == 'expired' || update.status == 'stopped') {
        _mapContainerKey.currentState?.clearLivePosition(update.key);
      }
      context.read<MapMarkersBloc>().add(
        LiveTrackingStatusUpdated(key: update.key, status: update.status),
      );
    });

    final compose = widget.composeType?.trim().toLowerCase();
    if (compose != null && compose.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final label = switch (compose) {
          'request' => 'request',
          'note' => 'note',
          'event' => 'event',
          _ => compose,
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.mapPostingModeSnackbar(label)),
            duration: const Duration(seconds: 2),
          ),
        );
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isTickerEnabled = TickerMode.of(context);

    if (isTickerEnabled && !_wasTickerEnabled && !_hasInitializedVisibleMap) {
      _armMapSurfaceGuard();
    }

    if (isTickerEnabled && _isStartupGateOpened && !_hasInitializedVisibleMap) {
      _hasInitializedVisibleMap = true;
      _startInitialMapBootstrapFlow(forceRefreshLocation: false);
    }

    _wasTickerEnabled = isTickerEnabled;
    _restartAutoRefreshIfNeeded();
  }

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    final changed =
        oldWidget.initialLatitude != widget.initialLatitude ||
        oldWidget.initialLongitude != widget.initialLongitude ||
        oldWidget.focusMarkerId != widget.focusMarkerId ||
        oldWidget.focusMarkerType != widget.focusMarkerType ||
        oldWidget.initialFocusMarker?.id != widget.initialFocusMarker?.id;
    if (!changed) return;

    _syncExternalRouteTargetFromWidget();
    _initialFocusApplied = false;
    _initialRouteFitted = false;
    _initialSelectionAttempted = false;

    _applyExternalTargetFocus();
    _applyPostedListingFocusIfNeeded();

    _applyMapFilters();
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchDebounce?.cancel();
    _initialBootstrapDelayTimer?.cancel();
    _mapSurfaceGuardTimer?.cancel();
    _deferredFirstCameraFocusTimer?.cancel();
    _deferredCloseRestoreTimer?.cancel();
    _deferredMediaEnableTimer?.cancel();
    _journeyRecenterTimer?.cancel();
    _journeyPositionSubscription?.cancel();
    _liveMarkersSubscription?.cancel();
    _liveStatusSubscription?.cancel();
    _ownLiveGpsSubscription?.cancel();
    _liveMarkersService.dispose();
    mapStartupAnimationGate.removeListener(_onStartupAnimationGateChanged);
    getIt<AppSettingsService>().removeListener(_onAlwaysSchematicMapSettingChanged);
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  /// Sync WebSocket subscriptions with currently loaded live markers.
  void _syncLiveMarkerSubscriptions(List<MapMarker> markers) {
    final liveKeys = <String>{};
    for (final m in markers) {
      if (m.locationType == 'live') {
        liveKeys.add('${m.type.backendType}_${m.id}');
      }
    }

    // ignore: avoid_print
    debugPrint('[LiveSync] total=${markers.length} liveFound=${liveKeys.length} keys=$liveKeys subscribedBefore=${_subscribedLiveKeys.toList()}');

    // Auto-resume GPS push for own live listings (e.g. after hot restart)
    final liveManager = getIt<LiveListingManager>();
    for (final m in markers) {
      if (m.locationType == 'live' && m.isMine) {
        final key = '${m.type.value}_${m.id}';
        if (!liveManager.isActive(type: m.type.backendType, id: m.id.toString())) {
          // ignore: avoid_print
          debugPrint('[LiveSync] auto-resuming GPS for $key');
          liveManager.start(type: m.type.backendType, id: m.id.toString());
        }
      }
    }

    // Compute own (isMine) live keys.
    final ownLiveKeys = <String>{};
    for (final m in markers) {
      if (m.locationType == 'live' && m.isMine) {
        ownLiveKeys.add('${m.type.value}_${m.id}');
      }
    }

    // Start/stop instant local GPS stream for own live markers.
    if (ownLiveKeys.isEmpty) {
      if (_ownLiveGpsSubscription != null) {
        _ownLiveGpsSubscription?.cancel();
        _ownLiveGpsSubscription = null;
        _ownLiveKeys.clear();
      }
    } else if (!setEquals(ownLiveKeys, _ownLiveKeys)) {
      _ownLiveKeys
        ..clear()
        ..addAll(ownLiveKeys);
      _ownLiveGpsSubscription?.cancel();
      _ownLiveGpsSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 1, // 1m — filters GPS jitter, still smooth on screen
        ),
      ).listen((pos) {
        if (!mounted) return;
        for (final key in _ownLiveKeys) {
          _mapContainerKey.currentState?.pushLivePosition(
            key, pos.latitude, pos.longitude);
        }
      });
    }

    // Subscribe to new ones
    for (final key in liveKeys) {
      if (!_subscribedLiveKeys.contains(key)) {
        final parts = key.split('_');
        if (parts.length >= 2) {
          final type = parts[0];
          final id = int.tryParse(parts.sublist(1).join('_'));
          if (id != null) {
            _liveMarkersService.subscribe(type: type, id: id);
          }
        }
        _subscribedLiveKeys.add(key);
      }
    }

    // Unsubscribe from removed ones
    for (final key in List<String>.from(_subscribedLiveKeys)) {
      if (!liveKeys.contains(key)) {
        final parts = key.split('_');
        if (parts.length >= 2) {
          final type = parts[0];
          final id = int.tryParse(parts.sublist(1).join('_'));
          if (id != null) {
            _liveMarkersService.unsubscribe(type: type, id: id);
          }
        }
        _subscribedLiveKeys.remove(key);
      }
    }

    _mapContainerKey.currentState?.notifyLiveMarkersPresent(liveKeys.isNotEmpty);
  }

  void _onStartupAnimationGateChanged() {
    final isOpened = mapStartupAnimationGate.value;
    if (isOpened == _isStartupGateOpened) {
      return;
    }

    _isStartupGateOpened = isOpened;
    if (!_isStartupGateOpened || !mounted) {
      return;
    }

    if (TickerMode.of(context) && !_hasInitializedVisibleMap) {
      _hasInitializedVisibleMap = true;
      _startInitialMapBootstrapFlow(forceRefreshLocation: false);
      if (!widget.showInteractionPointsOnly) {
        _startAutoRefresh();
      }
    }
  }

  void _armMapSurfaceGuard() {
    _mapSurfaceGuardTimer?.cancel();
    if (mounted) {
      setState(() {
        _showMapSurfaceGuard = true;
      });
    } else {
      _showMapSurfaceGuard = true;
    }

    _mapSurfaceGuardTimer = Timer(const Duration(milliseconds: 320), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _showMapSurfaceGuard = false;
      });
    });
  }

  void _startAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
    _autoRefreshInterval = null;
    if (!mounted || !_hasInitializedVisibleMap) return;
    if (widget.showInteractionPointsOnly) return;
    final interval = _resolveAutoRefreshInterval();
    _autoRefreshInterval = interval;
    _autoRefreshTimer = Timer.periodic(interval, (_) {
      if (!mounted) return;
      context.read<MapMarkersBloc>().add(const MapMarkersRefreshRequested());
    });
  }

  Duration _resolveAutoRefreshInterval() {
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    final isVisible = mounted ? TickerMode.of(context) : true;
    final isActive = isVisible && lifecycleState == AppLifecycleState.resumed;
    return isActive
        ? AppConstants.mapAutoRefreshActiveInterval
        : AppConstants.mapAutoRefreshIdleInterval;
  }

  void _restartAutoRefreshIfNeeded() {
    if (!mounted || !_hasInitializedVisibleMap) {
      _autoRefreshTimer?.cancel();
      _autoRefreshTimer = null;
      _autoRefreshInterval = null;
      return;
    }
    final newInterval = _resolveAutoRefreshInterval();
    if (_autoRefreshInterval == newInterval && _autoRefreshTimer != null) {
      return;
    }
    _startAutoRefresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        TickerMode.of(context)) {
      _startInitialMapBootstrapFlow(forceRefreshLocation: true);
    }
    if (!mounted) return;
    _restartAutoRefreshIfNeeded();
  }

  void _startInitialMapBootstrapFlow({required bool forceRefreshLocation}) {
    _hasBootstrappedLocationCamera = false;
    _initialCameraBootstrapCompleted = false;
    _pendingMarkersAfterLocationGrant = true;
    _hasAppliedAvailabilityZoom = false;
    _hasRequestedBootstrapMarkersRefresh = false;
    _availabilityBootstrapRetryCount = 0;
    _isAvailabilityBootstrapInProgress = false;
    _hasUserCameraInteraction = false;

    // In similar-listings mode, skip availability bootstrap entirely so
    // the camera never auto-jumps to the user's GPS location.
    if (widget.showInteractionPointsOnly) {
      _pendingMarkersAfterLocationGrant = false;
      _hasAppliedAvailabilityZoom = true;
      _hasBootstrappedLocationCamera = true;
      _initialCameraBootstrapCompleted = true;
      _applyInitialInteractionPointFocus();
      return;
    }

    final mapBloc = context.read<MapBloc>();
    final mapState = mapBloc.state;
    final hasWarmLocation =
        mapState.currentLocation != null &&
        _isUsableLocation(mapState.currentLocation!);
    final shouldRunMapInit =
        mapState.locationStatus == LocationStatus.initial ||
        (!hasWarmLocation && mapState.locationStatus != LocationStatus.loading);

    if (shouldRunMapInit) {
      mapBloc.add(const MapInitialized());
    }

    if (forceRefreshLocation || !hasWarmLocation) {
      mapBloc.add(const MapLocationRequested());
    }

    _applyMapFilters();
    _applyExternalTargetFocus();

    _initialBootstrapDelayTimer?.cancel();
    final sequence = ++_initialBootstrapSequence;
    _initialBootstrapDelayTimer = Timer(_initialBootstrapAnimationDelay, () {
      if (!mounted || sequence != _initialBootstrapSequence) {
        return;
      }

      final latestMapState = context.read<MapBloc>().state;
      unawaited(_tryBootstrapInitialLocationCamera(latestMapState));

      final latestMarkersState = context.read<MapMarkersBloc>().state;
      unawaited(_tryApplyAvailabilityBootstrap(latestMarkersState));
    });
  }

  /// Centres the camera on the first (current) interaction point when
  /// opening in similar-listings-only mode, without triggering the normal
  /// location-based bootstrap.
  void _applyInitialInteractionPointFocus() {
    if (widget.interactionPoints.isEmpty) return;
    final first = widget.interactionPoints.first;
    final lat = (first['lat'] as num?)?.toDouble();
    final lon = (first['lon'] as num?)?.toDouble();
    if (lat == null || lon == null) return;
    final target = Location(latitude: lat, longitude: lon);
    Future<void>.delayed(const Duration(milliseconds: 420), () {
      if (!mounted) return;
      _mapContainerKey.currentState?.moveToLocation(target, zoom: 14.0);
    });
  }

  void _onSearchTextChanged() {
    _dismissMarkerCardIfNeeded();
    final text = _searchController.text;
    setState(() {
      _showClearSearch = text.isNotEmpty;
      // Скрываем результаты если текст очищен
      if (text.isEmpty) {
        _showSearchResults = false;
      }
    });

    _searchDebounce?.cancel();
    final normalized = text.trim();
    if (normalized.isEmpty) {
      context.read<MapMarkersBloc>().add(const MapMarkersSearchCleared());
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _showSearchResults = true;
      });
      final shouldUseGeocoder =
          _searchScope == _MapSearchScope.map && normalized.length >= 3;
      _requestSearch(normalized, includeGeocoderPlaces: shouldUseGeocoder);
    });
  }

  void _onSearchSubmitted(String value, {bool includeAiSuggestions = true}) {
    _dismissMarkerCardIfNeeded();
    if (value.trim().isNotEmpty) {
      _searchDebounce?.cancel();
      setState(() {
        _showSearchResults = true;
      });
      final shouldUseGeocoder = _searchScope == _MapSearchScope.map;
      _requestSearch(
        value.trim(),
        includeGeocoderPlaces: shouldUseGeocoder,
        includeAiSuggestions: includeAiSuggestions,
      );
    }
  }

  void _requestSearch(
    String query, {
    required bool includeGeocoderPlaces,
    bool includeAiSuggestions = true,
  }) {
    final preferredLocation = context.read<MapBloc>().state.currentLocation;
    final normalizedQuery = query.trim();
    final shouldIncludeGeocoder =
        includeGeocoderPlaces && _searchScope == _MapSearchScope.map;

    context.read<MapMarkersBloc>().add(
      MapMarkersSearchRequested(
        normalizedQuery,
        productsAndServicesOnly:
            _searchScope == _MapSearchScope.productsAndServices,
        includeGeocoderPlaces: shouldIncludeGeocoder,
        includeMarkerMatches:
            _searchScope == _MapSearchScope.productsAndServices,
        includeAiSuggestions: includeAiSuggestions,
        preferredLocation: preferredLocation,
      ),
    );
  }

  void _onSearchScopeChanged(_MapSearchScope scope) {
    _dismissMarkerCardIfNeeded();
    if (_searchScope == scope) {
      return;
    }

    _searchDebounce?.cancel();

    setState(() {
      _searchScope = scope;
      _showSearchResults = _searchController.text.trim().isNotEmpty;
    });

    context.read<MapMarkersBloc>().add(const MapMarkersSearchCleared());

    final activeQuery = _searchController.text.trim();
    if (activeQuery.isNotEmpty) {
      _requestSearch(activeQuery, includeGeocoderPlaces: scope == _MapSearchScope.map);
    }
  }

  void _onClearSearch() {
    _dismissMarkerCardIfNeeded();
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _showSearchResults = false;
      _showClearSearch = false;
    });
    context.read<MapMarkersBloc>().add(const MapMarkersSearchCleared());
  }

  void _onSearchResultTap(SearchResult result) {
    setState(() {
      _showSearchResults = false;
      _showClearSearch = false;
    });
    _searchController.clear();
    FocusScope.of(context).unfocus();

    if (result.isMarker && result.markerId != null) {
      final markerType = result.markerType == null
          ? null
          : MarkerType.fromString(result.markerType!);
      context.read<MapMarkersBloc>().add(
        MapMarkerSelected(result.markerId!, markerType: markerType),
      );
      _mapContainerKey.currentState?.moveToLocation(
        result.location,
        zoom: 17.2,
      );
    } else {
      // Место из Geocoder: BLoC разрешает координаты и эмитит resolvedPlaceLocation.
      // BlocListener выше переместит камеру по полученным координатам.
      context.read<MapMarkersBloc>().add(
        SearchPlaceSelected(result),
      );
    }
  }

  void _moveToUserLocation() {
    _dismissMarkerCardIfNeeded();
    final mapState = context.read<MapBloc>().state;
    if (mapState.hasLocation) {
      final isAndroidDebug =
          kDebugMode && defaultTargetPlatform == TargetPlatform.android;
      _mapContainerKey.currentState?.moveToLocation(
        mapState.currentLocation!,
        zoom: isAndroidDebug ? 17.7 : 18.0,
      );
    } else {
      context.read<MapBloc>().add(const MapLocationRequested());
    }
  }

  bool get _isListingFocusMode =>
      (widget.focusMode ?? '').toLowerCase() == 'listing' ||
      widget.initialFocusMarker != null ||
      ((widget.focusMarkerId ?? '').trim().isNotEmpty &&
          (widget.focusMarkerType ?? '').trim().isNotEmpty);

  void _syncExternalRouteTargetFromWidget() {
    // In similar-listings mode we never want an automatic route to the origin
    // listing — the user did not ask for navigation.
    if (widget.showInteractionPointsOnly || _isListingFocusMode) {
      _externalRouteTarget = null;
      _mapContainerKey.currentState?.setExternalRouteTarget(null);
      return;
    }

    final lat = widget.initialLatitude;
    final lon = widget.initialLongitude;
    if (lat == null || lon == null) {
      _externalRouteTarget = null;
      _mapContainerKey.currentState?.setExternalRouteTarget(null);
      return;
    }

    _externalRouteTarget = Location(latitude: lat, longitude: lon);
    _mapContainerKey.currentState?.setExternalRouteTarget(_externalRouteTarget);
  }

  String _routeModeLabel(BuildContext context, ExternalRouteMode mode) {
    final l10n = AppLocalizations.of(context)!;
    return switch (mode) {
      ExternalRouteMode.driving => l10n.mapRouteModeCar,
      ExternalRouteMode.walking => l10n.mapRouteModeWalk,
      ExternalRouteMode.transit => l10n.mapRouteModeTransit,
    };
  }

  IconData _routeModeIcon(ExternalRouteMode mode) {
    return switch (mode) {
      ExternalRouteMode.driving => Icons.directions_car_rounded,
      ExternalRouteMode.walking => Icons.directions_walk_rounded,
      ExternalRouteMode.transit => Icons.directions_transit_rounded,
    };
  }

  Future<void> _openRoutePlanner(MapMarker marker) async {
    if (_isRoutePlannerOpening) {
      return;
    }

    _isRoutePlannerOpening = true;
    var selectedMode = _activeRouteMode;
    var isPlannerActionInProgress = false;

    if (mounted) {
      setState(() {
        _optimisticSelectedMarker = null;
      });
    }
    context.read<MapMarkersBloc>().add(const MapMarkerDeselected());

    mapRoutePlannerSheetOpen.value = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setModalState) {
              Widget buildModeChip(ExternalRouteMode mode) {
                final active = selectedMode == mode;
                final colorScheme = Theme.of(context).colorScheme;

                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setModalState(() {
                        selectedMode = mode;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 170),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: active
                            ? colorScheme.primaryContainer
                            : colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active
                              ? colorScheme.primary
                              : colorScheme.outlineVariant,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _routeModeIcon(mode),
                            size: 20,
                            color: active
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _routeModeLabel(context, mode),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? colorScheme.onPrimaryContainer
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    14,
                    16,
                    12 + MediaQuery.of(context).viewInsets.bottom,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Center(
                        child: SizedBox(
                          width: 42,
                          child: Divider(thickness: 4),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppLocalizations.of(context)!.mapBuildRouteTitle,
                        style: AdaptiveFonts.copseLike(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        marker.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          buildModeChip(ExternalRouteMode.driving),
                          const SizedBox(width: 8),
                          buildModeChip(ExternalRouteMode.walking),
                          const SizedBox(width: 8),
                          buildModeChip(ExternalRouteMode.transit),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                tapTargetSize: MaterialTapTargetSize.padded,
                              ),
                              onPressed: isPlannerActionInProgress
                                  ? null
                                  : () async {
                                      setModalState(() {
                                        isPlannerActionInProgress = true;
                                      });
                                      Navigator.of(context).pop();
                                      await _applyRouteToMarker(
                                        marker,
                                        selectedMode,
                                        startNavigation: false,
                                      );
                                    },
                              icon: const Icon(Icons.route_rounded, size: 18),
                              label: Text(AppLocalizations.of(context)!.mapRouteBuildButton),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                tapTargetSize: MaterialTapTargetSize.padded,
                              ),
                              onPressed: isPlannerActionInProgress
                                  ? null
                                  : () async {
                                      setModalState(() {
                                        isPlannerActionInProgress = true;
                                      });
                                      Navigator.of(context).pop();
                                      await _applyRouteToMarker(
                                        marker,
                                        selectedMode,
                                        startNavigation: true,
                                      );
                                    },
                              icon: const Icon(
                                Icons.navigation_rounded,
                                size: 18,
                              ),
                              label: Text(AppLocalizations.of(context)!.mapRouteGoButton),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      mapRoutePlannerSheetOpen.value = false;
      _isRoutePlannerOpening = false;
    }
  }

  Future<void> _applyRouteToMarker(
    MapMarker marker,
    ExternalRouteMode mode, {
    required bool startNavigation,
  }) async {
    final target = marker.location;
    final lat = target.latitude;
    final lng = target.longitude;
    final label = Uri.encodeComponent(marker.title);

    final Uri primaryUrl;
    if (defaultTargetPlatform == TargetPlatform.android) {
      primaryUrl = Uri.parse('geo:$lat,$lng?q=$lat,$lng($label)');
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      primaryUrl = Uri.parse('https://maps.apple.com/?daddr=$lat,$lng');
    } else {
      primaryUrl = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');
    }

    final fallbackUrl = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');

    try {
      if (await canLaunchUrl(primaryUrl)) {
        await launchUrl(primaryUrl, mode: LaunchMode.externalApplication);
      } else if (await canLaunchUrl(fallbackUrl)) {
        await launchUrl(fallbackUrl, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
          );
        }
      }
    } catch (e) {
      try {
        if (await canLaunchUrl(fallbackUrl)) {
          await launchUrl(fallbackUrl, mode: LaunchMode.externalApplication);
          return;
        }
      } catch (_) {}
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
        );
      }
    }
  }

  Future<void> _startJourneyMode() async {
    if (_isJourneyActionInProgress) {
      return;
    }

    final marker = _activeRouteMarker;
    if (marker == null) return;

    setState(() {
      _isJourneyActionInProgress = true;
    });

    try {
      final userLocation = context.read<MapBloc>().state.currentLocation;
      if (userLocation != null) {
        _journeyLatestLocation = userLocation;
        await _applyJourneyFollowCamera(from: userLocation, force: true);
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _isJourneyModeActive = true;
        _journeyUserControlUntil = null;
      });

      _startJourneyPositionTracking();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mapJourneyModeStarted(marker.title)),
          duration: const Duration(milliseconds: 1300),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isJourneyActionInProgress = false;
        });
      } else {
        _isJourneyActionInProgress = false;
      }
    }
  }

  void _clearBuiltRoute() {
    _stopJourneyPositionTracking();
    setState(() {
      _activeRouteMarker = null;
      _externalRouteTarget = null;
      _activeRouteCandidates = const <ExternalRouteCandidate>[];
      _activeRouteCandidateIndex = 0;
      _isJourneyModeActive = false;
      _isJourneyActionInProgress = false;
      _lastJourneyCameraUpdateAt = null;
      _journeyUserControlUntil = null;
      _journeyHeadingDegrees = null;
      _journeyLatestLocation = null;
    });
    _mapContainerKey.currentState?.setExternalRouteTarget(null);
  }

  Future<void> _stopJourneyMode() async {
    if (_isJourneyActionInProgress) {
      return;
    }

    setState(() {
      _isJourneyActionInProgress = true;
    });

    try {
      _stopJourneyPositionTracking();
      setState(() {
        _isJourneyModeActive = false;
        _journeyUserControlUntil = null;
        _lastJourneyCameraUpdateAt = null;
      });

      final userLocation = context.read<MapBloc>().state.currentLocation;
      if (userLocation != null) {
        await _mapContainerKey.currentState?.moveToLocation(
          userLocation,
          zoom: 18.0,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.mapJourneyModeStopped),
            duration: const Duration(milliseconds: 1200),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isJourneyActionInProgress = false;
        });
      } else {
        _isJourneyActionInProgress = false;
      }
    }
  }

  void _startJourneyPositionTracking() {
    _journeyPositionSubscription?.cancel();
    _journeyPositionSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 1,
          ),
        ).listen((position) {
          if (!_isJourneyModeActive) {
            return;
          }

          final previousLocation = _journeyLatestLocation;
          final from = Location(
            latitude: position.latitude,
            longitude: position.longitude,
          );
          _journeyLatestLocation = from;

          final gpsHeading = _sanitizeGpsHeading(position);
          final movementHeading = _estimateHeadingFromMovement(
            previousLocation,
            from,
          );
          final resolvedHeading = gpsHeading ?? movementHeading;
          if (resolvedHeading != null) {
            _journeyHeadingDegrees = _smoothHeading(
              _journeyHeadingDegrees,
              resolvedHeading,
            );
          }

          if (mounted) {
            final now = DateTime.now();
            final last = _lastJourneyMetricsUiUpdateAt;
            if (last == null ||
                now.difference(last) >= const Duration(milliseconds: 700)) {
              _lastJourneyMetricsUiUpdateAt = now;
              setState(() {});
            }
          }

          unawaited(
            _applyJourneyFollowCamera(
              from: from,
              headingOverride: _journeyHeadingDegrees,
            ),
          );
        });
  }

  void _stopJourneyPositionTracking() {
    _journeyPositionSubscription?.cancel();
    _journeyPositionSubscription = null;
    _journeyRecenterTimer?.cancel();
    _journeyRecenterTimer = null;
    _lastJourneyMetricsUiUpdateAt = null;
  }

  bool _isJourneyManualCameraWindowActive() {
    final until = _journeyUserControlUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  double? _normalizeHeading(double? heading) {
    if (heading == null || heading.isNaN || !heading.isFinite) {
      return null;
    }
    final normalized = heading % 360.0;
    return normalized < 0 ? normalized + 360.0 : normalized;
  }

  double? _sanitizeGpsHeading(Position position) {
    final heading = position.heading;
    if (!heading.isFinite || heading.isNaN) {
      return null;
    }

    // Geolocator may report -1 when heading is unavailable.
    if (heading < 0.0 || heading > 360.0) {
      return null;
    }

    return _normalizeHeading(heading);
  }

  double? _estimateHeadingFromMovement(Location? from, Location to) {
    if (from == null) {
      return null;
    }

    final meters = from.distanceTo(to) * 1000.0;
    if (meters < 1.5) {
      return null;
    }

    return _bearingBetween(from, to);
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

  double _shortestAngleDelta(double from, double to) {
    return ((to - from + 540.0) % 360.0) - 180.0;
  }

  double _smoothHeading(double? previous, double next) {
    final normalizedNext = _normalizeHeading(next) ?? next;
    final normalizedPrevious = _normalizeHeading(previous);
    if (normalizedPrevious == null) {
      return normalizedNext;
    }

    final delta = _shortestAngleDelta(normalizedPrevious, normalizedNext);
    // 0.35 keeps turn response fast enough while reducing jitter.
    return _normalizeHeading(normalizedPrevious + delta * 0.35)!;
  }

  void _scheduleJourneyAutoRecenter() {
    _journeyRecenterTimer?.cancel();
    _journeyRecenterTimer = Timer(_journeyManualCameraTimeout, () {
      if (!mounted || !_isJourneyModeActive) {
        return;
      }

      _journeyUserControlUntil = null;
      final from =
          _journeyLatestLocation ??
          context.read<MapBloc>().state.currentLocation;
      if (from == null) {
        return;
      }

      unawaited(
        _applyJourneyFollowCamera(
          from: from,
          headingOverride: _journeyHeadingDegrees,
          force: true,
        ),
      );
    });
  }

  Future<void> _applyJourneyFollowCamera({
    required Location from,
    double? headingOverride,
    bool force = false,
  }) async {
    if (!_isJourneyModeActive && !force) {
      return;
    }

    final marker = _activeRouteMarker;
    if (marker == null) {
      return;
    }

    // Keep journey camera locked to navigation heading even when map engines
    // emit noisy camera callbacks during programmatic moves.
    _journeyUserControlUntil = null;

    final now = DateTime.now();
    final last = _lastJourneyCameraUpdateAt;
    if (!force &&
        last != null &&
        now.difference(last) < const Duration(milliseconds: 600)) {
      return;
    }

    _lastJourneyCameraUpdateAt = now;
    await _mapContainerKey.currentState?.activateJourneyPerspective(
      from: from,
      to: marker.location,
      headingDegrees: _normalizeHeading(
        headingOverride ?? _journeyHeadingDegrees,
      ),
      animated: force,
    );
  }

  Future<void> _syncJourneyCamera(MapState state) async {
    if (!_isJourneyModeActive || !state.hasLocation) {
      return;
    }

    _journeyLatestLocation = state.currentLocation!;
    await _applyJourneyFollowCamera(
      from: state.currentLocation!,
      headingOverride: _journeyHeadingDegrees,
    );
  }

  void _onExternalRouteCandidatesChanged(List<ExternalRouteCandidate> routes) {
    if (!mounted) {
      return;
    }

    setState(() {
      _activeRouteCandidates = routes;
      if (_activeRouteCandidateIndex >= routes.length) {
        _activeRouteCandidateIndex = 0;
      }
    });
  }

  void _selectExternalRouteCandidate(int index) {
    if (index < 0 || index >= _activeRouteCandidates.length) {
      return;
    }

    setState(() {
      _activeRouteCandidateIndex = index;
    });
    _mapContainerKey.currentState?.setSelectedExternalRouteIndex(index);
  }

  ExternalRouteCandidate? _selectedRouteCandidate() {
    if (_activeRouteCandidates.isEmpty) {
      return null;
    }

    final safeIndex = _activeRouteCandidateIndex.clamp(
      0,
      _activeRouteCandidates.length - 1,
    );
    return _activeRouteCandidates[safeIndex];
  }

  List<Location> _selectedRoutePoints() {
    final selected = _selectedRouteCandidate();
    if (selected != null && selected.points.length >= 2) {
      return selected.points;
    }

    final current =
        _journeyLatestLocation ?? context.read<MapBloc>().state.currentLocation;
    final marker = _activeRouteMarker;
    if (current == null || marker == null) {
      return const <Location>[];
    }
    return <Location>[current, marker.location];
  }

  double _estimateDistanceMeters(List<Location> points) {
    if (points.length < 2) {
      return 0.0;
    }

    double total = 0.0;
    for (int i = 1; i < points.length; i++) {
      total += points[i - 1].distanceTo(points[i]) * 1000.0;
    }
    return total;
  }

  String _formatDistanceLabel(double meters) {
    if (meters < 950) {
      return '${meters.round()} m';
    }
    final km = meters / 1000.0;
    final precision = km < 10.0 ? 1 : 0;
    return '${km.toStringAsFixed(precision)} km';
  }

  Duration _estimateDurationByMode(double meters, ExternalRouteMode mode) {
    final speedKmh = switch (mode) {
      ExternalRouteMode.driving => 42.0,
      ExternalRouteMode.walking => 5.0,
      ExternalRouteMode.transit => 24.0,
    };
    final hours = (meters / 1000.0) / speedKmh;
    final minutes = (hours * 60).round().clamp(1, 24 * 60);
    return Duration(minutes: minutes);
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

  int? _parseDurationMinutes(String? label) {
    if (label == null || label.trim().isEmpty) {
      return null;
    }

    final text = label.toLowerCase();
    final hourMatch = RegExp(r'(\d+)\s*(h|hr|hour|hours|ч)').firstMatch(text);
    final minuteMatch = RegExp(
      r'(\d+)\s*(m|min|mins|minute|minutes|м)',
    ).firstMatch(text);

    final hours = hourMatch != null
        ? int.tryParse(hourMatch.group(1) ?? '') ?? 0
        : 0;
    final minutes = minuteMatch != null
        ? int.tryParse(minuteMatch.group(1) ?? '') ?? 0
        : 0;

    final total = hours * 60 + minutes;
    if (total > 0) {
      return total;
    }

    final fallback = RegExp(r'(\d+)').firstMatch(text);
    return fallback != null ? int.tryParse(fallback.group(1) ?? '') : null;
  }

  ({double total, double remaining, double progress}) _journeyDistanceProgress(
    Location current,
    List<Location> points,
  ) {
    final totalMeters = _estimateDistanceMeters(points);
    if (points.length < 2 || totalMeters <= 1) {
      return (total: totalMeters, remaining: 0.0, progress: 1.0);
    }

    int nearestIndex = 0;
    double nearestMeters = double.infinity;
    for (int i = 0; i < points.length; i++) {
      final meters = current.distanceTo(points[i]) * 1000.0;
      if (meters < nearestMeters) {
        nearestMeters = meters;
        nearestIndex = i;
      }
    }

    final remainingAlong = _estimateDistanceMeters(
      points.sublist(nearestIndex),
    );
    final remaining = (remainingAlong + nearestMeters).clamp(0.0, totalMeters);
    final progress = ((totalMeters - remaining) / totalMeters).clamp(0.0, 1.0);
    return (total: totalMeters, remaining: remaining, progress: progress);
  }

  Duration _journeyRemainingDuration(
    double remainingMeters,
    double totalMeters,
  ) {
    final selected = _selectedRouteCandidate();
    final totalMinutes = _parseDurationMinutes(selected?.durationLabel);
    if (totalMinutes != null && totalMeters > 1) {
      final ratio = (remainingMeters / totalMeters).clamp(0.0, 1.0);
      final remainingMinutes = (totalMinutes * ratio).round().clamp(
        1,
        totalMinutes,
      );
      return Duration(minutes: remainingMinutes);
    }
    return _estimateDurationByMode(remainingMeters, _activeRouteMode);
  }

  Widget _buildJourneyPanel() {
    final marker = _activeRouteMarker;
    if (marker == null) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;
    final current =
        _journeyLatestLocation ?? context.read<MapBloc>().state.currentLocation;
    final routePoints = _selectedRoutePoints();
    final hasProgress = current != null && routePoints.length >= 2;
    final progressData = hasProgress
        ? _journeyDistanceProgress(current!, routePoints)
        : null;
    final remainingMeters = progressData?.remaining ?? 0.0;
    final remainingDuration = progressData != null
        ? _journeyRemainingDuration(progressData.remaining, progressData.total)
        : Duration.zero;
    final progressValue = progressData?.progress ?? 0.0;

    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colorScheme.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _routeModeIcon(_activeRouteMode),
                    size: 20,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context)!.mapRouteLabel(_routeModeLabel(context, _activeRouteMode)),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        marker.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        hasProgress
                            ? AppLocalizations.of(context)!.mapRemaining('${_formatDistanceLabel(remainingMeters)} • ${_formatDurationLabel(remainingDuration)}')
                            : AppLocalizations.of(context)!.mapPreparingRoute,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _isJourneyActionInProgress
                      ? null
                      : _clearBuiltRoute,
                  child: Text(AppLocalizations.of(context)!.mapClearRoute),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: _isJourneyActionInProgress
                      ? null
                      : _isJourneyModeActive
                      ? () {
                          unawaited(_stopJourneyMode());
                        }
                      : _startJourneyMode,
                  child: _isJourneyActionInProgress
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isJourneyModeActive ? AppLocalizations.of(context)!.mapStopButton : AppLocalizations.of(context)!.mapGoButton),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final clampedProgress = hasProgress
                    ? progressValue.clamp(0.0, 1.0)
                    : 0.0;
                final width = constraints.maxWidth;
                final arrowSize = 18.0;
                final arrowLeft =
                    (width - arrowSize) * (clampedProgress as double);

                return SizedBox(
                  height: 18,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: clampedProgress,
                          child: Container(
                            decoration: BoxDecoration(
                              color: colorScheme.primary.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: arrowLeft,
                        top: -3,
                        child: Container(
                          width: arrowSize,
                          height: arrowSize,
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 5,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Transform.rotate(
                            angle: math.pi / 2,
                            child: Icon(
                              Icons.navigation_rounded,
                              size: 11,
                              color: colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (_activeRouteCandidates.isNotEmpty) ...[
              const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  Widget buildRouteCard(int index) {
                    final route = _activeRouteCandidates[index];
                    final selected = index == _activeRouteCandidateIndex;
                    final distanceText =
                        route.distanceLabel ??
                        _formatDistanceLabel(
                          _estimateDistanceMeters(route.points),
                        );
                    final durationText =
                        route.durationLabel ??
                        _formatDurationLabel(
                          _estimateDurationByMode(
                            _estimateDistanceMeters(route.points),
                            _activeRouteMode,
                          ),
                        );

                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        _selectExternalRouteCandidate(index);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 170),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? colorScheme.primaryContainer
                              : colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? colorScheme.primary
                                : colorScheme.outlineVariant,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              AppLocalizations.of(context)!.mapRouteAlt(index + 1),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? colorScheme.onPrimaryContainer
                                    : colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$durationText • $distanceText',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: selected
                                    ? colorScheme.onPrimaryContainer
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (_activeRouteCandidates.length <= 3) {
                    return Row(
                      children: List<Widget>.generate(
                        _activeRouteCandidates.length,
                        (index) {
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right:
                                    index == _activeRouteCandidates.length - 1
                                    ? 0
                                    : 8,
                              ),
                              child: SizedBox(
                                height: 56,
                                child: buildRouteCard(index),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  }

                  return SizedBox(
                    height: 56,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _activeRouteCandidates.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        return SizedBox(
                          width: 150,
                          child: buildRouteCard(index),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _applyExternalTargetFocus() {
    final target = _externalRouteTarget;
    if (target == null) return;

    Future<void>.delayed(const Duration(milliseconds: 420), () {
      if (!mounted || _initialFocusApplied || _hasUserCameraInteraction) {
        return;
      }
      _mapContainerKey.currentState?.setExternalRouteTarget(target);
      _mapContainerKey.currentState?.moveToLocation(target, zoom: 16.0);
      _initialFocusApplied = true;
    });
  }

  void _onUserCameraInteraction() {
    if (_isJourneyModeActive) {
      _journeyUserControlUntil = DateTime.now().add(
        _journeyManualCameraTimeout,
      );
      _scheduleJourneyAutoRecenter();
      return;
    }

    // Some devices emit camera-move callbacks during map bootstrap
    // (before any real user gesture). Ignore them until the first
    // location-driven camera bootstrap has been attempted.
    if (!_hasBootstrappedLocationCamera) {
      return;
    }

    if (_hasUserCameraInteraction) {
      return;
    }

    _hasUserCameraInteraction = true;
    _pendingMarkersAfterLocationGrant = false;
    _hasAppliedAvailabilityZoom = true;
  }

  void _scheduleInitialLocationBootstrapRetry() {
    if (_initialLocationBootstrapRetryScheduled) {
      return;
    }

    _initialLocationBootstrapRetryScheduled = true;
    Future<void>.delayed(const Duration(milliseconds: 240), () {
      _initialLocationBootstrapRetryScheduled = false;
      if (!mounted ||
          _hasBootstrappedLocationCamera ||
          _hasUserCameraInteraction) {
        return;
      }

      final latestState = context.read<MapBloc>().state;
      unawaited(_tryBootstrapInitialLocationCamera(latestState));
    });
  }

  Future<void> _tryBootstrapInitialLocationCamera(MapState state) async {
    if (_hasBootstrappedLocationCamera ||
        _hasUserCameraInteraction ||
        _isInitialCameraBootstrapInProgress) {
      return;
    }

    if (state.locationStatus != LocationStatus.loaded ||
        state.currentLocation == null) {
      return;
    }

    final location = state.currentLocation!;
    if (!_isUsableLocation(location)) {
      if (!_hasRequestedRefreshForInvalidLocation) {
        _hasRequestedRefreshForInvalidLocation = true;
        context.read<MapBloc>().add(const MapLocationRequested());
      }
      return;
    }

    _hasRequestedRefreshForInvalidLocation = false;

    if (!(_mapContainerKey.currentState?.isReady ?? false)) {
      _scheduleInitialLocationBootstrapRetry();
      return;
    }

    _isInitialCameraBootstrapInProgress = true;

    _hasBootstrappedLocationCamera = true;
    _initialCameraBootstrapCompleted = false;
    _pendingMarkersAfterLocationGrant = true;
    _hasAppliedAvailabilityZoom = false;
    _hasRequestedBootstrapMarkersRefresh = false;
    _availabilityBootstrapRetryCount = 0;
    _isAvailabilityBootstrapInProgress = false;
    _applyMapFilters();

    try {
      final target = _externalRouteTarget;
      if (target != null) {
        _mapContainerKey.currentState?.setExternalRouteTarget(target);
        if (!_initialRouteFitted) {
          await _mapContainerKey.currentState?.fitLocations([location, target]);
          _initialRouteFitted = true;
        }
        _initialCameraBootstrapCompleted = true;
        final markersState = context.read<MapMarkersBloc>().state;
        unawaited(_tryApplyAvailabilityBootstrap(markersState));
        return;
      }

      // Keep startup animation single-phase: do not jump to user location first.
      // Availability bootstrap will animate framing for [user + nearest posts].
      _initialCameraBootstrapCompleted = true;
      final markersState = context.read<MapMarkersBloc>().state;
      unawaited(_tryApplyAvailabilityBootstrap(markersState));
    } finally {
      _isInitialCameraBootstrapInProgress = false;
    }
  }

  void _trySelectInitialTargetMarker(MapMarkersState state) {
    if (_initialSelectionAttempted) return;

    // Prefer explicit focus from a successful post.
    final focusId = (widget.focusMarkerId ?? '').trim();
    final focusTypeRaw = (widget.focusMarkerType ?? '').trim();
    if (focusId.isNotEmpty && focusTypeRaw.isNotEmpty) {
      final focusType = MarkerType.fromString(focusTypeRaw);
      MapMarker? match;
      for (final marker in state.markers) {
        if (marker.id.toString() == focusId && marker.type == focusType) {
          match = marker;
          break;
        }
      }
      if (match != null) {
        _initialSelectionAttempted = true;
        setState(() => _optimisticSelectedMarker = null);
        context.read<MapMarkersBloc>().add(
          MapMarkerSelected(match.id, markerType: match.type),
        );
        unawaited(_moveCameraForCard(match));
        return;
      }
      // Marker may still be pending classification / not in viewport yet —
      // keep optimistic card and retry on later marker updates.
      return;
    }

    final target = _externalRouteTarget;
    if (target == null || state.markers.isEmpty) return;

    MapMarker? nearest;
    double? nearestDistance;
    for (final marker in state.markers) {
      final distance = marker.location.distanceTo(target);
      if (nearestDistance == null || distance < nearestDistance) {
        nearest = marker;
        nearestDistance = distance;
      }
    }

    _initialSelectionAttempted = true;

    if (nearest != null && (nearestDistance ?? 999) <= 1.2) {
      context.read<MapMarkersBloc>().add(
        MapMarkerSelected(nearest.id, markerType: nearest.type),
      );
    }
  }

  void _applyPostedListingFocusIfNeeded() {
    if (!_isListingFocusMode) return;

    final marker = widget.initialFocusMarker;
    final lat = marker?.latitude ?? widget.initialLatitude;
    final lon = marker?.longitude ?? widget.initialLongitude;

    if (marker != null && _optimisticSelectedMarker?.id != marker.id) {
      setState(() {
        _optimisticSelectedMarker = marker;
      });
      _lastHandledSelectedMarkerKey = '${marker.type.value}_${marker.id}';
      _markerFocusAnchor = marker.location;
    }

    if (lat == null || lon == null) return;

    Future<void>.delayed(const Duration(milliseconds: 360), () {
      if (!mounted) return;
      final target = Location(latitude: lat, longitude: lon);
      _mapContainerKey.currentState?.moveToLocation(target, zoom: 16.6);
      if (marker != null) {
        unawaited(_moveCameraForCard(marker));
      }
    });
  }

  /// Центрирует камеру так, чтобы пин был виден под карточкой.
  /// Избегаем агрессивного зума при тапе, чтобы не провоцировать
  /// тяжелый декод тайлов и микрофриз на первом выборе.
  Future<void> _moveCameraForCard(MapMarker marker) async {
    final mapState = _mapContainerKey.currentState;
    final currentZoom = mapState?.currentZoom ?? 15.0;
    final markerKey = '${marker.type.value}_${marker.id}';
    final isAndroidDebug =
        kDebugMode && defaultTargetPlatform == TargetPlatform.android;
    final focusZoom = isAndroidDebug ? 16.2 : 16.6;
    final maxFocusZoom = isAndroidDebug ? 17.2 : 17.6;
    final maxZoomStep = isAndroidDebug ? 0.35 : 0.45;
    double targetZoom;
    if (currentZoom < focusZoom) {
      targetZoom = focusZoom;
    } else if (currentZoom < maxFocusZoom) {
      targetZoom = (currentZoom + maxZoomStep).clamp(focusZoom, maxFocusZoom);
    } else {
      targetZoom = currentZoom;
    }

    Location cameraLocationForZoom(double zoom) {
      final screenSize = MediaQuery.sizeOf(context);
      // Keep selected pin clearly visible in the lower-left free area under the card.
      final shiftXPixels = (screenSize.width * 0.35).clamp(130.0, 250.0);
      final shiftYPixels = (screenSize.height * 0.43).clamp(220.0, 390.0);
      final latitude = marker.latitude;
      final cosLat = math.cos(latitude * math.pi / 180.0).abs().clamp(0.2, 1.0);
      final metersPerPixel =
          (156543.03392 * cosLat) / math.pow(2.0, zoom).toDouble();
      final shiftXMeters = metersPerPixel * shiftXPixels;
      final shiftYMeters = metersPerPixel * shiftYPixels;
      final metersPerLonDegree = 111320.0 * cosLat;
      final offsetLongitude = shiftXMeters / metersPerLonDegree;
      final offsetLatitude = shiftYMeters / 111320.0;

      return Location(
        latitude: marker.latitude + offsetLatitude,
        longitude: marker.longitude + offsetLongitude,
      );
    }

    final targetLocation = cameraLocationForZoom(targetZoom);
    final currentCenter = mapState?.currentCameraCenter;
    final zoomDelta = (currentZoom - targetZoom).abs();
    final centerDeltaKm = currentCenter == null
        ? double.infinity
        : currentCenter.distanceTo(targetLocation);
    final isNoOpMove = zoomDelta < 0.05 && centerDeltaKm < 0.003;

    final shouldDeferInitialFocusOnce =
        !_hasDeferredInitialCameraFocus &&
        defaultTargetPlatform == TargetPlatform.android &&
        _tapFlowId <= 1 &&
        currentZoom < focusZoom;

    if (shouldDeferInitialFocusOnce) {
      _hasDeferredInitialCameraFocus = true;
      _traceTap(
        'camera_deferred marker=${marker.type.value}_${marker.id} currentZoom=${currentZoom.toStringAsFixed(2)} targetZoom=${targetZoom.toStringAsFixed(2)}',
      );

      _deferredFirstCameraFocusTimer?.cancel();
      _deferredFirstCameraFocusTimer = Timer(
        const Duration(milliseconds: 130),
        () async {
          if (!mounted || _lastHandledSelectedMarkerKey != markerKey) {
            return;
          }

          _traceTap(
            'camera_start marker=${marker.type.value}_${marker.id} currentZoom=${currentZoom.toStringAsFixed(2)} targetZoom=${targetZoom.toStringAsFixed(2)} (deferred)',
          );

          await _mapContainerKey.currentState?.moveToLocation(
            targetLocation,
            zoom: targetZoom,
          );

          if (_lastHandledSelectedMarkerKey == markerKey) {
            _traceTap(
              'camera_end marker=${marker.type.value}_${marker.id} (deferred)',
            );
          }
        },
      );
      return;
    }

    _traceTap(
      'camera_start marker=${marker.type.value}_${marker.id} currentZoom=${currentZoom.toStringAsFixed(2)} targetZoom=${targetZoom.toStringAsFixed(2)}',
    );

    if (isNoOpMove) {
      _traceTap(
        'camera_end marker=${marker.type.value}_${marker.id} (skipped no-op move)',
      );
      return;
    }

    await _mapContainerKey.currentState?.moveToLocation(
      targetLocation,
      zoom: targetZoom,
    );

    if (_lastHandledSelectedMarkerKey == markerKey) {
      _traceTap('camera_end marker=${marker.type.value}_${marker.id}');
    }
  }

  Future<void> _restoreZoomAfterMarkerCardClosed() async {
    _closeFlowId += 1;
    _closeFlowStopwatch = Stopwatch()..start();

    final previousZoom = _zoomBeforeMarkerFocus;
    if (previousZoom == null) {
      return;
    }

    final currentZoom = _mapContainerKey.currentState?.currentZoom;
    if (currentZoom != null && (currentZoom - previousZoom).abs() < 0.12) {
      _zoomBeforeMarkerFocus = null;
      _markerFocusAnchor = null;
      return;
    }

    _traceClose(
      'restore_start currentZoom=${currentZoom?.toStringAsFixed(2) ?? 'n/a'} targetZoom=${previousZoom.toStringAsFixed(2)}',
    );

    await _mapContainerKey.currentState?.setZoomKeepingCenter(
      previousZoom,
      fallbackCenter: _markerFocusAnchor,
    );

    _traceClose('restore_end');

    _zoomBeforeMarkerFocus = null;
    _markerFocusAnchor = null;
  }

  void _onMapMarkerTapImmediate(MapMarker marker) {
    _tapFlowId += 1;
    _tapFlowStopwatch = Stopwatch()..start();
    _traceTap('tap_received marker=${marker.type.value}_${marker.id}');

    _precacheMarkerMedia(marker);

    final deferMediaThisSelection = _needsFirstCardLightMode;
    setState(() {
      _optimisticSelectedMarker = marker;
      _deferSelectedMarkerMedia = deferMediaThisSelection;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _traceTap('card_frame_rendered');

      if (!mounted || !_deferSelectedMarkerMedia) {
        return;
      }

      _deferredMediaEnableTimer?.cancel();
      _deferredMediaEnableTimer = Timer(const Duration(milliseconds: 90), () {
        if (!mounted || !_deferSelectedMarkerMedia) {
          return;
        }

        setState(() {
          _deferSelectedMarkerMedia = false;
          _needsFirstCardLightMode = false;
        });
      });
    });

    final selectedKey = '${marker.type.value}_${marker.id}';
    final previousKey = _lastHandledSelectedMarkerKey;

    if (previousKey == null) {
      _zoomBeforeMarkerFocus = _mapContainerKey.currentState?.currentZoom;
      _markerFocusAnchor = marker.location;
    }

    _lastHandledSelectedMarkerKey = selectedKey;
    unawaited(_moveCameraForCard(marker));
  }

  void _onSelectedMarkerCloseImmediate() {
    _closeFlowId += 1;
    _closeFlowStopwatch = Stopwatch()..start();
    _traceClose('close_received');

    setState(() {
      _optimisticSelectedMarker = null;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _traceClose('card_close_frame_rendered');
    });

    if (_lastHandledSelectedMarkerKey != null) {
      _lastHandledSelectedMarkerKey = null;
      _deferredCloseRestoreTimer?.cancel();
      // Let card close frame render first, then perform camera restore.
      _deferredCloseRestoreTimer = Timer(const Duration(milliseconds: 110), () {
        if (!mounted) {
          return;
        }
        unawaited(_restoreZoomAfterMarkerCardClosed());
      });
    }

    if (_deferSelectedMarkerMedia) {
      _deferredMediaEnableTimer?.cancel();
      setState(() {
        _deferSelectedMarkerMedia = false;
        _needsFirstCardLightMode = false;
      });
    }

    context.read<MapMarkersBloc>().add(const MapMarkerDeselected());
  }

  void _dismissMarkerCardIfNeeded() {
    final bloc = context.read<MapMarkersBloc>();
    if (_optimisticSelectedMarker != null ||
        bloc.state.selectedMarker != null) {
      setState(() {
        _optimisticSelectedMarker = null;
      });
      bloc.add(const MapMarkerDeselected());
    }
  }

  void _onMapLongPress(Location location) {
    final now = DateTime.now();
    final last = _lastLongPressAt;
    if (last != null &&
        now.difference(last) < const Duration(milliseconds: 1500)) {
      return;
    }
    _lastLongPressAt = now;
    _dismissMarkerCardIfNeeded();
    showPlusActionsSheet(
      context,
      initialLatitude: location.latitude,
      initialLongitude: location.longitude,
    );
  }

  void _handleMarkerSelectionTransition(MapMarkersState state) {
    final selected = state.selectedMarker;
    final previousKey = _lastHandledSelectedMarkerKey;

    if (selected == null) {
      if (previousKey != null) {
        unawaited(_restoreZoomAfterMarkerCardClosed());
      }
      _lastHandledSelectedMarkerKey = null;
      return;
    }

    final selectedKey = '${selected.type.value}_${selected.id}';

    if (selectedKey == previousKey) {
      return;
    }

    if (previousKey == null) {
      _zoomBeforeMarkerFocus = _mapContainerKey.currentState?.currentZoom;
      _markerFocusAnchor = selected.location;
    }

    _lastHandledSelectedMarkerKey = selectedKey;
    unawaited(_moveCameraForCard(selected));
  }

  void _tryPrewarmMarkerCard(MapMarkersState state) {
    if (_hasPrewarmedMarkerCard ||
        state.status != MarkersStatus.loaded ||
        state.displayMarkers.isEmpty ||
        state.selectedMarker != null ||
        _optimisticSelectedMarker != null) {
      return;
    }

    MapMarker candidate = state.displayMarkers.first;
    for (final marker in state.displayMarkers) {
      if (marker.imageUrl?.trim().isNotEmpty == true) {
        candidate = marker;
        break;
      }
    }

    var warmedCount = 0;
    for (final marker in state.displayMarkers) {
      final hasImage = marker.imageUrl?.trim().isNotEmpty == true;
      final hasAvatar = marker.authorAvatar?.trim().isNotEmpty == true;
      if (!hasImage && !hasAvatar) {
        continue;
      }

      _precacheMarkerMedia(marker);
      warmedCount += 1;
      if (warmedCount >= 8) {
        break;
      }
    }

    _precacheMarkerMedia(candidate);

    _hasPrewarmedMarkerCard = true;
    setState(() {
      _cardWarmupMarker = candidate;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _cardWarmupMarker = null;
      });
    });
  }

  void _precacheMarkerMedia(MapMarker marker) {
    // Collect all image URLs: prefer the full list, fall back to single imageUrl.
    final allImageUrls = marker.imageUrls.isNotEmpty
        ? marker.imageUrls
        : (marker.imageUrl != null && marker.imageUrl!.trim().isNotEmpty
            ? [marker.imageUrl!.trim()]
            : <String>[]);

    for (final imageUrl in allImageUrls) {
      final url = imageUrl.trim();
      if (url.isEmpty) continue;
      final provider = ResizeImage.resizeIfNeeded(
        520,
        280,
        CachedNetworkImageProvider(url),
      );
      // If the image was evicted from Flutter's memory imageCache, remove it
      // from the warmed-set so it can be re-warmed on the next tap.
      final cacheStatus = PaintingBinding.instance.imageCache.statusForKey(provider);
      if (!cacheStatus.pending && !cacheStatus.keepAlive && !cacheStatus.live) {
        _warmedMarkerImageUrls.remove(url);
      }
      if (_warmedMarkerImageUrls.add(url)) {
        unawaited(precacheImage(provider, context));
      }
    }

    final avatarUrl = marker.authorAvatar?.trim();
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      final resolvedAvatarUrl = ApiConstants.resolveMediaUrl(avatarUrl);
      final avatarProvider =
          CachedNetworkImageProvider(resolvedAvatarUrl, maxHeight: 64, maxWidth: 64);
      final avatarStatus =
          PaintingBinding.instance.imageCache.statusForKey(avatarProvider);
      if (!avatarStatus.pending && !avatarStatus.keepAlive && !avatarStatus.live) {
        _warmedMarkerAvatarUrls.remove(avatarUrl);
      }
      if (_warmedMarkerAvatarUrls.add(avatarUrl)) {
        unawaited(precacheImage(avatarProvider, context));
      }
    }
  }

  void _applyMapFilters() {
    final markersBloc = context.read<MapMarkersBloc>();
    final markersState = markersBloc.state;
    final currentTypes = markersState.selectedTypes.isNotEmpty
        ? markersState.selectedTypes
        : {markersState.selectedType};

    if (!setEquals(currentTypes, _activeFilterTypes)) {
      markersBloc.add(MapMarkersTypesChanged(_activeFilterTypes));
    }
  }

  Future<bool> _applyAvailabilityZoom(MapMarkersState markersState) async {
    if (_hasUserCameraInteraction) {
      return false;
    }

    if (!(_mapContainerKey.currentState?.isReady ?? false)) {
      return false;
    }

    final userLocation = context.read<MapBloc>().state.currentLocation;
    if (userLocation == null) {
      return false;
    }

    if (!_isUsableLocation(userLocation)) {
      return false;
    }

    final markers = markersState.displayMarkers
        .where(
          (marker) =>
              marker.type == MarkerType.job ||
              marker.type == MarkerType.service ||
              marker.type == MarkerType.product,
        )
        .toList(growable: false);

    if (markers.isNotEmpty) {
      final nearestMarkers = markers.toList(growable: false)
        ..sort(
          (a, b) => a.location
              .distanceTo(userLocation)
              .compareTo(b.location.distanceTo(userLocation)),
        );

      final markersToFrame = nearestMarkers
          .take(_nearestPostsForAutoFrame)
          .toList(growable: false);

      final locationsToFrame = <Location>[
        userLocation,
        ...markersToFrame.map((marker) => marker.location),
      ];

      await _mapContainerKey.currentState?.fitLocations(locationsToFrame);

      final currentZoom = _mapContainerKey.currentState?.currentZoom;
      if (currentZoom != null && currentZoom > _maxAutoFrameZoom) {
        await _mapContainerKey.currentState?.setZoomKeepingCenter(
          _maxAutoFrameZoom,
          fallbackCenter: userLocation,
        );
      }
      return true;
    }

    await _mapContainerKey.currentState?.moveToLocation(
      userLocation,
      zoom: _cityOverviewZoom,
    );
    return false;
  }

  void _scheduleAvailabilityBootstrapRetry() {
    if (_availabilityBootstrapRetryCount >= _availabilityBootstrapMaxRetries) {
      return;
    }

    _availabilityBootstrapRetryCount += 1;
    Future<void>.delayed(_availabilityBootstrapRetryDelay, () {
      if (!mounted ||
          !_pendingMarkersAfterLocationGrant ||
          _hasAppliedAvailabilityZoom) {
        return;
      }

      final latestMarkersState = context.read<MapMarkersBloc>().state;
      unawaited(_tryApplyAvailabilityBootstrap(latestMarkersState));
    });
  }

  Future<void> _tryApplyAvailabilityBootstrap(MapMarkersState state) async {
    if (_isAvailabilityBootstrapInProgress ||
        !_pendingMarkersAfterLocationGrant ||
        _hasAppliedAvailabilityZoom) {
      return;
    }

    if (!_initialCameraBootstrapCompleted) {
      _scheduleAvailabilityBootstrapRetry();
      return;
    }

    final mapState = context.read<MapBloc>().state;
    if (!mapState.hasLocation) {
      _scheduleAvailabilityBootstrapRetry();
      return;
    }

    bool isTransportFailure(String? message) {
      final value = (message ?? '').toLowerCase();
      if (value.isEmpty) {
        return false;
      }
      if (value == 'network_unavailable') return true;

      return value.contains('connection refused') ||
          value.contains('dioexceptiontype.connectionerror') ||
          value.contains('socketexception') ||
          value.contains('connection error') ||
          value.contains('failed host lookup') ||
          value.contains('network is unreachable') ||
          value.contains('timed out');
    }

    if (state.status == MarkersStatus.error &&
        isTransportFailure(state.errorMessage)) {
      _pendingMarkersAfterLocationGrant = false;
      _hasAppliedAvailabilityZoom = true;
      _availabilityBootstrapRetryCount = 0;
      return;
    }

    if (state.status != MarkersStatus.loaded) {
      _scheduleAvailabilityBootstrapRetry();
      return;
    }

    if (_hasUserCameraInteraction) {
      _pendingMarkersAfterLocationGrant = false;
      _hasAppliedAvailabilityZoom = true;
      return;
    }

    if (!(_mapContainerKey.currentState?.isReady ?? false)) {
      _scheduleAvailabilityBootstrapRetry();
      return;
    }

    final availabilityMarkers = state.displayMarkers
        .where(
          (marker) =>
              marker.type == MarkerType.job ||
              marker.type == MarkerType.service ||
              marker.type == MarkerType.product,
        )
        .toList(growable: false);

    if (availabilityMarkers.isEmpty && !_hasRequestedBootstrapMarkersRefresh) {
      if (isTransportFailure(state.errorMessage)) {
        _pendingMarkersAfterLocationGrant = false;
        _hasAppliedAvailabilityZoom = true;
        _availabilityBootstrapRetryCount = 0;
        return;
      }

      _hasRequestedBootstrapMarkersRefresh = true;
      context.read<MapMarkersBloc>().add(const MapMarkersRefreshRequested());
      _scheduleAvailabilityBootstrapRetry();
      return;
    }

    _isAvailabilityBootstrapInProgress = true;
    try {
      final shouldFinalizeWithoutPins = availabilityMarkers.isEmpty;
      final framedByNearestPins = await _applyAvailabilityZoom(state);

      if (!mounted) {
        return;
      }

      if (framedByNearestPins ||
          shouldFinalizeWithoutPins ||
          _hasUserCameraInteraction) {
        _pendingMarkersAfterLocationGrant = false;
        _hasAppliedAvailabilityZoom = true;
        _availabilityBootstrapRetryCount = 0;
      } else {
        _scheduleAvailabilityBootstrapRetry();
      }
    } finally {
      _isAvailabilityBootstrapInProgress = false;
    }
  }

  bool _isUsableLocation(Location location) {
    final lat = location.latitude;
    final lon = location.longitude;

    if (!lat.isFinite || !lon.isFinite) {
      return false;
    }

    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      return false;
    }

    // Guard against invalid provider fallback coordinate.
    if (lat.abs() < 0.0001 && lon.abs() < 0.0001) {
      return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<MapBloc, MapState>(
      listener: (context, state) {
        if (state.locationStatus == LocationStatus.denied ||
            state.locationStatus == LocationStatus.disabled ||
            state.locationStatus == LocationStatus.error) {
          if (state.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                action: state.locationStatus == LocationStatus.denied
                    ? SnackBarAction(label: AppLocalizations.of(context)!.mapSettingsLabel, onPressed: () {})
                    : null,
              ),
            );
          }
        }

        if (state.locationStatus == LocationStatus.loaded &&
            state.currentLocation != null) {
          unawaited(_syncJourneyCamera(state));
          unawaited(_tryBootstrapInitialLocationCamera(state));
        }
      },
      child: BlocConsumer<MapMarkersBloc, MapMarkersState>(
        listener: (context, state) {
          // When a full refresh starts, clear the precache-warmup tracking sets
          // so evicted images are re-warmed once the updated markers arrive.
          if (state.status == MarkersStatus.loading) {
            _warmedMarkerImageUrls.clear();
            _warmedMarkerAvatarUrls.clear();
          }

          if (state.selectedMarker == null &&
              _optimisticSelectedMarker != null &&
              !_isListingFocusMode) {
            setState(() {
              _optimisticSelectedMarker = null;
            });
          }

          _tryPrewarmMarkerCard(state);

          // Камера на разрешённое место из Geocoder (suggest → resolvePlace)
          if (state.resolvedPlaceLocation != null) {
            if (_mapContainerKey.currentState != null) {
              _mapContainerKey.currentState!.moveToLocation(
                state.resolvedPlaceLocation!,
                zoom: 19.0,
              );
            } else {
              Future.delayed(const Duration(milliseconds: 300), () {
                if (mounted) {
                  _mapContainerKey.currentState?.moveToLocation(
                    state.resolvedPlaceLocation!,
                    zoom: 19.0,
                  );
                }
              });
            }
            context.read<MapMarkersBloc>().add(
              const MapMarkersResolvedPlaceConsumed(),
            );
          }

          final mapState = context.read<MapBloc>().state;
          if (_pendingMarkersAfterLocationGrant &&
              !_hasAppliedAvailabilityZoom &&
              mapState.hasLocation &&
              state.status == MarkersStatus.loaded) {
            unawaited(_tryApplyAvailabilityBootstrap(state));
          }

          if (state.errorMessage == 'network_unavailable') {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context)!.mapNetworkUnavailable),
                duration: const Duration(seconds: 3),
              ),
            );
          }

          _trySelectInitialTargetMarker(state);
          _handleMarkerSelectionTransition(state);
          _syncLiveMarkerSubscriptions(state.markers);
        },
        builder: (context, markersState) {
          final selectedMarker =
              _optimisticSelectedMarker ?? markersState.selectedMarker;
          final isExternalPointsMode = widget.showInteractionPointsOnly;
          final hasSelectedMarker = selectedMarker != null;
          final hasSearchResults =
              _showSearchResults && markersState.searchQuery.trim().isNotEmpty;
          final topInset = MediaQuery.paddingOf(context).top;
          final screenHeight = MediaQuery.sizeOf(context).height;
          final mapViewportHeight = MediaQuery.sizeOf(context).height * 1.10;
          final selectedCardBottom = 118 + (screenHeight * 0.05);

          return Scaffold(
            body: Stack(
              children: [
                // Карта
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: mapViewportHeight,
                  child: MapContainer(
                    key: _mapContainerKey,
                    onMarkerTap: _onMapMarkerTapImmediate,
                    onMapLongPress: _onMapLongPress,
                    onUserCameraInteraction: _onUserCameraInteraction,
                    externalRouteTarget: _externalRouteTarget,
                    externalRouteMode: _activeRouteMode,
                    selectedMarkerId: selectedMarker?.id,
                    selectedMarkerType: selectedMarker?.type,
                    isJourneyModeActive: _isJourneyModeActive,
                    journeyHeadingDegrees: _journeyHeadingDegrees,
                    onExternalRouteCandidatesChanged:
                        _onExternalRouteCandidatesChanged,
                    externalPoints: _interactionMapPoints(),
                    externalPointsOnly: widget.showInteractionPointsOnly,
                    mapViewMode: _mapViewMode,
                  ),
                ),

                if (_showMapSurfaceGuard)
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(color: Color(0xFF0F1115)),
                    ),
                  ),

                if (!isExternalPointsMode)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _buildTopControls(context, markersState),
                  ),

                if (isExternalPointsMode)
                  Positioned(
                    left: 14,
                    right: 14,
                    top: 14,
                    child: SafeArea(
                      bottom: false,
                      child: BlocBuilder<MapBloc, MapState>(
                        builder: (context, mapState) {
                          return _buildExternalTopBar(mapState);
                        },
                      ),
                    ),
                  ),


                // Контролы локации (СПРАВА, фиксированная позиция)
                Positioned(
                  right: 16,
                  bottom: isExternalPointsMode ? 20 : 100,
                  child: BlocBuilder<MapBloc, MapState>(
                    builder: (context, mapState) {
                      return LocationPicker(
                        isLoadingLocation: mapState.isLoadingLocation,
                        hasLocation: mapState.hasLocation,
                        onMyLocationPressed: _moveToUserLocation,
                        onMapLayerPressed: _cycleMapViewMode,
                        mapLayerIcon: _mapViewModeIcon(_mapViewMode),
                        mapLayerTooltip:
                            AppLocalizations.of(context)!.mapViewModeTooltip(_mapViewModeLabel(context, _mapViewMode)),
                      );
                    },
                  ),
                ),

                // Карточка выбранного маркера (СПРАВА)
                if (hasSelectedMarker)
                  Positioned(
                    right: 12,
                    bottom: selectedCardBottom,
                    child: BlocBuilder<MapBloc, MapState>(
                      builder: (context, mapState) {
                        return MarkerWidget(
                          marker: selectedMarker!,
                          userLocation: mapState.currentLocation,
                          deferMediaLoad: _deferSelectedMarkerMedia,
                          isFavorite: markersState.isFavorite(
                            selectedMarker.id,
                          ),
                          onClose: () {
                            _onSelectedMarkerCloseImmediate();
                          },
                          onDetailsTap: () {
                            _openMarkerDetails(selectedMarker);
                          },
                          onRouteTap: () {
                            _openRoutePlanner(selectedMarker);
                          },
                          onFavoriteTap: () {
                            context.read<MapMarkersBloc>().add(
                              MapMarkerFavoriteToggled(selectedMarker.id),
                            );
                          },
                        );
                      },
                    ),
                  ),

                // One-shot hidden warmup to reduce first card render cost.
                if (_cardWarmupMarker != null)
                  Positioned(
                    left: -9999,
                    top: -9999,
                    child: IgnorePointer(
                      child: Offstage(
                        offstage: true,
                        child: BlocBuilder<MapBloc, MapState>(
                          builder: (context, mapState) {
                            return MarkerWidget(
                              marker: _cardWarmupMarker!,
                              userLocation: mapState.currentLocation,
                              onClose: () {},
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                // Dropdown с результатами поиска
                if (!isExternalPointsMode && hasSearchResults)
                  Positioned(
                    top: topInset + 164,
                    left: 16,
                    right: 16,
                    child: _buildSearchResults(markersState),
                  ),

                if (!isExternalPointsMode && _activeRouteMarker != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 58,
                    child: _buildJourneyPanel(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildExternalTopBar(MapState mapState) {
    final target = _externalRouteTarget;
    if (target == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: _buildExternalBackButton(),
      );
    }

    final current = mapState.currentLocation;
    final selectedRoute = _selectedRouteCandidate();
    final straightMeters = current == null
        ? null
        : current.distanceTo(target) * 1000.0;
    final l10n = AppLocalizations.of(context)!;
    final distanceLabel = selectedRoute?.distanceLabel ??
        (straightMeters == null ? l10n.commonNA : _formatDistanceLabel(straightMeters));
    final durationLabel = selectedRoute?.durationLabel ??
        (straightMeters == null
            ? l10n.commonNA
            : _formatDurationLabel(
                _estimateDurationByMode(straightMeters, _activeRouteMode),
              ));

    final rawTitle = widget.interactionPoints.isNotEmpty
        ? (widget.interactionPoints.first['title']?.toString() ?? '').trim()
        : '';
    final title = rawTitle.isEmpty ? AppLocalizations.of(context)!.mapSelectedPin : rawTitle;

    return Row(
      children: [
        _buildExternalBackButton(),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFDBE9FB)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  offset: Offset(0, 4),
                  blurRadius: 12,
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.near_me_rounded,
                  size: 15,
                  color: Color(0xFF3473B1),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1F5E96),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildExternalInfoChip(
                  icon: Icons.route_rounded,
                  text: distanceLabel,
                ),
                const SizedBox(width: 6),
                _buildExternalInfoChip(
                  icon: Icons.schedule_rounded,
                  text: durationLabel,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExternalBackButton() {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).maybePop(),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF3473B1), width: 1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x17000000),
                offset: Offset(0, 3),
                blurRadius: 8,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 15,
                color: Color(0xFF3473B1),
              ),
              const SizedBox(width: 6),
              Text(
                AppLocalizations.of(context)!.commonBack,
                style: GoogleFonts.balsamiqSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1F5E96),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExternalInfoChip({
    required IconData icon,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD6E4F6)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 12, color: const Color(0xFF3473B1)),
          const SizedBox(width: 4),
          Text(
            text,
            style: GoogleFonts.balsamiqSans(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF2E3F55),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopControls(BuildContext context, MapMarkersState state) {
    final l10n = AppLocalizations.of(context)!;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ─── Search bar island ─────────────────────────────────────
            TextField(
              controller: _searchController,
              onSubmitted: _onSearchSubmitted,
              textInputAction: TextInputAction.search,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF1E3552),
              ),
              decoration: InputDecoration(
                hintText: _searchScope == _MapSearchScope.map
                    ? l10n.mapSearchHintMap
                    : l10n.mapSearchHintProducts,
                hintStyle: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF7A8EA4),
                ),
                filled: true,
                fillColor: const Color(0xFFF1F5FA),
                prefixIcon: state.status == MarkersStatus.searching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF2E6DA4),
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: Color(0xFF7A8EA4),
                      ),
                suffixIcon: _showClearSearch
                    ? IconButton(
                        onPressed: _onClearSearch,
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Color(0xFF7A8EA4),
                        ),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFF2E6DA4),
                    width: 1.5,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
            const SizedBox(height: 8),
            // ─── Scope switcher island ──────────────────────────────
            _MapScopeSwitcher(
              isMapScope: _searchScope == _MapSearchScope.map,
              mapLabel: l10n.mapScopeMap,
              productsLabel: l10n.mapScopeProducts,
              onChanged: (isMap) => _onSearchScopeChanged(
                isMap
                    ? _MapSearchScope.map
                    : _MapSearchScope.productsAndServices,
              ),
            ),
            const SizedBox(height: 8),
            // ─── 6-chip filter row (no shared background) ─────────────
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip(MarkerType.job, l10n.mapFilterJobs),
                  _buildFilterChip(MarkerType.product, l10n.mapFilterMarket),
                  _buildFilterChip(MarkerType.service, l10n.mapFilterServices),
                  _buildFilterChip(MarkerType.request, l10n.mapFilterRequests),
                  _buildFilterChip(MarkerType.note, l10n.mapFilterNotes),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildMarkersCounter(state),
                _buildGlobalFilterButton(),
              ],
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildGlobalFilterButton() {
    final hasFilter = _globalFilter.hasAny;
    return GestureDetector(
      onTap: _showGlobalFilterSheet,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: hasFilter ? const Color(0xFF2E6DA4) : const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: hasFilter ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.tune_rounded,
              size: 16,
              color: hasFilter ? Colors.white : const Color(0xFF60778F),
            ),
            const SizedBox(width: 6),
            Text(
              AppLocalizations.of(context)!.mapFilterGlobal,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: hasFilter ? Colors.white : const Color(0xFF60778F),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showGlobalFilterSheet() {
    final l10n = AppLocalizations.of(context)!;
    final currentLocation = context.read<MapBloc>().state.currentLocation;
    mapFilterSheetOpen.value = true;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F5FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _GlobalFilterSheet(
        l10n: l10n,
        existing: _globalFilter,
        currentLocation: currentLocation,
        onChanged: (filter) {
          setState(() => _globalFilter = filter);
          context.read<MapMarkersBloc>().add(MapMarkersGlobalFilterChanged(
                priceFrom: filter.priceFrom,
                priceTo: filter.priceTo,
                radiusKm: filter.radiusKm,
                userLocation: currentLocation != null
                    ? Location(
                        latitude: currentLocation.latitude,
                        longitude: currentLocation.longitude,
                      )
                    : null,
              ));
        },
        onReset: () {
          setState(() => _globalFilter = const _GlobalFilter());
          context.read<MapMarkersBloc>().add(const MapMarkersGlobalFilterChanged());
          Navigator.of(ctx).pop();
        },
      ),
    ).whenComplete(() {
      mapFilterSheetOpen.value = false;
    });
  }

  void _showTypeDetailSheet(MarkerType type) {
    final l10n = AppLocalizations.of(context)!;
    final markersBloc = context.read<MapMarkersBloc>();

    final existing = _typeRangeFilters[type];

    // ── Sheet title per type ─────────────────────────────────────────
    final String sheetTitle;
    final String? typesSectionLabel;
    final bool showPrice = type == MarkerType.job ||
        type == MarkerType.product ||
        type == MarkerType.request;
    switch (type) {
      case MarkerType.job:
        sheetTitle = l10n.mapFilterJobs;
        typesSectionLabel = l10n.mapFilterJobType;
      case MarkerType.product:
        sheetTitle = l10n.mapFilterMarket;
        typesSectionLabel = l10n.mapFilterListingType;
      case MarkerType.service:
        sheetTitle = l10n.mapFilterServices;
        typesSectionLabel = null; // no sub-type filtering for services
      case MarkerType.request:
        sheetTitle = type.label;
        typesSectionLabel = null;
      default:
        sheetTitle = type.label;
        typesSectionLabel = null;
    }

    // ── Load sub-items from API (once, before sheet opens) ───────────
    Future<List<({String key, String label})>> loadSubItems() async {
      try {
        switch (type) {
          case MarkerType.job:
            return JobType.values
                .map((t) => (key: JobTypeMapper.toJson(t), label: _jobTypeLabel(l10n, t)))
                .toList();
          case MarkerType.product:
            return [
              (key: 'sell', label: l10n.mapFilterSell),
              (key: 'buy', label: l10n.mapFilterBuy),
              (key: 'free', label: l10n.mapFilterFree),
            ];
          case MarkerType.service:
            return []; // no sub-type filtering for services
          default:
            return [];
        }
      } catch (_) {
        return [];
      }
    }

    final subItemsFuture = loadSubItems();
    final currentLocation = context.read<MapBloc>().state.currentLocation;

    mapFilterSheetOpen.value = true;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F5FA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _TypeDetailFilterSheet(
        sheetTitle: sheetTitle,
        typesSectionLabel: typesSectionLabel,
        showPrice: showPrice,
        subItemsFuture: subItemsFuture,
        existing: existing,
        currentLocation: currentLocation,
        l10n: l10n,
        onChanged: (filter) {
          setState(() {
            _typeRangeFilters[type] = filter;
            if (!_activeFilterTypes.contains(type) && filter.hasAny) {
              _activeFilterTypes.add(type);
            }
          });
          markersBloc.add(
            MapMarkersDetailFiltersChanged(
              Map.fromEntries(
                _typeRangeFilters.entries.map((e) => MapEntry(
                  e.key,
                  MapTypeFilter(
                    subTypes: e.value.subTypes,
                    priceFrom: e.value.priceFrom,
                    priceTo: e.value.priceTo,
                    radiusKm: e.value.maxDistanceKm,
                  ),
                )),
              ),
            ),
          );
          _applyMapFilters();
        },
        onReset: () {
          setState(() {
            _typeRangeFilters[type] = _TypeRangeFilter();
          });
          markersBloc.add(
            MapMarkersDetailFiltersChanged(
              Map.fromEntries(
                _typeRangeFilters.entries.map((e) => MapEntry(
                  e.key,
                  MapTypeFilter(
                    subTypes: e.value.subTypes,
                    priceFrom: e.value.priceFrom,
                    priceTo: e.value.priceTo,
                    radiusKm: e.value.maxDistanceKm,
                  ),
                )),
              ),
            ),
          );
          Navigator.of(ctx).pop();
        },
      ),
    ).whenComplete(() {
      mapFilterSheetOpen.value = false;
    });
  }

  String _jobTypeLabel(AppLocalizations l10n, JobType type) {
    switch (type) {
      case JobType.emergency:
        return l10n.mapFilterEmergency;
      case JobType.oneTime:
        return l10n.mapFilterOneTimeJob;
      case JobType.shortTerm:
        return l10n.mapFilterShortTerm;
      case JobType.longTerm:
        return l10n.mapFilterLongTerm;
      case JobType.hashar:
        return l10n.mapFilterHashar;
    }
  }

  Widget _priceField({
    required TextEditingController controller,
    required String hint,
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: AdaptiveFonts.soraLike(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AdaptiveFonts.soraLike(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: const Color(0xFF7A8EA4),
        ),
        filled: true,
        fillColor: const Color(0xFFF1F5FA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _buildFilterChip(MarkerType type, String label) {
    final isActive = _activeFilterTypes.contains(type);
    final iconColor = isActive ? Colors.white : const Color(0xFF2E6DA4);
    final hasRangeFilter = _typeRangeFilters[type]?.hasAny ?? false;

    Widget avatarWidget;
    switch (type) {
      case MarkerType.job:
        avatarWidget = SvgPicture.asset(
          'assets/icons/nav_jobs.svg',
          width: 16,
          height: 16,
          colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
        );
      case MarkerType.product:
        avatarWidget = SvgPicture.asset(
          'assets/icons/nav_market.svg',
          width: 16,
          height: 16,
          colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
        );
      case MarkerType.service:
        avatarWidget = SvgPicture.asset(
          'assets/icons/nav_services.svg',
          width: 16,
          height: 16,
          colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
        );
      case MarkerType.events:
        avatarWidget = Icon(Icons.event_outlined, size: 16, color: iconColor);
      case MarkerType.request:
        avatarWidget = Icon(Icons.campaign_outlined, size: 16, color: iconColor);
      case MarkerType.note:
        avatarWidget = Icon(Icons.edit_note_rounded, size: 16, color: iconColor);
      default:
        avatarWidget = Icon(Icons.circle_outlined, size: 16, color: iconColor);
    }

    final chip = FilterChip(
      showCheckmark: false,
      avatar: avatarWidget,
      label: Text(
        label,
        overflow: TextOverflow.visible,
        softWrap: false,
        style: AdaptiveFonts.soraLike(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: iconColor,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      labelPadding: const EdgeInsets.only(left: 8, right: 8),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      selected: isActive,
      selectedColor: const Color(0xFF2E6DA4),
      backgroundColor: const Color(0xFFF1F5FA),
      side: BorderSide(
        width: hasRangeFilter ? 1.5 : 1,
        color: hasRangeFilter
            ? Colors.white
            : isActive
                ? const Color(0xFF2E6DA4)
                : const Color(0xFFD8E2ED),
      ),
      onSelected: (_) {
        _dismissMarkerCardIfNeeded();
        setState(() {
          if (isActive) {
            _activeFilterTypes.remove(type);
            _typeRangeFilters.remove(type);
          } else {
            _activeFilterTypes.add(type);
          }
        });
        if (!isActive || true) {
          context.read<MapMarkersBloc>().add(
                MapMarkersDetailFiltersChanged(
                  Map.fromEntries(
                    _typeRangeFilters.entries.map((e) => MapEntry(
                      e.key,
                      MapTypeFilter(
                        subTypes: e.value.subTypes,
                        priceFrom: e.value.priceFrom,
                        priceTo: e.value.priceTo,
                        radiusKm: e.value.maxDistanceKm,
                      ),
                    )),
                  ),
                ),
              );
        }
        _applyMapFilters();
      },
    );

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onLongPress: () => _showTypeDetailSheet(type),
        child: chip,
      ),
    );
  }

  /// Выпадающий список результатов поиска
  Widget _buildSearchResults(MapMarkersState state) {
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 400),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            if (state.status == MarkersStatus.searching)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text(AppLocalizations.of(context)!.mapFindingMatches),
                  ],
                ),
              ),

            if (state.searchAiSuggestions.isNotEmpty) ...[
              _buildSectionHeader(
                AppLocalizations.of(context)!.mapSectionAiSuggestions,
                state.searchAiSuggestions.length,
              ),
              ...state.searchAiSuggestions.map(_buildAiSuggestionTile),
            ],

            if (state.searchAiSuggestions.isNotEmpty &&
                (state.searchResults.isNotEmpty ||
                    state.searchPlaces.isNotEmpty))
              const Divider(height: 1),

            // Секция: Маркеры
            if (state.searchResults.isNotEmpty) ...[
              _buildSectionHeader(AppLocalizations.of(context)!.mapSectionMarkers, state.searchResults.length),
              ...state.searchResults.map(
                (marker) => _buildMarkerResultTile(marker),
              ),
            ],

            // Разделитель
            if (state.searchResults.isNotEmpty && state.searchPlaces.isNotEmpty)
              const Divider(height: 1),

            // Секция: Места из Yandex
            if (state.searchPlaces.isNotEmpty) ...[
              _buildSectionHeader(AppLocalizations.of(context)!.mapSectionPlaces, state.searchPlaces.length),
              ...state.searchPlaces.map(
                (place) => _buildPlaceResultTile(place),
              ),
            ],

            if (state.status != MarkersStatus.searching &&
                state.searchAiSuggestions.isEmpty &&
                state.searchResults.isEmpty &&
                state.searchPlaces.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                child: Text(
                  AppLocalizations.of(context)!.mapNoResults,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '($count)',
            style: TextStyle(fontSize: 12, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }

  Widget _buildAiSuggestionTile(String suggestion) {
    return ListTile(
      dense: true,
      leading: const Icon(Icons.auto_awesome_outlined, size: 20),
      title: Text(
        suggestion,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () {
        final current = _searchController.text
            .trim()
            .replaceAll(RegExp(r'\s+'), ' ')
            .toLowerCase();
        final next = suggestion
            .trim()
            .replaceAll(RegExp(r'\s+'), ' ')
            .toLowerCase();
        if (current == next) {
          return;
        }

        _searchController.value = TextEditingValue(
          text: suggestion,
          selection: TextSelection.collapsed(offset: suggestion.length),
        );
        _onSearchSubmitted(suggestion, includeAiSuggestions: false);
      },
    );
  }



  Widget _buildMarkerResultTile(MapMarker marker) {
    return ListTile(
      dense: true,
      leading: Icon(
        _getMarkerIcon(marker.type),
        color: _getTypeColor(marker.type),
        size: 24,
      ),
      title: Text(
        marker.title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        marker.description,
        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () => _onSearchResultTap(
        SearchResult(
          name: marker.title,
          description: marker.description,
          location: marker.location,
          isMarker: true,
          markerId: marker.id,
          markerType: marker.type.value,
        ),
      ),
    );
  }

  Widget _buildPlaceResultTile(SearchResult place) {
    return ListTile(
      dense: true,
      leading: Icon(
        Icons.location_on_outlined,
        color: Colors.red[400],
        size: 24,
      ),
      title: Text(
        place.name,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        place.description,
        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () => _onSearchResultTap(place),
    );
  }

  IconData _getMarkerIcon(MarkerType type) {
    switch (type) {
      case MarkerType.job:
        return Icons.work_outline;
      case MarkerType.note:
        return Icons.note_alt_outlined;
      case MarkerType.request:
        return Icons.help_outline;
      case MarkerType.poputi:
        return Icons.directions_car_outlined;
      case MarkerType.events:
        return Icons.event_outlined;
      case MarkerType.service:
        return Icons.build_outlined;
      case MarkerType.product:
        return Icons.shopping_bag_outlined;
    }
  }

  Widget _buildMarkersCounter(MapMarkersState state) {
    final colorScheme = Theme.of(context).colorScheme;
    final interactionPointsCount = _interactionMapPoints().length;
    if (widget.showInteractionPointsOnly) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: MapOverlayTokens.borderRadius(),
          border: Border.all(
            color: MapOverlayTokens.outline(colorScheme).color,
          ),
          boxShadow: [MapOverlayTokens.shadow(colorScheme)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.place, size: 16, color: colorScheme.primary),
            const SizedBox(width: 4),
            Text(
              AppLocalizations.of(context)!.mapInteractionPoints(interactionPointsCount),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: MapOverlayTokens.borderRadius(),
        border: Border.all(color: MapOverlayTokens.outline(colorScheme).color),
        boxShadow: [MapOverlayTokens.shadow(colorScheme)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.isLoading) ...[
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(
              AppLocalizations.of(context)!.mapLoadingLabel,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: colorScheme.onSurface,
              ),
            ),
          ] else ...[
            Icon(
              Icons.place,
              size: 16,
              color: _getTypeColor(state.selectedType),
            ),
            const SizedBox(width: 4),
            Text(
              AppLocalizations.of(context)!.mapMarkersFound(state.markersCount),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _getTypeColor(MarkerType type) {
    switch (type) {
      case MarkerType.job:
        return const Color(0xFF246DC9);
      case MarkerType.product:
        return const Color(0xFF359D6A);
      case MarkerType.service:
        return const Color(0xFFE89049);
      case MarkerType.request:
        return const Color(0xFFA560D5);
      case MarkerType.note:
        return const Color(0xFFF5C55F);
      case MarkerType.events:
        return const Color(0xFFE75850);
      case MarkerType.poputi:
        return const Color(0xFF246DC9);
      default:
        return const Color(0xFF246DC9);
    }
  }

  void _openMarkerDetails(MapMarker marker) {
    if (kDebugMode) {
      debugPrint('[MapDetails] open type=${marker.type.value} id=${marker.id}');
    }

    switch (marker.type) {
      case MarkerType.job:
        context.push('${RouteNames.getJobDetailsPath(marker.id)}?source=map');
        return;
      case MarkerType.product:
        context.push(
          '${RouteNames.getProductDetailsPath(marker.id)}?source=map',
        );
        return;
      case MarkerType.service:
        context.push(
          '${RouteNames.getServiceDetailsPath(marker.id)}?source=map',
        );
        return;
      case MarkerType.note:
      case MarkerType.request:
      case MarkerType.events:
        final userLoc = context.read<MapBloc>().state.currentLocation;
        unawaited(showMapMarkerDetailsSheet(
          context,
          marker: marker,
          userLocation: userLoc,
        ));
        return;
      case MarkerType.poputi:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.mapCategoryUnavailable,
            ),
          ),
        );
        return;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sliding-pill scope switcher — matches LocationTypeToggle in posting pages
// ─────────────────────────────────────────────────────────────────────────────

class _MapScopeSwitcher extends StatefulWidget {
  const _MapScopeSwitcher({
    required this.isMapScope,
    required this.mapLabel,
    required this.productsLabel,
    required this.onChanged,
  });

  final bool isMapScope;
  final String mapLabel;
  final String productsLabel;
  final ValueChanged<bool> onChanged; // true = map, false = products

  @override
  State<_MapScopeSwitcher> createState() => _MapScopeSwitcherState();
}

class _MapScopeSwitcherState extends State<_MapScopeSwitcher>
    with SingleTickerProviderStateMixin {
  static const _bg = Color(0xFFF1F5FA);
  static const _primary = Color(0xFF2E6DA4);
  static const _border = Color(0xFFD8E2ED);
  static const _txtSub = Color(0xFF60778F);
  static const _padding = 4.0;
  static const _gap = 4.0;
  static const _duration = Duration(milliseconds: 220);

  late final AnimationController _ctrl;
  late final CurvedAnimation _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: _duration,
      // value=0 → map (left), value=1 → products (right)
      value: widget.isMapScope ? 0.0 : 1.0,
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void didUpdateWidget(_MapScopeSwitcher old) {
    super.didUpdateWidget(old);
    if (old.isMapScope != widget.isMapScope) {
      final target = widget.isMapScope ? 0.0 : 1.0;
      if ((_ctrl.value - target).abs() > 0.01) {
        widget.isMapScope ? _ctrl.reverse() : _ctrl.forward();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _select(bool isMap) {
    isMap ? _ctrl.reverse() : _ctrl.forward();
    widget.onChanged(isMap);
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth =
              (constraints.maxWidth - _padding * 2 - _gap) / 2;

          return Container(
            padding: const EdgeInsets.all(_padding),
            decoration: BoxDecoration(
              color: _bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, _) {
                final t = _anim.value;
                final pillLeft = t * (tabWidth + _gap);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Stack(
                    children: [
                      // sliding pill
                      Positioned(
                        left: pillLeft,
                        top: 0,
                        bottom: 0,
                        width: tabWidth,
                        child: Container(
                          decoration: BoxDecoration(
                            color: _primary,
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                      // tap targets on top of pill
                      Row(
                        children: [
                          _ScopeTab(
                            label: widget.mapLabel,
                            colorT: 1.0 - t,
                            txtSub: _txtSub,
                            onTap: () => _select(true),
                          ),
                          SizedBox(width: _gap),
                          _ScopeTab(
                            label: widget.productsLabel,
                            colorT: t,
                            txtSub: _txtSub,
                            onTap: () => _select(false),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ScopeTab extends StatelessWidget {
  const _ScopeTab({
    required this.label,
    required this.colorT,
    required this.txtSub,
    required this.onTap,
  });

  final String label;
  final double colorT; // 0.0 = unselected, 1.0 = selected (white)
  final Color txtSub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(txtSub, Colors.white, colorT)!;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AdaptiveFonts.soraLike(
              fontSize: 12,
              fontWeight: colorT > 0.5 ? FontWeight.w600 : FontWeight.w400,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Per-type detail filter bottom sheet ─────────────────────────────────────

class _TypeDetailFilterSheet extends StatefulWidget {
  const _TypeDetailFilterSheet({
    required this.sheetTitle,
    required this.typesSectionLabel,
    required this.showPrice,
    required this.subItemsFuture,
    required this.existing,
    required this.currentLocation,
    required this.l10n,
    required this.onChanged,
    required this.onReset,
  });

  final String sheetTitle;
  final String? typesSectionLabel;
  final bool showPrice;
  final Future<List<({String key, String label})>> subItemsFuture;
  final _TypeRangeFilter? existing;
  final Location? currentLocation;
  final AppLocalizations l10n;
  final void Function(_TypeRangeFilter filter) onChanged;
  final VoidCallback onReset;

  @override
  State<_TypeDetailFilterSheet> createState() => _TypeDetailFilterSheetState();
}

class _TypeDetailFilterSheetState extends State<_TypeDetailFilterSheet> {
  late final TextEditingController _priceFromCtrl;
  late final TextEditingController _priceToCtrl;
  late Set<String> _draftSubTypes;
  late double _draftDistance;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _priceFromCtrl = TextEditingController(
        text: _FilterPriceFormatter.formatRawDigits(
            existing?.priceFrom?.toStringAsFixed(0) ?? ''));
    _priceToCtrl = TextEditingController(
        text: _FilterPriceFormatter.formatRawDigits(
            existing?.priceTo?.toStringAsFixed(0) ?? ''));
    _draftSubTypes = Set<String>.from(existing?.subTypes ?? {});
    _draftDistance = existing?.maxDistanceKm ?? 50.0;
    _priceFromCtrl.addListener(_onPriceChanged);
    _priceToCtrl.addListener(_onPriceChanged);
  }

  @override
  void dispose() {
    _priceFromCtrl.removeListener(_onPriceChanged);
    _priceToCtrl.removeListener(_onPriceChanged);
    _priceFromCtrl.dispose();
    _priceToCtrl.dispose();
    super.dispose();
  }

  void _onPriceChanged() {
    setState(() {}); // rebuild to update hasAny
    _notifyChanged();
  }

  void _notifyChanged() {
    final rawFrom = _priceFromCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final rawTo = _priceToCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final from = rawFrom.isEmpty ? null : double.tryParse(rawFrom);
    final to = rawTo.isEmpty ? null : double.tryParse(rawTo);
    widget.onChanged(
      _TypeRangeFilter(
        subTypes: Set<String>.from(_draftSubTypes),
        priceFrom: from,
        priceTo: to,
        maxDistanceKm: _draftDistance,
      ),
    );
  }

  void _toggleSubType(String key) {
    setState(() {
      if (_draftSubTypes.contains(key)) {
        _draftSubTypes.remove(key);
      } else {
        _draftSubTypes.add(key);
      }
    });
    _notifyChanged();
  }

  Widget _subChip(String key, String label) {
    final isOn = _draftSubTypes.contains(key);
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: Material(
        color: isOn ? const Color(0xFF2E6DA4) : const Color(0xFFF1F5FA),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isOn ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
          ),
        ),
        child: InkWell(
          onTap: () => _toggleSubType(key),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isOn ? Colors.white : const Color(0xFF60778F),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Widget _priceField({
    required TextEditingController controller,
    required String hint,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        _FilterPriceFormatter(),
      ],
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: hint,
        labelStyle: AdaptiveFonts.soraLike(
          fontSize: 13,
          color: const Color(0xFF7A8EA4),
        ),
        suffixText: 'UZS',
        suffixStyle: AdaptiveFonts.soraLike(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF7A8EA4),
        ),
        filled: true,
        fillColor: const Color(0xFFF1F5FA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final hasAny = _draftSubTypes.isNotEmpty ||
        _priceFromCtrl.text.trim().isNotEmpty ||
        _priceToCtrl.text.trim().isNotEmpty ||
        _draftDistance != 50.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Drag handle ──────────────────────────────────
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6DDE6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                widget.sheetTitle,
                style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFD8E2ED)),
            const SizedBox(height: 16),
            // ── Sub-type chips (async) ────────────────────────
            if (widget.typesSectionLabel != null) ...[              
              _SectionShell(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.typesSectionLabel!,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FutureBuilder<List<({String key, String label})>>(
                      future: widget.subItemsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF2E6DA4),
                              ),
                            ),
                          );
                        }
                        final items = snapshot.data ?? [];
                        if (items.isEmpty) return const SizedBox.shrink();
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: items.map((e) => _subChip(e.key, e.label)).toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            // ── Price range ──────────────────────────────────
            if (widget.showPrice) ...[              
              _SectionShell(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.mapFilterPriceRange,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _priceField(
                            controller: _priceFromCtrl,
                            hint: l10n.mapFilterPriceFrom,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _priceField(
                            controller: _priceToCtrl,
                            hint: l10n.mapFilterPriceTo,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            // ── Radius slider ────────────────────────────────
            _SectionShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.mapFilterSearchRadius,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2E6DA4),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          l10n.mapFilterDistanceKm(_draftDistance.round().toString()),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFF2E6DA4),
                      inactiveTrackColor: const Color(0xFFD8E2ED),
                      thumbColor: const Color(0xFF2E6DA4),
                      overlayColor: const Color(0x1F2E6DA4),
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                    ),
                    child: Slider(
                      value: _draftDistance,
                      min: 1,
                      max: 100,
                      divisions: 99,
                      onChanged: (v) {
                        setState(() => _draftDistance = v);
                        _notifyChanged();
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  _RadiusMiniMap(
                    radiusKm: _draftDistance,
                    currentLocation: widget.currentLocation,
                  ),
                ],
              ),
            ),
            if (hasAny) ...[      
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: widget.onReset,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.mapFilterReset,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

/// Reusable card shell matching the posting-page input shell style.
class _SectionShell extends StatelessWidget {
  const _SectionShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

/// Formats price input: digits only, no leading zeros, thousands with ',\u202F' separator.
class _FilterPriceFormatter extends TextInputFormatter {
  static const String _sep = ',\u202F';

  static String formatRawDigits(String digits) {
    final normalized = digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (normalized.isEmpty) return '';
    final stripped = normalized.replaceFirst(RegExp(r'^0+'), '');
    final toFormat = stripped.isEmpty ? '0' : stripped;
    final chunks = <String>[];
    for (int end = toFormat.length; end > 0; end -= 3) {
      final start = (end - 3).clamp(0, end);
      chunks.insert(0, toFormat.substring(start, end));
    }
    return chunks.join(_sep);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = formatRawDigits(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// A small non-interactive Google Map showing the search radius circle.
class _RadiusMiniMap extends StatefulWidget {
  const _RadiusMiniMap({
    required this.radiusKm,
    required this.currentLocation,
  });

  final double radiusKm;
  final Location? currentLocation;

  @override
  State<_RadiusMiniMap> createState() => _RadiusMiniMapState();
}

class _RadiusMiniMapState extends State<_RadiusMiniMap> {
  GoogleMapController? _ctrl;
  bool _mapReady = false;   // sheet animation done → mount GoogleMap
  bool _mapCreated = false; // onMapCreated fired → hide placeholder
  Animation<double>? _routeAnimation;
  AnimationStatusListener? _animListener;

  LatLng get _center => widget.currentLocation != null
      ? LatLng(widget.currentLocation!.latitude, widget.currentLocation!.longitude)
      : const LatLng(41.2995, 69.2401); // Tashkent fallback

  // Zoom so the full circle diameter fits within ~55% of the 160px map height,
  // using the standard Web Mercator formula:
  //   metersPerPx(z) = 156543.03392 * cos(lat) / 2^z
  //   targetDiameterPx = 2 * radiusM / metersPerPx(z)
  //   => z = log2(targetDiameterPx * 156543.03392 * cos(lat) / (2 * radiusM))
  double get _zoom {
    const mapHeightPx = 160.0;
    const fillFraction = 0.88; // 88 % of height for the diameter
    const metersPerPxZoom0 = 156543.03392;
    final latRad = _center.latitude * math.pi / 180;
    final cosLat = math.cos(latRad).clamp(0.0001, 1.0);
    final targetDiamPx = mapHeightPx * fillFraction;
    final radiusM = widget.radiusKm.clamp(1.0, 500.0) * 1000.0;
    final z = math.log(targetDiamPx * metersPerPxZoom0 * cosLat / (2.0 * radiusM)) /
        math.log(2);
    return z.clamp(3.0, 16.0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final animation = ModalRoute.of(context)?.animation;
      if (animation == null || animation.status == AnimationStatus.completed) {
        _showMap();
        return;
      }
      _routeAnimation = animation;
      _animListener = (AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          _routeAnimation?.removeStatusListener(_animListener!);
          _routeAnimation = null;
          _animListener = null;
          if (mounted) _showMap();
        }
      };
      _routeAnimation!.addStatusListener(_animListener!);
    });
  }

  void _showMap() {
    if (!mounted || _mapReady) return;
    setState(() => _mapReady = true);
  }

  @override
  void didUpdateWidget(_RadiusMiniMap old) {
    super.didUpdateWidget(old);
    if (_ctrl != null && old.radiusKm != widget.radiusKm) {
      _ctrl!.animateCamera(CameraUpdate.newLatLngZoom(_center, _zoom));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 160,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Map is mounted as soon as sheet animation ends,
            // but stays behind the placeholder until onMapCreated fires.
            if (_mapReady)
              GoogleMap(
                initialCameraPosition:
                    CameraPosition(target: _center, zoom: _zoom),
                mapType: getIt<AppSettingsService>().alwaysSchematicMap
                    ? MapType.normal
                    : MapType.hybrid,
                myLocationEnabled: false,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                zoomGesturesEnabled: false,
                scrollGesturesEnabled: false,
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
                mapToolbarEnabled: false,
                circles: {
                  Circle(
                    circleId: const CircleId('filter_radius'),
                    center: _center,
                    radius: widget.radiusKm * 1000,
                    fillColor: const Color(0x2D3A7BD5),
                    strokeColor: const Color(0xFF3A7BD5),
                    strokeWidth: 2,
                  ),
                },
                onMapCreated: (c) {
                  _ctrl = c;
                  // Small delay so first tiles have time to start rendering
                  Future.delayed(const Duration(milliseconds: 400), () {
                    if (mounted) setState(() => _mapCreated = true);
                  });
                },
              ),
            // Placeholder fades out once map is created
            AnimatedOpacity(
              opacity: _mapCreated ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 300),
              child: Container(
                color: const Color(0xFFEFF3F7),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        AppLocalizations.of(context)!.mapLoadingMap,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF5F6F83),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (_animListener != null) {
      _routeAnimation?.removeStatusListener(_animListener!);
    }
    _ctrl?.dispose();
    super.dispose();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Global filter data class
// ─────────────────────────────────────────────────────────────────────────────

class _GlobalFilter {
  final double? priceFrom;
  final double? priceTo;
  final double? radiusKm;

  const _GlobalFilter({this.priceFrom, this.priceTo, this.radiusKm});

  bool get hasAny => priceFrom != null || priceTo != null || radiusKm != null;
}

// ─────────────────────────────────────────────────────────────────────────────
// Global filter bottom sheet
// ─────────────────────────────────────────────────────────────────────────────

class _GlobalFilterSheet extends StatefulWidget {
  const _GlobalFilterSheet({
    required this.l10n,
    required this.existing,
    required this.currentLocation,
    required this.onChanged,
    required this.onReset,
  });

  final AppLocalizations l10n;
  final _GlobalFilter existing;
  final Location? currentLocation;
  final void Function(_GlobalFilter filter) onChanged;
  final VoidCallback onReset;

  @override
  State<_GlobalFilterSheet> createState() => _GlobalFilterSheetState();
}

class _GlobalFilterSheetState extends State<_GlobalFilterSheet> {
  late final TextEditingController _priceFromCtrl;
  late final TextEditingController _priceToCtrl;
  late double _draftDistance;

  @override
  void initState() {
    super.initState();
    _priceFromCtrl = TextEditingController(
        text: _FilterPriceFormatter.formatRawDigits(
            widget.existing.priceFrom?.toStringAsFixed(0) ?? ''));
    _priceToCtrl = TextEditingController(
        text: _FilterPriceFormatter.formatRawDigits(
            widget.existing.priceTo?.toStringAsFixed(0) ?? ''));
    _draftDistance = widget.existing.radiusKm ?? 50.0;
    _priceFromCtrl.addListener(_notify);
    _priceToCtrl.addListener(_notify);
  }

  @override
  void dispose() {
    _priceFromCtrl.removeListener(_notify);
    _priceToCtrl.removeListener(_notify);
    _priceFromCtrl.dispose();
    _priceToCtrl.dispose();
    super.dispose();
  }

  void _notify() {
    final rawFrom = _priceFromCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final rawTo = _priceToCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final from = rawFrom.isEmpty ? null : double.tryParse(rawFrom);
    final to = rawTo.isEmpty ? null : double.tryParse(rawTo);
    widget.onChanged(_GlobalFilter(
      priceFrom: from,
      priceTo: to,
      radiusKm: _draftDistance,
    ));
  }

  Widget _priceField({
    required TextEditingController controller,
    required String hint,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        _FilterPriceFormatter(),
      ],
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: hint,
        labelStyle: AdaptiveFonts.soraLike(
          fontSize: 13,
          color: const Color(0xFF7A8EA4),
        ),
        suffixText: 'UZS',
        suffixStyle: AdaptiveFonts.soraLike(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF7A8EA4),
        ),
        filled: true,
        fillColor: const Color(0xFFF1F5FA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final hasAny = _priceFromCtrl.text.trim().isNotEmpty ||
        _priceToCtrl.text.trim().isNotEmpty ||
        _draftDistance != 50.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Drag handle ──────────────────────────────────
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6DDE6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                l10n.mapFilterGlobal,
                style: AdaptiveFonts.soraLike(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFD8E2ED)),
            const SizedBox(height: 16),
            // ── Price range ──────────────────────────────────
            _SectionShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.mapFilterPriceRange,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _priceField(
                          controller: _priceFromCtrl,
                          hint: l10n.mapFilterPriceFrom,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _priceField(
                          controller: _priceToCtrl,
                          hint: l10n.mapFilterPriceTo,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // ── Radius ───────────────────────────────────────
            _SectionShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.mapFilterSearchRadius,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2E6DA4),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          l10n.mapFilterDistanceKm(
                              _draftDistance.round().toString()),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFF2E6DA4),
                      inactiveTrackColor: const Color(0xFFD8E2ED),
                      thumbColor: const Color(0xFF2E6DA4),
                      overlayColor: const Color(0x1F2E6DA4),
                      trackHeight: 3,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 8),
                    ),
                    child: Slider(
                      value: _draftDistance,
                      min: 1,
                      max: 100,
                      divisions: 99,
                      onChanged: (v) {
                        setState(() => _draftDistance = v);
                        _notify();
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  _RadiusMiniMap(
                    radiusKm: _draftDistance,
                    currentLocation: widget.currentLocation,
                  ),
                ],
              ),
            ),
            if (hasAny) ...[
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: widget.onReset,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.mapFilterReset,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}
