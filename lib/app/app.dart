import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:google_fonts/google_fonts.dart';
import '../shared/utils/adaptive_fonts.dart';
import 'dart:async';
import 'dart:io';
import '../core/constants/app_constants.dart';
import '../app/di/injection.dart';
import '../app/settings/app_settings_service.dart';
import '../features/auth/data/datasources/auth_local_datasource.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/entities/user.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/chat/presentation/services/chat_presence_service.dart';
import '../features/notifications/data/services/fcm_service.dart';
import '../features/chat/presentation/services/chat_realtime_service.dart';
import '../features/map/data/services/location_service.dart';
import '../features/map/data/services/map_preference_service.dart';
import '../features/map/presentation/bloc/map_bloc.dart';
import '../features/map/presentation/bloc/map_event.dart';
import '../features/map/presentation/bloc/map_state.dart';
import '../features/map/presentation/bloc/map_markers_bloc.dart';
import '../features/map/presentation/bloc/map_markers_event.dart';
import '../features/map/presentation/bloc/map_markers_state.dart';
import '../features/map/domain/entities/map_marker.dart';
import '../core/usecases/usecase.dart';
import '../features/jobs/domain/usecases/get_job_categories_version_usecase.dart';
import '../features/jobs/domain/usecases/get_job_category_tree_usecase.dart';
import '../features/jobs/presentation/bloc/jobs_list/jobs_list_bloc.dart';
import '../features/jobs/presentation/bloc/jobs_list/jobs_list_event.dart'
    as jobs_event;
import '../features/market/domain/usecases/get_market_categories_version_usecase.dart';
import '../features/market/domain/usecases/get_market_category_tree_usecase.dart';
import '../features/market/presentation/bloc/products_list_bloc.dart';
import '../features/market/presentation/bloc/products_list_event.dart'
    as market_event;
import '../features/services/domain/usecases/get_service_categories_version_usecase.dart';
import '../features/services/domain/usecases/get_service_category_tree_usecase.dart';
import '../features/services/presentation/bloc/services_list_bloc.dart';
import '../features/services/presentation/bloc/services_list_event.dart';
import '../features/map/presentation/state/map_startup_gate.dart';
import '../features/splash/presentation/pages/splash_page.dart';
import '../shared/services/bundled_categories_loader.dart';
import '../shared/services/picker_hierarchy_cache_service.dart';
import 'router/app_router.dart';
import 'router/route_names.dart';
import 'theme/app_theme.dart';

