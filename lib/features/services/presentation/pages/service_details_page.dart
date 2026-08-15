import 'dart:async';
import 'dart:convert';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../shared/widgets/full_screen_photo_viewer.dart';
import '../../../../shared/widgets/listing_author_row.dart';
import '../../../../shared/widgets/listing_text_section.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../chat/domain/usecases/create_conversation_usecase.dart';
import '../../../chat/presentation/navigation/chat_navigation_guard.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/data/services/map_preference_service.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/pages/map_page.dart';
import '../../../map/utils/map_marker_generator.dart';
import '../../../profile/data/local/deal_history_store.dart';
import '../../domain/usecases/get_similar_services_usecase.dart';
import '../../domain/usecases/get_services_usecase.dart';
import '../../domain/usecases/apply_for_service_usecase.dart';
import '../../domain/usecases/get_service_interactions_usecase.dart';
import '../../domain/usecases/accept_service_interaction_usecase.dart';
import '../../domain/usecases/reply_to_service_interaction_usecase.dart';
import '../../../../shared/widgets/comment_thread_section.dart';
import '../../domain/usecases/decline_service_interaction_usecase.dart';
import '../../domain/usecases/start_service_deal_usecase.dart';
import '../../domain/usecases/confirm_service_deal_completion_usecase.dart';
import '../../domain/usecases/cancel_service_deal_usecase.dart';
import '../../domain/usecases/open_service_deal_conflict_usecase.dart';
import '../../domain/usecases/create_service_deal_review_usecase.dart';
import '../../domain/entities/service.dart';
import '../bloc/service_details_bloc.dart';
import '../bloc/service_details_event.dart';
import '../bloc/service_details_state.dart';
import 'package:locallink/l10n/app_localizations.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/utils/currency_extension.dart';

bool _isDuplicateProposalError(String message) {
  return message.contains('only once for this listing') ||
      message.contains('only after the previous one is rejected') ||
      message.contains('maximum number of price offer') ||
      message.contains('pending proposal for this listing') ||
      message.contains('active deal for this listing');
}

void _showDuplicateProposalDialog(BuildContext context, String message) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final l10n = AppLocalizations.of(ctx)!;
      return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFDDE1E7),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Color(0xFFFFF3CD),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.info_outline_rounded,
                color: Color(0xFFC67C00),
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.chatDuplicateProposalTitle,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1A1A2E),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF6B7280),
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  elevation: 0,
                ),
                child: Text(
                  l10n.commonOk,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    },
  );
}

class ServiceDetailsPage extends StatelessWidget {
  final String serviceId;

  const ServiceDetailsPage({super.key, required this.serviceId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<ServiceDetailsBloc>()..add(LoadServiceDetails(serviceId)),
      child: BlocListener<ServiceDetailsBloc, ServiceDetailsState>(
        listenWhen: (previous, current) => current is ServiceDetailsError,
        listener: (context, state) {
          if (state is ServiceDetailsError) {
            final msg = state.message;
            if (_isDuplicateProposalError(msg)) {
              _showDuplicateProposalDialog(context, msg);
            } else {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(msg)));
            }
          }
        },
        child: _ServiceDetailsView(serviceId: serviceId),
      ),
    );
  }
}

class _ServiceDetailsView extends StatelessWidget {
  final String serviceId;

  const _ServiceDetailsView({required this.serviceId});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ServiceDetailsBloc, ServiceDetailsState>(
      builder: (context, state) {
        if (state is ServiceDetailsInitial || state is ServiceDetailsLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (state is ServiceDetailsError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48, color: Colors.grey),
                    const SizedBox(height: 16),
                    Text(
                      AppLocalizations.of(context)!.errorLoadingListing,
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => context.read<ServiceDetailsBloc>().add(
                        LoadServiceDetails(serviceId),
                      ),
                      child: Text(AppLocalizations.of(context)!.commonRetry),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (state is! ServiceDetailsLoaded) {
          return const SizedBox.shrink();
        }

        return _ServiceDetailsContent(service: state.service);
      },
    );
  }
}

class _ServiceDetailsContent extends StatefulWidget {
  final Service service;

  const _ServiceDetailsContent({required this.service});
  @override
  State<_ServiceDetailsContent> createState() => _ServiceDetailsContentState();
}

class _ServiceDetailsContentState extends State<_ServiceDetailsContent> {
  static const double _backSwipeHotZoneLeft = 22;
  static const double _backSwipeHotZoneWidth = 132;
  static const double _backSwipeVelocityThreshold = 320;
  static const double _backSwipeDistanceThreshold = 56;
  static const List<int> _miniMapPinWidths = <int>[24, 32, 42, 52];

  static final Map<String, _RouteCacheEntry> _routeCache =
      <String, _RouteCacheEntry>{};
  static const int _routeCacheMaxEntries = 36;
  static const Duration _routeCacheTtl = Duration(minutes: 12);

  late final PageController _pageController;
  late Future<_RouteData?> _routeFuture;
  int _currentImage = 0;
  bool _yandexPluginAvailable = true;
  bool _mapReadyAfterFirstFrame = false;
  bool _isInteractionsLoading = false;
  bool _isSubmittingInteraction = false;
  String? _interactionsError;
  List<Map<String, dynamic>> _interactions = const <Map<String, dynamic>>[]; 
  _ServiceInteractionsFilter _selectedInteractionsFilter =
      _ServiceInteractionsFilter.all;
  bool _showAllInteractionsForOwner = false;
  int _commentsCount = 0;
  int _offersCount = 0;
  int _requestsCount = 0;
  List<Map<String, dynamic>> _visibleInteractions =
      const <Map<String, dynamic>>[];
  final DealHistoryStore _dealHistoryStore = DealHistoryStore();
  bool _isBackSwipeCandidate = false;
  double _backSwipeDx = 0;
  final Map<String, Uint8List> _miniMapAssetCache = <String, Uint8List>{};
  int _miniMapPinBucket = 2;
  MapType _miniMapType = MapType.hybrid;
  bool _isOpeningSimilarServicesMap = false;

