import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geocoding/geocoding.dart' hide Location;
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:locallink/l10n/app_localizations.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/services/ai_image_analysis_service.dart';
import '../../../../shared/widgets/ai_regeneration_widget.dart';
import '../../../../shared/widgets/image_picker_widget.dart';
import '../../../../shared/widgets/contact_mode_selector.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/utils/post_success_map_navigation.dart';
import '../../../map/utils/map_marker_generator.dart';
import '../../data/datasources/market_remote_datasource.dart';
import '../../domain/entities/listing_type.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_image.dart';
import '../bloc/market_post_bloc.dart';
import '../bloc/market_post_event.dart';
import '../bloc/market_post_state.dart';
import '../../../map/presentation/widgets/post_fullscreen_location_picker.dart';
import '../widgets/post_listing/post_listing_gallery.dart';
import '../widgets/post_listing/post_listing_inputs.dart';
import '../widgets/post_listing_map_section.dart';

class PostListingPage extends StatefulWidget {
  final String? initialCategoryId;
  final String? initialCategoryName;
  final String? initialListingType;
  final String? productId;
  final bool isRequest;
  final double? initialLatitude;
  final double? initialLongitude;

  const PostListingPage({
    super.key,
    this.initialCategoryId,
    this.initialCategoryName,
    this.initialListingType,
    this.productId,
    this.isRequest = false,
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  State<PostListingPage> createState() => _PostListingPageState();
}

class _PostListingPageState extends State<PostListingPage> {
  static const double _backSwipeHotZoneLeft = 22;
  static const double _backSwipeHotZoneWidth = 132;
  static const double _backSwipeVelocityThreshold = 320;
  static const double _backSwipeDistanceThreshold = 56;
  static const int _maxImages = 7;
  static const LatLng _defaultMapCenter = LatLng(41.2995, 69.2401);
  static const double _selectionMaxZoom = 20;
  static const double _initialSelectionZoom = 19.2;
  static const double _metaControlWidth = 176;
  static const double _priceWithUnitControlWidth = 248;
  static const double _maxBudgetValue = 99999999999.99;
  static const double _metaRightInset = 0;
  static const double _metaRightShift = 0;
  static const double _priceRowRightNudge = 6;
  static const Duration _deferredMapLoadDelay = Duration(milliseconds: 120);
  static const Duration _mapSelectionIdleDelay = Duration(seconds: 2);
  static const Duration _mapAutoHideDelay = Duration(seconds: 3);
  static const Duration _minReverseGeocodeInterval = Duration(
    milliseconds: 1200,
  );
  static const double _minReverseGeocodeDistanceKm = 0.06;
  static const int _maxReverseGeocodeCacheEntries = 48;
  static Uint8List? _cachedYandexUserLocationBytes;
  static Future<void>? _yandexIconsLoadFuture;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _locationController = TextEditingController();
  final _unitController = TextEditingController(text: 'item');
  final _availableQuantityController = TextEditingController();

  static const List<String> _unitKeys = [
    'item',
    'kg',
    'liter',
    'pack',
    'box',
    'set',
  ];

  Map<String, String> _buildUnitOptions(AppLocalizations l10n) => {
    'item': l10n.marketUnitItem,
    'kg': l10n.marketUnitKg,
    'liter': l10n.marketUnitLiter,
    'pack': l10n.marketUnitPack,
    'box': l10n.marketUnitBox,
    'set': l10n.marketUnitSet,
  };

  final ImagePicker _imagePicker = ImagePicker();
  final PageController _photoPageController = PageController();
  final ValueNotifier<int> _currentPhotoNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _isResolvingLocationNotifier = ValueNotifier<bool>(
    false,
  );

  GoogleMapController? _googleMapController;
  yandex.YandexMapController? _yandexMapController;
  double _mapZoom = 14;
  LatLng _mapCenter = _defaultMapCenter;

  final List<XFile> _selectedImages = <XFile>[];
  final List<ProductImage> _existingImages = <ProductImage>[];

  Timer? _mapSelectionDebounce;
  Timer? _mapAutoHideTimer;
  Location? _lastReverseGeocodeLocation;
  DateTime? _lastReverseGeocodeAt;
  int _activeReverseGeocodeRequestId = 0;
  final Map<String, String> _reverseGeocodeCache = <String, String>{};
  bool _isBackSwipeCandidate = false;
  double _backSwipeDx = 0;

  ListingType _listingType = ListingType.sell;
  String? _categoryId;
  String? _categoryName;
  String? _aiBadge;
  String _priceType = 'specify';
  double? _selectedLatitude;
  double? _selectedLongitude;
  bool _isLoading = false;
  bool _isInteractiveMapEnabled = false;
  bool _isMapReady = false;
  bool _isMapLocationLocked = false;
  bool _effectiveIsRequest = false;
  bool _isAnalyzingImages = false;
  String _contactPhoneMode = 'registered';
  String? _customPhone;
  Uint8List? _yandexUserLocationBytes;
  PostPickerMapMode _pickerMapMode = PostPickerMapMode.hybrid;


  @override
  void initState() {
    super.initState();
    unawaited(AppImagePicker.prewarm());
    _categoryId = widget.initialCategoryId;
    _categoryName = widget.initialCategoryName;
    _listingType = _resolveInitialListingType(widget.initialListingType);
    _effectiveIsRequest = widget.isRequest;

    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _selectedLatitude = widget.initialLatitude;
      _selectedLongitude = widget.initialLongitude;
      _mapCenter = LatLng(widget.initialLatitude!, widget.initialLongitude!);
    }

    if (widget.productId != null && widget.productId!.isNotEmpty) {
      unawaited(_loadProductData());
    }

    // Auto-enable the map on open, same as service/job posting pages
    _enableInteractiveMap();
  }

  void _enableInteractiveMap() {
    if (_isInteractiveMapEnabled) {
      return;
    }

    setState(() {
      _isInteractiveMapEnabled = true;
      _isMapReady = false;
    });

    _scheduleDeferredMapLoad();
  }

  void _unlockMapLocation() {
    if (!_isMapLocationLocked) return;
    setState(() {
      _isMapLocationLocked = false;
      _isInteractiveMapEnabled = true;
      _isMapReady = true;
    });
  }

  void _scheduleDeferredMapLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(_deferredMapLoadDelay);
      if (!mounted || !_isInteractiveMapEnabled) return;

      setState(() {
        _isMapReady = true;
      });

      if (_selectedMapRegion() == MapRegion.postSoviet) {
        _prepareYandexPickerIcons();
      }

      if (_selectedLatitude == null && _selectedLongitude == null) {
        // No location yet — position map at user's current location
        if (widget.initialLatitude != null && widget.initialLongitude != null) {
          if (mounted) {
            setState(() {
              _mapCenter = LatLng(widget.initialLatitude!, widget.initialLongitude!);
              _mapZoom = _selectionMaxZoom;
              _selectedLatitude = widget.initialLatitude;
              _selectedLongitude = widget.initialLongitude;
              _isMapLocationLocked = true;
            });
          }
        } else {
          _applyInitialMapPositionFromCachedLocation();
        }
      } else {
        // Coordinates already known (edit mode / deep link) — lock map
        if (mounted) setState(() => _isMapLocationLocked = true);
      }
    });
  }

  void _applyInitialMapPositionFromCachedLocation() {
    final current = _locationService().currentLocation;
    if (current == null || !mounted) {
      return;
    }

    setState(() {
      _mapCenter = LatLng(current.latitude, current.longitude);
      _mapZoom = _initialSelectionZoom;
    });
  }

  Future<void> _prepareYandexPickerIcons() async {
    if (_cachedYandexUserLocationBytes != null) {
      if (!mounted) return;
      setState(() {
        _yandexUserLocationBytes = _cachedYandexUserLocationBytes;
      });
      return;
    }

    _yandexIconsLoadFuture ??= _loadAndCacheYandexPickerIcons();

    try {
      await _yandexIconsLoadFuture;
    } catch (_) {}

    if (!mounted) return;
    if (_cachedYandexUserLocationBytes == null) {
      return;
    }

    setState(() {
      _yandexUserLocationBytes = _cachedYandexUserLocationBytes;
    });
  }

  static Future<void> _loadAndCacheYandexPickerIcons() async {
    try {
      final userDot = await MapMarkerGenerator.generateUserLocationIcon();
      _cachedYandexUserLocationBytes = userDot;
    } finally {
      _yandexIconsLoadFuture = null;
    }
  }

  @override
  void dispose() {
    _mapSelectionDebounce?.cancel();
    _mapAutoHideTimer?.cancel();

    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _locationController.dispose();
    _unitController.dispose();
    _availableQuantityController.dispose();
    _photoPageController.dispose();
    _currentPhotoNotifier.dispose();
    _isResolvingLocationNotifier.dispose();
    _yandexMapController = null;
    _googleMapController = null;
    super.dispose();
  }

  Future<void> _loadProductData() async {
    setState(() => _isLoading = true);
    try {
      final datasource = getIt<MarketRemoteDataSource>();
      final product = await datasource.getProductDetails(widget.productId!);

      _titleController.text = product.title;
      _descriptionController.text = product.description;
      _priceType = product.isNegotiable ? 'negotiable' : 'specify';
      _priceController.text = product.isNegotiable ? '' : _formatBudgetForInput(product.price);
      _locationController.text = product.location;
      _unitController.text = product.unit;
      _availableQuantityController.text =
          product.availableQuantity?.toString() ?? '';
      _selectedLatitude = product.latitude;
      _selectedLongitude = product.longitude;
      _listingType = product.listingType;
      _categoryId = product.categoryId;
      _effectiveIsRequest = product.isRequest;
      _aiBadge = product.aiBadge;
      _contactPhoneMode = product.contactPhoneMode;
      _customPhone = product.customPhone;
      _existingImages
        ..clear()
        ..addAll(product.images);

      if (_selectedLatitude != null && _selectedLongitude != null) {
        _mapCenter = LatLng(_selectedLatitude!, _selectedLongitude!);
        _mapZoom = _selectionMaxZoom;
      }

      if (!mounted) return;
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.marketLoadFailed(error.toString()))));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MarketPostBloc>(),
      child: WillPopScope(
        onWillPop: () async {
          await _navigateBackToMarket(context);
          return false;
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFF1F5FA),
          extendBody: true,
          body: BlocConsumer<MarketPostBloc, MarketPostState>(
            listener: (context, state) {
              if (state is MarketPostSuccess) {
                unawaited(_handlePostSuccess(context, state.product));
              }

              if (state is MarketPostError) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(state.message)));
              }
            },
            builder: (context, state) {
              if (state is MarketPostLoading || _isLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              return Form(
                key: _formKey,
                child: Stack(
                  children: [
                    SafeArea(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PostListingPhotoGallery(
                              photoItems: [
                                ..._existingImages.map(PostListingPhotoItem.existing),
                                ..._selectedImages.map(PostListingPhotoItem.selected),
                              ],
                              isAnalyzingImages: _isAnalyzingImages,
                              pageController: _photoPageController,
                              currentPhotoNotifier: _currentPhotoNotifier,
                              maxImages: _maxImages,
                              onPickImages: _pickImages,
                              onDeletePhoto: (item) {
                                setState(() {
                                  if (item.isExisting) {
                                    _existingImages.remove(item.existing);
                                  } else {
                                    _selectedImages.remove(item.selected);
                                  }
                                });
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                20,
                                20,
                                40,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildAiRegenerationSection(),
                                  PostListingTitleInput(
                                    controller: _titleController,
                                    isAnalyzing: _isAnalyzingImages,
                                  ),
                                  const SizedBox(height: 20),
                                  PostListingDescriptionInput(
                                    controller: _descriptionController,
                                    isAnalyzing: _isAnalyzingImages,
                                  ),
                                  const SizedBox(height: 22),
                                  RepaintBoundary(
                                    child: PostListingMapSection(
                                      selectionPinAssetPath:
                                          _selectionPinAssetPath(),
                                      isInteractiveMapEnabled:
                                          _isInteractiveMapEnabled,
                                      isMapReady: _isMapReady,
                                      selectedLatitude: _selectedLatitude,
                                      selectedLongitude: _selectedLongitude,
                                      mapCenter: _mapCenter,
                                      mapZoom: _mapZoom,
                                      selectedRegion: _selectedMapRegion(),
                                      currentLocation:
                                          _locationService().currentLocation,
                                      yandexUserLocationBytes:
                                          _yandexUserLocationBytes,
                                      yandexUserLocationPixelRatio:
                                          WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio,
                                      onEnableInteractiveMap:
                                          _enableInteractiveMap,
                                      isMapLocked: _isMapLocationLocked,
                                      onUnlockMap: _unlockMapLocation,
                                      onYandexMapCreated:
                                          _handleYandexMapCreated,
                                      onGoogleMapCreated:
                                          _handleGoogleMapCreated,
                                      onMapTap: _handleMapTap,
                                      onMapCameraMove: _handleMapCameraMove,
                                      onMapCameraIdle:
                                          _scheduleCenterSelectionCommit,
                                      onMoveToMyLocation: () =>
                                          unawaited(_moveToMyLocation()),
                                      onOpenFullscreenPicker:
                                          _openFullscreenMapPicker,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _buildLocationCaption(),
                                  const SizedBox(height: 18),
                                  _buildPriceRow(),
                                  const SizedBox(height: 14),
                                  _buildAvailableQuantityRow(),
                                  const SizedBox(height: 28),
                                  ContactModeSelector(
                                    initialMode: _contactPhoneMode,
                                    initialCustomPhone: _customPhone,
                                    onModeChanged: (val) => setState(() => _contactPhoneMode = val),
                                    onPhoneChanged: (val) => setState(() => _customPhone = val),
                                  ),
                                  const SizedBox(height: 28),
                                  _buildPublishButton(context),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: SafeArea(
                        bottom: false,
                        child: _buildStickyBackButton(context),
                      ),
                    ),
                    _buildBackSwipeHotZone(),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _prepareForExitNavigation() async {
    _mapAutoHideTimer?.cancel();

    if (!_isInteractiveMapEnabled && !_isMapReady) {
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isInteractiveMapEnabled = false;
      _isMapReady = false;
    });

    await Future<void>.delayed(const Duration(milliseconds: 16));
  }

  Future<void> _navigateBackToMarket(BuildContext context) async {
    await _prepareForExitNavigation();

    if (!context.mounted) return;

    if (Navigator.of(context).canPop()) {
      context.pop();
      return;
    }

    final categoryId = widget.initialCategoryId;
    if (categoryId != null && categoryId.isNotEmpty) {
      context.go(
        '/market?categoryId=${Uri.encodeComponent(categoryId)}&restoreParent=1',
      );
      return;
    }

    context.go('/market');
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
      _isBackSwipeCandidate = false;
      _backSwipeDx = 0;
      return;
    }

    final velocity = details.primaryVelocity ?? 0;
    final draggedEnough = _backSwipeDx >= _backSwipeDistanceThreshold;
    _isBackSwipeCandidate = false;
    _backSwipeDx = 0;

    if (velocity > _backSwipeVelocityThreshold || draggedEnough) {
      unawaited(_navigateBackToMarket(context));
    }
  }

  void _handleBackSwipeCancel() {
    _isBackSwipeCandidate = false;
    _backSwipeDx = 0;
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


  String? _normalizeBadgeLabel(String? raw) {
    final value = (raw ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (value.isEmpty) {
      return null;
    }

    final firstChunk = value
        .split(RegExp(r'\s*(?:&|/|\||•|,)\s*'))
        .firstWhere((part) => part.trim().isNotEmpty, orElse: () => value)
        .trim();

    if (firstChunk.isEmpty) {
      return null;
    }

    const maxLength = 14;
    if (firstChunk.length <= maxLength) {
      return firstChunk;
    }

    return '${firstChunk.substring(0, maxLength - 1).trimRight()}…';
  }

  Future<void> _handleYandexMapCreated(
    yandex.YandexMapController controller,
  ) async {
    _yandexMapController = controller;

    final selected = _selectedLatitude != null && _selectedLongitude != null
        ? LatLng(_selectedLatitude!, _selectedLongitude!)
        : null;

    final initialTarget = selected ?? _mapCenter;
    await _safeMoveYandexCamera(
      yandex.CameraUpdate.newCameraPosition(
        yandex.CameraPosition(
          target: yandex.Point(
            latitude: initialTarget.latitude,
            longitude: initialTarget.longitude,
          ),
          zoom: _mapZoom,
        ),
      ),
    );
  }

  void _handleGoogleMapCreated(GoogleMapController controller) {
    _googleMapController = controller;
  }

  Widget _buildLocationCaption() {
    return ValueListenableBuilder<bool>(
      valueListenable: _isResolvingLocationNotifier,
      builder: (context, isResolving, _) {
        if (isResolving) {
          return const SizedBox(
            height: 18,
            child: Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        return ValueListenableBuilder<TextEditingValue>(
          valueListenable: _locationController,
          builder: (context, value, __) {
            final text = value.text.trim();
            if (text.isEmpty) {
              return const SizedBox.shrink();
            }

            return Row(
              children: [
                const Icon(
                  Icons.location_on,
                  size: 14,
                  color: Color(0xFF7A8EA4),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 14,
                      color: const Color(0xFF7A8EA4),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPriceRow() {
    if (_listingType == ListingType.free) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppLocalizations.of(context)!.marketPriceLabel,
            style: AdaptiveFonts.soraLike(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1E3552),
            ),
          ),
        SizedBox(
          width: _metaControlWidth,
          child: Container(
            height: 44,
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                'FREE',
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1E3552),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_priceType != 'negotiable') ...[
          _buildActualPriceInputRow(),
          const SizedBox(height: 14),
        ],
        _buildPriceTypeRow(),
      ],
    );
  }

  Widget _buildActualPriceInputRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          AppLocalizations.of(context)!.marketPriceLabel,
          style: AdaptiveFonts.soraLike(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E3552),
          ),
        ),
        SizedBox(
          width: _priceWithUnitControlWidth,
          child: Container(
            height: 44,
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SizedBox(
                  width: 88,
                  child: TextFormField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      const _ThousandsBudgetFormatter(),
                    ],
                    textAlign: TextAlign.right,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E3552),
                    ),
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF7A8EA4),
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.transparent,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                    ),
                    validator: (value) {
                      if (_priceType == 'negotiable') return null;
                      final parsed = _parseBudgetInput(value);
                      if (parsed == null ||
                          parsed < 0 ||
                          parsed > _maxBudgetValue) {
                        return AppLocalizations.of(context)!.marketRequired;
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'UZS',
                  style: AdaptiveFonts.soraLike(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF7A8EA4),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '/',
                  style: AdaptiveFonts.soraLike(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF7A8EA4),
                  ),
                ),
                const SizedBox(width: 2),
                _buildUnitSelectorButton(),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPriceTypeRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          _paymentTypeTitle(),
          style: AdaptiveFonts.soraLike(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E3552),
          ),
        ),
        SizedBox(
          width: _metaControlWidth,
          child: Container(
            height: 44,
            padding: const EdgeInsets.only(left: 12),
            decoration: const BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
            child: _buildPriceTypeSelectorButton(),
          ),
        ),
      ],
    );
  }

  Widget _buildPriceTypeSelectorButton() {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: _openPriceTypePicker,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  _priceTypeLabel(_priceType),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1E3552),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: Color(0xFF7A8EA4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPriceTypePicker() async {
    final selected = await _showMetaPickerSheet(
      title: _paymentTypeTitle(),
      selectedValue: _priceType,
      options: [
        _MetaOption('specify', _priceTypeLabel('specify')),
        _MetaOption('negotiable', _priceTypeLabel('negotiable')),
      ],
    );

    if (!mounted || selected == null || selected == _priceType) {
      return;
    }

    setState(() {
      _priceType = selected;
      if (selected == 'negotiable') {
        _priceController.clear();
      }
    });
  }

  String _priceTypeLabel(String value) {
    final l10n = AppLocalizations.of(context)!;
    return value == 'negotiable' ? l10n.marketNegotiable : l10n.marketSpecifyPrice;
  }

  String _paymentTypeTitle() {
    return AppLocalizations.of(context)!.marketPriceType;
  }

  Widget _buildAiRegenerationSection() {
    final locale = Localizations.maybeLocaleOf(context)?.languageCode ?? 'ru';
    final parsedPrice = _parseBudgetInput(_priceController.text);
    final contextType = switch (_listingType) {
      ListingType.sell => 'post_sell_item',
      ListingType.buy => 'post_request_to_buy',
      ListingType.free => _effectiveIsRequest
          ? 'post_request_free_stuff'
          : 'post_free_stuff',
    };

    return AiRegenerationWidget(
      images: _selectedImages,
      context: contextType,
      locale: locale,
      postingType: contextType,
      getPreviousContext: () => {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': parsedPrice,
        'price_type': _priceType,
        'unit': _resolvedUnitValue(),
        'available_quantity': _availableQuantityController.text.trim().isEmpty
            ? null
            : int.tryParse(_availableQuantityController.text.trim()),
        'currency': 'UZS',
        'location': _locationController.text.trim(),
        'listing_type': _listingType.name,
        'is_request': _effectiveIsRequest,
      },
      onRegenerated: (result) {
        setState(() {
          _titleController.text = result.title;
          _descriptionController.text = result.description;
          // Price
          if (result.price != null && result.price! > 0) {
            _priceController.text = _formatBudgetForInput(result.price!);
          }
          // Price type (specify vs negotiable)
          if (result.priceType == 'negotiable') {
            _priceType = 'negotiable';
            _priceController.clear();
          } else if (result.priceType == 'specify' && result.price != null) {
            _priceType = 'specify';
          }
          // Available quantity
          if (result.availableQuantity != null &&
              result.availableQuantity! > 0) {
            _availableQuantityController.text =
                result.availableQuantity.toString();
          }
          // Unit — only accepted known values
          const validUnits = {'item', 'kg', 'liter', 'pack', 'box', 'set'};
          if (result.unit != null &&
              validUnits.contains(result.unit!.toLowerCase())) {
            _unitController.text = result.unit!.toLowerCase();
          }
        });
      },
    );
  }

  Widget _buildAvailableQuantityRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          AppLocalizations.of(context)!.marketAvailable,
          style: AdaptiveFonts.soraLike(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1E3552),
          ),
        ),
        SizedBox(
          width: _metaControlWidth,
          child: Container(
            height: 44,
            padding: const EdgeInsets.only(left: 12, right: 12),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _availableQuantityController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.right,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E3552),
                    ),
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: AdaptiveFonts.soraLike(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF7A8EA4),
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.transparent,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                    ),
                    validator: (value) {
                      if (_effectiveIsRequest) {
                        return null;
                      }

                      final parsed = _parseAvailableQuantity(value);
                      if (parsed == null || parsed <= 0) {
                        return AppLocalizations.of(context)!.marketRequired;
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _unitSuffixLabel(),
                  style: AdaptiveFonts.soraLike(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF7A8EA4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _resolvedUnitValue() {
    final raw = _unitController.text.trim().toLowerCase();
    if (_unitKeys.contains(raw)) {
      return raw;
    }
    return 'item';
  }

  String _unitSuffixLabel() {
    final l10n = AppLocalizations.of(context)!;
    final selected = _resolvedUnitValue();
    return _buildUnitOptions(l10n)[selected] ?? selected;
  }

  Widget _buildUnitSelectorButton() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 66),
      child: IntrinsicWidth(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: _openUnitPicker,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _unitSuffixLabel(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E3552),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: Color(0xFF7A8EA4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openUnitPicker() async {
    final l10n = AppLocalizations.of(context)!;
    final unitOptions = _buildUnitOptions(l10n);
    final selected = await _showMetaPickerSheet(
      title: l10n.marketSelectUnit,
      selectedValue: _resolvedUnitValue(),
      options: unitOptions.entries
          .map((entry) => _MetaOption(entry.key, entry.value))
          .toList(growable: false),
    );

    if (!mounted || selected == null || selected == _resolvedUnitValue()) {
      return;
    }

    setState(() {
      _unitController.text = selected;
    });
  }

  Future<String?> _showMetaPickerSheet({
    required String title,
    required String selectedValue,
    required List<_MetaOption> options,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: false,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5DCE6),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final option in options)
                    InkWell(
                      onTap: () => Navigator.of(sheetContext).pop(option.value),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                option.label,
                                style: AdaptiveFonts.soraLike(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1E3552),
                                ),
                              ),
                            ),
                            Icon(
                              option.value == selectedValue
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                              size: 18,
                              color: option.value == selectedValue
                                  ? AppColors.primary
                                  : const Color(0xFF8AAFC8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPublishButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: () => _submit(context),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2E6DA4),
          disabledBackgroundColor: const Color(0xFF8AAFC8),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          widget.productId != null ? AppLocalizations.of(context)!.commonSave : AppLocalizations.of(context)!.commonPublish,
          style: AdaptiveFonts.soraLike(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildStickyBackButton(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => unawaited(_navigateBackToMarket(context)),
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


  Future<void> _pickImages() async {
    final currentTotal = _existingImages.length + _selectedImages.length;
    final remainingSlots = _maxImages - currentTotal;
    if (remainingSlots <= 0) {
      return;
    }

    final picked = await AppImagePicker.pickImages(
      context,
      picker: _imagePicker,
      remainingSlots: remainingSlots,
      imageQuality: 80,
      maxWidth: 800,
      maxHeight: 800,
      requestFullMetadata: false,
    );
    if (picked.isEmpty || !mounted) {
      return;
    }

    var showLimitNotice = false;
    final toAdd = <XFile>[];

    for (final image in picked) {
      if (_selectedImages.any((existing) => existing.path == image.path) ||
          toAdd.any((existing) => existing.path == image.path)) {
        continue;
      }

      if (toAdd.length >= remainingSlots) {
        showLimitNotice = true;
        break;
      }

      toAdd.add(image);
    }

    if (toAdd.isEmpty) {
      return;
    }

    setState(() {
      _selectedImages.addAll(toAdd);
    });

    if (showLimitNotice) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.marketTooManyPhotos)),
      );
    }

    unawaited(_analyzeImagesWithAi());
  }

  Future<void> _analyzeImagesWithAi() async {
    if (_selectedImages.isEmpty) return;

    setState(() => _isAnalyzingImages = true);

    try {
      final aiService = getIt<AiImageAnalysisService>();
      final contextType = switch (_listingType) {
        ListingType.sell => 'post_sell_item',
        ListingType.buy => 'post_request_to_buy',
        ListingType.free => _effectiveIsRequest
            ? 'post_request_free_stuff'
            : 'post_free_stuff',
      };
      
      final locale = Platform.localeName;
      final result = await aiService.analyze(
        _selectedImages,
        contextType,
        locale: locale,
        postingType: contextType,
      );

      if (!mounted || result == null) return;

      final filledFields = <String>[];

      setState(() {
        if (_titleController.text.trim().isEmpty && result.title.isNotEmpty) {
          _titleController.text = result.title;
          filledFields.add('title');
        }
        if (_descriptionController.text.trim().isEmpty &&
            result.description.isNotEmpty) {
          _descriptionController.text = result.description;
          filledFields.add('description');
        }
      });

      if (filledFields.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: AppColors.primaryLight,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context)!.aiFilledFields(filledFields.join(' & ')),
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint('🤖 AI analysis error in market form: $e');
    } finally {
      if (mounted) {
        setState(() => _isAnalyzingImages = false);
      }
    }
  }

  void _handleMapCameraMove({
    required LatLng center,
    required double zoom,
    bool isFinished = false,
  }) {
    if (_isMapLocationLocked) return;

    _mapAutoHideTimer?.cancel();
    _mapCenter = center;
    _mapZoom = zoom;

    if (isFinished) {
      _scheduleCenterSelectionCommit();
      return;
    }

    _mapSelectionDebounce?.cancel();
  }

  Future<void> _handleMapTap(LatLng latLng) async {
    if (_isMapLocationLocked) return;

    _mapSelectionDebounce?.cancel();
    _mapAutoHideTimer?.cancel();

    _mapCenter = latLng;

    await _animateToZoom(latLng, _mapZoom);
    _scheduleCenterSelectionCommit();
  }

  void _scheduleCenterSelectionCommit() {
    _mapSelectionDebounce?.cancel();
    _mapSelectionDebounce = Timer(_mapSelectionIdleDelay, () {
      unawaited(_commitSelectionFromCenter());
    });
  }

  Future<void> _commitSelectionFromCenter() async {
    final currentCenter = _mapCenter;
    final hasChanged =
        _selectedLatitude == null ||
        _selectedLongitude == null ||
        (_selectedLatitude! - currentCenter.latitude).abs() > 0.000001 ||
        (_selectedLongitude! - currentCenter.longitude).abs() > 0.000001;

    if (!hasChanged) {
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedLatitude = currentCenter.latitude;
      _selectedLongitude = currentCenter.longitude;
      _isMapLocationLocked = true;
    });

    if (_mapZoom < _selectionMaxZoom) {
      await _animateToZoom(currentCenter, _selectionMaxZoom);
      _mapZoom = _selectionMaxZoom;
    }

    await _resolveLocationName(target: currentCenter);
  }

  void _scheduleMapAutoHideAfterLocationResolved() {
    if (!_isInteractiveMapEnabled || !_isMapReady) {
      return;
    }

    if (_selectedLatitude == null || _selectedLongitude == null) {
      return;
    }

    _mapAutoHideTimer?.cancel();
    _mapAutoHideTimer = Timer(_mapAutoHideDelay, () {
      if (!mounted || !_isInteractiveMapEnabled) {
        return;
      }

      setState(() {
        _isInteractiveMapEnabled = false;
        _isMapReady = false;
      });
    });
  }

  Future<void> _animateToZoom(LatLng center, double zoom) async {
    if (_selectedMapRegion() == MapRegion.postSoviet) {
      await _safeMoveYandexCamera(
        yandex.CameraUpdate.newCameraPosition(
          yandex.CameraPosition(
            target: yandex.Point(
              latitude: center.latitude,
              longitude: center.longitude,
            ),
            zoom: zoom,
          ),
        ),
        animation: const yandex.MapAnimation(
          type: yandex.MapAnimationType.smooth,
          duration: 0.42,
        ),
      );
      return;
    }

    await _googleMapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: center, zoom: zoom),
      ),
    );
  }

  Future<void> _safeMoveYandexCamera(
    yandex.CameraUpdate cameraUpdate, {
    yandex.MapAnimation? animation,
  }) async {
    final controller = _yandexMapController;
    if (controller == null) {
      return;
    }

    try {
      await controller.moveCamera(cameraUpdate, animation: animation);
    } on MissingPluginException catch (_) {
      if (kDebugMode) {
        debugPrint('YandexMap moveCamera skipped: plugin channel unavailable');
      }
    } on PlatformException catch (_) {
      if (kDebugMode) {
        debugPrint('YandexMap moveCamera skipped: platform exception');
      }
    }
  }

  Future<void> _moveToMyLocation({
    bool forceMaxZoom = false,
    bool resolveAddress = true,
  }) async {
    final locationService = _locationService();
    Location? current = locationService.currentLocation;
    if (current == null) {
      final refreshed = await locationService.refreshLocation();
      current = refreshed.fold((_) => null, (value) => value);
    }

    if (current == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.marketLocationError)),
      );
      return;
    }

    final target = LatLng(current.latitude, current.longitude);
    setState(() {
      _mapCenter = target;
    });

    final targetZoom = forceMaxZoom
        ? _initialSelectionZoom
        : (_mapZoom < (_selectionMaxZoom - 1)
              ? _initialSelectionZoom
              : _mapZoom);
    await _animateToZoom(target, targetZoom);
    _mapZoom = targetZoom;

    if (resolveAddress) {
      _scheduleCenterSelectionCommit();
    }
  }

  Future<Location?> _requestCurrentLocationForPicker() async {
    final locationService = _locationService();
    final cached = locationService.currentLocation;
    if (cached != null) {
      return cached;
    }

    final refreshed = await locationService.refreshLocation();
    return refreshed.fold((_) => null, (value) => value);
  }

  Future<void> _openFullscreenMapPicker() async {
    final result = await Navigator.of(context).push<PostFullscreenLocationPickerResult>(
      MaterialPageRoute(
        builder: (_) => PostFullscreenLocationPicker(
          selectionPinAssetPath: _selectionPinAssetPath(),
          initialCenter: _mapCenter,
          initialZoom: _mapZoom,
          initialMapMode: _pickerMapMode,
          selectedRegion: _selectedMapRegion(),
          currentLocation: _locationService().currentLocation,
          requestCurrentLocation: _requestCurrentLocationForPicker,
        ),
        fullscreenDialog: true,
      ),
    );

    if (result == null || !mounted) {
      return;
    }

    _mapAutoHideTimer?.cancel();

    setState(() {
      _pickerMapMode = result.mapMode;
      _mapCenter = result.target;
      _mapZoom = result.zoom;
      _selectedLatitude = result.target.latitude;
      _selectedLongitude = result.target.longitude;
      _isMapLocationLocked = true;
    });

    await _animateToZoom(result.target, result.zoom);
    _mapZoom = result.zoom;
    final resolvedAddress = result.resolvedAddress?.trim();
    if (resolvedAddress != null && resolvedAddress.isNotEmpty) {
      _locationController.text = resolvedAddress;
    } else {
      await _resolveLocationName(target: result.target);
    }
  }

  LocationService _locationService() {
    try {
      return getIt<LocationService>();
    } catch (_) {
      return LocationService.instance;
    }
  }

  MapRegion _selectedMapRegion() {
    return _locationService().region;
  }

  Future<void> _resolveLocationName({LatLng? target}) async {
    final latitude = target?.latitude ?? _selectedLatitude;
    final longitude = target?.longitude ?? _selectedLongitude;
    if (latitude == null || longitude == null) {
      return;
    }

    if (_isResolvingLocationNotifier.value) {
      return;
    }

    final currentLocation = Location(latitude: latitude, longitude: longitude);
    final cacheKey = _buildReverseGeocodeCacheKey(latitude, longitude);
    final cachedAddress = _reverseGeocodeCache[cacheKey];
    if (cachedAddress != null && cachedAddress.trim().isNotEmpty) {
      _locationController.text = cachedAddress;
      _lastReverseGeocodeLocation = currentLocation;
      _lastReverseGeocodeAt = DateTime.now();
      return;
    }

    final now = DateTime.now();
    final lastLocation = _lastReverseGeocodeLocation;
    final lastAt = _lastReverseGeocodeAt;

    if (lastLocation != null && lastAt != null) {
      final movedKm = lastLocation.distanceTo(currentLocation);
      final tooSoon = now.difference(lastAt) < _minReverseGeocodeInterval;
      if (movedKm < _minReverseGeocodeDistanceKm && tooSoon) {
        return;
      }
    }

    final requestId = ++_activeReverseGeocodeRequestId;

    _isResolvingLocationNotifier.value = true;

    try {
      final placemarks = await placemarkFromCoordinates(latitude, longitude);

      if (!mounted || requestId != _activeReverseGeocodeRequestId) {
        return;
      }

      final place = placemarks.isNotEmpty ? placemarks.first : null;
      final parts = [
        place?.street,
        place?.subLocality,
        place?.locality,
        place?.administrativeArea,
      ].where((part) => (part ?? '').trim().isNotEmpty).cast<String>().toList();

      if (parts.isNotEmpty) {
        final resolvedAddress = parts.join(', ');
        _locationController.text = resolvedAddress;
        _reverseGeocodeCache[cacheKey] = resolvedAddress;
        if (_reverseGeocodeCache.length > _maxReverseGeocodeCacheEntries) {
          _reverseGeocodeCache.remove(_reverseGeocodeCache.keys.first);
        }
      }

      _lastReverseGeocodeLocation = currentLocation;
      _lastReverseGeocodeAt = DateTime.now();
    } catch (_) {
      if (!mounted || requestId != _activeReverseGeocodeRequestId) {
        return;
      }
    } finally {
      if (mounted && requestId == _activeReverseGeocodeRequestId) {
        _isResolvingLocationNotifier.value = false;
      }
    }
  }

  String _buildReverseGeocodeCacheKey(double latitude, double longitude) {
    final latBucket = latitude.toStringAsFixed(4);
    final lonBucket = longitude.toStringAsFixed(4);
    return '$latBucket,$lonBucket';
  }

  Future<void> _submit(BuildContext context) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedLatitude == null || _selectedLongitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.marketCurrentLocation)),
      );
      return;
    }

    final price = (_listingType == ListingType.free || _priceType == 'negotiable')
        ? 0.0
        : (_parseBudgetInput(_priceController.text.trim()) ?? 0.0);
    final unit = _resolvedUnitValue();
    final availableQuantity = _parseAvailableQuantity(
      _availableQuantityController.text.trim(),
    );
    final categoryId = widget.productId != null
        ? (_categoryId ?? widget.initialCategoryId ?? 'custom')
        : '';
    final aiBadge =
        _normalizeBadgeLabel(_aiBadge) ??
        (widget.productId != null ? _normalizeBadgeLabel(_categoryName) : null);

    final product = Product(
      id: widget.productId ?? 'local_${DateTime.now().millisecondsSinceEpoch}',
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      price: price,
      isNegotiable: _priceType == 'negotiable',
      currency: 'UZS',
      unit: unit,
      availableQuantity: _effectiveIsRequest ? null : availableQuantity,
      location: _locationController.text.trim(),
      latitude: _selectedLatitude,
      longitude: _selectedLongitude,
      createdAt: DateTime.now(),
      rating: 0,
      reviewsCount: 0,
      status: 'active',
      ownerId: null,
      ownerName: AppLocalizations.of(context)!.commonYou,
      ownerAvatarUrl: null,
      listingType: _listingType,
      categoryId: categoryId,
      images: List<ProductImage>.unmodifiable(_existingImages),
      isMine: true,
      aiBadge: aiBadge,
      contactPhoneMode: _contactPhoneMode,
      customPhone: _customPhone,
    );

    context.read<MarketPostBloc>().add(
      SubmitListing(
        product,
        imagePaths: _selectedImages.map((image) => image.path).toList(),
      ),
    );
  }

  Future<void> _handlePostSuccess(BuildContext context, Product product) async {
    final l10n = AppLocalizations.of(context)!;
    final message = widget.productId != null
        ? l10n.marketListingUpdated
        : l10n.marketListingPosted;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));

    await _prepareForExitNavigation();
    if (!context.mounted) {
      return;
    }

    if (product.latitude != null && product.longitude != null) {
      navigateToPostedListingOnMap(
        context: context,
        marker: mapMarkerFromProduct(product),
      );
      return;
    }

    if (Navigator.of(context).canPop()) {
      context.pop(true);
    } else {
      context.go('/market');
    }
  }

  String _formatBudgetForInput(double value) {
    final rounded = value.round().toString();
    return _ThousandsBudgetFormatter.formatRawDigits(rounded);
  }

  double? _parseBudgetInput(String? raw) {
    final digitsOnly = (raw ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return null;
    return double.tryParse(digitsOnly);
  }

  int? _parseAvailableQuantity(String? raw) {
    final digitsOnly = (raw ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) {
      return null;
    }
    return int.tryParse(digitsOnly);
  }

  ListingType _resolveInitialListingType(String? rawType) {
    switch ((rawType ?? '').toLowerCase()) {
      case 'buy':
        return ListingType.buy;
      case 'free':
        return ListingType.free;
      case 'sell':
      default:
        return ListingType.sell;
    }
  }

  String _selectionPinAssetPath() {
    switch (_listingType) {
      case ListingType.sell:
        return 'assets/pins/market_sell_pin.png';
      case ListingType.buy:
        return 'assets/pins/market_buy_pin.png';
      case ListingType.free:
        return 'assets/pins/market_free_pin.png';
    }
  }
}

class _ThousandsBudgetFormatter extends TextInputFormatter {
  const _ThousandsBudgetFormatter();

  static const String _separator = ',\u202F';

  static String formatRawDigits(String digits) {
    final normalized = digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (normalized.isEmpty) return '';

    final chunks = <String>[];
    for (int end = normalized.length; end > 0; end -= 3) {
      final start = (end - 3).clamp(0, end);
      chunks.insert(0, normalized.substring(start, end));
    }
    return chunks.join(_separator);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digitsOnly = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final formatted = formatRawDigits(digitsOnly);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}


class _MetaOption {
  final String value;
  final String label;

  const _MetaOption(this.value, this.label);
}
