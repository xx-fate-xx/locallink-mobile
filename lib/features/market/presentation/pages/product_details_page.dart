import 'dart:async';
import 'dart:convert';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:locallink/core/utils/currency_extension.dart';

import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../shared/widgets/listing_author_row.dart';
import '../../../../shared/widgets/listing_text_section.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../chat/domain/usecases/create_conversation_usecase.dart';
import '../../../chat/presentation/navigation/chat_navigation_guard.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/pages/map_page.dart';
import '../../../map/utils/map_marker_generator.dart';
import '../../../profile/data/local/deal_history_store.dart';
import '../../domain/usecases/apply_for_product_usecase.dart';
import '../../domain/usecases/confirm_product_interaction_usecase.dart';
import '../../domain/usecases/reject_product_interaction_usecase.dart';
import '../../domain/usecases/reply_to_product_interaction_usecase.dart';
import '../../../../shared/widgets/comment_thread_section.dart';
import '../../domain/usecases/get_product_interactions_usecase.dart';
import '../../domain/usecases/get_similar_products_usecase.dart';
import '../../domain/usecases/get_products_usecase.dart';
import '../../domain/usecases/start_market_deal_usecase.dart';
import '../../domain/usecases/confirm_market_deal_completion_usecase.dart';
import '../../domain/usecases/cancel_market_deal_usecase.dart';
import '../../domain/usecases/open_market_deal_conflict_usecase.dart';
import '../../domain/usecases/create_market_deal_review_usecase.dart';
import '../../domain/entities/listing_type.dart';
import '../../domain/entities/product.dart';
import '../../domain/usecases/propose_market_deal_quantity_usecase.dart';
import '../../domain/usecases/confirm_market_deal_quantity_proposal_usecase.dart';
import '../../domain/usecases/reject_market_deal_quantity_proposal_usecase.dart';
import '../../domain/topic/market_topic_taxonomy.dart';
import '../bloc/product_details_bloc.dart';
import '../bloc/product_details_event.dart';
import '../bloc/product_details_state.dart';
import '../widgets/product_details/product_ask_question_section.dart';
import '../widgets/product_details/product_interactions_section.dart';
import '../widgets/product_details/product_slider_section.dart';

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
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3CD),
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

class ProductDetailsPage extends StatelessWidget {
  final String productId;

