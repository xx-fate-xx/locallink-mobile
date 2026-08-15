import 'dart:async';
import 'dart:io';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geocoding/geocoding.dart' hide Location;
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../app/di/injection.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/services/ai_image_analysis_service.dart';
import '../../../../shared/services/live_listing_manager.dart';
import '../../../../shared/utils/image_picker_helper.dart';
import '../../../../shared/utils/location_picker_helper.dart';
import '../../../../shared/widgets/full_screen_photo_viewer.dart';
import '../../../../shared/widgets/image_picker_widget.dart';
import '../../../../shared/widgets/ai_regeneration_widget.dart';
import '../../../../shared/widgets/contact_mode_selector.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/presentation/bloc/map_markers_bloc.dart';
import '../../../map/presentation/bloc/map_markers_event.dart';
import '../../../map/presentation/utils/post_success_map_navigation.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/widgets/post_fullscreen_location_picker.dart';
import '../../../map/utils/map_marker_generator.dart';
import '../../domain/entities/service.dart';
import '../../domain/usecases/get_service_details_usecase.dart';
import '../../../market/presentation/widgets/post_listing_map_section.dart';
import '../../../../shared/widgets/location_type_toggle.dart';
import '../bloc/service_post_bloc.dart';
import '../bloc/service_post_event.dart';
import '../bloc/service_post_state.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../currency/presentation/bloc/currency_bloc.dart';
import 'package:locallink/l10n/app_localizations.dart';

class PostServicePage extends StatelessWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? serviceId;

  const PostServicePage({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.serviceId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ServicePostBloc>(),
      child: _PostServiceView(
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
        serviceId: serviceId,
      ),
    );
  }
}

class _PostServiceView extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? serviceId;

  const _PostServiceView({
    this.initialLatitude,
    this.initialLongitude,
    this.serviceId,
  });

  @override
  State<_PostServiceView> createState() => _PostServiceViewState();
}

class _PostServiceViewState extends State<_PostServiceView> {
  static const double _backSwipeHotZoneLeft = 22;
  static const double _backSwipeHotZoneWidth = 132;
  static const double _backSwipeVelocityThreshold = 320;
  static const double _backSwipeDistanceThreshold = 56;
  static const int _maxImages = 7;
  static const int _maxUploadImageBytes = 5 * 1024 * 1024;
  static const List<String> _allowedImageExtensions = <String>[
    'jpg',
    'jpeg',
    'png',
    'webp',
  ];
  static const LatLng _defaultMapCenter = LatLng(41.2995, 69.2401);
  static const double _selectionMaxZoom = 20;
  static const double _initialSelectionZoom = 19.2;
  static const Duration _deferredMapLoadDelay = Duration(milliseconds: 120);
  static const Duration _mapSelectionIdleDelay = Duration(seconds: 2);
  static const Duration _mapAutoHideDelay = Duration(seconds: 3);
  static const Duration _minReverseGeocodeInterval = Duration(milliseconds: 1200);
  static const double _minReverseGeocodeDistanceKm = 0.06;
  static const int _maxReverseGeocodeCacheEntries = 48;
  static Uint8List? _cachedYandexUserLocationBytes;
  static Future<void>? _yandexIconsLoadFuture;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _priceKey = GlobalKey<FormFieldState>();
  final _locationController = TextEditingController();
  final _photoCaptionController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final PageController _photoPageController = PageController();
  final ValueNotifier<int> _currentPhotoNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _isResolvingLocationNotifier =
      ValueNotifier<bool>(false);

  bool _isAnalyzingImages = false;
  bool _isLoading = false;
  String _listingType = 'offer';
  String _selectedCategoryId = '';
  final List<_WeekdayScheduleDraft> _scheduleDrafts = <_WeekdayScheduleDraft>[
    _WeekdayScheduleDraft(dayCode: 'monday'),
    _WeekdayScheduleDraft(dayCode: 'tuesday'),
    _WeekdayScheduleDraft(dayCode: 'wednesday'),
    _WeekdayScheduleDraft(dayCode: 'thursday'),
    _WeekdayScheduleDraft(dayCode: 'friday'),
    _WeekdayScheduleDraft(dayCode: 'saturday'),
    _WeekdayScheduleDraft(dayCode: 'sunday'),
  ];
  bool _is24x7 = false;

  final List<XFile> _selectedImages = <XFile>[];
  GoogleMapController? _googleMapController;
  yandex.YandexMapController? _yandexMapController;
  double _mapZoom = 14;
  LatLng _mapCenter = _defaultMapCenter;
  double? _selectedLatitude;
  double? _selectedLongitude;
  String _locationPickType = 'static';
  String _priceTypeUi = 'fixed';
  String _contactPhoneMode = 'registered';
  String? _customPhone;
  bool get _isNegotiable => _priceTypeUi == 'negotiable';
  bool _isInteractiveMapEnabled = false;
  bool _isMapLocationLocked = false;
  bool _isMapReady = false;
  Uint8List? _yandexUserLocationBytes;
  PostPickerMapMode _pickerMapMode = PostPickerMapMode.hybrid;
  Timer? _mapSelectionDebounce;
  Timer? _mapAutoHideTimer;
  Location? _lastReverseGeocodeLocation;
  DateTime? _lastReverseGeocodeAt;
  int _activeReverseGeocodeRequestId = 0;
  final Map<String, String> _reverseGeocodeCache = <String, String>{};
  bool _isBackSwipeCandidate = false;
  double _backSwipeDx = 0;