/// Главный виджет приложения
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const bool _startupProfileLogs = bool.fromEnvironment(
    'APP_STARTUP_PROFILE',
    defaultValue: false,
  );

  static const Set<MarkerType> _startupMarkerTypes = {
    MarkerType.job,
    MarkerType.service,
    MarkerType.product,
  };
  static const Duration _requiredBootstrapStepMaxDuration = Duration(
    seconds: 25,
  );
  static const Duration _mapWarmupUnderSplashDuration = Duration(
    milliseconds: 1200,
  );
  static const Duration _criticalBootstrapGuardTimeout = Duration(seconds: 5);
  static const Duration _criticalBootstrapRetryDelay = Duration(
    milliseconds: 450,
  );

  final ChatPresenceService _chatPresenceService = getIt<ChatPresenceService>();
  final AppSettingsService _appSettingsService = getIt<AppSettingsService>();
  bool _isAuthenticated = false;
  bool _isInitialized = false;
  bool _isMapWarmupStage = false;
  // Router is created once. Auth changes are communicated via _routerAuthNotifier
  // so GoRouter re-evaluates its redirect without tearing down the navigation stack.
  GoRouter? _router;
  final ValueNotifier<bool> _routerAuthNotifier = ValueNotifier(false);
  Timer? _presenceHeartbeatTimer;
  bool _isAppResumed = true;
  _AppLifecycleObserver? _lifecycleObserver;
  String? _lastKnownLanguage;

  /// Incremented on every prewarm launch. The prewarm checks this token
  /// before each cache write — if it no longer matches, the prewarm is stale
  /// (a newer language change already started a fresh prewarm) and the write
  /// is discarded. This prevents a slow in-flight uz-prewarm from overwriting
  /// the cache after the language has been switched back to ru.
  int _prewarmGeneration = 0;

  @override
  void initState() {
    super.initState();
    mapStartupAnimationGate.value = false;
    _lifecycleObserver = _AppLifecycleObserver(
      onStateChanged: _onAppLifecycleChanged,
    );
    WidgetsBinding.instance.addObserver(_lifecycleObserver!);
    _appSettingsService.addListener(_onAppSettingsChanged);
    _appSettingsService.initialize();
    _checkAuthentication();
    _initFcm();
  }

  void _initFcm() {
    getIt<FcmService>().onNotificationTap = (RemoteMessage message) {
      _handleNotificationTap(message, _router);
    };
    getIt<FcmService>().navigateToNotifications = () {
      _router?.push(RouteNames.notifications);
    };
  }

  void _handleNotificationTap(RemoteMessage message, GoRouter? router) {
    final data = message.data;
    final type = data['type']?.toString() ?? '';

    if (type.startsWith('chat.') || type == 'chat') {
      final conversationId = data['conversation_id']?.toString();
      if (conversationId != null && router != null) {
        router.push('/chat/$conversationId');
      } else {
        router?.push(RouteNames.conversations);
      }
    } else if (type.startsWith('job.') || type.startsWith('jobs.')) {
      final jobId = data['job_id']?.toString() ?? data['id']?.toString();
      if (jobId != null) {
        router?.push('/jobs/$jobId');
      }
    } else if (type.startsWith('market.') || type.startsWith('product.')) {
      final productId = data['product_id']?.toString() ?? data['id']?.toString();
      if (productId != null) {
        router?.push('/market/products/$productId');
      }
    } else if (type.startsWith('service.') || type.startsWith('services.')) {
      final serviceId = data['service_id']?.toString() ?? data['id']?.toString();
      if (serviceId != null) {
        router?.push('/services/$serviceId');
      }
    } else {
      router?.push(RouteNames.notifications);
    }
  }

  void _onAppSettingsChanged() {
    final newLang = _appSettingsService.languageCode;
    AdaptiveFonts.setLanguageCode(newLang);
    if (_lastKnownLanguage != null && _lastKnownLanguage != newLang) {
      _lastKnownLanguage = newLang;
      _onLanguageChanged(newLang);
    } else {
      _lastKnownLanguage = newLang;
    }
  }

  void _onLanguageChanged(String newLang) {
    if (kDebugMode) debugPrint('🌐 Language changed to $newLang — clearing picker caches & re-prewarming');
    final cacheService = getIt<PickerHierarchyCacheService>();
    // Invalidate any in-flight prewarm before starting a new one.
    _prewarmGeneration++;
    // Clear ALL locales so no stale tree is served from a previously-used locale key.
    // Then prewarm with new locale — locale is snapshotted inside _prewarmPickerTrees.
    cacheService.clearEverything().then((_) {
      _prewarmPickerTrees();
    }).catchError((_) {
      _prewarmPickerTrees();
    });

    // Reload list BLoCs so titles/descriptions are fetched in the new locale.
    // The Accept-Language header is already updated in DioClient by AppSettingsService.
    getIt<JobsListBloc>().add(jobs_event.RefreshJobs());
    getIt<ProductsListBloc>().add(market_event.RefreshMarket());
    getIt<ServicesListBloc>().add(RefreshServices());
    getIt<MapMarkersBloc>().add(const MapMarkersRefreshRequested(force: true));

    // Re-register FCM token so the backend stores the updated locale.
    if (_isAuthenticated) {
      getIt<FcmService>().registerToken();
    }
  }

  void _onAppLifecycleChanged(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppResumed = true;
      _syncOwnOnlinePresence();
      return;
    }

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _isAppResumed = false;
      _syncOwnOnlinePresence();
    }
  }

  void _startPresenceHeartbeat() {
    _presenceHeartbeatTimer?.cancel();
    _presenceHeartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!_isAuthenticated || !_isAppResumed) {
        return;
      }
      _chatPresenceService.setOnlineStatus(isOnline: true).catchError((_) {});
    });
  }

  void _syncOwnOnlinePresence() {
    _presenceHeartbeatTimer?.cancel();

    if (!_isAuthenticated) {
      return;
    }

    if (_isAppResumed) {
      _chatPresenceService.setOnlineStatus(isOnline: true).catchError((_) {});
      _startPresenceHeartbeat();
    } else {
      _chatPresenceService.setOnlineStatus(isOnline: false).catchError((_) {});
    }
  }

  /// Проверить наличие токена при старте приложения
  /// Если токен есть - валидировать на бэкенде через GET /me
  /// Если невалидный - удалить и показать login
  /// Показывает splash минимум 3 секунды.
  /// Если bootstrap длится дольше, экран остаётся до завершения (в разумном таймауте).
  void _checkAuthentication() async {
    const minSplashDuration = Duration(milliseconds: 1500);
    const authValidationTimeout = Duration(seconds: 7);
    final startedAt = DateTime.now();

    try {
      final localDataSource = getIt<AuthLocalDataSource>();
      final authRepo = getIt<AuthRepositoryImpl>();

      final authFuture =
          _resolveInitialAuthState(
            localDataSource: localDataSource,
            authRepo: authRepo,
          ).timeout(
            authValidationTimeout,
            onTimeout: () async {
              return localDataSource.getUser();
            },
          );

      final user = await authFuture;
      final isAuthenticated = user != null;

      await _runSplashBootstrap();
      await _ensureCriticalMapReadyBeforeExitSplash();

      final elapsed = DateTime.now().difference(startedAt);
      if (elapsed < minSplashDuration) {
        await Future.delayed(minSplashDuration - elapsed);
      }

      if (mounted) {
        setState(() {
          _isMapWarmupStage = true;
        });
      }

      await _runMapWarmupUnderSplash();

      if (mounted) {
        mapStartupAnimationGate.value = true;
        setState(() {
          _isAuthenticated = isAuthenticated;
          _isInitialized = true;
          _isMapWarmupStage = false;
        });

        if (user != null) {
          getIt<ChatRealtimeService>().setCurrentUserId(user.id.toString());
          context.read<AuthBloc>().add(RestoreAuthUserEvent(user));
          _syncOwnOnlinePresence();
        } else {
          getIt<ChatRealtimeService>().setCurrentUserId(null);
          context.read<AuthBloc>().add(SetUnauthenticatedEvent());
          _syncOwnOnlinePresence();
        }
      }
    } catch (e) {
      final elapsed = DateTime.now().difference(startedAt);
      if (elapsed < minSplashDuration) {
        await Future.delayed(minSplashDuration - elapsed);
      }

      if (mounted) {
        mapStartupAnimationGate.value = true;
        setState(() {
          _isAuthenticated = false;
          _isInitialized = true;
        });

        getIt<ChatRealtimeService>().setCurrentUserId(null);
        context.read<AuthBloc>().add(SetUnauthenticatedEvent());
        _syncOwnOnlinePresence();
      }
    }
  }

  Future<void> _runMapWarmupUnderSplash() async {
    // Final startup stage: allow route tree (including map platform view)
    // to initialize under splash before user enters the app.
    await Future.delayed(_mapWarmupUnderSplashDuration);
  }

  Future<void> _runSplashBootstrap() async {
    final totalStopwatch = Stopwatch()..start();

    await _runBootstrapStep(
      name: 'fonts.preload',
      action: _preloadStartupFonts,
      timeout: const Duration(seconds: 8),
    );

    await _runBootstrapStep(
      name: 'settings.initialize',
      action: () => _appSettingsService.initialize(),
      timeout: const Duration(seconds: 2),
    );

    await _runRequiredBootstrapStep(
      name: 'mapPreference.initialize',
      action: () => getIt<MapPreferenceService>().initialize(),
      retryDelay: const Duration(milliseconds: 500),
      perAttemptTimeout: const Duration(seconds: 4),
    );

    await _runRequiredBootstrapStep(
      name: 'location.initialize',
      action: () => getIt<LocationService>().initialize(),
      retryDelay: const Duration(seconds: 2),
      perAttemptTimeout: const Duration(seconds: 8),
    );

    await _runRequiredBootstrapStep(
      name: 'mapBloc.bootstrap',
      action: () async {
        final mapBloc = getIt<MapBloc>();
        mapBloc.add(const MapInitialized());
        mapBloc.add(const MapLocationRequested());
        await _waitForMapBootstrap(mapBloc);
      },
      retryDelay: const Duration(seconds: 2),
      perAttemptTimeout: const Duration(seconds: 8),
    );

    // Dispatch startup marker types immediately (reactive — viewport-based
    // loading happens once the map widget is visible, so we don't block
    // splash waiting for MarkersStatus.loaded which would hang forever when
    // location services are disabled or the device has no GPS fix yet).
    getIt<MapMarkersBloc>().add(const MapMarkersTypesChanged(_startupMarkerTypes));
    await _runBootstrapStep(
      name: 'markers.bootstrap',
      action: () => _waitForMarkersBootstrap(getIt<MapMarkersBloc>()),
      timeout: const Duration(seconds: 4),
    );

    await _runRequiredBootstrapStep(
      name: 'pickerTrees.bootstrap',
      action: () {
        _prewarmGeneration++;
        return _prewarmPickerTrees();
      },
      retryDelay: const Duration(seconds: 2),
      perAttemptTimeout: const Duration(seconds: 12),
      maxTotalDuration: const Duration(seconds: 35),
      shouldRetry: _shouldRetryNetworkBootstrapStep,
    );

    await _runRequiredBootstrapStep(
      name: 'featureLists.bootstrap',
      action: _prewarmFeatureLists,
      retryDelay: const Duration(seconds: 2),
      perAttemptTimeout: const Duration(seconds: 12),
      maxTotalDuration: const Duration(seconds: 35),
      shouldRetry: _shouldRetryNetworkBootstrapStep,
    );

    _logStartup(
      '[StartupProfile] splash_bootstrap_total=${totalStopwatch.elapsedMilliseconds}ms',
    );
  }

  Future<void> _preloadStartupFonts() async {
    final startupFonts = <TextStyle Function()>[
      () => AdaptiveFonts.coinyLike(),
      () => GoogleFonts.balsamiqSans(),
      () => AdaptiveFonts.almaraiLike(),
      () => AdaptiveFonts.inderLike(),
    ];

    for (var i = 0; i < startupFonts.length; i++) {
      final styleBuilder = startupFonts[i];
      final timer = Stopwatch()..start();
      await GoogleFonts.pendingFonts(<TextStyle>[styleBuilder()]);
      _logStartup(
        '[StartupProfile] fonts.preload.step=${i + 1}/${startupFonts.length} ${timer.elapsedMilliseconds}ms',
      );
    }
  }

  Future<void> _ensureCriticalMapReadyBeforeExitSplash() async {
    final startedAt = DateTime.now();
    var attempt = 0;

    while (DateTime.now().difference(startedAt) <
        _criticalBootstrapGuardTimeout) {
      attempt += 1;

      final mapBloc = getIt<MapBloc>();
      final markersBloc = getIt<MapMarkersBloc>();

      final mapReady = _isMapLocationSettled(mapBloc.state.locationStatus);
      final markersReady = _isMarkersBootstrapSettled(markersBloc.state);

      if (mapReady && markersReady) {
        _logStartup(
          '[StartupProfile] critical_guard=ready attempt=$attempt elapsed=${DateTime.now().difference(startedAt).inMilliseconds}ms',
        );
        return;
      }

      if (!mapReady) {
        mapBloc.add(const MapInitialized());
        mapBloc.add(const MapLocationRequested());
      }

      if (!markersReady) {
        markersBloc.add(const MapMarkersTypesChanged(_startupMarkerTypes));
      }

      await Future.delayed(_criticalBootstrapRetryDelay);
    }

    _logStartup(
      '[StartupProfile] critical_guard=timeout elapsed=${DateTime.now().difference(startedAt).inMilliseconds}ms',
    );
  }

  Future<void> _runBootstrapStep({
    required String name,
    required Future<void> Function() action,
    required Duration timeout,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      await action().timeout(timeout);
      _logStartup(
        '[StartupProfile] $name=ok ${stopwatch.elapsedMilliseconds}ms',
      );
    } catch (_) {
      _logStartup(
        '[StartupProfile] $name=timeout_or_error ${stopwatch.elapsedMilliseconds}ms',
      );
      // Optional bootstrap step.
    }
  }

  Future<void> _runRequiredBootstrapStep({
    required String name,
    required Future<void> Function() action,
    required Duration retryDelay,
    Duration? perAttemptTimeout,
    Duration maxTotalDuration = _requiredBootstrapStepMaxDuration,
    bool Function(Object error)? shouldRetry,
  }) async {
    var attempt = 0;
    final total = Stopwatch()..start();
    Object? lastError;

    while (total.elapsed < maxTotalDuration) {
      attempt += 1;
      final stopwatch = Stopwatch()..start();
      try {
        final run = action();
        if (perAttemptTimeout != null) {
          await run.timeout(perAttemptTimeout);
        } else {
          await run;
        }
        _logStartup(
          '[StartupProfile] $name=ok attempt=$attempt ${stopwatch.elapsedMilliseconds}ms',
        );
        return;
      } catch (error) {
        lastError = error;
        _logStartup(
          '[StartupProfile] $name=retry attempt=$attempt ${stopwatch.elapsedMilliseconds}ms err=$error',
        );

        if (shouldRetry != null && !shouldRetry(error)) {
          _logStartup(
            '[StartupProfile] $name=fail_fast_non_retryable attempt=$attempt err=$error',
          );
          break;
        }

        if (total.elapsed >= maxTotalDuration) {
          break;
        }

        await Future.delayed(retryDelay);
      }
    }

    _logStartup(
      '[StartupProfile] $name=giveup attempts=$attempt total=${total.elapsedMilliseconds}ms lastErr=$lastError',
    );
  }

  bool _shouldRetryNetworkBootstrapStep(Object error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout) {
        return false;
      }

      // 4xx errors are definitive — the endpoint is missing or invalid.
      // Retrying won't help and causes a flood of repeated requests.
      if (error.type == DioExceptionType.badResponse) {
        final statusCode = error.response?.statusCode ?? 0;
        if (statusCode >= 400 && statusCode < 500) {
          return false;
        }
      }

      final sourceError = error.error;
      if (sourceError is SocketException) {
        return false;
      }
      if ((sourceError?.toString().toLowerCase() ?? '').contains(
        'connection refused',
      )) {
        return false;
      }
    }

    if (error is SocketException) {
      return false;
    }

    return true;
  }

  Future<void> _prewarmPickerTrees() async {
    // Snapshot locale and generation at prewarm start.
    // Locale is passed explicitly to every cache write to avoid locale-key
    // cross-writes when concurrent prewarms run.
    // Generation is checked before each write: if it changed, a newer prewarm
    // has been launched and this one is stale — discard the write.
    final locale = _appSettingsService.languageCode;
    final generation = _prewarmGeneration;
    final cacheService = getIt<PickerHierarchyCacheService>();
    const bundledLoader = BundledCategoriesLoader();

    bool _isCurrent() => _prewarmGeneration == generation;

    // ── Step 1: Seed from bundled assets if cache is empty ─────────────────
    // This is instant (no network) and ensures the user sees real categories
    // even on first launch with no internet connection.
    for (final scope in PickerHierarchyScope.values) {
      try {
        final seeded = await bundledLoader.seedIfEmpty(
          cacheService,
          scope,
          locale: locale,
        );
        if (kDebugMode && seeded) {
          debugPrint('📦 prewarm[$locale] ${scope.name}: seeded from bundle');
        }
      } catch (e) {
        if (kDebugMode) debugPrint('📦 prewarm[$locale] ${scope.name}: bundle seed error $e');
      }
    }

    if (!_isCurrent()) return;

    // ── Step 2: Sync from network — update cache when version changed ───────
    await _prewarmScopeFromNetwork(
      scope: PickerHierarchyScope.jobs,
      locale: locale,
      cacheService: cacheService,
      isCurrent: _isCurrent,
      getVersion: () => getIt<GetJobCategoriesVersionUseCase>()(NoParams()),
      getTree: () => getIt<GetJobCategoryTreeUseCase>()(NoParams()),
    );

    if (!_isCurrent()) return;

    await _prewarmScopeFromNetwork(
      scope: PickerHierarchyScope.market,
      locale: locale,
      cacheService: cacheService,
      isCurrent: _isCurrent,
      getVersion: () => getIt<GetMarketCategoriesVersionUseCase>()(NoParams()),
      getTree: () => getIt<GetMarketCategoryTreeUseCase>()(NoParams()),
    );

    if (!_isCurrent()) return;

    await _prewarmScopeFromNetwork(
      scope: PickerHierarchyScope.services,
      locale: locale,
      cacheService: cacheService,
      isCurrent: _isCurrent,
      getVersion: () => getIt<GetServiceCategoriesVersionUseCase>()(NoParams()),
      getTree: () => getIt<GetServiceCategoryTreeUseCase>()(NoParams()),
    );
  }

  /// Fetches the remote version for [scope], compares it with the cached version,
  /// and downloads the full tree only when they differ.
  Future<void> _prewarmScopeFromNetwork({
    required PickerHierarchyScope scope,
    required String locale,
    required PickerHierarchyCacheService cacheService,
    required bool Function() isCurrent,
    required Future<dynamic> Function() getVersion,
    required Future<dynamic> Function() getTree,
  }) async {
    try {
      // Read cached version (may already be bundled version from Step 1).
      final cached = await cacheService.read(scope, locale: locale);

      String remoteVersion = '';
      try {
        final vr = await getVersion();
        remoteVersion = (vr as dynamic).fold((_) => '', (v) => v as String) as String;
      } catch (_) {}

      // If versions match there's nothing to update.
      if (remoteVersion.isNotEmpty &&
          cached != null &&
          cached.version == remoteVersion) {
        if (kDebugMode) {
          debugPrint(
            '📦 prewarm[$locale] ${scope.name}: up-to-date v=$remoteVersion',
          );
        }
        return;
      }

      // Fetch full tree from network.
      final tr = await getTree();
      final tree = (tr as dynamic).fold((f) => throw f, (v) => v) as List;
      if (kDebugMode) {
        debugPrint(
          '📦 prewarm[$locale] ${scope.name}: updated roots=${tree.length}',
        );
      }

      if (tree.isNotEmpty && isCurrent()) {
        await cacheService.write(
          scope: scope,
          locale: locale,
          version: remoteVersion.isNotEmpty
              ? remoteVersion
              : 'fallback_${tree.length}',
          tree: tree
              .map((item) => (item as dynamic).toJson() as Map<String, dynamic>)
              .toList(growable: false),
        );
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('📦 prewarm[$locale] ${scope.name} network ERROR: $e\n$st');
      }
    }
  }

  Future<void> _prewarmFeatureLists() async {
    final jobsBloc = getIt<JobsListBloc>();
    if (!(jobsBloc.state.hasLoadedOnce && !jobsBloc.state.isLoading)) {
      jobsBloc.add(const jobs_event.LoadJobs());
      await _waitForJobsListBootstrap(jobsBloc);
    }

    final marketBloc = getIt<ProductsListBloc>();
    if (!(marketBloc.state.hasLoadedOnce && !marketBloc.state.isLoading)) {
      marketBloc.add(const market_event.LoadMarket());
      await _waitForMarketListBootstrap(marketBloc);
    }

    final servicesBloc = getIt<ServicesListBloc>();
    if (!(servicesBloc.state.hasLoadedOnce && !servicesBloc.state.isLoading)) {
      servicesBloc.add(const LoadServices());
      await _waitForServicesListBootstrap(servicesBloc);
    }
  }

  Future<void> _waitForJobsListBootstrap(JobsListBloc bloc) async {
    if (bloc.state.hasLoadedOnce && !bloc.state.isLoading) {
      return;
    }
    await bloc.stream.firstWhere(
      (state) => state.hasLoadedOnce && !state.isLoading,
    );
  }

  Future<void> _waitForMarketListBootstrap(ProductsListBloc bloc) async {
    if (bloc.state.hasLoadedOnce && !bloc.state.isLoading) {
      return;
    }
    await bloc.stream.firstWhere(
      (state) => state.hasLoadedOnce && !state.isLoading,
    );
  }

  Future<void> _waitForServicesListBootstrap(ServicesListBloc bloc) async {
    if (bloc.state.hasLoadedOnce && !bloc.state.isLoading) {
      return;
    }
    await bloc.stream.firstWhere(
      (state) => state.hasLoadedOnce && !state.isLoading,
    );
  }

  void _logStartup(String message) {
    if (!kDebugMode || !_startupProfileLogs) {
      return;
    }
    debugPrint(message);
  }

  Future<void> _waitForMapBootstrap(MapBloc mapBloc) async {
    final status = mapBloc.state.locationStatus;
    if (_isMapLocationSettled(status)) {
      return;
    }

    await mapBloc.stream.firstWhere(
      (state) => _isMapLocationSettled(state.locationStatus),
    );
  }

  bool _isMapLocationSettled(LocationStatus status) {
    return status == LocationStatus.loaded ||
        status == LocationStatus.denied ||
        status == LocationStatus.disabled ||
        status == LocationStatus.error;
  }

  Future<void> _waitForMarkersBootstrap(MapMarkersBloc markersBloc) async {
    if (_isMarkersBootstrapSettled(markersBloc.state)) {
      return;
    }

    await markersBloc.stream.firstWhere(_isMarkersBootstrapSettled);
  }

  bool _isMarkersBootstrapSettled(MapMarkersState state) {
    // Startup types must be dispatched.
    if (!state.selectedTypes.containsAll(_startupMarkerTypes)) {
      return false;
    }

    // Viewport-based loading happens reactively once the map widget has a
    // camera position. Waiting for MarkersStatus.loaded here would block
    // splash indefinitely when location services are off or no GPS fix is
    // available. Accept any terminal-ish status (loaded/error) OR initial
    // (types set but no viewport yet — will load once map becomes visible).
    return state.status == MarkersStatus.loaded ||
        state.status == MarkersStatus.error ||
        state.status == MarkersStatus.initial;
  }

  GoRouter _resolveRouter() {
    if (_router == null) {
      _router = AppRouter.createRouter(
        isAuthenticated: () => _isAuthenticated,
        refreshListenable: _routerAuthNotifier,
        initialLocation: RouteNames.map,
      );
    }
    // Notify the router to re-evaluate redirect whenever auth state changes.
    if (_routerAuthNotifier.value != _isAuthenticated) {
      _routerAuthNotifier.value = _isAuthenticated;
    }
    return _router!;
  }

  Future<User?> _resolveInitialAuthState({
    required AuthLocalDataSource localDataSource,
    required AuthRepositoryImpl authRepo,
  }) async {
    final token = localDataSource.getToken();

    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final result = await authRepo.getCurrentUser();
      final user = result.fold((_) => null, (u) => u);
      if (user != null) {
        return user;
      }
    } catch (_) {}

    // Do not force logout on transient network/API failures during bootstrap.
    // If token exists but /me failed, try restoring last cached profile.
    return localDataSource.getUser();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        // Обновить статус авторизации при изменении auth state
        if (state is AuthAuthenticated) {
          getIt<ChatRealtimeService>().setCurrentUserId(
            state.user.id.toString(),
          );
          final wasAuthenticated = _isAuthenticated;
          if (!_isAuthenticated) {
            setState(() {
              _isAuthenticated = true;
            });
          }
          _syncOwnOnlinePresence();
          if (wasAuthenticated) {
            return;
          }
          // Register FCM token after login
          getIt<FcmService>().registerToken();
        } else if (state is AuthUnauthenticated) {
          getIt<ChatRealtimeService>().setCurrentUserId(null);
          final wasAuthenticated = _isAuthenticated;
          if (_isAuthenticated) {
            setState(() {
              _isAuthenticated = false;
            });
          }
          _syncOwnOnlinePresence();
          if (!wasAuthenticated) {
            return;
          }
          // Unregister FCM token on logout
          getIt<FcmService>().unregisterToken();
        }
      },
      child: _buildApp(),
    );
  }

  /// Построить основное приложение с роутингом
  Widget _buildApp() {
    final router = _resolveRouter();

    // Create BLoC instances once (outside of widget context)
    final mapBloc = getIt<MapBloc>();
    final mapMarkersBloc = getIt<MapMarkersBloc>();

    return MultiBlocProvider(
      providers: [
        BlocProvider<MapBloc>.value(value: mapBloc),
        BlocProvider<MapMarkersBloc>.value(value: mapMarkersBloc),
      ],
      child: AnimatedBuilder(
        animation: _appSettingsService,
        builder: (context, _) => MaterialApp.router(
          // ═══════════════════════════════════════════════════════════════
          //                         BASIC CONFIG
          // ═══════════════════════════════════════════════════════════════
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,

          // ═══════════════════════════════════════════════════════════════
          //                           THEME
          // ═══════════════════════════════════════════════════════════════
          theme: AppTheme.light(),
          themeMode: ThemeMode.light,

          // ═══════════════════════════════════════════════════════════════
          //                          ROUTING
          // ═══════════════════════════════════════════════════════════════
          routerConfig: router,

          // ═══════════════════════════════════════════════════════════════
          //                      LOCALIZATION
          // ═══════════════════════════════════════════════════════════════
          locale: Locale(_appSettingsService.languageCode),
          supportedLocales: const [Locale('ru'), Locale('en'), Locale('uz')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],

          // ═══════════════════════════════════════════════════════════════
          //                          BUILDER
          // ═══════════════════════════════════════════════════════════════
          builder: (context, child) {
            final content = child ?? const SizedBox.shrink();

            // Phase 1: show splash only (no route content mounted yet).
            if (!_isInitialized && !_isMapWarmupStage) {
              return const SplashPage();
            }

            // Phase 2/3: keep the same root layout while warming map under
            // splash and after initialization. This avoids rapid platform-view
            // mount/unmount churn on some Android devices.
            return Stack(
              fit: StackFit.expand,
              children: [content, if (!_isInitialized) const SplashPage()],
            );
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _presenceHeartbeatTimer?.cancel();
    if (_isAuthenticated) {
      _chatPresenceService.setOnlineStatus(isOnline: false).catchError((_) {});
    }
    _appSettingsService.removeListener(_onAppSettingsChanged);
    if (_lifecycleObserver != null) {
      WidgetsBinding.instance.removeObserver(_lifecycleObserver!);
      _lifecycleObserver = null;
    }
    _router?.dispose();
    _routerAuthNotifier.dispose();
    super.dispose();
  }
}

class _AppLifecycleObserver with WidgetsBindingObserver {
  final ValueChanged<AppLifecycleState> onStateChanged;

  _AppLifecycleObserver({required this.onStateChanged});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    onStateChanged(state);
  }
}