  const ProductDetailsPage({super.key, required this.productId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<ProductDetailsBloc>()..add(LoadProductDetails(productId)),
      child: BlocListener<ProductDetailsBloc, ProductDetailsState>(
        listenWhen: (previous, current) => current is ProductDetailsError,
        listener: (context, state) {
          if (state is ProductDetailsError) {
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
        child: _ProductDetailsView(productId: productId),
      ),
    );
  }
}

class _ProductDetailsView extends StatelessWidget {
  final String productId;

  const _ProductDetailsView({required this.productId});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductDetailsBloc, ProductDetailsState>(
      builder: (context, state) {
        if (state is ProductDetailsInitial || state is ProductDetailsLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (state is ProductDetailsError) {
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
                      onPressed: () => context.read<ProductDetailsBloc>().add(
                        LoadProductDetails(productId),
                      ),
                      child: Text(AppLocalizations.of(context)!.commonRetry),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (state is ProductDetailsLoaded) {
          return _ProductDetailsContent(product: state.product);
        }

        return const SizedBox.shrink();
      },
    );
  }
}

class _ProductDetailsContent extends StatefulWidget {
  final Product product;

  const _ProductDetailsContent({required this.product});

  @override
  State<_ProductDetailsContent> createState() => _ProductDetailsContentState();
}

class _ProductDetailsContentState extends State<_ProductDetailsContent>
  with WidgetsBindingObserver {
  static const double _backSwipeHotZoneLeft = 22;
  static const double _backSwipeHotZoneWidth = 132;
  static const double _backSwipeVelocityThreshold = 320;
  static const double _backSwipeDistanceThreshold = 56;

  static final Map<String, _RouteCacheEntry> _routeCache =
      <String, _RouteCacheEntry>{};
  static const int _routeCacheMaxEntries = 36;
  static const Duration _routeCacheTtl = Duration(minutes: 12);
  static const List<int> _miniMapPinWidths = <int>[24, 32, 42, 52];
  static _YandexPinIcons? _cachedPinIcons;
  static BitmapDescriptor? _cachedGoogleUserMarkerIcon;
  static BitmapDescriptor? _cachedGoogleResponseMarkerIcon;
  static BitmapDescriptor? _cachedGoogleProposalMarkerIcon;
  static BitmapDescriptor? _cachedGoogleQuestionMarkerIcon;

  late final PageController _pageController;
  late Future<_RouteData?> _routeFuture;
  StreamSubscription<AuthState>? _authStateSubscription;
  bool _isOwnerMode = false;
  int _currentImage = 0;
  MapType _miniMapType = MapType.hybrid;
  bool _yandexPluginAvailable = true;
  _YandexPinIcons? _yandexPinIcons;
  BitmapDescriptor? _googleProductMarkerIcon;
  BitmapDescriptor? _googleUserMarkerIcon;
  BitmapDescriptor? _googleResponseMarkerIcon;
  BitmapDescriptor? _googleProposalMarkerIcon;
  BitmapDescriptor? _googleQuestionMarkerIcon;
  bool _mapReadyAfterFirstFrame = false;
  bool _isInteractionsLoading = false;
  String? _interactionsError;
  List<Map<String, dynamic>> _interactions = const [];

  final DealHistoryStore _dealHistoryStore = DealHistoryStore();
  final Map<String, String> _marketDealIdByInteractionId = <String, String>{};
  Timer? _interactionsRefreshTimer;
  DateTime? _lastInteractionsRefreshDispatchAt;
  bool _isBackSwipeCandidate = false;
  double _backSwipeDx = 0;
  bool _isOpeningSimilarProductsMap = false;
  final Map<String, Uint8List> _miniMapAssetCache = <String, Uint8List>{};
  int _miniMapPinBucket = 2;
  double _devicePixelRatio = 1.0;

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    getIt<AppSettingsService>().addListener(_onAppSettingsChanged);
    _pageController = PageController();
    _isOwnerMode = _resolveOwnerFromAuth(widget.product);
    _routeFuture = (widget.product.isMine || _isOwnerMode)
        ? Future<_RouteData?>.value(null)
        : _loadRouteData();
    _authStateSubscription = context.read<AuthBloc>().stream.listen((_) {
      if (!mounted) return;
      final ownerNow = _resolveOwnerFromAuth(widget.product);
      if (ownerNow == _isOwnerMode) {
        return;
      }

      setState(() {
        _isOwnerMode = ownerNow;
        _routeFuture = (widget.product.isMine || _isOwnerMode)
            ? Future<_RouteData?>.value(null)
            : _loadRouteData();
      });
    });
    _loadInteractions();
    _startInteractionsAutoRefresh();
    _prepareYandexPinIcons();
    _prepareGoogleMiniMapPins();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _mapReadyAfterFirstFrame = true;
      });
    });
  }

  String _productPinAssetPath() {
    switch (widget.product.listingType) {
      case ListingType.buy:
        return 'assets/pins/market_buy_pin.png';
      case ListingType.sell:
        return 'assets/pins/market_sell_pin.png';
      case ListingType.free:
        return 'assets/pins/market_free_pin.png';
    }
  }

  Future<void> _prepareGoogleMiniMapPins() async {
    try {
      _devicePixelRatio =
          WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
      final pinWidth = _miniMapPinWidths[_miniMapPinBucket];
      final productData = await _loadResizedPngAsset(
        _productPinAssetPath(),
        targetWidth: pinWidth,
      );
      final productIcon = BitmapDescriptor.bytes(
        productData,
        imagePixelRatio: _devicePixelRatio,
      );
      if (!mounted) return;
      setState(() {
        _googleProductMarkerIcon = productIcon;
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
    _prepareYandexPinIcons();
  }

  double _yandexMiniMapPinScaleForBucket(int bucket) {
    const scales = <double>[0.27, 0.36, 0.47, 0.58];
    final logicalScale = scales[bucket.clamp(0, scales.length - 1)];
    return logicalScale / _devicePixelRatio;
  }

  bool _shouldUseYandexMiniMap() {
    if (_miniMapType != MapType.normal) {
      return false;
    }
    return _selectedMapRegion() == MapRegion.postSoviet && _yandexPluginAvailable;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restartInteractionsAutoRefresh();
      _refreshInteractionsNow();
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _stopInteractionsAutoRefresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    getIt<AppSettingsService>().removeListener(_onAppSettingsChanged);
    _stopInteractionsAutoRefresh();
    _authStateSubscription?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _onAppSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _startInteractionsAutoRefresh() {
    if (_interactions.isEmpty) {
      _stopInteractionsAutoRefresh();
      return;
    }

    _stopInteractionsAutoRefresh();
    _scheduleNextInteractionsRefresh();
  }

  void _restartInteractionsAutoRefresh() {
    _startInteractionsAutoRefresh();
  }

  void _stopInteractionsAutoRefresh() {
    _interactionsRefreshTimer?.cancel();
    _interactionsRefreshTimer = null;
  }

  void _scheduleNextInteractionsRefresh({bool immediate = false}) {
    if (!mounted) return;

    _interactionsRefreshTimer?.cancel();
    final delay = immediate ? Duration.zero : _nextRefreshInterval();
    _interactionsRefreshTimer = Timer(delay, () {
      if (!mounted) return;
      _refreshInteractionsNow();
      _scheduleNextInteractionsRefresh();
    });
  }

  Duration _nextRefreshInterval() {
    final isVisible = _isInteractionsSectionVisible();
    return isVisible ? const Duration(seconds: 30) : const Duration(seconds: 90);
  }

  bool _isInteractionsSectionVisible() {
    final route = ModalRoute.of(context);
    return route != null && route.isCurrent;
  }

  void _refreshInteractionsNow() {
    if (!mounted || _isInteractionsLoading) return;

    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return;
    }

    final now = DateTime.now();
    final last = _lastInteractionsRefreshDispatchAt;
    if (last != null && now.difference(last) < const Duration(seconds: 4)) {
      return;
    }

    _lastInteractionsRefreshDispatchAt = now;
    _loadInteractions();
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

    context.go('/market');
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

  Widget _buildMiniMapExpandButton(Product product) {
    return Positioned(
      right: 10,
      top: 10,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _openSimilarProductsMap(product),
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
    final product = widget.product;
    final userLocation = _currentUserLocation();
    final productCoordinates = _extractCoordinates(product);
    final distanceKm = (userLocation != null && productCoordinates != null)
        ? userLocation.distanceTo(
            Location(
              latitude: productCoordinates.lat,
              longitude: productCoordinates.lon,
            ),
          )
        : null;
    final etaMin = distanceKm == null ? null : ((distanceKm / 32) * 60).round();
    final images = product.images
        .map((item) => ApiConstants.resolveMediaUrl(item.url))
        .where((url) => url.trim().isNotEmpty)
        .toList(growable: false);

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
                  ProductSliderSection(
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
                          ownerId: product.ownerId,
                          ownerName: product.ownerName,
                          ownerAvatarUrl: product.ownerAvatarUrl,
                        ),
                        const SizedBox(height: 10),
                        ListingTextSection(
                          title: product.title,
                          description: product.description,
                          originalTitle: product.originalTitle,
                          originalDescription: product.originalDescription,
                          showOriginal: product.showOriginal,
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
                            child: _buildLocationPreviewMap(product),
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
                                _compactLocation(product.location),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AdaptiveFonts.soraLike(
                                  fontSize: 14,
                                  color: const Color(0xFF9E9E9E),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (!_isOwnerListing(product))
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
                        _buildPriceRow(product),
                        _buildPhoneRow(product),
                        const SizedBox(height: 15),
                        _buildAvailableRow(product),
                        const SizedBox(height: 15),
                        _buildPublicationRow(product),
                        const SizedBox(height: 50),
                        const SizedBox(height: 32),
                        const SizedBox(height: 18),
                        CommentThreadSection(
                          comments: _interactions
                              .where((item) => (item['interactionType'] ?? '').toString().toLowerCase() == 'comment')
                              .toList(growable: false),
                          ownerUserId: product.ownerId,
                          currentUserId: () {
                            final s = context.read<AuthBloc>().state;
                            return s is AuthAuthenticated ? s.user.id.toString() : null;
                          }(),
                          currentLocale: Localizations.localeOf(context).languageCode,
                          isLoading: _isInteractionsLoading,
                          error: _interactionsError,
                          onSendTopLevel: (msg) => _sendTopLevelProductComment(product, msg),
                          onSendReply: _sendProductReply,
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
                child: _buildStickyBottomActions(product),
              ),
              _buildBackSwipeHotZone(),
            ],
          ),
      ),
    );
  }


  Widget _buildStickyBottomActions(Product product) {
    if (_isOwnerListing(product)) {
      return const SizedBox.shrink();
    }

    final hasPhone = product.contactPhoneMode != 'none' &&
        (product.resolvedPhoneNumber ?? '').trim().isNotEmpty;

    final actionsButton = SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: () => _showActionsSheet(product),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2E6DA4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            AppLocalizations.of(context)!.commonActions,
            maxLines: 1,
            style: AdaptiveFonts.soraLike(
              fontSize: 16,
              fontWeight: FontWeight.w400,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: hasPhone
          ? Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final url = Uri.parse(
                          'tel:${product.resolvedPhoneNumber!.trim()}',
                        );
                        if (await canLaunchUrl(url)) {
                          await launchUrl(url);
                        }
                      },
                      icon: const Icon(
                        Icons.phone_rounded,
                        size: 20,
                        color: Color(0xFF2E6DA4),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF2E6DA4),
                        side: const BorderSide(
                          color: Color(0xFF2E6DA4),
                          width: 1.5,
                        ),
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
                Expanded(child: actionsButton),
              ],
            )
          : Align(
              alignment: Alignment.center,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                child: actionsButton,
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

  Future<void> _openPrivateMessage(Product product) async {
    final ownerId = product.ownerId?.trim();
    if (ownerId == null || ownerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.commonErrorNoAuthor)),
      );
      return;
    }

    final priceLabel = (product.price == 0 || product.isNegotiable)
        ? AppLocalizations.of(context)!.marketNegotiable
        : '${product.price.toCurrency(context, from: product.currency, listen: false)}/${product.unit}';
    final aiBadgeLabel = (product.aiBadge ?? '').trim().isNotEmpty
        ? product.aiBadge!.trim()
        : (((product.categoryName ?? '').trim().isNotEmpty)
              ? product.categoryName!.trim()
              : null);
    final imageUrl =
        product.images.isEmpty ? null : product.images.first.url;
    final ownerName =
        product.ownerName.isEmpty ? AppLocalizations.of(context)!.commonUser : product.ownerName;
    final subtitleParts = <String>[
      if (priceLabel != null) priceLabel,
      if ((product.location ?? '').trim().isNotEmpty) product.location!.trim(),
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
                      AppLocalizations.of(ctx)!.marketPrivateMessage,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 22,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Listing preview card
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
                                    Icons.inventory_2_outlined,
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
                                Icons.inventory_2_outlined,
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
                                  product.title,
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
                        hintText: AppLocalizations.of(ctx)!.marketWriteMessage,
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
                                        'source': 'product',
                                        'listing_id': product.id,
                                        'title': product.title,
                                        'price_label': priceLabel,
                                        'location': product.location,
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
                                AppLocalizations.of(ctx)!.marketSendMessage,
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

  Future<void> _sendInteractionSystemMessageForProduct({
    required Product product,
    required String interactionType,
    String? interactionId,
    double? expectedPrice,
    int requestedQuantity = 1,
    bool priceIsPerUnit = false,
  }) async {
    final ownerId = product.ownerId?.trim();
    if (ownerId == null || ownerId.isEmpty) {
      return;
    }

    final result = await getIt<CreateConversationUseCase>()(
      CreateConversationParams(participantId: ownerId),
    );
    await result.fold(
      (_) async {},
      (conversation) async {
        final authState = context.read<AuthBloc>().state;
        final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';
        final priceLabel = (product.price == 0 || product.isNegotiable)
            ? AppLocalizations.of(context)!.marketNegotiable
            : '${product.price.toCurrency(context, from: product.currency, listen: false)}/${product.unit}';
        final formattedOfferedPrice = expectedPrice != null && expectedPrice > 0
            ? expectedPrice.toCurrency(context, from: userCurrency, listen: false)
            : null;
        final offeredPriceLabel = formattedOfferedPrice != null
            ? priceIsPerUnit
                ? '$formattedOfferedPrice/${product.unit} × $requestedQuantity'
                : '$formattedOfferedPrice total (${requestedQuantity} ${product.unit})'
            : null;
        final aiBadgeLabel = (product.aiBadge ?? '').trim().isNotEmpty
            ? product.aiBadge!.trim()
            : (((product.categoryName ?? '').trim().isNotEmpty)
                  ? product.categoryName!.trim()
                  : null);

        await _sendInteractionSystemMessageToConversation(
          conversationId: conversation.id,
          interactionType: interactionType,
          interactionId: interactionId,
          listingSource: 'product',
          listingId: product.id,
          listingTitle: product.title,
          counterpartName: product.ownerName,
          priceLabel: priceLabel,
          offeredPriceLabel: offeredPriceLabel,
          location: product.location,
          aiBadge: aiBadgeLabel,
          imageUrl: product.images.isEmpty ? null : product.images.first.url,
          requestedQuantity: requestedQuantity,
          priceIsPerUnit: priceIsPerUnit,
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
    int requestedQuantity = 1,
    bool priceIsPerUnit = false,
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
      if (requestedQuantity > 1) 'requested_quantity': requestedQuantity,
      if (requestedQuantity > 1) 'price_is_per_unit': priceIsPerUnit,
      'message': _buildInteractionSystemText(
        interactionType: interactionType,
        listingTitle: listingTitle,
        counterpartName: counterpartName,
        offeredPriceLabel: offeredPriceLabel,
        requestedQuantity: requestedQuantity,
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
    String? offeredPriceLabel,
    int requestedQuantity = 1,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final normalized = interactionType.trim().toLowerCase();
    final title = listingTitle.trim().isEmpty ? l10n.commonInteraction : listingTitle.trim();
    final actor = counterpartName.trim().isEmpty ? l10n.commonAuthor : counterpartName.trim();
    final qtyStr = requestedQuantity > 1 ? l10n.chatMsgQtyUnits(requestedQuantity) : '';

    switch (normalized) {
      case 'private_message':
        return l10n.chatMsgStartedPrivate(actor, title);
      case 'proposal':
      case 'offer':
        final priceStr = offeredPriceLabel != null && offeredPriceLabel.trim().isNotEmpty
            ? l10n.chatMsgAtPrice(offeredPriceLabel.trim())
            : '';
        return l10n.chatMsgPriceOffer(actor, title, '$qtyStr$priceStr');
      case 'response':
      case 'request':
        return l10n.chatMsgDealRequest(actor, title, qtyStr);
      default:
        return l10n.chatMsgInteractionUpdate(actor, title);
    }
  }

  Future<void> _showPublicCommentSheet(Product product) async {
    final formKey = GlobalKey<FormState>();
    var messageText = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(sheetContext)!;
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
                    l10n.commonLeavePublicComment,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.commonVisibleForAll,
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
                      hintText: AppLocalizations.of(sheetContext)!.commonYourCommentHint,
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
                        return l10n.commonRequired;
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
                          await getIt<ApplyForProductUseCase>()(ApplyForProductParams(
                            productId: product.id,
                            interactionType: 'comment',
                            message: messageText.trim(),
                            latitude: currentLocation?.latitude,
                            longitude: currentLocation?.longitude,
                          ));
                        } catch (_) {}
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
                        l10n.jobsPostComment,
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

  Future<void> _showActionsSheet(Product product) async {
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
                  AppLocalizations.of(sheetContext)!.commonActions,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 24,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF1E3552),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(sheetContext)!.marketContactSeller,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF667A8F),
                  ),
                ),
                const SizedBox(height: 14),
                actionTile(
                  icon: Icons.mail_outline_rounded,
                  title: AppLocalizations.of(sheetContext)!.jobsActionPrivateMessageTitle,
                  subtitle: AppLocalizations.of(sheetContext)!.jobsActionPrivateMessageSubtitle,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated()) return;
                    await _openPrivateMessage(product);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.forum_outlined,
                  title: AppLocalizations.of(sheetContext)!.commonLeavePublicComment,
                  subtitle: AppLocalizations.of(sheetContext)!.commonVisibleForAll,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated()) return;
                    await _showPublicCommentSheet(product);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.sell_outlined,
                  title: AppLocalizations.of(sheetContext)!.jobsActionPriceOfferTitle,
                  subtitle: AppLocalizations.of(sheetContext)!.jobsActionPriceOfferSubtitle,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated()) return;
                    await _showProposeSheet(product);
                  },
                ),
                const SizedBox(height: 8),
                actionTile(
                  icon: Icons.handshake_outlined,
                  title: AppLocalizations.of(sheetContext)!.jobsRequestDealTitle,
                  subtitle: AppLocalizations.of(sheetContext)!.marketRequestDealSubtitle,
                  emphasized: true,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!_ensureAuthenticated()) return;
                    await _showResponseSheet(product);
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
        .toList(growable: false);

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

  Future<void> _openSimilarProductsMap(Product product) async {
    if (_isOpeningSimilarProductsMap) {
      return;
    }

    final currentCoords = _extractCoordinates(product);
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
      _isOpeningSimilarProductsMap = true;
    });

    try {
      final categoryId = product.categoryId.trim();
      final fetched = await getIt<GetSimilarProductsUseCase>()(product.id).then((r) => r.fold((_) => <Product>[], (v) => v));

      final currentProduct = product;
      final currentImageUrl = currentProduct.images
          .where((img) => img.url.trim().isNotEmpty)
          .map((img) => img.url)
          .firstOrNull;
      final points = <Map<String, dynamic>>[
        {
          'id': 'product-current-${currentProduct.id}',
          'type': 'product',
          'isCurrent': true,
          'title': currentProduct.title.trim().isEmpty ? 'Current listing' : currentProduct.title,
          'description': currentProduct.description,
          'imageUrl': currentImageUrl,
          'price': currentProduct.price,
          'currency': currentProduct.currency,
          'authorName': currentProduct.ownerName,
          'lat': currentCoords.lat,
          'lon': currentCoords.lon,
        },
      ];

      final seen = <String>{
        'product:${currentCoords.lat.toStringAsFixed(5)}:${currentCoords.lon.toStringAsFixed(5)}',
      };

      void appendProducts(Iterable<Product> candidates) {
        for (final candidate in candidates) {
          if (candidate.id == product.id) {
            continue;
          }

          final coords = _extractCoordinates(candidate);
          if (coords == null) {
            continue;
          }

          final dedupeKey =
              'product:${coords.lat.toStringAsFixed(5)}:${coords.lon.toStringAsFixed(5)}';
          if (seen.contains(dedupeKey)) {
            continue;
          }
          seen.add(dedupeKey);

          final candidateImageUrl = candidate.images
              .where((img) => img.url.trim().isNotEmpty)
              .map((img) => img.url)
              .firstOrNull;

          points.add({
            'id': 'product-${candidate.id}',
            'type': 'product',
            'isCurrent': false,
            'title': candidate.title.trim().isEmpty ? 'Similar listing' : candidate.title,
            'description': candidate.description,
            'imageUrl': candidateImageUrl,
            'price': candidate.price,
            'currency': candidate.currency,
            'authorName': candidate.ownerName,
            'lat': coords.lat,
            'lon': coords.lon,
          });
        }
      }

      appendProducts(fetched);

      if (points.length <= 1) {
        final fallback = await getIt<GetProductsUseCase>()(
          GetProductsParams(categoryId: categoryId.isEmpty ? null : categoryId),
        ).then((r) => r.fold((_) => <Product>[], (v) => v));
        appendProducts(fallback);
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
          _isOpeningSimilarProductsMap = false;
        });
      }
    }
  }

  Location? _currentUserLocation() {
    try {
      return getIt<LocationService>().currentLocation;
    } catch (_) {
      return LocationService.instance.currentLocation;
    }
  }

  ({double lat, double lon})? _extractCoordinates(Product product) {
    final directLat = product.latitude;
    final directLon = product.longitude;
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
    ).firstMatch(product.location);
    if (match == null) {
      return null;
    }

    final lat = double.tryParse(match.group(1)!);
    final lon = double.tryParse(match.group(2)!);
    if (lat == null || lon == null) {
      return null;
    }
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      return null;
    }

    return (lat: lat, lon: lon);
  }

  Widget _buildLocationPreviewMap(Product product) {
    if (!_mapReadyAfterFirstFrame) {
      return _buildMapLoadingPlaceholder();
    }

    final coordinates = _extractCoordinates(product);
    final hasLocationText = product.location.trim().isNotEmpty;

    if (coordinates == null) {
      if (!hasLocationText) {
        return Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5FA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          ),
          child: Text(AppLocalizations.of(context)!.marketLocationNotSpecified),
        );
      }

      return InkWell(
        onTap: () => _openSimilarProductsMap(product),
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
                  _compactLocation(product.location),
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

    final productPoint = _RoutePoint(
      latitude: coordinates.lat,
      longitude: coordinates.lon,
    );

    if (_isOwnerListing(product)) {
      final interactions = _ownerInteractionLocations();
      final ownerUserLocation = _currentUserLocation();
      final points = <_RoutePoint>[
        productPoint,
        ...interactions.map((item) => item.point),
        if (ownerUserLocation != null)
          _RoutePoint(
            latitude: ownerUserLocation.latitude,
            longitude: ownerUserLocation.longitude,
          ),
      ];
      final routeSignature =
          'owner:${points.length}:${productPoint.latitude.toStringAsFixed(5)},${productPoint.longitude.toStringAsFixed(5)}';
      final mapBounds = _expandedBounds(points);
      final useYandex = _shouldUseYandexMiniMap();

      final mapWidget = useYandex
          ? yandex.YandexMap(
              key: ValueKey('market-yandex-owner-$routeSignature'),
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
              onMapTap: (_) => _openSimilarProductsMap(product),
              mapObjects: _buildYandexOwnerObjects(
                productPoint: productPoint,
                interactions: interactions,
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
              key: ValueKey('market-google-owner-$routeSignature-${getIt<AppSettingsService>().schematicMiniMaps ? 'normal' : _miniMapType.name}'),
              mapType: getIt<AppSettingsService>().schematicMiniMaps ? MapType.normal : _miniMapType,
              initialCameraPosition: CameraPosition(
                target: LatLng(productPoint.latitude, productPoint.longitude),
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
              onTap: (_) => _openSimilarProductsMap(product),
              markers: _buildGoogleOwnerMarkers(
                productPoint: productPoint,
                interactions: interactions,
              ),
              circles: const <Circle>{},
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
            _buildMiniMapExpandButton(product),
            _buildMiniMapTypeButton(),
          ],
        ),
      );
    }

    return FutureBuilder<_RouteData?>(
      future: _routeFuture,
      builder: (context, snapshot) {
        final routeData = snapshot.data;
        if (snapshot.connectionState == ConnectionState.waiting &&
            routeData == null) {
          return _buildMapLoadingPlaceholder();
        }

        final points = routeData?.points.isNotEmpty == true
            ? routeData!.points
            : <_RoutePoint>[productPoint];
        final routeSignature =
            '${points.length}:${points.first.latitude.toStringAsFixed(5)},${points.first.longitude.toStringAsFixed(5)}:${points.last.latitude.toStringAsFixed(5)},${points.last.longitude.toStringAsFixed(5)}';
        final mapBounds = _expandedBounds(points);

        final useYandex = _shouldUseYandexMiniMap();

        final mapWidget = useYandex
            ? yandex.YandexMap(
                key: ValueKey('market-yandex-$routeSignature'),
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
                onMapTap: (_) => _openSimilarProductsMap(product),
                mapObjects: _buildYandexObjects(
                  routeData: routeData,
                  productPoint: productPoint,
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
                key: ValueKey('market-google-$routeSignature-${getIt<AppSettingsService>().schematicMiniMaps ? 'normal' : _miniMapType.name}'),
                mapType: getIt<AppSettingsService>().schematicMiniMaps ? MapType.normal : _miniMapType,
                initialCameraPosition: CameraPosition(
                  target: LatLng(productPoint.latitude, productPoint.longitude),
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
                onTap: (_) => _openSimilarProductsMap(product),
                markers: _buildGoogleMarkers(
                  routeData: routeData,
                  productPoint: productPoint,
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
              _buildMiniMapExpandButton(product),
              _buildMiniMapTypeButton(),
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

  List<_OwnerInteractionPoint> _ownerInteractionLocations() {
    final result = <_OwnerInteractionPoint>[];
    final dedupe = <String>{};

    for (final interaction in _interactions) {
      final rawType = (interaction['interactionType'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final isMapInteraction =
          rawType == 'response' || rawType == 'proposal' || rawType == 'comment';
      if (!isMapInteraction) {
        continue;
      }

      ProductInteractionsFilter interactionType;
      switch (rawType.trim().toLowerCase()) {
        case 'comment':
          interactionType = ProductInteractionsFilter.comment;
          break;
        case 'proposal':
          interactionType = ProductInteractionsFilter.proposal;
          break;
        case 'response':
          interactionType = ProductInteractionsFilter.response;
          break;
        default:
          interactionType = ProductInteractionsFilter.all;
      }
      if (interactionType == ProductInteractionsFilter.all) {
        continue;
      }

      final lat = (interaction['latitude'] as num?)?.toDouble();
      final lon = (interaction['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null) {
        continue;
      }

      if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
        continue;
      }

      final key =
          '${interactionType.name}:${lat.toStringAsFixed(5)}:${lon.toStringAsFixed(5)}';
      if (dedupe.contains(key)) {
        continue;
      }

      dedupe.add(key);
      result.add(
        _OwnerInteractionPoint(
          point: _RoutePoint(latitude: lat, longitude: lon),
          interactionType: interactionType,
        ),
      );
    }

    return result;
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
    required _RoutePoint productPoint,
  }) {
    final markers = <Marker>{};
    final productIcon = _googleProductMarkerIcon;
    if (productIcon != null) {
      markers.add(
        Marker(
          markerId: MarkerId('product-${widget.product.id}'),
          position: LatLng(productPoint.latitude, productPoint.longitude),
          infoWindow: const InfoWindow(title: 'Product'),
          icon: productIcon,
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
    final userIcon = _googleUserMarkerIcon;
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
        circleId: const CircleId('user_location_circle'),
        center: LatLng(user.latitude, user.longitude),
        radius: 50,
        fillColor: const Color(0xFF2E6DA4).withValues(alpha: 0.1),
        strokeColor: const Color(0xFF2E6DA4).withValues(alpha: 0.3),
        strokeWidth: 1,
      ),
    };
  }

  Set<Marker> _buildGoogleOwnerMarkers({
    required _RoutePoint productPoint,
    required List<_OwnerInteractionPoint> interactions,
  }) {
    final markers = <Marker>{};
    final productIcon = _googleProductMarkerIcon;
    if (productIcon != null) {
      markers.add(
        Marker(
          markerId: MarkerId('product-owner-${widget.product.id}'),
          position: LatLng(productPoint.latitude, productPoint.longitude),
          infoWindow: const InfoWindow(title: 'Product location'),
          zIndexInt: 3,
          icon: productIcon,
        ),
      );
    }

    for (var index = 0; index < interactions.length; index++) {
      final item = interactions[index];
      final point = item.point;
      final icon = _googleOwnerInteractionIcon(item.interactionType);
      if (icon == null) {
        continue;
      }
      markers.add(
        Marker(
          markerId: MarkerId('interaction-${item.interactionType.name}-$index'),
          position: LatLng(point.latitude, point.longitude),
          infoWindow: InfoWindow(
            title:
                '${_interactionTypeLabel(item.interactionType)} ${index + 1}',
          ),
          zIndexInt: 2,
          icon: icon,
        ),
      );
    }

    final userLocation = _currentUserLocation();
    final userIcon = _googleUserMarkerIcon;
    if (userLocation != null && userIcon != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('user-location-owner'),
          position: LatLng(userLocation.latitude, userLocation.longitude),
          infoWindow: const InfoWindow(title: 'You'),
          icon: userIcon,
          anchor: const Offset(0.5, 0.5),
          zIndexInt: 4,
        ),
      );
    }

    return markers;
  }

  Set<Polyline> _buildGooglePolylines(_RouteData? routeData) {
    final points = _optimizeRoutePoints(
      routeData?.points ?? const <_RoutePoint>[],
      maxPoints: 220,
    );
    if (points.length < 2) return <Polyline>{};

    return {
      Polyline(
        polylineId: const PolylineId('user_to_product_route'),
        points: points
            .map((point) => LatLng(point.latitude, point.longitude))
            .toList(growable: false),
        color: const Color(0xFF2E6DA4),
        width: 5,
      ),
    };
  }

  List<yandex.MapObject> _buildYandexObjects({
    required _RouteData? routeData,
    required _RoutePoint productPoint,
  }) {
    final objects = <yandex.MapObject>[
      yandex.PlacemarkMapObject(
        mapId: yandex.MapObjectId('product_${widget.product.id}'),
        opacity: 1,
        zIndex: 2,
        icon: _yandexPinIcons?.productIcon,
        point: yandex.Point(
          latitude: productPoint.latitude,
          longitude: productPoint.longitude,
        ),
        text: const yandex.PlacemarkText(
          text: 'Product',
          style: yandex.PlacemarkTextStyle(
            size: 12,
            color: Color(0xFF2E6DA4),
            outlineColor: Colors.white,
            placement: yandex.TextStylePlacement.top,
          ),
        ),
      ),
    ];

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
          mapId: const yandex.MapObjectId('user_location_route_dot'),
          opacity: 1,
          zIndex: 4,
          icon: _yandexPinIcons?.userIcon,
          point: yandex.Point(
            latitude: user.latitude,
            longitude: user.longitude,
          ),
        ),
      );
      objects.add(
        yandex.CircleMapObject(
          mapId: const yandex.MapObjectId('user_location_route_circle'),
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

    final optimizedRoutePoints = _optimizeRoutePoints(
      routeData?.points ?? const <_RoutePoint>[],
      maxPoints: 220,
    );
    if (optimizedRoutePoints.length >= 2) {
      objects.add(
        yandex.PolylineMapObject(
          mapId: const yandex.MapObjectId('user_to_product_route'),
          polyline: yandex.Polyline(
            points: optimizedRoutePoints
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

    return objects;
  }

  List<yandex.MapObject> _buildYandexOwnerObjects({
    required _RoutePoint productPoint,
    required List<_OwnerInteractionPoint> interactions,
  }) {
    final objects = <yandex.MapObject>[
      yandex.PlacemarkMapObject(
        mapId: yandex.MapObjectId('product_owner_${widget.product.id}'),
        opacity: 1,
        zIndex: 4,
        icon: _yandexPinIcons?.productIcon,
        point: yandex.Point(
          latitude: productPoint.latitude,
          longitude: productPoint.longitude,
        ),
        text: const yandex.PlacemarkText(
          text: 'Product',
          style: yandex.PlacemarkTextStyle(
            size: 12,
            color: Color(0xFF2E6DA4),
            outlineColor: Colors.white,
            placement: yandex.TextStylePlacement.top,
          ),
        ),
      ),
    ];

    for (var index = 0; index < interactions.length; index++) {
      final item = interactions[index];
      final point = item.point;
      objects.add(
        yandex.PlacemarkMapObject(
          mapId: yandex.MapObjectId(
            'interaction_${item.interactionType.name}_$index',
          ),
          opacity: 1,
          zIndex: 2,
          icon: _yandexOwnerInteractionIcon(item.interactionType),
          point: yandex.Point(
            latitude: point.latitude,
            longitude: point.longitude,
          ),
          text: yandex.PlacemarkText(
            text: _interactionTypeLabel(item.interactionType),
            style: const yandex.PlacemarkTextStyle(
              size: 10,
              color: Color(0xFF6D6D6D),
              outlineColor: Colors.white,
              placement: yandex.TextStylePlacement.bottom,
            ),
          ),
        ),
      );
    }

    final userLocation = _currentUserLocation();
    if (userLocation != null) {
      objects.add(
        yandex.PlacemarkMapObject(
          mapId: const yandex.MapObjectId('owner_user_location_dot'),
          opacity: 1,
          zIndex: 5,
          icon: _yandexPinIcons?.userIcon,
          point: yandex.Point(
            latitude: userLocation.latitude,
            longitude: userLocation.longitude,
          ),
        ),
      );
      objects.add(
        yandex.CircleMapObject(
          mapId: const yandex.MapObjectId('owner_user_location_circle'),
          circle: yandex.Circle(
            center: yandex.Point(
              latitude: userLocation.latitude,
              longitude: userLocation.longitude,
            ),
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
      if (!mounted) return;
      try {
        await controller.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: LatLng(point.latitude, point.longitude),
              zoom: 12.9,
            ),
          ),
        );
      } catch (_) {}
      return;
    }

    final bounds = _expandedBounds(fitPoints);
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    for (final padding in const [124.0, 154.0, 184.0]) {
      if (!mounted) return;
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
      } catch (e) {
        if (e is StateError) return; // controller disposed — abort
        await Future<void>.delayed(const Duration(milliseconds: 90));
      }
    }

    if (!mounted) return;
    final center = _center(fitPoints);
    try {
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: center, zoom: _fallbackZoom(fitPoints)),
        ),
      );
    } catch (_) {}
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

  Future<void> _prepareYandexPinIcons() async {
    final cached = _cachedPinIcons;
    if (cached != null) {
      _yandexPinIcons = cached;
      _googleUserMarkerIcon = _cachedGoogleUserMarkerIcon;
      _googleResponseMarkerIcon = _cachedGoogleResponseMarkerIcon;
      _googleProposalMarkerIcon = _cachedGoogleProposalMarkerIcon;
      _googleQuestionMarkerIcon = _cachedGoogleQuestionMarkerIcon;
    }

    try {
      final pinWidth = _miniMapPinWidths[_miniMapPinBucket];
      final yandexPinScale = _yandexMiniMapPinScaleForBucket(_miniMapPinBucket);
      final productBytes = await _loadResizedPngAsset(
        _productPinAssetPath(),
        targetWidth: pinWidth,
      );
      final userBytes = await MapMarkerGenerator.generateUserLocationIcon(
        pixelRatio: _devicePixelRatio,
      );
      final responseBytes = await _loadResizedPngAsset(
        'assets/pins/responds_pin.png',
        targetWidth: pinWidth,
      );
      final proposalBytes = await _loadResizedPngAsset(
        'assets/pins/proposals_pin.png',
        targetWidth: pinWidth,
      );
      final questionBytes = await MapMarkerGenerator.generateMarkerIcon(
        color: const Color(0xFF43B86D),
        icon: Icons.help_outline,
        cacheKey: 'market_details_question_pin',
        size: 70,
        pixelRatio: _devicePixelRatio,
      );

      if (!mounted) return;
      setState(() {
        final generated = _YandexPinIcons(
          productIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(productBytes),
              anchor: const Offset(0.5, 0.85),
              scale: yandexPinScale,
            ),
          ),
          userIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(userBytes),
              anchor: const Offset(0.5, 0.5),
              scale: 0.9 / _devicePixelRatio,
            ),
          ),
          responseIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(responseBytes),
              anchor: const Offset(0.5, 0.85),
              scale: yandexPinScale,
            ),
          ),
          proposalIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(proposalBytes),
              anchor: const Offset(0.5, 0.85),
              scale: yandexPinScale,
            ),
          ),
          questionIcon: yandex.PlacemarkIcon.single(
            yandex.PlacemarkIconStyle(
              image: yandex.BitmapDescriptor.fromBytes(questionBytes),
              anchor: const Offset(0.5, 0.85),
              scale: yandexPinScale,
            ),
          ),
        );
        final googleProduct = BitmapDescriptor.bytes(
          productBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final googleUser = BitmapDescriptor.bytes(
          userBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final googleResponse = BitmapDescriptor.bytes(
          responseBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final googleProposal = BitmapDescriptor.bytes(
          proposalBytes,
          imagePixelRatio: _devicePixelRatio,
        );
        final googleQuestion = BitmapDescriptor.bytes(
          questionBytes,
          imagePixelRatio: _devicePixelRatio,
        );

        _yandexPinIcons = generated;
        _googleResponseMarkerIcon = googleResponse;
        _googleProposalMarkerIcon = googleProposal;
        _googleQuestionMarkerIcon = googleQuestion;

        _googleProductMarkerIcon = googleProduct;
        _googleUserMarkerIcon = googleUser;

        if (cached == null) {
          _cachedPinIcons = generated;
          _cachedGoogleResponseMarkerIcon = googleResponse;
          _cachedGoogleProposalMarkerIcon = googleProposal;
          _cachedGoogleQuestionMarkerIcon = googleQuestion;
          _cachedGoogleUserMarkerIcon = googleUser;
        }
      });
    } catch (_) {}
  }

  Future<_RouteData?> _loadRouteData() async {
    if (_isOwnerListing(widget.product)) {
      return null;
    }

    final user = _currentUserLocation();
    final coordinates = _extractCoordinates(widget.product);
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
        'market_traffic_v3_${region.name}_${from.latitude.toStringAsFixed(5)},${from.longitude.toStringAsFixed(5)}_${to.latitude.toStringAsFixed(5)},${to.longitude.toStringAsFixed(5)}';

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

    final googleRoute = await _fetchGoogleDirections(from: from, to: to);
    if (googleRoute != null) {
      _writeRouteCache(cacheKey, googleRoute);
      return googleRoute;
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

  bool _isOwnerListing(Product product) {
    if (product.isMine) {
      return true;
    }

    return _isOwnerMode;
  }

  bool _resolveOwnerFromAuth(Product product) {
    if (product.isMine) {
      return true;
    }

    final ownerId = product.ownerId?.trim();
    if (ownerId == null || ownerId.isEmpty) {
      return false;
    }

    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) {
      return false;
    }

    return ownerId == authState.user.id.toString();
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

  Future<_RouteData?> _fetchGoogleDirections({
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
            'https://maps.googleapis.com/maps/api/directions/json',
            queryParameters: {
              'origin': '${from.latitude},${from.longitude}',
              'destination': '${to.latitude},${to.longitude}',
              'mode': 'driving',
              'departure_time': 'now',
              'traffic_model': 'best_guess',
              'key': ApiConstants.googleMapsApiKey,
            },
          );

      final data = response.data;
      if (data is! Map<String, dynamic>) return null;
      final routes = data['routes'];
      if (routes is! List || routes.isEmpty) return null;
      final first = routes.first;
      if (first is! Map<String, dynamic>) return null;
      final overview = first['overview_polyline'];
      if (overview is! Map<String, dynamic>) return null;
      final encoded = overview['points'];
      if (encoded is! String || encoded.isEmpty) return null;

      final decoded = _optimizeRoutePoints(
        _decodePolyline(encoded),
        maxPoints: 240,
      );
      if (decoded.length < 2) return null;

      String? routeDistanceText;
      String? etaWithTrafficText;
      double? trafficDelayRatio;
      double? trafficDelaySeconds;

      final legs = first['legs'];
      if (legs is List &&
          legs.isNotEmpty &&
          legs.first is Map<String, dynamic>) {
        final leg = legs.first as Map<String, dynamic>;

        final distanceObj = leg['distance'];
        if (distanceObj is Map<String, dynamic>) {
          routeDistanceText = distanceObj['text'] as String?;
        }

        final durationObj = leg['duration'];
        final durationInTrafficObj = leg['duration_in_traffic'];
        if (durationInTrafficObj is Map<String, dynamic>) {
          etaWithTrafficText = durationInTrafficObj['text'] as String?;
        } else if (durationObj is Map<String, dynamic>) {
          etaWithTrafficText = durationObj['text'] as String?;
        }

        final baseSec = (durationObj is Map<String, dynamic>)
            ? (durationObj['value'] as num?)?.toDouble()
            : null;
        final trafficSec = (durationInTrafficObj is Map<String, dynamic>)
            ? (durationInTrafficObj['value'] as num?)?.toDouble()
            : null;
        if (baseSec != null && trafficSec != null && baseSec > 0) {
          trafficDelaySeconds = (trafficSec - baseSec).clamp(0.0, 7200.0);
          trafficDelayRatio = (trafficDelaySeconds / baseSec).clamp(0.0, 2.0);
        }
      }

      return _RouteData(
        points: decoded,
        userPoint: from,
        routeDistanceText: routeDistanceText,
        etaWithTrafficText: etaWithTrafficText,
        trafficDelayRatio: trafficDelayRatio,
        trafficDelaySeconds: trafficDelaySeconds,
      );
    } catch (_) {
      return null;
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
      return _RouteData(points: points, userPoint: from);
    } catch (_) {
      return null;
    }
  }

  List<_RoutePoint> _decodePolyline(String encoded) {
    final points = <_RoutePoint>[];
    int index = 0;
    int lat = 0;
    int lon = 0;

    while (index < encoded.length) {
      int shift = 0;
      int result = 0;
      int b;

      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);

      final dLat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dLat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);

      final dLon = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lon += dLon;

      points.add(_RoutePoint(latitude: lat / 1e5, longitude: lon / 1e5));
    }

    return points;
  }

  MapRegion _selectedMapRegion() {
    try {
      return getIt<LocationService>().region;
    } catch (_) {
      return LocationService.instance.region;
    }
  }

  String _interactionTypeLabel(ProductInteractionsFilter type) {
    final l10n = AppLocalizations.of(context)!;
    switch (type) {
      case ProductInteractionsFilter.comment:
        return l10n.jobsInteractionTypeComment;
      case ProductInteractionsFilter.proposal:
        return l10n.jobsInteractionTypeProposal;
      case ProductInteractionsFilter.response:
        return l10n.jobsInteractionTypeResponse;
      case ProductInteractionsFilter.all:
        return l10n.commonInteraction;
    }
  }

  BitmapDescriptor? _googleOwnerInteractionIcon(ProductInteractionsFilter type) {
    switch (type) {
      case ProductInteractionsFilter.response:
        return _googleResponseMarkerIcon;
      case ProductInteractionsFilter.proposal:
        return _googleProposalMarkerIcon;
      case ProductInteractionsFilter.comment:
        return _googleQuestionMarkerIcon;
      case ProductInteractionsFilter.all:
        return null;
    }
  }

  yandex.PlacemarkIcon? _yandexOwnerInteractionIcon(ProductInteractionsFilter type) {
    switch (type) {
      case ProductInteractionsFilter.response:
        return _yandexPinIcons?.responseIcon;
      case ProductInteractionsFilter.proposal:
        return _yandexPinIcons?.proposalIcon ?? _yandexPinIcons?.responseIcon;
      case ProductInteractionsFilter.comment:
        return _yandexPinIcons?.questionIcon ?? _yandexPinIcons?.responseIcon;
      case ProductInteractionsFilter.all:
        return _yandexPinIcons?.responseIcon;
    }
  }

  Widget _buildPhoneRow(Product product) {
    if (!product.isMine || product.resolvedPhoneNumber == null || product.resolvedPhoneNumber!.isEmpty) {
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
              product.resolvedPhoneNumber!,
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

  Widget _buildPriceRow(Product product) {
    final unit = product.unit.trim().isEmpty ? 'item' : product.unit.trim();
    final isFree = product.listingType == ListingType.free;
    final l10n = AppLocalizations.of(context)!;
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
              l10n.marketPriceLabel,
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
              color: const Color(0xFFEAF7EF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              isFree
                  ? l10n.marketPriceFree
                  : (product.price == 0 || product.isNegotiable)
                      ? l10n.marketNegotiable
                      : '${product.price.toCurrency(context, from: product.currency)} / $unit',
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF43B86D),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailableRow(Product product) {
    final quantity = product.availableQuantity;
    final unit = product.unit.trim().isEmpty ? 'item' : product.unit.trim();
    final l10n = AppLocalizations.of(context)!;
    final label = quantity == null ? l10n.servicesScheduleNotSpecified : '$quantity $unit';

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
              l10n.marketAvailableLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Text(
            label,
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

  Widget _buildPublicationRow(Product product) {
    final l10n = AppLocalizations.of(context)!;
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
              l10n.commonPublicationDate,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Text(
            _formatPublicationDate(product),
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

  String _formatPublicationDate(Product product) {
    final source = product.createdAt ?? DateTime.now();
    final mm = source.month.toString().padLeft(2, '0');
    final dd = source.day.toString().padLeft(2, '0');
    final yyyy = source.year.toString();
    final hh = source.hour.toString().padLeft(2, '0');
    final min = source.minute.toString().padLeft(2, '0');
    return '$mm.$dd.$yyyy $hh:$min';
  }

  Future<void> _sendTopLevelProductComment(dynamic product, String message) async {
    final currentLocation = _currentUserLocation();
    try {
      await getIt<ApplyForProductUseCase>()(ApplyForProductParams(
        productId: product.id,
        interactionType: 'comment',
        message: message,
        latitude: currentLocation?.latitude,
        longitude: currentLocation?.longitude,
      ));
      await _loadInteractions(silent: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.marketErrorSendComment(error.toString())),
        ),
      );
      rethrow;
    }
  }

  Future<void> _sendProductReply(
    String interactionId,
    String message, {
    String? parentReplyId,
  }) async {
    try {
      await getIt<ReplyToProductInteractionUseCase>()(
        ReplyToProductInteractionParams(
          interactionId: interactionId,
          message: message,
          parentReplyId: parentReplyId,
        ),
      );
      await _loadInteractions(silent: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.marketErrorSendReply(error.toString())),
        ),
      );
      rethrow;
    }
  }

  Future<void> _loadInteractions({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isInteractionsLoading = true;
        _interactionsError = null;
      });
    }

    try {
      final items = await getIt<GetProductInteractionsUseCase>()(widget.product.id)
          .then((r) => r.fold((_) => <Map<String, dynamic>>[], (v) => v));
      if (!mounted) return;
      setState(() {
        _interactions = items;
        _isInteractionsLoading = false;
        _interactionsError = null;
      });
      _startInteractionsAutoRefresh();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _interactionsError = error.toString();
        _isInteractionsLoading = false;
      });
      _stopInteractionsAutoRefresh();
    }
  }

  Future<void> _persistMarketDealHistory(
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
        dealType: 'market',
        dealId: parsedDealId,
        jobId: null,
        status: status,
        currentUserRole: 'seller',
        rating: rating,
        reviewComment: (reviewComment ?? '').trim(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> _showMarketDealActions(String dealId) async {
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
        await _persistMarketDealHistory(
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
                      action: () async => getIt<StartMarketDealUseCase>()(dealId).then((r) => r.fold((f) => throw f, (_) {})),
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
                      action: () async => getIt<ConfirmMarketDealCompletionUseCase>()(dealId).then((r) => r.fold((f) => throw f, (_) {})),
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
                      action: () async => getIt<CancelMarketDealUseCase>()(CancelMarketDealParams(dealId: dealId, reason: reason)).then((r) => r.fold((f) => throw f, (_) {})),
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
                      action: () async => getIt<OpenMarketDealConflictUseCase>()(OpenMarketDealConflictParams(dealId: dealId, reason: reason)).then((r) => r.fold((f) => throw f, (_) {})),
                      successMessage: l10n.serviceDealConflictOpened,
                      status: 'conflict',
                    );
                  },
                  child: Text(l10n.serviceDealOpenConflict),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    await _showProposeQuantitySheet(dealId);
                  },
                  child: const Text('Предложить новое количество'),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    await runAction(
                      action: () async =>
                          getIt<ConfirmMarketDealQuantityProposalUseCase>()(dealId)
                              .then((r) => r.fold((f) => throw f, (_) {})),
                      successMessage: 'Предложение по количеству принято',
                      status: 'quantity_confirmed',
                    );
                  },
                  child: const Text('Принять предложение по количеству'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    await runAction(
                      action: () async =>
                          getIt<RejectMarketDealQuantityProposalUseCase>()(dealId)
                              .then((r) => r.fold((f) => throw f, (_) {})),
                      successMessage: 'Предложение по количеству отклонено',
                      status: 'quantity_rejected',
                    );
                  },
                  child: const Text('Отклонить предложение по количеству'),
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
                      action: () async => getIt<CreateMarketDealReviewUseCase>()(CreateMarketDealReviewParams(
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

  Future<void> _showProposeQuantitySheet(String dealId) async {
    int qty = 1;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return SafeArea(
              top: false,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  10,
                  16,
                  MediaQuery.of(sheetContext).viewInsets.bottom + 16,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[400],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const Text(
                      'Предложить новое количество',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.outlined(
                          onPressed: qty > 1
                              ? () => setState(() => qty--)
                              : null,
                          icon: const Icon(Icons.remove),
                        ),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            '$qty',
                            style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                        IconButton.outlined(
                          onPressed: qty < 99999
                              ? () => setState(() => qty++)
                              : null,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        try {
                          final result =
                              await getIt<ProposeMarketDealQuantityUseCase>()(
                            ProposeMarketDealQuantityParams(
                              dealId: dealId,
                              quantity: qty,
                            ),
                          );
                          result.fold(
                            (f) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(
                                          f.toString())),
                                );
                              }
                            },
                            (_) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text(
                                          'Предложение отправлено')),
                                );
                              }
                            },
                          );
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString())),
                            );
                          }
                        }
                      },
                      child: const Text('Отправить'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showProposeSheet(Product product) async {
    final formKey = GlobalKey<FormState>();
    var messageText = '';
    var priceText = '';
    var proposalQty = 1;
    var priceIsPerUnit = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final maxQty = product.availableQuantity ?? 99999;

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
                  MediaQuery.of(ctx).viewInsets.bottom + 16,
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
                        l10n.jobsActionPriceOfferTitle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 24,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF1E3552),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.jobsPriceOfferSheetSubtitle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF667A8F),
                        ),
                      ),
                      ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: product.listingType == ListingType.free
                                ? const Color(0xFFE8F5E9)
                                : const Color(0xFFEAF0F6),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: product.listingType == ListingType.free
                                  ? const Color(0xFF81C784)
                                  : const Color(0xFFB0C4D8),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                product.listingType == ListingType.free
                                    ? Icons.card_giftcard_outlined
                                    : Icons.sell_outlined,
                                size: 15,
                                color: product.listingType == ListingType.free
                                    ? const Color(0xFF2E7D32)
                                    : const Color(0xFF4A6580),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                l10n.marketAuthorPriceLabel(
                                  product.listingType == ListingType.free
                                      ? l10n.marketPriceFree
                                      : product.isNegotiable
                                          ? l10n.marketNegotiable
                                          : '${product.price.toCurrency(ctx, from: product.currency)}/${product.unit}',
                                ),
                                style: AdaptiveFonts.soraLike(
                                  fontSize: 14,
                                  color: product.listingType == ListingType.free
                                      ? const Color(0xFF2E7D32)
                                      : const Color(0xFF3D5A73),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      // Quantity stepper
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.marketQuantityLabel,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 15,
                              color: const Color(0xFF3D5A73),
                            ),
                          ),
                          if (product.availableQuantity != null)
                            Text(
                              l10n.marketAvailableQty(product.availableQuantity!.toString()),
                              style: AdaptiveFonts.soraLike(
                                fontSize: 13,
                                color: const Color(0xFF667A8F),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            color: proposalQty > 1
                                ? const Color(0xFF2E6DA4)
                                : const Color(0xFFB0C4D8),
                            onPressed: proposalQty > 1
                                ? () => setSheetState(() => proposalQty--)
                                : null,
                          ),
                          Container(
                            constraints: const BoxConstraints(minWidth: 52),
                            alignment: Alignment.center,
                            child: Text(
                              '$proposalQty',
                              style: AdaptiveFonts.soraLike(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1E3552),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            color: proposalQty < maxQty
                                ? const Color(0xFF2E6DA4)
                                : const Color(0xFFB0C4D8),
                            onPressed: proposalQty < maxQty
                                ? () => setSheetState(() => proposalQty++)
                                : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Price mode toggle
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setSheetState(() => priceIsPerUnit = true),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  color: priceIsPerUnit
                                      ? const Color(0xFF2E6DA4)
                                      : Colors.white,
                                  borderRadius: const BorderRadius.horizontal(
                                    left: Radius.circular(10),
                                  ),
                                  border: Border.all(
                                    color: priceIsPerUnit
                                        ? const Color(0xFF2E6DA4)
                                        : const Color(0xFFD6E0EA),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  l10n.marketPricePerUnit,
                                  style: AdaptiveFonts.soraLike(
                                    fontSize: 14,
                                    color: priceIsPerUnit
                                        ? Colors.white
                                        : const Color(0xFF3D5A73),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setSheetState(() => priceIsPerUnit = false),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  color: !priceIsPerUnit
                                      ? const Color(0xFF2E6DA4)
                                      : Colors.white,
                                  borderRadius: const BorderRadius.horizontal(
                                    right: Radius.circular(10),
                                  ),
                                  border: Border.all(
                                    color: !priceIsPerUnit
                                        ? const Color(0xFF2E6DA4)
                                        : const Color(0xFFD6E0EA),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  l10n.marketTotalPrice,
                                  style: AdaptiveFonts.soraLike(
                                    fontSize: 14,
                                    color: !priceIsPerUnit
                                        ? Colors.white
                                        : const Color(0xFF3D5A73),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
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
                          hintText: priceIsPerUnit
                              ? l10n.marketPricePerUnitHint
                              : l10n.marketTotalPriceHint,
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
                          if (raw.isEmpty) return l10n.commonRequired;
                          final parsed = double.tryParse(raw.replaceAll(',', '.'));
                          if (parsed == null || parsed <= 0) {
                            return l10n.commonErrorInvalidAmount;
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
                          hintText: l10n.commonYourMessageHint,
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
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.commonErrorInvalidAmount)),
                              );
                              return;
                            }

                            final capturedQty = proposalQty;
                            final capturedPerUnit = priceIsPerUnit;

                            try {
                              final currentLocation = _currentUserLocation();
                              final interactionResult =
                                  await getIt<ApplyForProductUseCase>()(ApplyForProductParams(
                                productId: product.id,
                                interactionType: 'proposal',
                                message: messageText,
                                expectedPrice: parsedPrice,
                                requestedQuantity: capturedQty,
                                priceIsPerUnit: capturedPerUnit,
                                latitude: currentLocation?.latitude,
                                longitude: currentLocation?.longitude,
                              ));
                              final interactionId = interactionResult.fold(
                                (failure) => throw failure,
                                (v) => v,
                              );
                              if (interactionId == null || interactionId.trim().isEmpty) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(AppLocalizations.of(context)!.marketProposalError)),
                                  );
                                }
                                return;
                              }
                              await _sendInteractionSystemMessageForProduct(
                                product: product,
                                interactionType: 'proposal',
                                interactionId: interactionId,
                                expectedPrice: parsedPrice,
                                requestedQuantity: capturedQty,
                                priceIsPerUnit: capturedPerUnit,
                              );
                            } catch (error) {
                              if (!mounted) return;
                              if (_isDuplicateProposalError(error.toString())) {
                                _showDuplicateProposalDialog(context, error.toString());
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(AppLocalizations.of(context)!.marketErrorSendProposal(error.toString())),
                                  ),
                                );
                              }
                              return;
                            }

                            if (!mounted) return;
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                            final offered = priceText.trim();
                            final message = messageText.trim();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  message.isEmpty
                                      ? l10n.marketProposalSentWithOffer(offered)
                                  : l10n.marketProposalSent,
                            ),
                          ),
                        );
                        await _loadInteractions();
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
                        l10n.jobsSendOffer,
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
      },
    );
  }

  Future<void> _showResponseSheet(Product product) async {
    final formKey = GlobalKey<FormState>();
    var messageText = '';
    var requestedQuantity = 1;
    final availableQty = product.availableQuantity;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(sheetContext)!;
        return StatefulBuilder(
          builder: (statefulContext, setSheetState) {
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
                    l10n.jobsRequestDealTitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.serviceRequestDealSheetSubtitle,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF667A8F),
                    ),
                  ),
                  if (availableQty != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.commonQuantity,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 16,
                            color: const Color(0xFF2A3F57),
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove),
                              onPressed: requestedQuantity > 1
                                  ? () => setSheetState(() => requestedQuantity--)
                                  : null,
                            ),
                            Text(
                              '$requestedQuantity',
                              style: AdaptiveFonts.soraLike(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF2A3F57),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add),
                              onPressed: requestedQuantity < availableQty
                                  ? () => setSheetState(() => requestedQuantity++)
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                    Text(
                      l10n.marketAvailableQty(availableQty.toString()),
                      style: AdaptiveFonts.soraLike(
                        fontSize: 13,
                        color: const Color(0xFF7A8EA4),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    maxLines: 4,
                    onChanged: (value) => messageText = value,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      color: const Color(0xFF2A3F57),
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.commonYourMessageHint,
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
                          final interactionId =
                              await getIt<ApplyForProductUseCase>()(ApplyForProductParams(
                            productId: product.id,
                            interactionType: 'response',
                            message: messageText,
                            requestedQuantity: requestedQuantity,
                            latitude: currentLocation?.latitude,
                            longitude: currentLocation?.longitude,
                          )).then((r) => r.fold((f) => throw f, (v) => v));
                          if (interactionId == null || interactionId.trim().isEmpty) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(AppLocalizations.of(context)!.marketRequestError)),
                              );
                            }
                            return;
                          }
                          await _sendInteractionSystemMessageForProduct(
                            product: product,
                            interactionType: 'response',
                            interactionId: interactionId,
                            requestedQuantity: requestedQuantity,
                          );
                        } catch (error) {
                          if (!mounted) return;
                          final msg = AppLocalizations.of(context)!.marketErrorSendResponse(error.toString());
                          if (_isDuplicateProposalError(error.toString())) {
                            _showDuplicateProposalDialog(context, error.toString());
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          }
                          return;
                        }

                        if (!mounted) return;
                        if (!sheetContext.mounted) return;
                        Navigator.of(sheetContext).pop();
                        final message = messageText.trim();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              message.isEmpty
                                  ? l10n.marketResponseSentTo(product.ownerName)
                                  : l10n.marketResponseSent,
                            ),
                          ),
                        );
                        await _loadInteractions();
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
                        l10n.commonSendRequest,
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
      },
    );
  }
}





class _RoutePoint {
  final double latitude;
  final double longitude;

  const _RoutePoint({required this.latitude, required this.longitude});
}

class _OwnerInteractionPoint {
  final _RoutePoint point;
  final ProductInteractionsFilter interactionType;

  const _OwnerInteractionPoint({
    required this.point,
    required this.interactionType,
  });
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

class _YandexPinIcons {
  final yandex.PlacemarkIcon productIcon;
  final yandex.PlacemarkIcon userIcon;
  final yandex.PlacemarkIcon responseIcon;
  final yandex.PlacemarkIcon proposalIcon;
  final yandex.PlacemarkIcon questionIcon;

  const _YandexPinIcons({
    required this.productIcon,
    required this.userIcon,
    required this.responseIcon,
    required this.proposalIcon,
    required this.questionIcon,
  });
}