  BitmapDescriptor? _googleServiceMarkerIcon;
  BitmapDescriptor? _googleUserLocationIcon;
  Uint8List? _yandexServicePinBytes;
  Uint8List? _yandexUserLocationBytes;
  double _devicePixelRatio = 1.0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _routeFuture = _loadRouteData();
    getIt<AppSettingsService>().addListener(_onAppSettingsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _mapReadyAfterFirstFrame = true;
      });
    });
    _prepareGoogleMiniMapPins();
    unawaited(_loadInteractions());
  }

  void _onAppSettingsChanged() {
    if (mounted) setState(() {});
  }

  Future<Uint8List> _loadResizedPngAsset(
    String assetPath, {
    required int targetWidth,
  }) async {
    final physicalWidth = (targetWidth * _devicePixelRatio).round();
    final cacheKey = '$assetPath|$physicalWidth';
    final cached = _miniMapAssetCache[cacheKey];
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

    _miniMapAssetCache[cacheKey] = bytes;
    return bytes;
  }

  Future<void> _prepareGoogleMiniMapPins() async {
    try {
      _devicePixelRatio =
          WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
      final pinWidth = _miniMapPinWidths[_miniMapPinBucket];
      final serviceBytes = await _loadResizedPngAsset(
        'assets/pins/services_pin.png',
        targetWidth: pinWidth,
      );
      final serviceIcon = BitmapDescriptor.bytes(
        serviceBytes,
        imagePixelRatio: _devicePixelRatio,
      );
      final userDotBytes = await MapMarkerGenerator.generateUserLocationIcon(
        pixelRatio: _devicePixelRatio,
      );
      if (!mounted) return;
      setState(() {
        _googleServiceMarkerIcon = serviceIcon;
        _googleUserLocationIcon = BitmapDescriptor.bytes(
          userDotBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        _yandexServicePinBytes = serviceBytes;
        _yandexUserLocationBytes = userDotBytes;
      });
    } catch (_) {}
  }

  int _zoomBucketForMiniMap(double zoom) {
    if (zoom < 12.5) return 0;
    if (zoom < 14.5) return 1;
    if (zoom < 16.5) return 2;
    return 3;
  }

  void _updateMiniMapPinBucket(double zoom) {
    final next = _zoomBucketForMiniMap(zoom);
    if (next == _miniMapPinBucket) {
      return;
    }
    _miniMapPinBucket = next;
    _prepareGoogleMiniMapPins();
  }

  double _yandexMiniMapPinScaleForBucket(int bucket) {
    const scales = <double>[0.27, 0.36, 0.47, 0.58];
    final logicalScale = scales[bucket.clamp(0, scales.length - 1)];
    return logicalScale / _devicePixelRatio;
  }

  bool _shouldUseYandexMiniMap() {
    final effectiveMiniMapType = getIt<AppSettingsService>().schematicMiniMaps
        ? MapType.normal
        : _miniMapType;
    if (effectiveMiniMapType != MapType.normal) return false;
    if (!_yandexPluginAvailable) return false;
    final schematic = getIt<MapPreferenceService>().schematicProvider;
    switch (schematic) {
      case SchematicMapProvider.yandex:
        return true;
      case SchematicMapProvider.google:
        return false;
      case SchematicMapProvider.auto:
        return _selectedMapRegion() == MapRegion.postSoviet;
    }
  }

  @override
  void dispose() {
    getIt<AppSettingsService>().removeListener(_onAppSettingsChanged);
    _pageController.dispose();
    super.dispose();
  }

  bool get _openedFromMap {
    try {
      return GoRouterState.of(context).uri.queryParameters['source'] == 'map';
    } catch (_) {
      return false;
    }
  }

  void _handleBackNavigation() {
    if (_openedFromMap) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/map');
      }
      return;
    }

    if (context.canPop()) {
      context.pop();
      return;
    }

    context.go('/services');
  }

  void _resetBackSwipeTracking() {
    _isBackSwipeCandidate = false;
    _backSwipeDx = 0;
  }

  void _handleBackSwipeStart(DragStartDetails details) {
    _isBackSwipeCandidate = true;
    _backSwipeDx = 0;
  }

  void _handleBackSwipeUpdate(DragUpdateDetails details) {
    if (!_isBackSwipeCandidate) {
      return;
    }

    if (details.delta.dx > 0) {
      _backSwipeDx += details.delta.dx;
      return;
    }

    if (_backSwipeDx <= 0 && details.delta.dx < -2) {
      _isBackSwipeCandidate = false;
    }
  }

  void _handleBackSwipeEnd(DragEndDetails details) {
    if (!_isBackSwipeCandidate) {
      _resetBackSwipeTracking();
      return;
    }

    final velocity = details.primaryVelocity ?? 0;
    final draggedEnough = _backSwipeDx >= _backSwipeDistanceThreshold;
    if (velocity > _backSwipeVelocityThreshold || draggedEnough) {
      _handleBackNavigation();
    }

    _resetBackSwipeTracking();
  }

  void _handleBackSwipeCancel() {
    _resetBackSwipeTracking();
  }

  void _cycleMiniMapType() {
    if (getIt<AppSettingsService>().schematicMiniMaps) return;
    setState(() {
      _miniMapType = switch (_miniMapType) {
        MapType.normal => MapType.hybrid,
        MapType.hybrid => MapType.satellite,
        MapType.satellite => MapType.normal,
        _ => MapType.hybrid,
      };
    });
  }

  IconData _miniMapTypeIcon() {
    return switch (_miniMapType) {
      MapType.normal => Icons.map_outlined,
      MapType.hybrid => Icons.layers_rounded,
      MapType.satellite => Icons.satellite_alt_outlined,
      _ => Icons.layers_rounded,
    };
  }

  Widget _buildMiniMapTypeButton() {
    return Positioned(
      right: 10,
      bottom: 10,
      child: Material(
        color: const Color(0xE6FFFFFF),
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _cycleMiniMapType,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(_miniMapTypeIcon(), size: 18, color: const Color(0xFF2E3F55)),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniMapExpandButton(Service service) {
    return Positioned(
      right: 10,
      top: 10,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _openServiceOnMap(service),
          child: SizedBox(
            width: 36,
            height: 36,
            child: const Icon(
              Icons.open_in_full_rounded,
              size: 18,
              color: Color(0xFF2E6DA4),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackSwipeHotZone() {
    return Positioned(
      left: _backSwipeHotZoneLeft,
      top: 0,
      bottom: 0,
      width: _backSwipeHotZoneWidth,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: _handleBackSwipeStart,
        onHorizontalDragUpdate: _handleBackSwipeUpdate,
        onHorizontalDragEnd: _handleBackSwipeEnd,
        onHorizontalDragCancel: _handleBackSwipeCancel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final images = service.images
        .where((url) => url.trim().isNotEmpty)
        .map(ApiConstants.resolveMediaUrl)
        .toList();
    final userLocation = _currentUserLocation();
    final coordinates = _extractCoordinates(service);
    final distanceKm = (userLocation != null && coordinates != null)
        ? userLocation.distanceTo(
            Location(latitude: coordinates.lat, longitude: coordinates.lon),
          )
        : null;
    final etaMin = distanceKm == null ? null : ((distanceKm / 32) * 60).round();

    return WillPopScope(
      onWillPop: () async {
        _handleBackNavigation();
        return false;
      },
      child: Scaffold(
          backgroundColor: const Color(0xFFF1F5FA),
          body: Stack(
            children: [
              SafeArea(
                child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DetailsSliderSection(
                    images: images,
                    currentImage: _currentImage,
                    onPageChanged: (index) =>
                        setState(() => _currentImage = index),
                    controller: _pageController,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListingAuthorRow(
                          ownerId: service.ownerId,
                          ownerName: service.ownerName,
                          ownerAvatarUrl: service.ownerAvatarUrl,
                        ),
                        const SizedBox(height: 10),
                        ListingTextSection(
                          title: service.title,
                          description: service.description,
                          originalTitle: service.originalTitle,
                          originalDescription: service.originalDescription,
                          showOriginal: service.showOriginal,
                          titleStyle: AdaptiveFonts.soraLike(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1E3552),
                          ),
                          descriptionStyle: AdaptiveFonts.soraLike(
                            fontSize: 14,
                            height: 1.6,
                            color: const Color(0xFF5E748C),
                          ),
                          spacingBetween: 35,
                          titleOverflow: TextOverflow.visible,
                          descriptionOverflow: TextOverflow.visible,
                        ),
                        const SizedBox(height: 35),
                        Center(
                          child: SizedBox(
                            width: MediaQuery.of(context).size.width * 0.9,
                            height: 187,
                            child: _buildLocationPreviewMap(service),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Icon(
                              Icons.location_on,
                              size: 14,
                              color: Color(0xFF9E9E9E),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _compactLocation(service.location),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AdaptiveFonts.soraLike(
                                  fontSize: 14,
                                  color: const Color(0xFF9E9E9E),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (service.isMine)
                              const SizedBox.shrink()
                            else
                              FutureBuilder<_RouteData?>(
                                future: _routeFuture,
                                builder: (context, snapshot) {
                                  return Text(
                                    _distanceEtaLabel(
                                      distanceKm,
                                      etaMin,
                                      routeData: snapshot.data,
                                    ),
                                    style: AdaptiveFonts.soraLike(
                                      fontSize: 14,
                                      color: const Color(0xFF9E9E9E),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        _buildPriceRow(service),
                        const SizedBox(height: 15),
                        _buildPriceTypeRow(service),
                        _buildPhoneRow(service),
                        const SizedBox(height: 15),
                        _buildScheduleBlock(service),
                        const SizedBox(height: 15),
                        _buildPublicationRow(service),
                        if (!service.isMine) ...[
                          const SizedBox(height: 50),
                        ],
                        const SizedBox(height: 18),
                        CommentThreadSection(
                          comments: _interactions
                              .where((item) => _mapInteractionType(item) == 'comment')
                              .toList(growable: false),
                          ownerUserId: service.ownerId,
                          currentUserId: () {
                            final s = context.read<AuthBloc>().state;
                            return s is AuthAuthenticated ? s.user.id.toString() : null;
                          }(),
                          currentLocale: Localizations.localeOf(context).languageCode,
                          isLoading: _isInteractionsLoading,
                          error: _interactionsError,
                          onSendTopLevel: (msg) => _sendTopLevelServiceComment(service, msg),
                          onSendReply: _sendServiceReply,
                          onRetry: _loadInteractions,
                        ),
                        const SizedBox(height: 110),
                      ],
                    ),
                  ),
                ],
              ),
              ),
              ),
              Positioned(
                left: 14,
                top: 14,
                child: SafeArea(
                  bottom: false,
                  child: _buildStickyBackButton(context),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _buildStickyBottomActions(service),
              ),
              _buildBackSwipeHotZone(),
            ],
          ),
      ),
    );
  }

  Widget _buildLocationPreviewMap(Service service) {
    if (!_mapReadyAfterFirstFrame) {
      return _buildMapLoadingPlaceholder();
    }

    final coordinates = _extractCoordinates(service);

    if (coordinates != null) {
      final servicePoint = _RoutePoint(
        latitude: coordinates.lat,
        longitude: coordinates.lon,
      );

      return FutureBuilder<_RouteData?>(
        future: _routeFuture,
        builder: (context, snapshot) {
          final routeData = snapshot.data;
          if (snapshot.connectionState == ConnectionState.waiting &&
              routeData == null) {
            return _buildMapLoadingPlaceholder();
          }

          final fallbackUser = _currentUserLocation();
          final routeUserPoint = routeData?.userPoint ??
              (fallbackUser == null
                  ? null
                  : _RoutePoint(
                      latitude: fallbackUser.latitude,
                      longitude: fallbackUser.longitude,
                    ));
          final points = routeData?.points.isNotEmpty == true
              ? routeData!.points
              : <_RoutePoint>[
                  servicePoint,
                  if (routeUserPoint != null) routeUserPoint,
                ];
          final routeSignature =
              '${points.length}:${points.first.latitude.toStringAsFixed(5)},${points.first.longitude.toStringAsFixed(5)}:${points.last.latitude.toStringAsFixed(5)},${points.last.longitude.toStringAsFixed(5)}';
          final mapBounds = _expandedBounds(points);
            final useYandex = _shouldUseYandexMiniMap();

          final mapWidget = useYandex
              ? yandex.YandexMap(
                  key: ValueKey('service-yandex-$routeSignature'),
                  onMapCreated: (controller) {
                    Future<void>.delayed(
                      const Duration(milliseconds: 260),
                      () => _scheduleYandexFit(controller, points),
                    );
                  },
                  onCameraPositionChanged: (cameraPosition, _, __) {
                    _updateMiniMapPinBucket(cameraPosition.zoom);
                  },
                  logoAlignment: const yandex.MapAlignment(
                    horizontal: yandex.HorizontalAlignment.left,
                    vertical: yandex.VerticalAlignment.bottom,
                  ),
                  onMapTap: (_) => _openServiceOnMap(service),
                  mapObjects: _buildYandexObjects(
                    routeData: routeData,
                    servicePoint: servicePoint,
                  ),
                  gestureRecognizers: {
                    Factory<OneSequenceGestureRecognizer>(
                      () => EagerGestureRecognizer(),
                    ),
                  },
                  cameraBounds: yandex.CameraBounds(
                    minZoom: 2,
                    maxZoom: 18,
                    latLngBounds: yandex.BoundingBox(
                      northEast: yandex.Point(
                        latitude: mapBounds.maxLat,
                        longitude: mapBounds.maxLon,
                      ),
                      southWest: yandex.Point(
                        latitude: mapBounds.minLat,
                        longitude: mapBounds.minLon,
                      ),
                    ),
                  ),
                  zoomGesturesEnabled: true,
                  scrollGesturesEnabled: true,
                  rotateGesturesEnabled: false,
                  tiltGesturesEnabled: false,
                )
              : GoogleMap(
                  key: ValueKey('service-google-$routeSignature-${getIt<AppSettingsService>().schematicMiniMaps ? 'normal' : _miniMapType.name}'),
                  mapType: getIt<AppSettingsService>().schematicMiniMaps
                      ? MapType.normal
                      : _miniMapType,
                  initialCameraPosition: CameraPosition(
                    target: LatLng(servicePoint.latitude, servicePoint.longitude),
                    zoom: 15,
                  ),
                  onMapCreated: (controller) {
                    Future<void>.delayed(
                      const Duration(milliseconds: 220),
                      () => _fitGoogleToRoute(controller, points),
                    );
                  },
                  onCameraMove: (position) {
                    _updateMiniMapPinBucket(position.zoom);
                  },
                  onTap: (_) => _openServiceOnMap(service),
                  markers: _buildGoogleMarkers(
                    routeData: routeData,
                    servicePoint: servicePoint,
                  ),
                  circles: _buildGoogleUserCircles(routeData),
                  polylines: _buildGooglePolylines(routeData),
                  cameraTargetBounds: CameraTargetBounds(
                    LatLngBounds(
                      southwest: LatLng(mapBounds.minLat, mapBounds.minLon),
                      northeast: LatLng(mapBounds.maxLat, mapBounds.maxLon),
                    ),
                  ),
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  scrollGesturesEnabled: true,
                  zoomGesturesEnabled: true,
                  rotateGesturesEnabled: false,
                  tiltGesturesEnabled: false,
                  gestureRecognizers: {
                    Factory<OneSequenceGestureRecognizer>(
                      () => EagerGestureRecognizer(),
                    ),
                  },
                );

          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                mapWidget,
                _buildMiniMapExpandButton(service),
                _buildMiniMapTypeButton(),
                if (routeData != null) ...[
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _buildTrafficDelayBadge(routeData),
                  ),
                ],
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Color(0x22000000),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );
    }

    if (service.location.trim().isEmpty) {
      return Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Text(AppLocalizations.of(context)!.jobsNoLocation),
      );
    }

    return InkWell(
      onTap: () => _openServiceOnMap(service),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.map_outlined,
                size: 34,
                color: Color(0xFF718096),
              ),
              const SizedBox(height: 8),
              Text(
                _compactLocation(service.location),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  color: const Color(0xFF5F6F83),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openServiceOnMap(Service service) async {
    if (_isOpeningSimilarServicesMap) {
      return;
    }

    final currentCoords = _extractCoordinates(service);
    if (currentCoords == null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.serviceNoMapCoordinates)),
      );
      return;
    }

    setState(() {
      _isOpeningSimilarServicesMap = true;
    });

    try {
      final categoryId = service.categoryId.trim();
      final fetched = await getIt<GetSimilarServicesUseCase>()(service.id).then((r) => r.fold((_) => <Service>[], (v) => v));

      final currentService = service;
      final points = <Map<String, dynamic>>[
        {
          'id': 'service-current-${currentService.id}',
          'type': 'service',
          'isCurrent': true,
          'title': currentService.title.trim().isEmpty ? AppLocalizations.of(context)!.serviceCurrentListingTitle : currentService.title,
          'description': currentService.description,
          'imageUrl': currentService.images.isNotEmpty ? currentService.images.first : null,
          'price': currentService.price,
          'currency': currentService.currency,
          'authorName': currentService.ownerName,
          'lat': currentCoords.lat,
          'lon': currentCoords.lon,
        },
      ];

      final seen = <String>{
        'service:${currentCoords.lat.toStringAsFixed(5)}:${currentCoords.lon.toStringAsFixed(5)}',
      };

      void appendServices(Iterable<Service> candidates) {
        for (final candidate in candidates) {
          if (candidate.id == service.id) {
            continue;
          }

          final coords = _extractCoordinates(candidate);
          if (coords == null) {
            continue;
          }

          final dedupeKey =
              'service:${coords.lat.toStringAsFixed(5)}:${coords.lon.toStringAsFixed(5)}';
          if (seen.contains(dedupeKey)) {
            continue;
          }
          seen.add(dedupeKey);

          points.add({
            'id': 'service-${candidate.id}',
            'type': 'service',
            'isCurrent': false,
            'title': candidate.title.trim().isEmpty ? AppLocalizations.of(context)!.serviceSimilarListingTitle : candidate.title,
            'description': candidate.description,
            'imageUrl': candidate.images.isNotEmpty ? candidate.images.first : null,
            'price': candidate.price,
            'currency': candidate.currency,
            'authorName': candidate.ownerName,
            'lat': coords.lat,
            'lon': coords.lon,
          });
        }
      }

      appendServices(fetched);
      if (points.length <= 1) {
        final fallback = await getIt<GetServicesUseCase>()(
          GetServicesParams(categoryId: categoryId.isEmpty ? null : categoryId),
        ).then((r) => r.fold((_) => <Service>[], (v) => v));
        appendServices(fallback);
      }

      if (!mounted) {
        return;
      }

      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => MapPage(
            initialLatitude: currentCoords.lat,
            initialLongitude: currentCoords.lon,
            interactionPoints: points,
            showInteractionPointsOnly: true,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.serviceFailedOpenSimilarMap)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningSimilarServicesMap = false;
        });
      }
    }
  }

  Widget _buildPriceRow(Service service) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.marketPriceLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3EA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              (service.price == 0 || service.isNegotiable)
                  ? 'Договорная'
                  : service.price.toCurrency(context, from: service.currency),
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFE89049),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneRow(Service service) {
    if (!service.isMine || service.resolvedPhoneNumber == null || service.resolvedPhoneNumber!.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 15),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Контактный номер',
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
            Text(
              service.resolvedPhoneNumber!,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E3552),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriceTypeRow(Service service) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.servicesPriceTypeLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Text(
            _priceTypeSuffix(service.priceType),
            style: AdaptiveFonts.soraLike(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E3552),
            ),
          ),
        ],
      ),
    );
  }

  String _priceTypeSuffix(String priceType) {
    final l10n = AppLocalizations.of(context)!;
    switch (priceType.trim().toLowerCase()) {
      case 'hourly':
        return l10n.servicesPriceTypeHourly;
      case 'daily':
        return l10n.servicesPriceTypeDaily;
      case 'per_visit':
        return l10n.servicesPriceTypePerVisit;
      case 'monthly':
        return l10n.servicesPriceTypeMonthly;
      case 'fixed':
      default:
        return l10n.servicesPriceTypeFixed;
    }
  }

  bool _isSchedule24x7(List<ServiceScheduleEntry> entries) {
    if (entries.length != 7) return false;
    const kDays = {
      'monday', 'tuesday', 'wednesday', 'thursday',
      'friday', 'saturday', 'sunday',
    };
    final covered = entries.map((e) => e.day.trim().toLowerCase()).toSet();
    if (!covered.containsAll(kDays)) return false;
    return entries.every((e) => e.from == '00:00' && e.to == '23:59');
  }

  Widget _buildScheduleBlock(Service service) {
    final l10n = AppLocalizations.of(context)!;
    final entries = service.schedule;
    final is24x7 = _isSchedule24x7(entries);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row + 24/7 badge (if applicable)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.servicesScheduleTitle,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3552),
                ),
              ),
              if (is24x7)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E6DA4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.access_time_filled_rounded,
                        size: 12,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.services247Toggle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Day chips row — all 7 days, active ones highlighted
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: _kWeekdayCodes.map((dayCode) {
              final isActive = is24x7 ||
                  entries.any(
                    (e) => e.day.trim().toLowerCase() == dayCode,
                  );
              final shortLabel = _shortDayLabel(dayCode, l10n);
              return Container(
                width: 38,
                height: 34,
                decoration: BoxDecoration(
                  color: isActive
                      ? const Color(0xFF2E6DA4)
                      : const Color(0xFFE3EDF7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isActive
                        ? const Color(0xFF2E6DA4)
                        : const Color(0xFFD5DCE6),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  shortLabel,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isActive ? Colors.white : const Color(0xFF7A8EA4),
                  ),
                ),
              );
            }).toList(),
          ),
          // 24/7 mode: show "around the clock" label
          if (is24x7) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE3EDF7)),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E6DA4).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF2E6DA4).withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.access_time_filled_rounded,
                        size: 14,
                        color: Color(0xFF2E6DA4),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.services247Label,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF2E6DA4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ] else if (entries.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE3EDF7)),
            const SizedBox(height: 8),
            ...List.generate(entries.length, (i) {
              final entry = entries[i];
              final shortLabel = _shortDayLabel(
                  entry.day.trim().toLowerCase(), l10n);
              final hasLunch = entry.lunchFrom != null &&
                  entry.lunchTo != null &&
                  entry.lunchFrom!.isNotEmpty &&
                  entry.lunchTo!.isNotEmpty;
              return Column(
                children: [
                  _buildScheduleReadRow(
                    leading: Text(
                      shortLabel,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                    from: entry.from,
                    to: entry.to,
                  ),
                  if (hasLunch)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _buildScheduleReadRow(
                        leading: const Icon(
                          Icons.free_breakfast_outlined,
                          size: 14,
                          color: Color(0xFFB07A30),
                        ),
                        from: entry.lunchFrom!,
                        to: entry.lunchTo!,
                      ),
                    ),
                  if (i < entries.length - 1)
                    const Divider(
                        height: 10, thickness: 1, color: Color(0xFFE3EDF7)),
                ],
              );
            }),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              l10n.servicesScheduleNotSpecified,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                color: const Color(0xFF7A8EA4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static const _kWeekdayCodes = [
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'
  ];

  Widget _buildScheduleReadRow({
    required Widget leading,
    required String from,
    required String to,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 38, child: Center(child: leading)),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFE3EDF7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD5DCE6)),
              ),
              child: Text(
                from,
                textAlign: TextAlign.center,
                style: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text('—',
              style: AdaptiveFonts.soraLike(
                  fontSize: 13, color: const Color(0xFF7A8EA4))),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFE3EDF7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD5DCE6)),
              ),
              child: Text(
                to,
                textAlign: TextAlign.center,
                style: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E3552),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _shortDayLabel(String dayCode, AppLocalizations l10n) {
    switch (dayCode) {
      case 'monday': return l10n.servicesWeekdayMondayShort;
      case 'tuesday': return l10n.servicesWeekdayTuesdayShort;
      case 'wednesday': return l10n.servicesWeekdayWednesdayShort;
      case 'thursday': return l10n.servicesWeekdayThursdayShort;
      case 'friday': return l10n.servicesWeekdayFridayShort;
      case 'saturday': return l10n.servicesWeekdaySaturdayShort;
      case 'sunday': return l10n.servicesWeekdaySundayShort;
      default: return dayCode.substring(0, 2).toUpperCase();
    }
  }

  Widget _buildPublicationRow(Service service) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.servicePubDateLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Text(
            _formatPublicationDate(service),
            style: AdaptiveFonts.soraLike(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E3552),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _commentInteractions() {
    return _interactions.where((item) => _mapInteractionType(item) == 'comment').toList(growable: false);
  }

  String _mapInteractionType(Map<String, dynamic> item) {
    final raw = ((item['interactionType'] ?? '').toString()).trim().toLowerCase();
    if (raw == 'offer' || raw == 'proposal') return 'offer';
    if (raw == 'request' || raw == 'response') return 'request';
    if (raw == 'question' || raw == 'comment') return 'comment';
    return 'unknown';
  }

  void _recomputeInteractionsCache() {
    var comments = 0;
    var offers = 0;
    var requests = 0;

    for (final item in _interactions) {
      switch (_mapInteractionType(item)) {
        case 'comment':
          break;
        case 'offer':
          offers++;
          break;
        case 'request':
          requests++;
          break;
        default:
          break;
      }
    }

    _commentsCount = comments;
    _offersCount = offers;
    _requestsCount = requests;
    _visibleInteractions = _filteredInteractions();
  }

  List<Map<String, dynamic>> _filteredInteractions() {
    if (!widget.service.isMine || !_showAllInteractionsForOwner) {
      return _commentInteractions();
    }

    switch (_selectedInteractionsFilter) {
      case _ServiceInteractionsFilter.all:
        return _interactions;
      case _ServiceInteractionsFilter.comment:
        return _interactions
            .where((item) => _mapInteractionType(item) == 'comment')
            .toList(growable: false);
      case _ServiceInteractionsFilter.offer:
        return _interactions
            .where((item) => _mapInteractionType(item) == 'offer')
            .toList(growable: false);
      case _ServiceInteractionsFilter.request:
        return _interactions
            .where((item) => _mapInteractionType(item) == 'request')
            .toList(growable: false);
    }
  }

  Widget _buildInteractionsFilterRow() {
    final allCount = _interactions.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInteractionsFilterChip(
          _ServiceInteractionsFilter.all,
          AppLocalizations.of(context)!.jobsFilterAll(_interactions.length),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildInteractionsFilterChip(
              _ServiceInteractionsFilter.comment,
              AppLocalizations.of(context)!.jobsFilterComments(_commentsCount),
            ),
            _buildInteractionsFilterChip(
              _ServiceInteractionsFilter.offer,
              AppLocalizations.of(context)!.serviceFilterOffers(_offersCount),
            ),
            _buildInteractionsFilterChip(
              _ServiceInteractionsFilter.request,
              AppLocalizations.of(context)!.serviceFilterRequests(_requestsCount),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInteractionsFilterChip(
    _ServiceInteractionsFilter filter,
    String label,
  ) {
    final isSelected = _selectedInteractionsFilter == filter;
    return ChoiceChip(
      label: Text(
        label,
        style: AdaptiveFonts.soraLike(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isSelected ? Colors.white : const Color(0xFF2E6DA4),
        ),
      ),
      selected: isSelected,
      onSelected: (_) {
        if (isSelected) {
          return;
        }
        setState(() {
          _selectedInteractionsFilter = filter;
          _visibleInteractions = _filteredInteractions();
        });
      },
      selectedColor: const Color(0xFF2E6DA4),
      backgroundColor: Colors.white,
      showCheckmark: false,
      side: const BorderSide(color: Color(0xFF2E6DA4)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -1, vertical: -2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    );
  }

  Future<void> _loadInteractions({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isInteractionsLoading = true;
        _interactionsError = null;
      });
    }

    try {
      final items = await getIt<GetServiceInteractionsUseCase>()(widget.service.id)
          .then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
      if (!mounted) return;
      setState(() {
        _interactions = items;
        _recomputeInteractionsCache();
        _isInteractionsLoading = false;
        _interactionsError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _interactionsError = error.toString();
        _visibleInteractions = _filteredInteractions();
        _isInteractionsLoading = false;
      });
    }
  }

  Future<void> _sendTopLevelServiceComment(Service service, String message) async {
    try {
      final currentLocation = _currentUserLocation();
      await getIt<ApplyForServiceUseCase>()(ApplyForServiceParams(
        serviceId: service.id,
        interactionType: 'comment',
        message: message,
        latitude: currentLocation?.latitude,
        longitude: currentLocation?.longitude,
      ));
      await _loadInteractions(silent: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.serviceFailedSendComment(error.toString()))),
      );
      rethrow;
    }
  }

  Future<void> _sendServiceReply(
    String interactionId,
    String message, {
    String? parentReplyId,
  }) async {
    try {
      await getIt<ReplyToServiceInteractionUseCase>()(
        ReplyToServiceInteractionParams(
          interactionId: interactionId,
          message: message,
          parentReplyId: parentReplyId,
        ),
      );
      await _loadInteractions(silent: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.serviceFailedSendComment(error.toString()))),
      );
      rethrow;
    }
  }

  Future<void> _decideInteraction(String interactionId, {required bool accept}) async {
    setState(() {
      _isSubmittingInteraction = true;
    });

    try {
      String? dealId;
      if (accept) {
        dealId = await getIt<AcceptServiceInteractionUseCase>()(interactionId).then((r) => r.fold((_) => null, (v) => v));
        if (dealId != null && dealId.trim().isNotEmpty) {
          await _persistServiceDealHistory(dealId, status: 'created');
        }
      } else {
        await getIt<DeclineServiceInteractionUseCase>()(DeclineServiceInteractionParams(interactionId: interactionId));
      }
      await _loadInteractions();

      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept ? l10n.serviceContractorConfirmed : l10n.serviceProposalRejected,
          ),
        ),
      );

      if (accept && dealId != null && dealId.trim().isNotEmpty) {
        await _showServiceDealActions(dealId);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept
                ? AppLocalizations.of(context)!.serviceFailedConfirmInteraction(error.toString())
                : AppLocalizations.of(context)!.serviceFailedRejectInteraction(error.toString()),
          ),
        ),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _isSubmittingInteraction = false;
      });
    }
  }

  Future<void> _persistServiceDealHistory(
    String dealId, {
    required String status,
    int? rating,
    String? reviewComment,
  }) async {
    final parsedDealId = int.tryParse(dealId);
    if (parsedDealId == null || parsedDealId <= 0) {
      return;
    }

    await _dealHistoryStore.upsertEntry(
      DealHistoryEntry(
        dealType: 'service',
        dealId: parsedDealId,
        jobId: null,
        status: status,
        currentUserRole: 'provider',
        rating: rating,
        reviewComment: (reviewComment ?? '').trim(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> _showServiceDealActions(String dealId) async {
    final l10n = AppLocalizations.of(context)!;
    Future<void> runAction({
      required Future<void> Function() action,
      required String successMessage,
      required String status,
      int? rating,
      String? reviewComment,
    }) async {
      try {
        await action();
        await _persistServiceDealHistory(
          dealId,
          status: status,
          rating: rating,
          reviewComment: reviewComment,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.serviceDealActionFailed(error.toString()))),
        );
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.serviceDealActionsTitle,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                FilledButton.tonal(
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    await runAction(
                      action: () async => getIt<StartServiceDealUseCase>()(dealId).then((r) => r.fold((f) => throw f, (_) {})),
                      successMessage: l10n.serviceDealStarted,
                      status: 'in_progress',
                    );
                  },
                  child: Text(l10n.serviceDealStart),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    await runAction(
                      action: () async => getIt<ConfirmServiceDealCompletionUseCase>()(dealId).then((r) => r.fold((f) => throw f, (_) {})),
                      successMessage: l10n.serviceDealCompletionConfirmed,
                      status: 'one_side_confirmed',
                    );
                  },
                  child: Text(l10n.serviceDealConfirmCompletion),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () async {
                    final reasonController = TextEditingController();
                    final reason = await showDialog<String>(
                      context: context,
                      builder: (dialogContext) {
                        return AlertDialog(
                          title: Text(l10n.serviceDealCancel),
                          content: TextField(
                            controller: reasonController,
                            maxLines: 3,
                            decoration: InputDecoration(
                              hintText: l10n.commonReason,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(dialogContext).pop(),
                              child: Text(l10n.commonClose),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(dialogContext)
                                  .pop(reasonController.text.trim()),
                              child: Text(l10n.commonSubmit),
                            ),
                          ],
                        );
                      },
                    );

                    if (reason == null || reason.isEmpty) {
                      return;
                    }

                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }

                    await runAction(
                      action: () async => getIt<CancelServiceDealUseCase>()(CancelServiceDealParams(dealId: dealId, reason: reason)).then((r) => r.fold((f) => throw f, (_) {})),
                      successMessage: l10n.serviceDealCancelled,
                      status: 'cancelled',
                    );
                  },
                  child: Text(l10n.serviceDealCancel),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () async {
                    final reasonController = TextEditingController();
                    final reason = await showDialog<String>(
                      context: context,
                      builder: (dialogContext) {
                        return AlertDialog(
                          title: Text(l10n.serviceDealOpenConflict),
                          content: TextField(
                            controller: reasonController,
                            maxLines: 3,
                            decoration: InputDecoration(
                              hintText: l10n.serviceDealConflictReasonHint,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(dialogContext).pop(),
                              child: Text(l10n.commonClose),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(dialogContext)
                                  .pop(reasonController.text.trim()),
                              child: Text(l10n.commonSubmit),
                            ),
                          ],
                        );
                      },
                    );

                    if (reason == null || reason.isEmpty) {
                      return;
                    }

                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }

                    await runAction(
                      action: () async => getIt<OpenServiceDealConflictUseCase>()(OpenServiceDealConflictParams(dealId: dealId, reason: reason)).then((r) => r.fold((f) => throw f, (_) {})),
                      successMessage: l10n.serviceDealConflictOpened,
                      status: 'conflict',
                    );
                  },
                  child: Text(l10n.serviceDealOpenConflict),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () async {
                    final ratingController = TextEditingController();
                    final commentController = TextEditingController();

                    final reviewData = await showDialog<(int, String)?>(
                      context: context,
                      builder: (dialogContext) {
                        return AlertDialog(
                          title: Text(l10n.serviceDealLeaveReview),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextField(
                                controller: ratingController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  hintText: l10n.serviceDealRatingHint,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: commentController,
                                maxLines: 3,
                                decoration: InputDecoration(
                                  hintText: l10n.commonCommentHint,
                                ),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(dialogContext).pop(),
                              child: Text(l10n.commonClose),
                            ),
                            FilledButton(
                              onPressed: () {
                                final rating = int.tryParse(
                                  ratingController.text.trim(),
                                );
                                if (rating == null || rating < 1 || rating > 5) {
                                  return;
                                }
                                Navigator.of(dialogContext)
                                    .pop((rating, commentController.text.trim()));
                              },
                              child: Text(l10n.commonSubmit),
                            ),
                          ],
                        );
                      },
                    );

                    if (reviewData == null) {
                      return;
                    }

                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }

                    final (rating, comment) = reviewData;
                    await runAction(
                      action: () async => getIt<CreateServiceDealReviewUseCase>()(CreateServiceDealReviewParams(
                        dealId: dealId,
                        rating: rating,
                        body: comment,
                      )).then((r) => r.fold((f) => throw f, (_) {})),
                      successMessage: l10n.serviceDealReviewSubmitted,
                      status: 'reviewed',
                      rating: rating,
                      reviewComment: comment,
                    );
                  },
                  child: Text(l10n.serviceDealLeaveReview),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _interactionStatusLabel(String status, AppLocalizations l10n) {
    return switch (status) {
      'PENDING' => l10n.jobsStatusPending,
      'REPLIED' => l10n.jobsStatusReplied,
      'CONFIRMED' => l10n.jobsStatusConfirmed,
      'REJECTED' => l10n.jobsStatusRejected,
      'DECLINED' => l10n.serviceInteractionStatusDeclined,
      'CANCELLED' => l10n.serviceInteractionStatusCancelled,
      _ => status,
    };
  }

  Color _interactionStatusBadgeColor(String status) {
    final normalized = status.trim().toUpperCase();
    if (normalized == 'CONFIRMED' || normalized == 'ACCEPTED' || normalized == 'HIRED') {
      return const Color(0xFF43B86D);
    }
    if (normalized == 'REJECTED' || normalized == 'DECLINED' || normalized == 'CANCELLED') {
      return const Color(0xFFE74C3C);
    }
    return const Color(0xFF7A838D);
  }

  String _formatInteractionDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    final date = parsed ?? DateTime.now();
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    final hh = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    return '$mm.$dd.$yyyy $hh:$min';
  }

  Future<void> _showProposeSheet(Service service) async {
    final formKey = GlobalKey<FormState>();
    var messageText = '';
    var priceText = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD0D9E2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLocalizations.of(context)!.jobsMakePriceOfferSheetTitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context)!.jobsPriceOfferSheetSubtitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF667A8F),
                    ),
                  ),
                  if (service.price > 0) ...[const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF0F6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFB0C4D8),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.sell_outlined,
                          size: 15,
                          color: Color(0xFF4A6580),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppLocalizations.of(context)!.marketAuthorPriceLabel(
                            service.isNegotiable
                                ? 'Договорная'
                                : service.price.toCurrency(context, from: service.currency, listen: false),
                          ),
                          style: AdaptiveFonts.soraLike(
                            fontSize: 14,
                            color: const Color(0xFF3D5A73),
                          ),
                        ),
                      ],
                    ),
                  )],
                  const SizedBox(height: 12),
                  TextFormField(
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (value) => priceText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context)!.jobsYourPriceHint,
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 16,
                        color: const Color(0xFF7A8EA4),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                      ),
                    ),
                    validator: (value) {
                      final raw = (value ?? priceText).trim();
                      if (raw.isEmpty) return AppLocalizations.of(context)!.jobsErrorEnterPrice;
                      final parsed = double.tryParse(raw.replaceAll(',', '.'));
                      if (parsed == null || parsed <= 0) {
                        return AppLocalizations.of(context)!.commonErrorInvalidAmount;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    maxLines: 3,
                    onChanged: (value) => messageText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context)!.serviceYourMessageHint,
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 16,
                        color: const Color(0xFF7A8EA4),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final parsedPrice = double.tryParse(
                          priceText.trim().replaceAll(',', '.'),
                        );
                        if (parsedPrice == null || parsedPrice <= 0) {
                          return;
                        }

                        try {
                          final authState = context.read<AuthBloc>().state;
                          final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';

                          final currentLocation = _currentUserLocation();
                          final interactionId = await getIt<ApplyForServiceUseCase>()(
                            ApplyForServiceParams(
                              serviceId: service.id,
                              interactionType: 'offer',
                              message: messageText,
                              expectedPrice: parsedPrice,
                              latitude: currentLocation?.latitude,
                              longitude: currentLocation?.longitude,
                            ),
                          ).then((r) => r.fold((f) => throw f, (v) => v));
                          await _sendInteractionSystemMessageForService(
                            service: service,
                            interactionType: 'offer',
                            interactionId: interactionId,
                            offeredPriceLabel: parsedPrice != null && parsedPrice > 0
                                ? parsedPrice.toCurrency(context, from: userCurrency, listen: false)
                                : null,
                          );
                        } catch (error) {
                          if (!mounted) return;
                          if (_isDuplicateProposalError(error.toString())) {
                            _showDuplicateProposalDialog(context, error.toString());
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppLocalizations.of(context)!.serviceFailedSendOffer(error.toString())),
                              ),
                            );
                          }
                          return;
                        }

                        if (!mounted) return;
                        if (!sheetContext.mounted) return;
                        Navigator.of(sheetContext).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(AppLocalizations.of(context)!.serviceOfferSent)),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E6DA4),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        AppLocalizations.of(context)!.jobsSendOffer,
                        style: AdaptiveFonts.soraLike(fontSize: 18),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showResponseSheet(Service service) async {
    final formKey = GlobalKey<FormState>();
    var messageText = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD0D9E2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLocalizations.of(context)!.serviceRequestDealSheetTitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context)!.serviceRequestDealSheetSubtitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF667A8F),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    maxLines: 4,
                    onChanged: (value) => messageText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context)!.serviceYourMessageHint,
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 16,
                        color: const Color(0xFF7A8EA4),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;

                        try {
                          final currentLocation = _currentUserLocation();
                          final interactionId = await getIt<ApplyForServiceUseCase>()(
                            ApplyForServiceParams(
                              serviceId: service.id,
                              interactionType: 'request',
                              message: messageText,
                              latitude: currentLocation?.latitude,
                              longitude: currentLocation?.longitude,
                            ),
                          ).then((r) => r.fold((f) => throw f, (v) => v));
                          await _sendInteractionSystemMessageForService(
                            service: service,
                            interactionType: 'request',
                            interactionId: interactionId,
                          );
                        } catch (error) {
                          if (!mounted) return;
                          if (_isDuplicateProposalError(error.toString())) {
                            _showDuplicateProposalDialog(context, error.toString());
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppLocalizations.of(context)!.serviceFailedSendRequest(error.toString())),
                              ),
                            );
                          }
                          return;
                        }

                        if (!mounted) return;
                        if (!sheetContext.mounted) return;
                        Navigator.of(sheetContext).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(AppLocalizations.of(context)!.serviceRequestSent)),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E6DA4),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        AppLocalizations.of(context)!.serviceSendRequest,
                        style: AdaptiveFonts.soraLike(fontSize: 18),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStickyBottomActions(Service service) {
    if (service.isMine) {
      return const SizedBox.shrink();
    }

    final hasPhone = service.contactPhoneMode != 'none' &&
        (service.resolvedPhoneNumber ?? '').trim().isNotEmpty;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Align(
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (hasPhone) ...[
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final url = Uri.parse('tel:${service.resolvedPhoneNumber!.trim()}');
                      if (await canLaunchUrl(url)) {
                        await launchUrl(url);
                      }
                    },
                    icon: const Icon(Icons.phone_rounded, size: 20, color: Color(0xFF2E6DA4)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF2E6DA4),
                      side: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        AppLocalizations.of(context)!.commonCall,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 1,
              child: FractionallySizedBox(
                alignment: Alignment.centerRight,
                widthFactor: hasPhone ? 1.0 : 0.5,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => _showActionsSheet(service),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E6DA4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        AppLocalizations.of(context)!.jobsActionsTitle,
                        maxLines: 1,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _ensureAuthenticated() {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      return true;
    }

    context.go(RouteNames.login);
    return false;
  }

  Future<void> _sendInteractionSystemMessageForService({
    required Service service,
    required String interactionType,
    String? interactionId,
    String? offeredPriceLabel,
  }) async {
    final ownerId = service.ownerId?.trim();
    if (ownerId == null || ownerId.isEmpty) {
      return;
    }

    final result = await getIt<CreateConversationUseCase>()(
      CreateConversationParams(participantId: ownerId),
    );
    result.fold(
      (_) async {},
      (conversation) async {
        final priceLabel = (service.price == 0 || service.isNegotiable)
            ? 'Договорная'
            : service.price.toCurrency(context, from: service.currency, listen: false);
        final aiBadgeLabel = (service.aiBadge ?? '').trim().isNotEmpty
            ? service.aiBadge!.trim()
            : (((service.categoryName ?? '').trim().isNotEmpty)
                  ? service.categoryName!.trim()
                  : null);

        await _sendInteractionSystemMessageToConversation(
          conversationId: conversation.id,
          interactionType: interactionType,
          interactionId: interactionId,
          listingSource: 'service',
          listingId: service.id,
          listingTitle: service.title,
          counterpartName: service.ownerName,
          priceLabel: priceLabel,
          offeredPriceLabel: offeredPriceLabel,
          location: service.location,
          aiBadge: aiBadgeLabel,
          imageUrl: service.images.isEmpty ? null : service.images.first,
        );
      },
    );
  }

  Future<void> _sendInteractionSystemMessageToConversation({
    required String conversationId,
    required String interactionType,
    String? interactionId,
    required String listingSource,
    required String listingId,
    required String listingTitle,
    required String counterpartName,
    String? priceLabel,
    String? offeredPriceLabel,
    String? location,
    String? aiBadge,
    String? imageUrl,
  }) async {
    final normalizedConversationId = conversationId.trim();
    if (normalizedConversationId.isEmpty) {
      return;
    }

    final payload = <String, dynamic>{
      'kind': 'listing_interaction_event',
      'action': interactionType,
      'source': listingSource,
      if (interactionId != null && interactionId.trim().isNotEmpty)
        'interaction_id': interactionId.trim(),
      'listing_id': listingId,
      if (offeredPriceLabel != null && offeredPriceLabel.trim().isNotEmpty)
        'offered_price_label': offeredPriceLabel.trim(),
      'message': _buildInteractionSystemText(
        interactionType: interactionType,
        listingTitle: listingTitle,
        counterpartName: counterpartName,
      ),
      'created_at': DateTime.now().toIso8601String(),
      'listing': <String, dynamic>{
        'source': listingSource,
        'listing_id': listingId,
        'title': listingTitle,
        'price_label': priceLabel,
        'location': location,
        'ai_badge': aiBadge,
        'image_url': imageUrl,
      },
    };

    final authState = context.read<AuthBloc>().state;
    final senderId = authState is AuthAuthenticated
        ? authState.user.id.toString()
        : null;

    await getIt<ChatRepository>().sendMessage(
      conversationId: normalizedConversationId,
      text: jsonEncode(payload),
      type: 'system',
      senderId: senderId,
    );
  }

  String _buildInteractionSystemText({
    required String interactionType,
    required String listingTitle,
    required String counterpartName,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final normalized = interactionType.trim().toLowerCase();
    final title = listingTitle.trim().isEmpty ? l10n.commonInteraction : listingTitle.trim();
    final actor = counterpartName.trim().isEmpty ? l10n.commonAuthor : counterpartName.trim();

    switch (normalized) {
      case 'private_message':
        return l10n.chatMsgStartedPrivate(actor, title);
      case 'proposal':
      case 'offer':
        return l10n.chatMsgPriceOffer(actor, title, '');
      case 'response':
      case 'request':
        return l10n.chatMsgDealRequest(actor, title, '');
      default:
        return l10n.chatMsgInteractionUpdate(actor, title);
    }
  }

  Future<void> _openPrivateMessage(Service service) async {
    final ownerId = service.ownerId?.trim();
    if (ownerId == null || ownerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.serviceUnableResolveAuthor)),
      );
      return;
    }

    final priceLabel = (service.price == 0 || service.isNegotiable)
        ? 'Договорная'
        : service.price.toCurrency(context, from: service.currency, listen: false);
    final aiBadgeLabel = (service.aiBadge ?? '').trim().isNotEmpty
        ? service.aiBadge!.trim()
        : (((service.categoryName ?? '').trim().isNotEmpty)
              ? service.categoryName!.trim()
              : null);
    final imageUrl =
        service.images.isEmpty ? null : service.images.first;
    final ownerName =
        service.ownerName.isEmpty ? AppLocalizations.of(context)!.commonUser : service.ownerName;
    final subtitleParts = <String>[
      if (priceLabel != null) priceLabel,
      if ((service.location ?? '').trim().isNotEmpty) service.location!.trim(),
    ];
    final subtitle = subtitleParts.isEmpty ? null : subtitleParts.join(' • ');

    final controller = TextEditingController();
    String? targetConversationId;
    var isSending = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final l10n = AppLocalizations.of(ctx)!;
            return SafeArea(
              top: false,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  10,
                  16,
                  MediaQuery.of(sheetContext).viewInsets.bottom + 16,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD0D9E2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.marketPrivateMessage,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 22,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFD6E0EA)),
                      ),
                      child: Row(
                        children: [
                          if (imageUrl != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                imageUrl,
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAF0F6),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.handyman_outlined,
                                    size: 20,
                                    color: Color(0xFF7A9EB8),
                                  ),
                                ),
                              ),
                            )
                          else
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF0F6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.handyman_outlined,
                                size: 20,
                                color: Color(0xFF7A9EB8),
                              ),
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  service.title,
                                  style: AdaptiveFonts.soraLike(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E3552),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (subtitle != null)
                                  Text(
                                    subtitle,
                                    style: AdaptiveFonts.soraLike(
                                      fontSize: 11,
                                      color: const Color(0xFF5E748C),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      maxLines: 4,
                      minLines: 2,
                      autofocus: true,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 17,
                        color: const Color(0xFF2A3F57),
                      ),
                      decoration: InputDecoration(
                        hintText: l10n.marketWriteMessage,
                        hintStyle: AdaptiveFonts.soraLike(
                          fontSize: 16,
                          color: const Color(0xFF7A8EA4),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFD6E0EA)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFD6E0EA)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFF2E6DA4)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isSending
                            ? null
                            : () async {
                                final text = controller.text.trim();
                                if (text.isEmpty) return;
                                final nav = Navigator.of(sheetContext);
                                setSheetState(() => isSending = true);
                                try {
                                  final convResult =
                                      await getIt<CreateConversationUseCase>()(
                                    CreateConversationParams(
                                        participantId: ownerId),
                                  );
                                  await convResult.fold(
                                    (_) async {
                                      setSheetState(() => isSending = false);
                                    },
                                    (conversation) async {
                                      final listingJson = jsonEncode({
                                        'kind': 'listing_card',
                                        'source': 'service',
                                        'listing_id': service.id,
                                        'title': service.title,
                                        'price_label': priceLabel,
                                        'location': service.location,
                                        'ai_badge': aiBadgeLabel,
                                        'image_url': imageUrl,
                                      });
                                      await getIt<ChatRepository>().sendMessage(
                                        conversationId: conversation.id,
                                        text:
                                            '[[listing_card]]$listingJson\n$text',
                                        type: 'text',
                                      );
                                      targetConversationId = conversation.id;
                                      nav.pop();
                                    },
                                  );
                                } catch (_) {
                                  setSheetState(() => isSending = false);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2E6DA4),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        child: isSending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                l10n.marketSendMessage,
                                style: AdaptiveFonts.soraLike(fontSize: 18),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (targetConversationId != null && mounted) {
      await ChatNavigationGuard.pushChat(
        context,
        conversationId: targetConversationId!,
        title: ownerName,
      );
    }
  }

  Future<void> _showPublicCommentSheet(Service service) async {
    final formKey = GlobalKey<FormState>();
    var messageText = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD0D9E2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLocalizations.of(context)!.jobsLeavePublicComment,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context)!.jobsVisibleForEveryone,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF667A8F),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    maxLines: 4,
                    onChanged: (value) => messageText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context)!.jobsYourCommentHint,
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 16,
                        color: const Color(0xFF7A8EA4),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFD6E0EA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF2E6DA4)),
                      ),
                    ),
                    validator: (value) {
                      if ((value ?? '').trim().isEmpty) {
                        return AppLocalizations.of(context)!.jobsErrorCommentRequired;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;

                        try {
                          final currentLocation = _currentUserLocation();
                          await getIt<ApplyForServiceUseCase>()(ApplyForServiceParams(
                            serviceId: service.id,
                            interactionType: 'comment',
                            message: messageText.trim(),
                            latitude: currentLocation?.latitude,
                            longitude: currentLocation?.longitude,
                          ));
                        } catch (error) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(AppLocalizations.of(context)!.serviceFailedPostComment(error.toString())),
                            ),
                          );
                          return;
                        }

                        if (!mounted) return;
                        Navigator.of(sheetContext).pop();
                        if (widget.service.isMine) {
                          await _loadInteractions();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E6DA4),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        AppLocalizations.of(context)!.jobsPostComment,
                        style: AdaptiveFonts.soraLike(fontSize: 18),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showActionsSheet(Service service) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        Widget actionTile({
          required IconData icon,
          required String title,
          required String subtitle,
          required VoidCallback onTap,
          bool emphasized = false,
        }) {
          final tileColor = emphasized
              ? const Color(0xFF2E6DA4)
              : const Color(0xFFEAF0F6);
          final titleColor = emphasized
              ? Colors.white
              : const Color(0xFF1E3552);
          final subtitleColor = emphasized
              ? const Color(0xFFE4EDF7)
              : const Color(0xFF5E748C);

          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: tileColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: emphasized
                            ? const Color(0x33FFFFFF)
                            : const Color(0xFFD7E4F0),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 18, color: titleColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 18,
                              fontWeight: FontWeight.w400,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: titleColor,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F9FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD0D9E2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  AppLocalizations.of(context)!.jobsActionsTitle,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 24,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF1E3552),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context)!.serviceContactProvider,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF667A8F),
                  ),
                ),
                const SizedBox(height: 14),
                actionTile(
                  icon: Icons.mail_outline_rounded,
                  title: AppLocalizations.of(context)!.jobsSendPrivateMessage,
                  subtitle: AppLocalizations.of(context)!.jobsPrivateMessageSubtitle,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated()) return;
                    await _openPrivateMessage(service);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.forum_outlined,
                  title: AppLocalizations.of(context)!.jobsLeavePublicComment,
                  subtitle: AppLocalizations.of(context)!.jobsVisibleForEveryone,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated()) return;
                    await _showPublicCommentSheet(service);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.sell_outlined,
                  title: AppLocalizations.of(context)!.jobsMakePriceOfferTitle,
                  subtitle: AppLocalizations.of(context)!.jobsPriceOfferSubtitle,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated()) return;
                    await _showProposeSheet(service);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.handshake_outlined,
                  title: AppLocalizations.of(context)!.serviceRequestDealTileTitle,
                  subtitle: AppLocalizations.of(context)!.jobsRequestDealTileSubtitle,
                  emphasized: true,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated()) return;
                    await _showResponseSheet(service);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStickyBackButton(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _handleBackNavigation,
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: Color(0xFF1E3552),
          ),
        ),
      ),
    );
  }

  String _compactLocation(String raw) {
    final parts = raw
        .split(RegExp(r'[,;]'))
        .map(_normalizeLocationToken)
        .where((e) => e.isNotEmpty)
        .where((e) => !_isNoiseLocationToken(e))
        .toList();

    final uniqueParts = <String>[];
    for (final part in parts) {
      if (!uniqueParts.contains(part)) {
        uniqueParts.add(part);
      }
    }

    if (uniqueParts.length >= 2) {
      return '${uniqueParts[0]}, ${uniqueParts[1]}';
    }
    if (uniqueParts.length == 1) return uniqueParts.first;

    final fallback = _normalizeLocationToken(raw);
    if (fallback.isNotEmpty && !_isNoiseLocationToken(fallback)) {
      return fallback;
    }

    return '';
  }

  String _normalizeLocationToken(String token) {
    var value = token.trim();
    if (value.isEmpty) return '';

    value = value
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(
          RegExp(r'^\s*[A-Z0-9]{4,10}\+[A-Z0-9]{2,4}\s*', caseSensitive: false),
          '',
        );

    value = value.replaceAll(
      RegExp(r'\b(tuman|tumani)\b', caseSensitive: false),
      'district',
    );

    return value.trim();
  }

  bool _isNoiseLocationToken(String token) {
    final value = token.trim();
    if (value.isEmpty) return true;

    if (RegExp(
      r'^[A-Z0-9]{4,10}\+[A-Z0-9]{2,4}$',
      caseSensitive: false,
    ).hasMatch(value)) {
      return true;
    }

    if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(value)) {
      return true;
    }

    return false;
  }



  String _formatPublicationDate(Service service) {
    final parsedId = int.tryParse(service.id);
    final source = parsedId != null
        ? DateTime.fromMillisecondsSinceEpoch(parsedId)
        : DateTime.now();
    final mm = source.month.toString().padLeft(2, '0');
    final dd = source.day.toString().padLeft(2, '0');
    final yyyy = source.year.toString();
    final hh = source.hour.toString().padLeft(2, '0');
    final min = source.minute.toString().padLeft(2, '0');
    return '$mm.$dd.$yyyy $hh:$min';
  }

  Location? _currentUserLocation() {
    try {
      return getIt<LocationService>().currentLocation;
    } catch (_) {
      return LocationService.instance.currentLocation;
    }
  }

  MapRegion _selectedMapRegion() {
    try {
      return getIt<LocationService>().region;
    } catch (_) {
      return LocationService.instance.region;
    }
  }

  String _distanceEtaLabel(
    double? distanceKm,
    int? etaMin, {
    _RouteData? routeData,
  }) {
    final distanceText = routeData?.routeDistanceText;
    final etaText = routeData?.etaWithTrafficText;
    if (distanceText != null && distanceText.isNotEmpty) {
      if (etaText != null && etaText.isNotEmpty) {
        return '$distanceText ~ $etaText';
      }
      return distanceText;
    }

    if (distanceKm == null || etaMin == null) {
      return AppLocalizations.of(context)!.routeSummaryPlaceholder;
    }

    return AppLocalizations.of(context)!.routeSummary(
      distanceKm.toStringAsFixed(distanceKm < 10 ? 1 : 0),
      etaMin.toString(),
    );
  }

  Widget _buildMapLoadingPlaceholder() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        color: const Color(0xFFF1F5FA),
        alignment: Alignment.center,
        child: const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Set<Marker> _buildGoogleMarkers({
    required _RouteData? routeData,
    required _RoutePoint servicePoint,
  }) {
    final markers = <Marker>{};
    final serviceIcon = _googleServiceMarkerIcon;
    if (serviceIcon != null) {
      markers.add(
        Marker(
          markerId: MarkerId('service-${widget.service.id}'),
          position: LatLng(servicePoint.latitude, servicePoint.longitude),
          infoWindow: const InfoWindow(title: 'Service'),
          icon: serviceIcon,
        ),
      );
    }

    final fallbackUser = _currentUserLocation();
    final user = routeData?.userPoint ??
        (fallbackUser == null
            ? null
            : _RoutePoint(
                latitude: fallbackUser.latitude,
                longitude: fallbackUser.longitude,
              ));
    final userIcon = _googleUserLocationIcon;
    if (user != null && userIcon != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('user-location'),
          position: LatLng(user.latitude, user.longitude),
          infoWindow: const InfoWindow(title: 'You'),
          icon: userIcon,
          anchor: const Offset(0.5, 0.5),
          zIndexInt: 4,
        ),
      );
    }

    return markers;
  }

  Set<Circle> _buildGoogleUserCircles(_RouteData? routeData) {
    final fallbackUser = _currentUserLocation();
    final user = routeData?.userPoint ??
        (fallbackUser == null
            ? null
            : _RoutePoint(
                latitude: fallbackUser.latitude,
                longitude: fallbackUser.longitude,
              ));
    if (user == null) {
      return const <Circle>{};
    }

    return {
      Circle(
        circleId: const CircleId('user-radius'),
        center: LatLng(user.latitude, user.longitude),
        radius: 50,
        fillColor: const Color(0xFF2E6DA4).withValues(alpha: 0.1),
        strokeColor: const Color(0xFF2E6DA4).withValues(alpha: 0.3),
        strokeWidth: 1,
      ),
    };
  }

  Set<Polyline> _buildGooglePolylines(_RouteData? routeData) {
    final routePoints = routeData?.points ?? const <_RoutePoint>[];
    if (routePoints.length < 2) return const <Polyline>{};

    return {
      Polyline(
        polylineId: const PolylineId('service-route'),
        points: routePoints
            .map((point) => LatLng(point.latitude, point.longitude))
            .toList(growable: false),
        width: 5,
        color: const Color(0xFF2E6DA4),
      ),
    };
  }

  Widget _buildTrafficDelayBadge(_RouteData routeData) {
    final delaySeconds = routeData.trafficDelaySeconds;
    final delayRatio = routeData.trafficDelayRatio;

    if (delaySeconds == null || delaySeconds < 60) {
      return const SizedBox.shrink();
    }

    final delayMinutes = (delaySeconds / 60).round();
    final severe = (delayRatio ?? 0) >= 0.25;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: severe
            ? const Color(0xFFFDEBEC).withValues(alpha: 0.96)
            : const Color(0xFFFFF6E8).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: severe ? const Color(0xFFF3C0C4) : const Color(0xFFF0D39B),
        ),
      ),
      child: Text(
        AppLocalizations.of(context)!.servicesTrafficDelay(delayMinutes),
        style: AdaptiveFonts.soraLike(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: severe ? const Color(0xFFB94A53) : const Color(0xFF9A6B1A),
        ),
      ),
    );
  }

  List<yandex.MapObject> _buildYandexObjects({
    required _RouteData? routeData,
    required _RoutePoint servicePoint,
  }) {
    final objects = <yandex.MapObject>[];
    final servicePinScale = _yandexMiniMapPinScaleForBucket(_miniMapPinBucket);

    final routePoints = routeData?.points ?? const <_RoutePoint>[];
    if (routePoints.length >= 2) {
      objects.add(
        yandex.PolylineMapObject(
          mapId: const yandex.MapObjectId('service-route-line'),
          polyline: yandex.Polyline(
            points: routePoints
                .map(
                  (point) => yandex.Point(
                    latitude: point.latitude,
                    longitude: point.longitude,
                  ),
                )
                .toList(growable: false),
          ),
          strokeColor: const Color(0xFF2E6DA4),
          strokeWidth: 4,
        ),
      );
    }

    objects.add(
      yandex.PlacemarkMapObject(
        mapId: yandex.MapObjectId('service-${widget.service.id}'),
        point: yandex.Point(
          latitude: servicePoint.latitude,
          longitude: servicePoint.longitude,
        ),
        icon: _yandexServicePinBytes == null
            ? null
            : yandex.PlacemarkIcon.single(
                yandex.PlacemarkIconStyle(
                  image: yandex.BitmapDescriptor.fromBytes(_yandexServicePinBytes!),
                  anchor: const Offset(0.5, 0.88),
                  scale: servicePinScale,
                ),
              ),
      ),
    );

    final fallbackUser = _currentUserLocation();
    final user = routeData?.userPoint ??
        (fallbackUser == null
            ? null
            : _RoutePoint(
                latitude: fallbackUser.latitude,
                longitude: fallbackUser.longitude,
              ));
    if (user != null) {
      objects.add(
        yandex.PlacemarkMapObject(
          mapId: const yandex.MapObjectId('service-user-location-dot'),
          point: yandex.Point(
            latitude: user.latitude,
            longitude: user.longitude,
          ),
          zIndex: 4,
          icon: _yandexUserLocationBytes == null
              ? null
              : yandex.PlacemarkIcon.single(
                  yandex.PlacemarkIconStyle(
                    image: yandex.BitmapDescriptor.fromBytes(_yandexUserLocationBytes!),
                    anchor: const Offset(0.5, 0.5),
                    scale: 0.9 / _devicePixelRatio,
                  ),
                ),
        ),
      );
      objects.add(
        yandex.CircleMapObject(
          mapId: const yandex.MapObjectId('service-user-location-circle'),
          circle: yandex.Circle(
            center: yandex.Point(latitude: user.latitude, longitude: user.longitude),
            radius: 50,
          ),
          fillColor: const Color(0xFF2E6DA4).withValues(alpha: 0.1),
          strokeColor: const Color(0xFF2E6DA4).withValues(alpha: 0.3),
          strokeWidth: 1,
        ),
      );
    }

    return objects;
  }

  Future<void> _scheduleYandexFit(
    yandex.YandexMapController controller,
    List<_RoutePoint> points,
  ) async {
    if (!_yandexPluginAvailable) return;

    try {
      await _fitYandexToRoute(controller, points);
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _yandexPluginAvailable = false;
      });
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _yandexPluginAvailable = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _yandexPluginAvailable = false;
      });
    }
  }

  Future<void> _fitGoogleToRoute(
    GoogleMapController controller,
    List<_RoutePoint> points,
  ) async {
    final fitPoints = _optimizeRoutePoints(points, maxPoints: 80);
    if (fitPoints.isEmpty) return;

    if (fitPoints.length == 1) {
      final point = fitPoints.first;
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(point.latitude, point.longitude),
            zoom: 12.9,
          ),
        ),
      );
      return;
    }

    final bounds = _expandedBounds(fitPoints);
    await Future<void>.delayed(const Duration(milliseconds: 220));

    for (final padding in const [124.0, 154.0, 184.0]) {
      try {
        await controller.animateCamera(
          CameraUpdate.newLatLngBounds(
            LatLngBounds(
              southwest: LatLng(bounds.minLat, bounds.minLon),
              northeast: LatLng(bounds.maxLat, bounds.maxLon),
            ),
            padding,
          ),
        );
        return;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 90));
      }
    }

    final center = _center(fitPoints);
    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: center, zoom: _fallbackZoom(fitPoints)),
      ),
    );
  }

  Future<void> _fitYandexToRoute(
    yandex.YandexMapController controller,
    List<_RoutePoint> points,
  ) async {
    final fitPoints = _optimizeRoutePoints(points, maxPoints: 80);
    if (fitPoints.isEmpty) return;

    if (fitPoints.length == 1) {
      final point = fitPoints.first;
      await controller.moveCamera(
        yandex.CameraUpdate.newCameraPosition(
          yandex.CameraPosition(
            target: yandex.Point(
              latitude: point.latitude,
              longitude: point.longitude,
            ),
            zoom: 12.9,
          ),
        ),
      );
      return;
    }

    final bounds = _expandedBounds(fitPoints);
    final yandexBounds = yandex.BoundingBox(
      northEast: yandex.Point(
        latitude: bounds.maxLat,
        longitude: bounds.maxLon,
      ),
      southWest: yandex.Point(
        latitude: bounds.minLat,
        longitude: bounds.minLon,
      ),
    );

    try {
      await controller.moveCamera(
        yandex.CameraUpdate.newGeometry(
          yandex.Geometry.fromBoundingBox(yandexBounds),
        ),
        animation: const yandex.MapAnimation(
          type: yandex.MapAnimationType.smooth,
          duration: 0.45,
        ),
      );
    } catch (_) {
      final polyline = yandex.Polyline(
        points: fitPoints
            .map(
              (point) => yandex.Point(
                latitude: point.latitude,
                longitude: point.longitude,
              ),
            )
            .toList(growable: false),
      );

      await controller.moveCamera(
        yandex.CameraUpdate.newGeometry(yandex.Geometry.fromPolyline(polyline)),
        animation: const yandex.MapAnimation(
          type: yandex.MapAnimationType.smooth,
          duration: 0.45,
        ),
      );
    }
  }

  List<_RoutePoint> _optimizeRoutePoints(
    List<_RoutePoint> input, {
    int maxPoints = 140,
  }) {
    if (input.length <= maxPoints) {
      return input;
    }

    final output = <_RoutePoint>[];
    final step = (input.length - 1) / (maxPoints - 1);

    for (int index = 0; index < maxPoints; index++) {
      final sourceIndex = (index * step).round().clamp(0, input.length - 1);
      final point = input[sourceIndex];
      if (output.isEmpty ||
          output.last.latitude != point.latitude ||
          output.last.longitude != point.longitude) {
        output.add(point);
      }
    }

    if (output.first.latitude != input.first.latitude ||
        output.first.longitude != input.first.longitude) {
      output.insert(0, input.first);
    }
    if (output.last.latitude != input.last.latitude ||
        output.last.longitude != input.last.longitude) {
      output.add(input.last);
    }

    return output;
  }

  _GeoBounds _expandedBounds(List<_RoutePoint> points) {
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLon = points.first.longitude;
    double maxLon = points.first.longitude;

    for (final point in points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLon = math.min(minLon, point.longitude);
      maxLon = math.max(maxLon, point.longitude);
    }

    final latSpan = math.max(maxLat - minLat, 0.0065);
    final lonSpan = math.max(maxLon - minLon, 0.0065);
    final latPad = latSpan * 0.45;
    final lonPad = lonSpan * 0.45;

    return _GeoBounds(
      minLat: (minLat - latPad).clamp(-85.0, 85.0),
      maxLat: (maxLat + latPad).clamp(-85.0, 85.0),
      minLon: (minLon - lonPad).clamp(-179.9, 179.9),
      maxLon: (maxLon + lonPad).clamp(-179.9, 179.9),
    );
  }

  LatLng _center(List<_RoutePoint> points) {
    double lat = 0;
    double lon = 0;
    for (final point in points) {
      lat += point.latitude;
      lon += point.longitude;
    }

    return LatLng(lat / points.length, lon / points.length);
  }

  double _fallbackZoom(List<_RoutePoint> points) {
    if (points.length < 2) return 15;

    final first = points.first;
    final last = points.last;
    final distanceKm = Location(
      latitude: first.latitude,
      longitude: first.longitude,
    ).distanceTo(Location(latitude: last.latitude, longitude: last.longitude));

    if (distanceKm < 0.5) return 13.8;
    if (distanceKm < 1) return 13.2;
    if (distanceKm < 3) return 12.3;
    if (distanceKm < 7) return 11.4;
    if (distanceKm < 15) return 10.6;
    return 9.9;
  }

  Future<_RouteData?> _loadRouteData() async {
    if (widget.service.isMine) {
      return null;
    }

    final user = _currentUserLocation();
    final coordinates = _extractCoordinates(widget.service);
    if (user == null || coordinates == null) {
      return null;
    }

    final from = _RoutePoint(
      latitude: user.latitude,
      longitude: user.longitude,
    );
    final to = _RoutePoint(
      latitude: coordinates.lat,
      longitude: coordinates.lon,
    );

    final region = _selectedMapRegion();
    final cacheKey =
        'service_route_v1_${region.name}_${from.latitude.toStringAsFixed(5)},${from.longitude.toStringAsFixed(5)}_${to.latitude.toStringAsFixed(5)},${to.longitude.toStringAsFixed(5)}';

    final cached = _readRouteCache(cacheKey);
    if (cached != null) {
      return cached;
    }

    if (region == MapRegion.postSoviet) {
      final yandexRoute = await _fetchYandexDrivingRoute(from: from, to: to);
      if (yandexRoute != null) {
        _writeRouteCache(cacheKey, yandexRoute);
        return yandexRoute;
      }
    }

    final osrmRoute = await _fetchOsrmRoute(from: from, to: to);
    if (osrmRoute != null) {
      _writeRouteCache(cacheKey, osrmRoute);
      return osrmRoute;
    }

    final fallbackRoute = _RouteData(points: [from, to], userPoint: from);
    _writeRouteCache(cacheKey, fallbackRoute);
    return fallbackRoute;
  }

  _RouteData? _readRouteCache(String key) {
    if (_routeCache.isEmpty) {
      return null;
    }

    _pruneExpiredRouteCacheEntries();

    final entry = _routeCache.remove(key);
    if (entry == null) {
      return null;
    }

    final isExpired =
        DateTime.now().difference(entry.createdAt) > _routeCacheTtl;
    if (isExpired) {
      return null;
    }

    _routeCache[key] = entry;
    return entry.data;
  }

  void _writeRouteCache(String key, _RouteData data) {
    _pruneExpiredRouteCacheEntries();

    _routeCache.remove(key);
    _routeCache[key] = _RouteCacheEntry(data: data, createdAt: DateTime.now());

    while (_routeCache.length > _routeCacheMaxEntries) {
      final oldestKey = _routeCache.keys.first;
      _routeCache.remove(oldestKey);
    }
  }

  void _pruneExpiredRouteCacheEntries() {
    if (_routeCache.isEmpty) {
      return;
    }

    final now = DateTime.now();
    final expiredKeys = <String>[];
    for (final entry in _routeCache.entries) {
      if (now.difference(entry.value.createdAt) > _routeCacheTtl) {
        expiredKeys.add(entry.key);
      }
    }

    for (final key in expiredKeys) {
      _routeCache.remove(key);
    }
  }

  Future<_RouteData?> _fetchYandexDrivingRoute({
    required _RoutePoint from,
    required _RoutePoint to,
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
          routesCount: 1,
          departureTime: DateTime.now().toUtc(),
        ),
      );

      session = request.$1;
      final result = await request.$2.timeout(const Duration(seconds: 9));
      final routes = result.routes;
      if (routes == null || routes.isEmpty) return null;

      final route = routes.first;
      final points = _optimizeRoutePoints(
        route.geometry.points
            .map(
              (point) => _RoutePoint(
                latitude: point.latitude,
                longitude: point.longitude,
              ),
            )
            .toList(growable: false),
        maxPoints: 240,
      );
      if (points.length < 2) return null;

      final weight = route.metadata.weight;
      final timeValue = weight.time.value;
      final timeWithTrafficValue = weight.timeWithTraffic.value;
      double? delayRatio;
      double? delaySeconds;
      if (timeValue != null && timeWithTrafficValue != null && timeValue > 0) {
        delaySeconds = (timeWithTrafficValue - timeValue).clamp(0.0, 7200.0);
        delayRatio = (delaySeconds / timeValue).clamp(0.0, 2.0);
      }

      return _RouteData(
        points: points,
        userPoint: from,
        routeDistanceText: weight.distance.text,
        etaWithTrafficText: weight.timeWithTraffic.text,
        trafficDelayRatio: delayRatio,
        trafficDelaySeconds: delaySeconds,
      );
    } catch (_) {
      return null;
    } finally {
      if (session != null) {
        try {
          await session.close();
        } catch (_) {}
      }
    }
  }

  Future<_RouteData?> _fetchOsrmRoute({
    required _RoutePoint from,
    required _RoutePoint to,
  }) async {
    try {
      final response =
          await Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 8),
            ),
          ).get(
            'https://router.project-osrm.org/route/v1/driving/${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
            queryParameters: {'overview': 'full', 'geometries': 'geojson'},
          );

      final data = response.data;
      if (data is! Map<String, dynamic>) return null;
      final routes = data['routes'];
      if (routes is! List || routes.isEmpty) return null;
      final route = routes.first;
      if (route is! Map<String, dynamic>) return null;
      final geometry = route['geometry'];
      if (geometry is! Map<String, dynamic>) return null;
      final coordinates = geometry['coordinates'];
      if (coordinates is! List || coordinates.isEmpty) return null;

      final points = <_RoutePoint>[];
      final step = coordinates.length > 520
          ? (coordinates.length / 240).ceil()
          : 1;
      for (int index = 0; index < coordinates.length; index += step) {
        final coordinate = coordinates[index];
        if (coordinate is List && coordinate.length >= 2) {
          final lon = (coordinate[0] as num?)?.toDouble();
          final lat = (coordinate[1] as num?)?.toDouble();
          if (lat != null && lon != null) {
            points.add(_RoutePoint(latitude: lat, longitude: lon));
          }
        }
      }

      if (points.isNotEmpty) {
        final last = coordinates.last;
        if (last is List && last.length >= 2) {
          final lon = (last[0] as num?)?.toDouble();
          final lat = (last[1] as num?)?.toDouble();
          if (lat != null && lon != null) {
            final end = _RoutePoint(latitude: lat, longitude: lon);
            if (points.last.latitude != end.latitude ||
                points.last.longitude != end.longitude) {
              points.add(end);
            }
          }
        }
      }

      if (points.length < 2) return null;

      final distanceMeters = (route['distance'] as num?)?.toDouble();
      final durationSeconds = (route['duration'] as num?)?.toDouble();

      return _RouteData(
        points: points,
        userPoint: from,
        routeDistanceText: _formatRouteDistance(distanceMeters),
        etaWithTrafficText: _formatRouteDuration(durationSeconds),
      );
    } catch (_) {
      return null;
    }
  }

  String? _formatRouteDistance(double? meters) {
    if (meters == null || meters <= 0) {
      return null;
    }
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000;
    if (km < 10) {
      return '${km.toStringAsFixed(1)} km';
    }
    return '${km.round()} km';
  }

  String? _formatRouteDuration(double? seconds) {
    if (seconds == null || seconds <= 0) {
      return null;
    }
    final totalMinutes = (seconds / 60).round();
    if (totalMinutes < 60) {
      return '$totalMinutes min';
    }
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (minutes == 0) {
      return '$hours h';
    }
    return '$hours h $minutes min';
  }

  ({double lat, double lon})? _extractCoordinates(Service service) {
    final directLat = service.latitude;
    final directLon = service.longitude;
    if (directLat != null && directLon != null) {
      if (directLat >= -90 &&
          directLat <= 90 &&
          directLon >= -180 &&
          directLon <= 180) {
        return (lat: directLat, lon: directLon);
      }
    }

    final match = RegExp(
      r'(-?\d{1,2}\.\d+)\s*[,;]\s*(-?\d{1,3}\.\d+)',
    ).firstMatch(service.location);
    if (match == null) return null;

    final lat = double.tryParse(match.group(1)!);
    final lon = double.tryParse(match.group(2)!);
    if (lat == null || lon == null) return null;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;

    return (lat: lat, lon: lon);
  }
}