  @override
  void initState() {
    super.initState();
    unawaited(AppImagePicker.prewarm());
    _selectedCategoryId = '';
    _enableInteractiveMap();
    if (widget.serviceId != null) {
      _loadServiceData();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _locationController.dispose();
    _photoCaptionController.dispose();
    _photoPageController.dispose();
    _currentPhotoNotifier.dispose();
    _isResolvingLocationNotifier.dispose();
    _mapSelectionDebounce?.cancel();
    _mapAutoHideTimer?.cancel();
    _yandexMapController = null;
    _googleMapController = null;
    super.dispose();
  }

  double? _parsePrice(String raw) {
    final digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return null;
    return double.tryParse(digitsOnly);
  }

  String _formatPriceForInput(double value) {
    final rounded = value.round().toString();
    return _ThousandsBudgetFormatter.formatRawDigits(rounded);
  }

  void _navigateBackToServices() {
    final openedFromMap =
        GoRouterState.of(context).uri.queryParameters['source'] == 'map';
    if (openedFromMap) {
      context.go('/map');
      return;
    }

    context.go('/services');
  }

  Future<void> _loadServiceData() async {
    if (widget.serviceId == null) return;

    setState(() => _isLoading = true);
    try {
      final result = await getIt<GetServiceDetailsUseCase>()(widget.serviceId!);

      if (!mounted) return;

      result.fold(
        (failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(failure.message)),
          );
        },
        (service) {
          _titleController.text = service.title;
          _descriptionController.text = service.description;
          _locationController.text = service.location;
          _selectedCategoryId = service.categoryId;
          _priceTypeUi = service.priceType;
          _listingType = service.listingType;
          _locationPickType = service.locationType;
          _contactPhoneMode = service.contactPhoneMode;
          _customPhone = service.customPhone;
          _selectedLatitude = service.latitude;
          _selectedLongitude = service.longitude;

          if (service.price > 0) {
            _priceController.text = _formatPriceForInput(service.price);
          }

          if (_selectedLatitude != null && _selectedLongitude != null) {
            _mapCenter = LatLng(_selectedLatitude!, _selectedLongitude!);
            _mapZoom = _selectionMaxZoom;
            _isMapLocationLocked = true;
          }

          // Restore schedule from existing service
          if (service.schedule.isNotEmpty) {
            _is24x7 = _detectIs24x7(service.schedule);
            if (!_is24x7) {
              for (final entry in service.schedule) {
                final idx = _scheduleDrafts.indexWhere(
                  (d) => d.dayCode == entry.day.trim().toLowerCase(),
                );
                if (idx == -1) continue;
                _scheduleDrafts[idx].enabled = true;
                _scheduleDrafts[idx].from = _parseTimeFromString(entry.from);
                _scheduleDrafts[idx].to = _parseTimeFromString(entry.to);
                if (entry.lunchFrom != null && entry.lunchTo != null) {
                  _scheduleDrafts[idx].lunchEnabled = true;
                  _scheduleDrafts[idx].lunchFrom =
                      _parseTimeFromString(entry.lunchFrom!);
                  _scheduleDrafts[idx].lunchTo =
                      _parseTimeFromString(entry.lunchTo!);
                }
              }
            }
          }

          setState(() {});
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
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
      _navigateBackToServices();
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
    if (!_isMapLocationLocked) {
      return;
    }

    setState(() {
      _isMapLocationLocked = false;
      _isInteractiveMapEnabled = true;
      _isMapReady = true;
    });
  }

  void _scheduleDeferredMapLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(_deferredMapLoadDelay);
      if (!mounted || !_isInteractiveMapEnabled) {
        return;
      }

      setState(() {
        _isMapReady = true;
      });

      if (_selectedMapRegion() == MapRegion.postSoviet) {
        _prepareYandexPickerIcons();
      }

      if (_selectedLatitude == null && _selectedLongitude == null) {
        if (widget.initialLatitude != null && widget.initialLongitude != null) {
          setState(() {
            _mapCenter = LatLng(widget.initialLatitude!, widget.initialLongitude!);
            _mapZoom = _selectionMaxZoom;
            _selectedLatitude = widget.initialLatitude;
            _selectedLongitude = widget.initialLongitude;
            _isMapLocationLocked = true;
          });
        } else {
          _applyInitialMapPositionFromCachedLocation();
        }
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
    final dpr =
        WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;

    if (_cachedYandexUserLocationBytes != null) {
      if (!mounted) {
        return;
      }
      setState(() {
        _yandexUserLocationBytes = _cachedYandexUserLocationBytes;
      });
      return;
    }

    _yandexIconsLoadFuture ??= _loadAndCacheYandexPickerIcons(pixelRatio: dpr);

    try {
      await _yandexIconsLoadFuture;
    } catch (_) {}

    if (!mounted || _cachedYandexUserLocationBytes == null) {
      return;
    }

    setState(() {
      _yandexUserLocationBytes = _cachedYandexUserLocationBytes;
    });
  }

  static Future<void> _loadAndCacheYandexPickerIcons({
    required double pixelRatio,
  }) async {
    try {
      final userDot = await MapMarkerGenerator.generateUserLocationIcon(
        pixelRatio: pixelRatio,
      );
      _cachedYandexUserLocationBytes = userDot;
    } finally {
      _yandexIconsLoadFuture = null;
    }
  }

  Future<void> _handleYandexMapCreated(yandex.YandexMapController controller) async {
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

  void _handleMapCameraMove({
    required LatLng center,
    required double zoom,
    bool isFinished = false,
  }) {
    if (_isMapLocationLocked) {
      return;
    }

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
    if (_isMapLocationLocked) {
      return;
    }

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

    if (!hasChanged || !mounted) {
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
    final googleController = _googleMapController;
    if (googleController != null) {
      await googleController.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: center, zoom: zoom),
        ),
      );
      return;
    }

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
    if (_isMapLocationLocked) {
      return;
    }

    final locationService = _locationService();
    Location? current = locationService.currentLocation;
    if (current == null) {
      final refreshed = await locationService.refreshLocation();
      current = refreshed.fold((_) => null, (value) => value);
    }

    if (current == null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.commonErrorNoLocation)),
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
    final result = await openFullscreenLocationPicker(
      context: context,
      selectionPinAssetPath: 'assets/pins/services_pin.png',
      initialCenter: _mapCenter,
      initialZoom: _mapZoom,
      initialMapMode: _pickerMapMode,
      selectedRegion: _selectedMapRegion(),
      currentLocation: _locationService().currentLocation,
      requestCurrentLocation: _requestCurrentLocationForPicker,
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

  Future<void> _pickImages() async {
    final remainingSlots = _maxImages - _selectedImages.length;
    final result = await pickAndFilterImages(
      context: context,
      picker: _imagePicker,
      remainingSlots: remainingSlots,
      totalLimit: _maxImages,
      imageQuality: 82,
      maxDimension: 1024,
      alreadySelected: _selectedImages,
      requestFullMetadata: false,
      initialCaption: _photoCaptionController.text,
      allowedExtensions: _allowedImageExtensions,
      maxFileSizeBytes: _maxUploadImageBytes,
    );

    if (result.toAdd.isEmpty || !mounted) {
      if (_photoCaptionController.text != result.caption) {
        setState(() {
          _photoCaptionController.text = result.caption;
        });
      }
      return;
    }

    setState(() {
      _selectedImages.addAll(result.toAdd);
      _photoCaptionController.text = result.caption;
    });

    if (result.showLimitNotice) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.commonMaxPhotosWarning)),
      );
    }

    if (result.hasUnsupportedFormat && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.servicesErrorImageFormat),
        ),
      );
    }

    if (result.hasOversizedImages && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.servicesErrorImageTooLarge),
        ),
      );
    }

    // AI auto-fill: analyze uploaded images
    unawaited(_analyzeImagesWithAi());
  }

  Future<void> _analyzeImagesWithAi() async {
    if (_selectedImages.isEmpty) return;

    setState(() => _isAnalyzingImages = true);

    try {
      final aiService = getIt<AiImageAnalysisService>();
      final locale = getIt<AppSettingsService>().languageCode;
      final caption = _photoCaptionController.text.trim();
      final parsedPrice = _parsePrice(_priceController.text);
      final authState = context.read<AuthBloc>().state;
      final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';
      final userFields = <String, dynamic>{
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': parsedPrice,
        'price_type': _priceTypeUi,
        'currency': userCurrency,
        'location': _locationController.text.trim(),
        'category_id': _selectedCategoryId,
      };
      final result = await aiService.analyze(
        _selectedImages,
        'post_a_service',
        locale: locale,
        postingType: 'post_a_service',
        caption: caption,
        userFields: userFields,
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
        if (_priceController.text.trim().isEmpty &&
            result.price != null &&
            result.price! > 0) {
          final aiCurrency = result.currency ?? userCurrency;
          final convertedAiPrice = context.read<CurrencyBloc>().state.convert(
            result.price!,
            from: aiCurrency,
            to: userCurrency,
          );
          _priceController.text = _formatPriceForInput(convertedAiPrice);
          filledFields.add('price');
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
      debugPrint('AI analysis error: $e');
    } finally {
      if (mounted) {
        setState(() => _isAnalyzingImages = false);
      }
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      setState(() {});
      return;
    }
    setState(() {});

    if (_locationPickType == 'static' &&
        (_selectedLatitude == null || _selectedLongitude == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.jobsErrorSelectLocation)),
      );
      return;
    }

    final price = _parsePrice(_priceController.text);
    if (!_isNegotiable && (price == null || price <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.servicesErrorInvalidPrice)),
      );
      return;
    }

    if (!_validateSchedule()) {
      return;
    }

    final schedule = _buildScheduleForSubmit();
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';

    context.read<ServicePostBloc>().add(
      SubmitServicePost(
        serviceId: widget.serviceId,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        price: _isNegotiable ? 0.0 : (price ?? 0.0),
        priceType: _priceTypeUi,
        currency: userCurrency,
        categoryId: _selectedCategoryId,
        location: _locationController.text.trim(),
        imagePaths: _selectedImages.map((item) => item.path).toList(growable: false),
        schedule: schedule,
        latitude: _selectedLatitude,
        longitude: _selectedLongitude,
        listingType: _listingType,
        locationType: _locationPickType,
        contactPhoneMode: _contactPhoneMode,
        customPhone: _customPhone,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AuthBloc>(); // Rebuild when user currency changes

    return BlocConsumer<ServicePostBloc, ServicePostState>(
      listener: (context, state) {
        if (state is ServicePostSuccess) {
          // Live GPS starts only after moderation approval.
          final message = widget.serviceId != null
              ? AppLocalizations.of(context)!.servicesUpdatedSnackbar
              : AppLocalizations.of(context)!.servicesPostedSnackbar;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message)),
          );
          final service = state.service;
          if (service.latitude != null && service.longitude != null) {
            navigateToPostedListingOnMap(
              context: context,
              marker: mapMarkerFromService(service),
            );
          } else {
            getIt<MapMarkersBloc>().add(MapMarkersRefreshRequested());
            context.go('/services');
          }
        }

        if (state is ServicePostError) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      builder: (context, state) {
        if (_isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return WillPopScope(
          onWillPop: () async {
            _navigateBackToServices();
            return false;
          },
          child: Scaffold(
            backgroundColor: const Color(0xFFF1F5FA),
            extendBody: true,
            body: Form(
              key: _formKey,
              child: Stack(
                children: [
                  SafeArea(
                    bottom: false,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildPhotoGallery(),
                          _buildPhotoCaptionPreview(),
                          Padding(
                            padding: EdgeInsets.fromLTRB(20, 20, 20, 40 + MediaQuery.of(context).padding.bottom),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildAiRegenerationSection(),
                                _buildTitleInput(),
                                const SizedBox(height: 20),
                                _buildDescriptionInput(),
                                const SizedBox(height: 24),
                                LocationTypeToggle(
                                  value: _locationPickType,
                                  onChanged: (v) {
                                    setState(() => _locationPickType = v);
                                    _enableInteractiveMap();
                                  },
                                ),
                                const SizedBox(height: 16),
                                // Keep map always in tree (Offstage) so the
                                // native view isn't destroyed on live↔static toggle.
                                Offstage(
                                  offstage: _locationPickType != 'static',
                                  child: Column(
                                    children: [
                                      RepaintBoundary(
                                        child: PostListingMapSection(
                                          selectionPinAssetPath:
                                              'assets/pins/services_pin.png',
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
                                      const SizedBox(height: 20),
                                    ],
                                  ),
                                ),
                                if (_locationPickType != 'static')
                                  const SizedBox(height: 20),
                                if (!_isNegotiable) ...[
                                  _buildPriceInput(),
                                  const SizedBox(height: 10),
                                ],
                                _buildPriceTypeRow(),
                                const SizedBox(height: 14),
                                _buildScheduleSection(),
                                const SizedBox(height: 28),
                                ContactModeSelector(
                                  initialMode: _contactPhoneMode,
                                  initialCustomPhone: _customPhone,
                                  onModeChanged: (val) => setState(() => _contactPhoneMode = val),
                                  onPhoneChanged: (val) => setState(() => _customPhone = val),
                                ),
                                const SizedBox(height: 28),
                                _buildPublishButton(isSubmitting: state is ServicePostLoading),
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
                      child: _buildStickyBackButton(),
                    ),
                  ),
                  _buildBackSwipeHotZone(),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Builder(
                      builder: (ctx) {
                        final h = MediaQuery.of(ctx).padding.bottom;
                        if (h == 0) return const SizedBox.shrink();
                        return ClipRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                            child: SizedBox(height: h),
                          ),
                        );
                      },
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

  Widget _buildPhotoGallery() {
    final media = MediaQuery.of(context);
    final previewCacheWidth =
        (media.size.width * media.devicePixelRatio).round().clamp(720, 2048);
    final previewCacheHeight =
        (235 * media.devicePixelRatio).round().clamp(360, 1600);

    final hasAddSlide = _selectedImages.length < _maxImages;
    final totalSlides = _selectedImages.length + (hasAddSlide ? 1 : 0);

    return SizedBox(
      height: 235,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _photoPageController,
            physics: const PageScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            itemCount: totalSlides,
            onPageChanged: (index) => _currentPhotoNotifier.value = index,
            itemBuilder: (context, index) {
              if (index < _selectedImages.length) {
                final image = _selectedImages[index];
                final imageFile = File(image.path);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Image.file(
                        imageFile,
                        fit: BoxFit.cover,
                        cacheWidth: previewCacheWidth,
                        cacheHeight: previewCacheHeight,
                        filterQuality: FilterQuality.low,
                      ),
                    ),
                    ColoredBox(color: Colors.black.withValues(alpha: 0.18)),
                    GestureDetector(
                      onTap: () {
                        showFullScreenPhotoViewer(
                          context: context,
                          initialIndex: index,
                          count: _selectedImages.length,
                          imageBuilder: (ctx, i) => Image.file(
                            File(_selectedImages[i].path),
                            fit: BoxFit.contain,
                          ),
                        );
                      },
                      child: Image.file(
                        imageFile,
                        fit: BoxFit.contain,
                        cacheWidth: previewCacheWidth,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, __, ___) =>
                            _buildAddPhotoSlide(errorMode: true),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      child: _buildSlideDeleteButton(() {
                        setState(() {
                          _selectedImages.removeAt(index);
                          final lastIndex =
                              (_selectedImages.length + (hasAddSlide ? 1 : 0)) - 1;
                          if (_currentPhotoNotifier.value > lastIndex && lastIndex >= 0) {
                            _currentPhotoNotifier.value = lastIndex;
                          }
                        });
                      }),
                    ),
                  ],
                );
              }
              return _buildAddPhotoSlide();
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: ValueListenableBuilder<int>(
              valueListenable: _currentPhotoNotifier,
              builder: (context, currentIndex, _) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    totalSlides,
                    (index) => Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: index == currentIndex
                            ? Colors.white
                            : null,
                        border: Border.all(
                          color: const Color(0xFF2E6DA4),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_isAnalyzingImages)
            Positioned.fill(
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
                  child: Container(
                    color: Colors.black.withOpacity(0.45),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.auto_awesome,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppLocalizations.of(context)!.commonAiAnalyzing,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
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

  Widget _buildPhotoCaptionPreview() {
    final caption = _photoCaptionController.text.trim();
    if (caption.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        children: [
          const Icon(
            Icons.short_text_rounded,
            size: 16,
            color: Color(0xFF7A8EA4),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF7A8EA4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlideDeleteButton(VoidCallback onTap) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: const SizedBox(
          width: 26,
          height: 26,
          child: Icon(Icons.close, size: 15, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildAddPhotoSlide({bool errorMode = false}) {
    return GestureDetector(
      onTap: _pickImages,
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
                border: Border.all(color: const Color(0xFF2E6DA4).withValues(alpha: 0.30), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2E6DA4).withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(Icons.add, size: 32, color: Color(0xFF2E6DA4)),
            ),
            const SizedBox(height: 10),
            Text(
              errorMode ? AppLocalizations.of(context)!.commonImageUnavailable : AppLocalizations.of(context)!.commonAddPhotos,
              style: AdaptiveFonts.soraLike(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2E6DA4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiRegenerationSection() {
    final locale = getIt<AppSettingsService>().languageCode;
    final parsedPrice = _parsePrice(_priceController.text);
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';

    return AiRegenerationWidget(
      images: _selectedImages,
      context: 'post_a_service',
      locale: locale,
      postingType: 'post_a_service',
      getPreviousContext: () => {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': parsedPrice,
        'price_type': _priceTypeUi,
        'currency': userCurrency,
        'location': _locationController.text.trim(),
        'category_id': _selectedCategoryId,
        'schedule': _scheduleDrafts
            .where((d) => d.enabled && d.from != null && d.to != null)
            .map((d) => {
                  'day': d.dayCode,
                  'from': _formatTime(d.from!),
                  'to': _formatTime(d.to!),
                  if (d.lunchEnabled && d.lunchFrom != null)
                    'lunch_from': _formatTime(d.lunchFrom!),
                  if (d.lunchEnabled && d.lunchTo != null)
                    'lunch_to': _formatTime(d.lunchTo!),
                })
            .toList(),
      },
      onRegenerated: (result) {
        setState(() {
          _titleController.text = result.title;
          _descriptionController.text = result.description;
          // Price
          if (result.price != null && result.price! > 0) {
            final aiCurrency = result.currency ?? userCurrency;
            final converted = context.read<CurrencyBloc>().state.convert(
              result.price!,
              from: aiCurrency,
              to: userCurrency,
            );
            _priceController.text = _formatPriceForInput(converted);
          }
          // Price type
          const validPriceTypes = {
            'fixed', 'hourly', 'daily', 'per_visit', 'monthly', 'negotiable',
          };
          if (result.priceType != null &&
              validPriceTypes.contains(result.priceType)) {
            _priceTypeUi = result.priceType!;
            if (_priceTypeUi == 'negotiable') _priceController.clear();
          }
          // Work schedule
          if (result.schedule != null && result.schedule!.isNotEmpty) {
            // Reset existing schedule drafts first
            for (final d in _scheduleDrafts) {
              d.enabled = false;
              d.from = null;
              d.to = null;
              d.lunchEnabled = false;
              d.lunchFrom = null;
              d.lunchTo = null;
            }
            for (final entry in result.schedule!) {
              final dayCode = entry['day'] as String?;
              if (dayCode == null) continue;
              final idx = _scheduleDrafts.indexWhere(
                (d) => d.dayCode == dayCode,
              );
              if (idx < 0) continue;
              final from = _parseTimeFromString(entry['from'] as String?);
              final to = _parseTimeFromString(entry['to'] as String?);
              if (from == null || to == null) continue;
              _scheduleDrafts[idx].enabled = true;
              _scheduleDrafts[idx].from = from;
              _scheduleDrafts[idx].to = to;
              final lf =
                  _parseTimeFromString(entry['lunch_from'] as String?);
              final lt =
                  _parseTimeFromString(entry['lunch_to'] as String?);
              if (lf != null && lt != null) {
                _scheduleDrafts[idx].lunchEnabled = true;
                _scheduleDrafts[idx].lunchFrom = lf;
                _scheduleDrafts[idx].lunchTo = lt;
              }
            }
            // Detect if AI suggested 24/7
            final aiEntries = result.schedule!
                .where((e) => e['day'] != null)
                .map(
                  (e) => ServiceScheduleEntry(
                    day: e['day'] as String,
                    from: e['from'] as String? ?? '',
                    to: e['to'] as String? ?? '',
                  ),
                )
                .toList();
            _is24x7 = _detectIs24x7(aiEntries);
          }
        });
      },
    );
  }

  Widget _buildTitleInput() {
    return TextFormField(
      controller: _titleController,
      readOnly: _isAnalyzingImages,
      textInputAction: TextInputAction.next,
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: _isAnalyzingImages
            ? const Color(0xFF8AAFC8)
            : const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: _isAnalyzingImages
            ? AppLocalizations.of(context)!.commonAiAnalyzing
            : AppLocalizations.of(context)!.commonTitleHint,
        labelStyle: AdaptiveFonts.soraLike(
          fontSize: 13,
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA83B50)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA83B50), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      validator: (value) {
        if ((value ?? '').trim().length < 3) {
          return AppLocalizations.of(context)!.commonErrorMinChars3;
        }
        return null;
      },
    );
  }

  Widget _buildDescriptionInput() {
    return TextFormField(
      controller: _descriptionController,
      readOnly: _isAnalyzingImages,
      textInputAction: TextInputAction.newline,
      minLines: 1,
      maxLines: null,
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        height: 1.5,
        color: _isAnalyzingImages
            ? const Color(0xFF8AAFC8)
            : const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: _isAnalyzingImages
            ? AppLocalizations.of(context)!.commonAiAnalyzing
            : AppLocalizations.of(context)!.commonDescriptionHint,
        labelStyle: AdaptiveFonts.soraLike(
          fontSize: 13,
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA83B50)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA83B50), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      validator: (value) {
        if ((value ?? '').trim().length < 10) {
          return AppLocalizations.of(context)!.commonErrorMinChars10;
        }
        return null;
      },
    );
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
                const Icon(Icons.location_on, size: 14, color: Color(0xFF9E9E9E)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF60778F),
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

  Widget _buildPriceInput() {
    if (_isNegotiable) {
      return const SizedBox.shrink();
    }
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildInputShell(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.commonPriceLabel,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E3552),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            key: _priceKey,
                            controller: _priceController,
                            enabled: !_isNegotiable,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              _ThousandsBudgetFormatter(),
                            ],
                            textInputAction: TextInputAction.done,
                            textAlign: TextAlign.right,
                            style: AdaptiveFonts.soraLike(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _isNegotiable
                                  ? const Color(0xFF7A8EA4)
                                  : const Color(0xFF1E3552),
                            ),
                            decoration: InputDecoration(
                              hintText: '0',
                              hintStyle: AdaptiveFonts.soraLike(
                                fontSize: 15,
                                color: const Color(0xFF7A8EA4),
                              ),
                              filled: true,
                              fillColor: Colors.transparent,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              errorStyle: const TextStyle(fontSize: 0, height: 0),
                            ),
                            validator: (value) {
                              if (_isNegotiable) return null;
                              final parsed = _parsePrice(value ?? '');
                              if (parsed == null || parsed <= 0) {
                                return AppLocalizations.of(context)!.commonErrorInvalidPrice;
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          userCurrency,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF7A8EA4),
                          ),
                        ),
                      ],
                    ),
                    if (_priceKey.currentState?.errorText != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          _priceKey.currentState!.errorText!,
                          style: AdaptiveFonts.soraLike(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFA83B50),
                            letterSpacing: 0.15,
                            height: 1.4,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceTypeRow() {
    final l10n = AppLocalizations.of(context)!;
    return _buildInputShell(
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.servicesPriceTypeLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Expanded(
            child: _buildMetaSelectorButton(
              label: _priceTypeLabel(_priceTypeUi),
              onTap: _openPriceTypePicker,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaSelectorButton({
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF1F5FA),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFD8E2ED)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AdaptiveFonts.soraLike(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E3552),
                ),
              ),
              const Positioned(
                right: 0,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: Color(0xFF60778F),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPriceTypePicker() async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await _showMetaPickerSheet(
      title: l10n.servicesPriceTypePickerTitle,
      selectedValue: _priceTypeUi,
      options: [
        _MetaOption('fixed', l10n.servicesPriceTypeFixed),
        _MetaOption('hourly', l10n.servicesPriceTypeHourly),
        _MetaOption('daily', l10n.servicesPriceTypeDaily),
        _MetaOption('per_visit', l10n.servicesPriceTypePerVisit),
        _MetaOption('monthly', l10n.servicesPriceTypeMonthly),
        _MetaOption('negotiable', _priceTypeLabel('negotiable')),
      ],
    );
    if (!mounted || selected == null || selected == _priceTypeUi) return;
    setState(() {
      _priceTypeUi = selected;
      if (selected == 'negotiable') {
        _priceController.clear();
      }
    });
  }

  Future<String?> _showMetaPickerSheet({
    required String title,
    required String selectedValue,
    required List<_MetaOption> options,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFFF1F5FA),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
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
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(
                    title,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFD8E2ED)),
                const SizedBox(height: 8),
                for (int i = 0; i < options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 6),
                  _buildPickerOption(
                    sheetContext: sheetContext,
                    option: options[i],
                    isSelected: options[i].value == selectedValue,
                  ),
                ],
                const SizedBox(height: 4),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPickerOption({
    required BuildContext sheetContext,
    required _MetaOption option,
    required bool isSelected,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => Navigator.of(sheetContext).pop(option.value),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFDEEAF7)
                : const Color(0xFFF1F5FA),
            borderRadius: BorderRadius.circular(12),
            border: isSelected
                ? Border.all(color: const Color(0xFF2E6DA4), width: 1.5)
                : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  option.label,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? const Color(0xFF2E6DA4)
                        : const Color(0xFF1E3552),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isSelected
                    ? Icons.task_alt_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: isSelected
                    ? const Color(0xFF2E6DA4)
                    : const Color(0xFFB8C6D6),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _priceTypeLabel(String value) {
    final l10n = AppLocalizations.of(context)!;
    switch (value) {
      case 'hourly':
        return l10n.servicesPriceTypeHourly;
      case 'daily':
        return l10n.servicesPriceTypeDaily;
      case 'per_visit':
        return l10n.servicesPriceTypePerVisit;
      case 'monthly':
        return l10n.servicesPriceTypeMonthly;
      case 'negotiable':
        return l10n.marketNegotiable;
      case 'fixed':
      default:
        return l10n.servicesPriceTypeFixed;
    }
  }

  void _toggle24x7() {
    setState(() {
      _is24x7 = !_is24x7;
      if (_is24x7) {
        // Clear individual day selections when switching to 24/7 mode
        for (final d in _scheduleDrafts) {
          d.enabled = false;
          d.from = null;
          d.to = null;
          d.lunchEnabled = false;
          d.lunchFrom = null;
          d.lunchTo = null;
        }
      }
    });
  }

  Widget _buildScheduleSection() {
    final l10n = AppLocalizations.of(context)!;
    final enabledDrafts = _scheduleDrafts.where((d) => d.enabled).toList();

    return _buildInputShell(
      verticalPadding: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row + 24/7 toggle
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
              GestureDetector(
                onTap: _toggle24x7,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _is24x7
                        ? const Color(0xFF2E6DA4)
                        : const Color(0xFFF1F5FA),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _is24x7
                          ? const Color(0xFF2E6DA4)
                          : const Color(0xFFD5DCE6),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.access_time_rounded,
                        size: 13,
                        color: _is24x7
                            ? Colors.white
                            : const Color(0xFF7A8EA4),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.services247Toggle,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _is24x7
                              ? Colors.white
                              : const Color(0xFF7A8EA4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Day chips — always shown; disabled when 24/7 is on
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: _scheduleDrafts.map((draft) {
              if (_is24x7) {
                // All chips appear active but are not tappable
                return Container(
                  width: 38,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E6DA4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF2E6DA4)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _shortDayLabel(draft.dayCode, l10n),
                    style: AdaptiveFonts.soraLike(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                );
              }
              return _buildDayToggleChip(draft);
            }).toList(),
          ),
          // 24/7 active: show "around the clock" banner
          if (_is24x7) ...[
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
          ],
          // Normal mode: individual day time details
          if (!_is24x7 && enabledDrafts.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE3EDF7)),
            const SizedBox(height: 8),
            ...List.generate(enabledDrafts.length, (i) {
              return Column(
                children: [
                  _buildEnabledDayDetails(enabledDrafts[i], l10n),
                  if (i < enabledDrafts.length - 1)
                    const Divider(
                      height: 10,
                      thickness: 1,
                      color: Color(0xFFE3EDF7),
                    ),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }

  String _translateWeekdayLabel(String dayCode, AppLocalizations l10n) {
    switch (dayCode) {
      case 'monday': return l10n.servicesWeekdayMonday;
      case 'tuesday': return l10n.servicesWeekdayTuesday;
      case 'wednesday': return l10n.servicesWeekdayWednesday;
      case 'thursday': return l10n.servicesWeekdayThursday;
      case 'friday': return l10n.servicesWeekdayFriday;
      case 'saturday': return l10n.servicesWeekdaySaturday;
      case 'sunday': return l10n.servicesWeekdaySunday;
      default: return dayCode;
    }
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

  Widget _buildDayToggleChip(_WeekdayScheduleDraft draft) {
    final l10n = AppLocalizations.of(context)!;
    final shortLabel = _shortDayLabel(draft.dayCode, l10n);
    return GestureDetector(
      onTap: () {
        setState(() {
          draft.enabled = !draft.enabled;
          if (!draft.enabled) {
            draft.from = null;
            draft.to = null;
            draft.lunchEnabled = false;
            draft.lunchFrom = null;
            draft.lunchTo = null;
          }
        });
      },
      child: Container(
        width: 38,
        height: 34,
        decoration: BoxDecoration(
          color: draft.enabled ? const Color(0xFF2E6DA4) : const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: draft.enabled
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
            color: draft.enabled ? Colors.white : const Color(0xFF7A8EA4),
          ),
        ),
      ),
    );
  }

  Widget _buildScheduleRow({
    required Widget leading,
    required Widget fromChip,
    required Widget toChip,
    required Widget action,
  }) {
    return Row(
      children: [
        Expanded(
          flex: 10,
          child: Center(child: leading),
        ),
        const Expanded(flex: 3, child: SizedBox.shrink()),
        Expanded(flex: 25, child: fromChip),
        const Expanded(flex: 2, child: SizedBox.shrink()),
        Expanded(
          flex: 6,
          child: Center(
            child: Text(
              '—',
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                color: const Color(0xFF7A8EA4),
              ),
            ),
          ),
        ),
        const Expanded(flex: 2, child: SizedBox.shrink()),
        Expanded(flex: 25, child: toChip),
        const Expanded(flex: 5, child: SizedBox.shrink()),
        Expanded(flex: 22, child: action),
      ],
    );
  }

  Widget _buildTimeChipFull(
      {required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFD5DCE6)),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AdaptiveFonts.soraLike(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1E3552),
          ),
        ),
      ),
    );
  }

  Widget _buildEnabledDayDetails(
      _WeekdayScheduleDraft draft, AppLocalizations l10n) {
    final shortLabel = _shortDayLabel(draft.dayCode, l10n);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildScheduleRow(
            leading: Text(
              shortLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E3552),
              ),
            ),
            fromChip: _buildTimeChipFull(
              label: draft.from == null
                  ? l10n.servicesTimeFrom
                  : _formatTime(draft.from!),
              onTap: () => _pickTime(draft: draft, pickFrom: true),
            ),
            toChip: _buildTimeChipFull(
              label: draft.to == null
                  ? l10n.servicesTimeTo
                  : _formatTime(draft.to!),
              onTap: () => _pickTime(draft: draft, pickFrom: false),
            ),
            action: draft.lunchEnabled
                ? const SizedBox.shrink()
                : _buildAddLunchButton(draft, l10n),
          ),
          if (draft.lunchEnabled)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _buildScheduleRow(
                leading: const Icon(
                  Icons.free_breakfast_outlined,
                  size: 14,
                  color: Color(0xFFB07A30),
                ),
                fromChip: _buildTimeChipFull(
                  label: draft.lunchFrom == null
                      ? l10n.servicesTimeFrom
                      : _formatTime(draft.lunchFrom!),
                  onTap: () =>
                      _pickTime(draft: draft, pickFrom: true, isLunch: true),
                ),
                toChip: _buildTimeChipFull(
                  label: draft.lunchTo == null
                      ? l10n.servicesTimeTo
                      : _formatTime(draft.lunchTo!),
                  onTap: () =>
                      _pickTime(draft: draft, pickFrom: false, isLunch: true),
                ),
                action: GestureDetector(
                  onTap: () {
                    setState(() {
                      draft.lunchEnabled = false;
                      draft.lunchFrom = null;
                      draft.lunchTo = null;
                    });
                  },
                  child: Align(
                    alignment: Alignment.center,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5FA),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: const Color(0xFFD5DCE6)),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.remove,
                          size: 16,
                          color: Color(0xFF7A8EA4),
                        ),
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

  Widget _buildAddLunchButton(
      _WeekdayScheduleDraft draft, AppLocalizations l10n) {
    return GestureDetector(
      onTap: () {
        setState(() {
          draft.lunchEnabled = true;
          draft.lunchFrom = const TimeOfDay(hour: 13, minute: 0);
          draft.lunchTo = const TimeOfDay(hour: 14, minute: 0);
        });
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0xFFD5DCE6)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.free_breakfast_outlined,
              size: 13,
              color: Color(0xFF2E6DA4),
            ),
            const SizedBox(width: 4),
            Text(
              l10n.servicesScheduleAddLunch,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.soraLike(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2E6DA4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeChip({required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minWidth: 58),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFD5DCE6)),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AdaptiveFonts.soraLike(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1E3552),
          ),
        ),
      ),
    );
  }

  Future<void> _pickTime({
    required _WeekdayScheduleDraft draft,
    required bool pickFrom,
    bool isLunch = false,
  }) async {
    final TimeOfDay initial;
    if (isLunch) {
      initial = pickFrom
          ? (draft.lunchFrom ?? const TimeOfDay(hour: 13, minute: 0))
          : (draft.lunchTo ?? const TimeOfDay(hour: 14, minute: 0));
    } else {
      initial = pickFrom
          ? (draft.from ?? const TimeOfDay(hour: 9, minute: 0))
          : (draft.to ?? const TimeOfDay(hour: 18, minute: 0));
    }

    final picked = await showModalBottomSheet<TimeOfDay>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TimePickerSheet(initial: initial),
    );

    if (picked == null) return;

    setState(() {
      if (isLunch) {
        if (pickFrom) {
          draft.lunchFrom = picked;
        } else {
          draft.lunchTo = picked;
        }
      } else {
        if (pickFrom) {
          draft.from = picked;
        } else {
          draft.to = picked;
        }
      }
    });
  }

  String _formatTime(TimeOfDay time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  TimeOfDay? _parseTimeFromString(String? value) {
    if (value == null || value.isEmpty) return null;
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  bool _detectIs24x7(List<ServiceScheduleEntry> entries) {
    if (entries.length != 7) return false;
    const kDays = {
      'monday', 'tuesday', 'wednesday', 'thursday',
      'friday', 'saturday', 'sunday',
    };
    final covered = entries.map((e) => e.day.trim().toLowerCase()).toSet();
    if (!covered.containsAll(kDays)) return false;
    return entries.every(
      (e) => e.from == '00:00' && e.to == '23:59',
    );
  }

  int _toMinutes(TimeOfDay time) => (time.hour * 60) + time.minute;

  bool _validateSchedule() {
    final l10n = AppLocalizations.of(context)!;
    for (final item in _scheduleDrafts) {
      if (!item.enabled) {
        continue;
      }

      if (item.from == null || item.to == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.servicesErrorSpecifyTimeFor(_translateWeekdayLabel(item.dayCode, l10n)))),
        );
        return false;
      }

      if (_toMinutes(item.from!) >= _toMinutes(item.to!)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.servicesErrorInvalidTimeRange(_translateWeekdayLabel(item.dayCode, l10n)))),
        );
        return false;
      }

      if (item.lunchEnabled) {
        if (item.lunchFrom == null || item.lunchTo == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.servicesErrorLunchTimeRange(_translateWeekdayLabel(item.dayCode, l10n)))),
          );
          return false;
        }
        if (_toMinutes(item.lunchFrom!) >= _toMinutes(item.lunchTo!)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.servicesErrorLunchTimeRange(_translateWeekdayLabel(item.dayCode, l10n)))),
          );
          return false;
        }
        if (_toMinutes(item.lunchFrom!) <= _toMinutes(item.from!) ||
            _toMinutes(item.lunchTo!) >= _toMinutes(item.to!)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.servicesErrorLunchOutsideWork(_translateWeekdayLabel(item.dayCode, l10n)))),
          );
          return false;
        }
      }
    }

    return true;
  }

  List<ServiceScheduleEntry> _buildScheduleForSubmit() {
    if (_is24x7) {
      const kDays = [
        'monday', 'tuesday', 'wednesday', 'thursday',
        'friday', 'saturday', 'sunday',
      ];
      return kDays
          .map(
            (day) => ServiceScheduleEntry(
              day: day,
              from: '00:00',
              to: '23:59',
            ),
          )
          .toList(growable: false);
    }
    return _scheduleDrafts
        .where((item) => item.enabled && item.from != null && item.to != null)
        .map(
          (item) => ServiceScheduleEntry(
            day: item.dayCode,
            from: _formatTime(item.from!),
            to: _formatTime(item.to!),
            lunchFrom: item.lunchEnabled && item.lunchFrom != null
                ? _formatTime(item.lunchFrom!)
                : null,
            lunchTo: item.lunchEnabled && item.lunchTo != null
                ? _formatTime(item.lunchTo!)
                : null,
          ),
        )
        .toList(growable: false);
  }

  Widget _buildPublishButton({bool isSubmitting = false}) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: isSubmitting ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2E6DA4),
          disabledBackgroundColor: const Color(0xFF8AAFC8),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: isSubmitting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                AppLocalizations.of(context)!.commonPublish,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _buildStickyBackButton() {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _navigateBackToServices,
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

  Widget _buildInputShell({
    required Widget child,
    double horizontalPadding = 14,
    double verticalPadding = 10,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class _MetaOption {
  final String value;
  final String label;

  const _MetaOption(this.value, this.label);
}

class _WeekdayScheduleDraft {
  final String dayCode;
  bool enabled;
  TimeOfDay? from;
  TimeOfDay? to;
  bool lunchEnabled;
  TimeOfDay? lunchFrom;
  TimeOfDay? lunchTo;

  _WeekdayScheduleDraft({
    required this.dayCode,
    this.enabled = false,
    this.from,
    this.to,
    this.lunchEnabled = false,
    this.lunchFrom,
    this.lunchTo,
  });
}

class _TimePickerSheet extends StatefulWidget {
  final TimeOfDay initial;
  const _TimePickerSheet({required this.initial});

  @override
  State<_TimePickerSheet> createState() => _TimePickerSheetState();
}

class _TimePickerSheetState extends State<_TimePickerSheet> {
  late final TextEditingController _hourCtrl;
  late final TextEditingController _minCtrl;
  final FocusNode _hourFocus = FocusNode();
  final FocusNode _minFocus = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    _hourCtrl = TextEditingController(
        text: widget.initial.hour.toString().padLeft(2, '0'));
    _minCtrl = TextEditingController(
        text: widget.initial.minute.toString().padLeft(2, '0'));
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minCtrl.dispose();
    _hourFocus.dispose();
    _minFocus.dispose();
    super.dispose();
  }

  void _onHourChanged(String v) {
    final digits = v.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 2) {
      final h = int.tryParse(digits);
      if (h != null && h <= 23) {
        _hourFocus.unfocus();
        _minFocus.requestFocus();
        _minCtrl.selection =
            TextSelection(baseOffset: 0, extentOffset: _minCtrl.text.length);
      }
    }
    setState(() => _error = null);
  }

  void _submit() {
    final h = int.tryParse(_hourCtrl.text);
    final m = int.tryParse(_minCtrl.text);
    if (h == null || m == null || h > 23 || m > 59) {
      setState(() => _error = 'Введите корректное время (00–23 : 00–59)');
      return;
    }
    Navigator.of(context).pop(TimeOfDay(hour: h, minute: m));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD5DCE6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Время',
              style: AdaptiveFonts.soraLike(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildTimeField(
                  controller: _hourCtrl,
                  focusNode: _hourFocus,
                  hint: 'ЧЧ',
                  max: 23,
                  onChanged: _onHourChanged,
                  onSubmitted: (_) {
                    _minFocus.requestFocus();
                    _minCtrl.selection = TextSelection(
                        baseOffset: 0,
                        extentOffset: _minCtrl.text.length);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    ':',
                    style: AdaptiveFonts.soraLike(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E3552),
                    ),
                  ),
                ),
                _buildTimeField(
                  controller: _minCtrl,
                  focusNode: _minFocus,
                  hint: 'ММ',
                  max: 59,
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _submit(),
                ),
              ],
            ),
            if (_error != null) ...
              [
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 12,
                    color: const Color(0xFFA83B50),
                  ),
                ),
              ],
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E6DA4),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Готово',
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    required int max,
    required ValueChanged<String> onChanged,
    required ValueChanged<String> onSubmitted,
  }) {
    return SizedBox(
      width: 90,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 2,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          _TimePartFormatter(max: max),
        ],
        style: AdaptiveFonts.soraLike(
          fontSize: 36,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF1E3552),
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AdaptiveFonts.soraLike(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: const Color(0xFFD5DCE6),
          ),
          counterText: '',
          filled: true,
          fillColor: const Color(0xFFF1F5FA),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD5DCE6)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD5DCE6)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide:
                const BorderSide(color: Color(0xFF2E6DA4), width: 2),
          ),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        ),
      ),
    );
  }
}

class _TimePartFormatter extends TextInputFormatter {
  final int max;
  const _TimePartFormatter({required this.max});

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return newValue.copyWith(text: '');
    }
    final value = int.tryParse(digits);
    if (value == null || value > max) {
      return oldValue;
    }
    return newValue.copyWith(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

class _ThousandsBudgetFormatter extends TextInputFormatter {
  const _ThousandsBudgetFormatter();

  static const String _separator = ',\u202F';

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