enum _ServiceInteractionsFilter { all, comment, offer, request }

class _DetailsSliderSection extends StatelessWidget {
  final List<String> images;
  final int currentImage;
  final ValueChanged<int> onPageChanged;
  final PageController controller;

  const _DetailsSliderSection({
    required this.images,
    required this.currentImage,
    required this.onPageChanged,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) {
      return SizedBox(
        height: 260,
        child: Container(
          color: const Color(0xFFE8EDF5),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFDDE8F5),
                  border: Border.all(
                    color: const Color(0xFF2E6DA4).withOpacity(0.25),
                    width: 1.5,
                  ),
                ),
                child: const Icon(Icons.build_outlined,
                    size: 26, color: Color(0xFF2E6DA4)),
              ),
              const SizedBox(height: 10),
              Text(
                AppLocalizations.of(context)!.marketNoPhotos,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF7A8EA4),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 260,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: controller,
            physics: const PageScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            itemCount: images.length,
            onPageChanged: onPageChanged,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () => showFullScreenPhotoViewer(
                  context: context,
                  initialIndex: index,
                  count: images.length,
                  imageBuilder: (ctx, i) => CachedNetworkImage(
                    imageUrl: images[i],
                    fit: BoxFit.contain,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter:
                          ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: CachedNetworkImage(
                        imageUrl: images[index],
                        fit: BoxFit.cover,
                        memCacheWidth: 200,
                        errorWidget: (_, __, ___) =>
                            const ColoredBox(color: Color(0xFFDDE8F5)),
                      ),
                    ),
                    ColoredBox(color: Colors.black.withOpacity(0.18)),
                    CachedNetworkImage(
                      imageUrl: images[index],
                      fit: BoxFit.contain,
                      memCacheWidth: 800,
                      fadeInDuration: Duration.zero,
                      fadeOutDuration: Duration.zero,
                      placeholderFadeInDuration: Duration.zero,
                      placeholder: (_, __) => const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white70),
                        ),
                      ),
                      errorWidget: (_, __, ___) => const Center(
                        child: Icon(Icons.broken_image_outlined,
                            color: Colors.white54, size: 40),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  images.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: index == currentImage ? 10 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index == currentImage
                          ? Colors.white
                          : Colors.white.withOpacity(0.55),
                      border: index == currentImage
                          ? null
                          : Border.all(
                              color: const Color(0xFF2E6DA4),
                              width: 1,
                            ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoutePoint {
  final double latitude;
  final double longitude;

  const _RoutePoint({required this.latitude, required this.longitude});
}

class _RouteData {
  final List<_RoutePoint> points;
  final _RoutePoint? userPoint;
  final String? routeDistanceText;
  final String? etaWithTrafficText;
  final double? trafficDelayRatio;
  final double? trafficDelaySeconds;

  const _RouteData({
    required this.points,
    this.userPoint,
    this.routeDistanceText,
    this.etaWithTrafficText,
    this.trafficDelayRatio,
    this.trafficDelaySeconds,
  });
}

class _GeoBounds {
  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;

  const _GeoBounds({
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
  });
}

class _RouteCacheEntry {
  final _RouteData data;
  final DateTime createdAt;

  const _RouteCacheEntry({required this.data, required this.createdAt});
}


