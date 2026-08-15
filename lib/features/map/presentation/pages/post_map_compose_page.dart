import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart' hide Location;
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:image_picker/image_picker.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../app/di/injection.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/services/ai_image_analysis_service.dart';
import '../../../../shared/widgets/full_screen_photo_viewer.dart';
import '../../../../shared/widgets/image_picker_widget.dart';
import '../../../../shared/widgets/ai_regeneration_widget.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/widgets/post_fullscreen_location_picker.dart';
import '../../../map/utils/map_marker_generator.dart';
import '../../../market/presentation/widgets/post_listing_map_section.dart';
import '../../domain/entities/map_marker.dart';
import '../../domain/usecases/add_marker_usecase.dart';
import '../utils/post_success_map_navigation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../currency/presentation/bloc/currency_bloc.dart';

enum MapComposeType { note, request, event }

class PostMapComposePage extends StatefulWidget {
  final MapComposeType composeType;
  final double? initialLatitude;
  final double? initialLongitude;

  const PostMapComposePage.note({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  }) : composeType = MapComposeType.note;

  const PostMapComposePage.request({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  }) : composeType = MapComposeType.request;

  const PostMapComposePage.event({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  }) : composeType = MapComposeType.event;

  @override
  State<PostMapComposePage> createState() => _PostMapComposePageState();
}

class _PostMapComposePageState extends State<PostMapComposePage> {
  static const double _backSwipeHotZoneLeft = 22;
  static const double _backSwipeHotZoneWidth = 132;
  static const double _backSwipeVelocityThreshold = 320;
  static const double _backSwipeDistanceThreshold = 56;
  static const int _maxImages = 7;
  static const LatLng _defaultMapCenter = LatLng(41.2995, 69.2401);
  static const double _selectionMaxZoom = 20;
  static const double _initialSelectionZoom = 19.2;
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

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _photoCaptionController = TextEditingController();
  final TextEditingController _eventPeopleController = TextEditingController();
  final _peopleKey = GlobalKey<FormFieldState>();
  final _priceKey = GlobalKey<FormFieldState>();

  final ImagePicker _imagePicker = ImagePicker();
  final PageController _photoPageController = PageController();
  final ValueNotifier<int> _currentPhotoNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _isResolvingLocationNotifier =
      ValueNotifier<bool>(false);

  final List<XFile> _selectedImages = <XFile>[];

  GoogleMapController? _googleMapController;
  yandex.YandexMapController? _yandexMapController;
  double _mapZoom = 14;
  LatLng _mapCenter = _defaultMapCenter;
  double? _selectedLatitude;
  double? _selectedLongitude;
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

  bool _eventPaidParticipation = false;
  bool _eventUnlimitedPeople = true;
  double _eventRadiusKm = 3.0;

  bool _submitting = false;
  bool _didInit = false;
  bool _isAnalyzingImages = false;
  bool _isBackSwipeCandidate = false;
  double _backSwipeDx = 0;

  // Route-animation listener — kept so we can remove it in dispose
  void Function(AnimationStatus)? _routeAnimationListener;

  @override
  void initState() {
    super.initState();
    unawaited(AppImagePicker.prewarm());
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _enableInteractiveMap();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInit) {
      _didInit = true;
      if (widget.composeType == MapComposeType.request) {
        _titleController.text = _defaultTitle();
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _locationController.dispose();
    _photoCaptionController.dispose();
    _eventPeopleController.dispose();
    _photoPageController.dispose();
    _currentPhotoNotifier.dispose();
    _isResolvingLocationNotifier.dispose();
    _mapSelectionDebounce?.cancel();
    _mapAutoHideTimer?.cancel();
    // Clean up route animation listener if disposed before transition finishes
    if (_routeAnimationListener != null) {
      ModalRoute.of(context)?.animation
          ?.removeStatusListener(_routeAnimationListener!);
      _routeAnimationListener = null;
    }
    _googleMapController = null;
    _yandexMapController = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AuthBloc>(); // Rebuild when user currency changes
    return WillPopScope(
      onWillPop: () async {
        _navigateBack();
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
                            if (widget.composeType != MapComposeType.note) ...[
                              _buildTitleInput(),
                              const SizedBox(height: 20),
                            ],
                            _buildDescriptionInput(),
                            if (widget.composeType == MapComposeType.request) ...[
                              const SizedBox(height: 14),
                              _buildPriceInput(label: AppLocalizations.of(context)!.mapPriceUzsLabel),
                            ],
                            if (widget.composeType == MapComposeType.event) ...[
                              const SizedBox(height: 14),
                              _buildParticipationTypeRow(),
                              const SizedBox(height: 10),
                              _buildPeopleLimitRow(),
                              const SizedBox(height: 14),
                              _buildEventRadiusSection(),
                            ],
                            const SizedBox(height: 22),
                            RepaintBoundary(
                              child: PostListingMapSection(
                                selectionPinAssetPath:
                                    _selectionPinAssetPath(),
                                isInteractiveMapEnabled:
                                    _isInteractiveMapEnabled,
                                isMapLocked: _isMapLocationLocked,
                                onUnlockMap: _unlockMapLocation,
                                isMapReady: _isMapReady,
                                selectedLatitude: _selectedLatitude,
                                selectedLongitude: _selectedLongitude,
                                mapCenter: _mapCenter,
                                mapZoom: _mapZoom,
                                selectedRegion: _selectedMapRegion(),
                                currentLocation: _locationService().currentLocation,
                                yandexUserLocationBytes:
                                    _yandexUserLocationBytes,
                                yandexUserLocationPixelRatio:
                                    WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio,
                                onEnableInteractiveMap: _enableInteractiveMap,
                                onYandexMapCreated: _handleYandexMapCreated,
                                onGoogleMapCreated: _handleGoogleMapCreated,
                                onMapTap: _handleMapTap,
                                onMapCameraMove: _handleMapCameraMove,
                                onMapCameraIdle:
                                    _scheduleCenterSelectionCommit,
                                onMoveToMyLocation: () =>
                                    unawaited(_moveToMyLocation()),
                                onOpenFullscreenPicker:
                                  _openFullscreenMapPicker,
                                eventRadiusKm: widget.composeType == MapComposeType.event
                                    ? _eventRadiusKm
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildLocationCaption(),
                            const SizedBox(height: 28),
                            _buildPublishButton(),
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
                child: SafeArea(bottom: false, child: _buildStickyBackButton()),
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
                              (_selectedImages.length + (hasAddSlide ? 1 : 0)) -
                              1;
                          if (_currentPhotoNotifier.value > lastIndex &&
                              lastIndex >= 0) {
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
    final postingType = _aiPostingTypeForCompose();
    final locale = getIt<AppSettingsService>().languageCode;
    final parsedPrice = _parsePrice(_priceController.text);
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';

    return AiRegenerationWidget(
      images: _selectedImages,
      context: postingType,
      locale: locale,
      postingType: postingType,
      getPreviousContext: () => {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': parsedPrice,
        'currency': userCurrency,
        'location': _locationController.text.trim(),
        'compose_type': widget.composeType.name,
        'event_paid_participation': _eventPaidParticipation,
        'event_unlimited_people': _eventUnlimitedPeople,
        'event_radius_km': _eventRadiusKm,
        'event_people_limit': _eventPeopleController.text.trim(),
      },
      onRegenerated: (result) {
        setState(() {
          if (widget.composeType != MapComposeType.note) {
            _titleController.text = result.title;
          }
          _descriptionController.text = result.description;

          if (widget.composeType == MapComposeType.event) {
            // Paid participation flag
            if (result.eventPaidParticipation != null) {
              _eventPaidParticipation = result.eventPaidParticipation!;
            }
            // People limit
            if (result.eventPeopleLimit != null &&
                result.eventPeopleLimit! > 0) {
              _eventUnlimitedPeople = false;
              _eventPeopleController.text =
                  result.eventPeopleLimit.toString();
            }
            // Radius
            if (result.eventRadiusKm != null) {
              _eventRadiusKm =
                  result.eventRadiusKm!.clamp(1.0, 5.0);
            }
          }

          // Price — for requests and paid events
          final allowsPrice =
              widget.composeType == MapComposeType.request ||
              (widget.composeType == MapComposeType.event &&
                  _eventPaidParticipation);
          if (allowsPrice &&
              result.price != null &&
              result.price! > 0) {
            final aiCurrency = result.currency ?? userCurrency;
            final converted = context.read<CurrencyBloc>().state.convert(
              result.price!,
              from: aiCurrency,
              to: userCurrency,
            );
            _priceController.text = converted.toStringAsFixed(
              converted % 1 == 0 ? 0 : 2,
            );
          }
        });
      },
    );
  }

  Widget _buildTitleInput() {
    return TextFormField(
      controller: _titleController,
      textInputAction: TextInputAction.next,
      readOnly: _isAnalyzingImages,
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: _isAnalyzingImages ? const Color(0xFF8AAFC8) : const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: _isAnalyzingImages
            ? AppLocalizations.of(context)!.commonAiAnalyzing
            : AppLocalizations.of(context)!.commonTitleHint,
        labelStyle: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF7A8EA4)),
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
        if (widget.composeType == MapComposeType.note) {
          return null;
        }
        if ((value ?? '').trim().length < 3) {
          return AppLocalizations.of(context)!.mapMinChars;
        }
        return null;
      },
    );
  }

  Widget _buildDescriptionInput() {
    final hint = widget.composeType == MapComposeType.note
        ? AppLocalizations.of(context)!.mapNoteDescriptionHint
        : AppLocalizations.of(context)!.mapDescriptionHint;

    return TextFormField(
      controller: _descriptionController,
      textInputAction: TextInputAction.newline,
      minLines: 1,
      maxLines: null,
      readOnly: _isAnalyzingImages,
      style: AdaptiveFonts.soraLike(
        fontSize: 15,
        height: 1.5,
        color: _isAnalyzingImages ? const Color(0xFF8AAFC8) : const Color(0xFF1E3552),
      ),
      decoration: InputDecoration(
        labelText: _isAnalyzingImages
            ? AppLocalizations.of(context)!.commonAiAnalyzing
            : hint,
        labelStyle: AdaptiveFonts.soraLike(fontSize: 13, color: const Color(0xFF7A8EA4)),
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

  Widget _buildPriceInput({required String label}) {
    final l10n = AppLocalizations.of(context)!;
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';
    return _buildInputShell(
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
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
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: _priceKey,
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          _ThousandsFormatter(),
                        ],
                        textAlign: TextAlign.right,
                        textInputAction: TextInputAction.done,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E3552),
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
                          if (widget.composeType == MapComposeType.event &&
                              !_eventPaidParticipation) {
                            return null;
                          }
                          if (widget.composeType == MapComposeType.note) {
                            return null;
                          }
                          final parsed = _parsePrice(value ?? '');
                          if (parsed == null || parsed <= 0) {
                            return l10n.commonErrorInvalidPrice;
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
                ValueListenableBuilder<FormFieldState?>(
                  valueListenable: ValueNotifier(null),
                  builder: (_, __, ___) {
                    final err = _priceKey.currentState?.errorText;
                    if (err == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        err,
                        style: AdaptiveFonts.soraLike(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFA83B50),
                          letterSpacing: 0.15,
                          height: 1.4,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventRadiusSection() {
    final l10n = AppLocalizations.of(context)!;
    final radiusLabel = _eventRadiusKm == _eventRadiusKm.roundToDouble()
        ? _eventRadiusKm.toInt().toString()
        : _eventRadiusKm.toStringAsFixed(1);

    return _buildInputShell(
      verticalPadding: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.mapEventRadiusLabel,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E3552),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF2E6DA4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$radiusLabel ${l10n.mapKmUnit}',
                  style: AdaptiveFonts.soraLike(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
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
              value: _eventRadiusKm,
              min: 1.0,
              max: 5.0,
              divisions: 8,
              onChanged: (value) {
                setState(() => _eventRadiusKm = value);
              },
              onChangeEnd: (value) {
                if (_selectedLatitude != null && _selectedLongitude != null) {
                  unawaited(_animateToZoom(
                    LatLng(_selectedLatitude!, _selectedLongitude!),
                    _zoomForEventRadius(value),
                  ));
                }
              },
            ),
          ),
          Text(
            l10n.mapEventRadiusDescription(radiusLabel),
            style: AdaptiveFonts.soraLike(
              fontSize: 12,
              color: const Color(0xFF60778F),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParticipationTypeRow() {
    final l10n = AppLocalizations.of(context)!;
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';
    return _buildInputShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  l10n.mapParticipationType,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E3552),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: _SlidingToggle(
                  leftLabel: l10n.mapFreeParticipation,
                  rightLabel: l10n.mapPaidParticipation,
                  rightSelected: _eventPaidParticipation,
                  onChanged: (rightSelected) =>
                      setState(() => _eventPaidParticipation = rightSelected),
                ),
              ),
            ],
          ),
          if (_eventPaidParticipation) ...[
            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFFD8E2ED)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                _ThousandsFormatter(),
              ],
              textInputAction: TextInputAction.done,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E3552),
              ),
              decoration: InputDecoration(
                hintText: l10n.mapParticipationFeeLabel,
                hintStyle: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  color: const Color(0xFF7A8EA4),
                ),
                filled: true,
                fillColor: const Color(0xFFF1F5FA),
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                suffixText: userCurrency,
                suffixStyle: AdaptiveFonts.soraLike(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF7A8EA4),
                ),
              ),
              validator: (value) {
                if (!_eventPaidParticipation) return null;
                final parsed = _parsePrice(value ?? '');
                if (parsed == null || parsed <= 0) {
                  return l10n.commonErrorInvalidPrice;
                }
                return null;
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPeopleLimitRow() {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInputShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  l10n.mapParticipantLimit,
                  style: AdaptiveFonts.soraLike(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E3552),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: _SlidingToggle(
                  leftLabel: l10n.mapNoParticipantLimit,
                  rightLabel: l10n.mapWithParticipantLimit,
                  rightSelected: !_eventUnlimitedPeople,
                  onChanged: (rightSelected) =>
                      setState(() => _eventUnlimitedPeople = !rightSelected),
                ),
              ),
            ],
          ),
          if (!_eventUnlimitedPeople) ...[
            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFFD8E2ED)),
            const SizedBox(height: 12),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: _peopleKey,
                        controller: _eventPeopleController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          _NoLeadingZeroFormatter(),
                        ],
                        style: AdaptiveFonts.soraLike(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E3552),
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.mapEventPeopleHint,
                          hintStyle: AdaptiveFonts.soraLike(
                            fontSize: 15,
                            color: const Color(0xFF7A8EA4),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF1F5FA),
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
                          if (widget.composeType != MapComposeType.event ||
                              _eventUnlimitedPeople) {
                            return null;
                          }
                          final parsed = int.tryParse((value ?? '').trim());
                          if (parsed == null || parsed <= 0) {
                            return l10n.mapEnterPeopleCount;
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    _buildPeopleCounterButton(
                      icon: Icons.remove,
                      onTap: () {
                        final current =
                            int.tryParse(_eventPeopleController.text.trim()) ?? 0;
                        if (current > 1) {
                          _eventPeopleController.text = (current - 1).toString();
                        }
                      },
                    ),
                    const SizedBox(width: 6),
                    _buildPeopleCounterButton(
                      icon: Icons.add,
                      onTap: () {
                        final current =
                            int.tryParse(_eventPeopleController.text.trim()) ?? 0;
                        _eventPeopleController.text = (current + 1).toString();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
        ),
        if (_peopleKey.currentState?.errorText != null)
          Transform.translate(
            offset: const Offset(18, -6),
            child: Text(
              _peopleKey.currentState!.errorText!,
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
    );
  }

  Widget _buildPeopleCounterButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return _HoldRepeatButton(
      icon: icon,
      onAction: onTap,
      iconColor: const Color(0xFF3473B1),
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

  Widget _buildStickyBackButton() {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _navigateBack,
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

  Widget _buildPublishButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _submitting ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2E6DA4),
          disabledBackgroundColor: const Color(0xFF8AAFC8),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: _submitting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                widget.composeType == MapComposeType.note
                    ? AppLocalizations.of(context)!.mapPublishNote
                    : widget.composeType == MapComposeType.request
                    ? AppLocalizations.of(context)!.mapPublishRequest
                    : AppLocalizations.of(context)!.mapPublishEvent,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  void _navigateBack() {
    if (Navigator.of(context).canPop()) {
      context.pop();
      return;
    }
    context.go(RouteNames.map);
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
      _navigateBack();
    }
  }

  void _handleBackSwipeCancel() {
    _isBackSwipeCandidate = false;
    _backSwipeDx = 0;
  }

  Widget _buildBackSwipeHotZone() {
    final topOffset = _selectedImages.isNotEmpty ? 235.0 : 0.0;
    return Positioned(
      left: _backSwipeHotZoneLeft,
      top: topOffset,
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

  double? _parsePrice(String raw) {
    final normalized = raw
        .replaceAll('\u202F', '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();
    return double.tryParse(normalized);
  }

  /// Computes an appropriate Google Maps zoom level so that a circle of
  /// [radiusKm] km is fully visible with padding (approximately).
  double _zoomForEventRadius(double radiusKm) {
    // Linear interpolation: 1 km > zoom 13.5, 5 km > zoom 11.5
    return 13.5 - (radiusKm - 1.0) * 0.5;
  }

  Future<void> _pickImages() async {
    final remainingSlots = _maxImages - _selectedImages.length;
    if (remainingSlots <= 0) {
      return;
    }

    final pickedResult = await AppImagePicker.pickImagesWithCaption(
      context,
      picker: _imagePicker,
      remainingSlots: remainingSlots,
      totalLimit: _maxImages,
      imageQuality: 82,
      requestFullMetadata: false,
      initialCaption: _photoCaptionController.text,
    );
    final picked = pickedResult.files;

    if (picked.isEmpty || !mounted) {
      if (_photoCaptionController.text != pickedResult.caption) {
        setState(() {
          _photoCaptionController.text = pickedResult.caption;
        });
      }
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
      _photoCaptionController.text = pickedResult.caption;
    });

    if (showLimitNotice) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.commonMaxPhotosWarning)),
      );
    }

    unawaited(_analyzeImagesWithAi());
  }

  String _aiPostingTypeForCompose() {
    return switch (widget.composeType) {
      MapComposeType.note => 'post_a_note',
      MapComposeType.request => 'post_a_request',
      MapComposeType.event => 'post_an_event',
    };
  }

  Future<void> _analyzeImagesWithAi() async {
    if (_selectedImages.isEmpty) return;

    setState(() => _isAnalyzingImages = true);

    try {
      final aiService = getIt<AiImageAnalysisService>();
      final postingType = _aiPostingTypeForCompose();
      final locale = getIt<AppSettingsService>().languageCode;
      final parsedPrice = _parsePrice(_priceController.text);
      final caption = _photoCaptionController.text.trim();
      final aiAuthState = context.read<AuthBloc>().state;
      final userCurrency = aiAuthState is AuthAuthenticated ? aiAuthState.user.currency : 'UZS';
      final userFields = <String, dynamic>{
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'price': parsedPrice,
        'currency': userCurrency,
        'location': _locationController.text.trim(),
        'compose_type': widget.composeType.name,
        'event_paid_participation': _eventPaidParticipation,
        'event_unlimited_people': _eventUnlimitedPeople,
        'event_radius_km': _eventRadiusKm,
        'event_people_limit': _eventPeopleController.text.trim(),
      };

      final result = await aiService.analyze(
        _selectedImages,
        postingType,
        locale: locale,
        postingType: postingType,
        caption: caption,
        userFields: userFields,
      );

      if (!mounted || result == null) return;

      final filledFields = <String>[];
      setState(() {
        if (widget.composeType != MapComposeType.note &&
            _titleController.text.trim().isEmpty &&
            result.title.isNotEmpty) {
          _titleController.text = result.title;
          filledFields.add('title');
        }

        if (_descriptionController.text.trim().isEmpty &&
            result.description.isNotEmpty) {
          _descriptionController.text = result.description;
          filledFields.add('description');
        }

        final allowsPrice =
            widget.composeType == MapComposeType.request ||
            (widget.composeType == MapComposeType.event &&
                _eventPaidParticipation);
        if (allowsPrice &&
            _priceController.text.trim().isEmpty &&
            result.price != null &&
            result.price! > 0) {
          final aiCurrency = result.currency ?? userCurrency;
          final convertedAiPrice = context.read<CurrencyBloc>().state.convert(
            result.price!,
            from: aiCurrency,
            to: userCurrency,
          );
          _priceController.text = convertedAiPrice.toStringAsFixed(
            convertedAiPrice % 1 == 0 ? 0 : 2,
          );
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
                  color: Color(0xFF2E6DA4),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context)!.aiFilledFields(filledFields.join(' & ')),
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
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
      debugPrint('?? AI analysis error in map compose form: $e');
    } finally {
      if (mounted) {
        setState(() => _isAnalyzingImages = false);
      }
    }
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isInteractiveMapEnabled) return;
      final animation = ModalRoute.of(context)?.animation;
      if (animation == null || animation.status == AnimationStatus.completed) {
        _triggerMapLoad();
        return;
      }
      _routeAnimationListener = (AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          animation.removeStatusListener(_routeAnimationListener!);
          _routeAnimationListener = null;
          if (mounted && _isInteractiveMapEnabled) _triggerMapLoad();
        }
      };
      animation.addStatusListener(_routeAnimationListener!);
    });
  }

  void _triggerMapLoad() {
    if (!mounted || !_isInteractiveMapEnabled || _isMapReady) return;
    setState(() => _isMapReady = true);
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

    final targetZoom = widget.composeType == MapComposeType.event
        ? _zoomForEventRadius(_eventRadiusKm)
        : _selectionMaxZoom;
    if (_mapZoom < targetZoom || widget.composeType == MapComposeType.event) {
      await _animateToZoom(currentCenter, targetZoom);
      _mapZoom = targetZoom;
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
        : (_mapZoom < (_selectionMaxZoom - 1) ? _initialSelectionZoom : _mapZoom);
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
    final result =
        await Navigator.of(context).push<PostFullscreenLocationPickerResult>(
          MaterialPageRoute(
            builder: (_) => PostFullscreenLocationPicker(
              selectionPinAssetPath: _selectionPinAssetPath(),
              initialCenter: _mapCenter,
              initialZoom: _mapZoom,
              initialMapMode: _pickerMapMode,
              selectedRegion: _selectedMapRegion(),
              currentLocation: _locationService().currentLocation,
              requestCurrentLocation: _requestCurrentLocationForPicker,
              eventRadiusKm: widget.composeType == MapComposeType.event
                  ? _eventRadiusKm
                  : null,
            ),
            fullscreenDialog: true,
          ),
        );

    if (result == null || !mounted) {
      return;
    }

    _mapAutoHideTimer?.cancel();

    // If the user adjusted the radius inside the fullscreen picker, sync it back.
    if (result.eventRadiusKm != null &&
        widget.composeType == MapComposeType.event) {
      _eventRadiusKm = result.eventRadiusKm!;
    }

    setState(() {
      _pickerMapMode = result.mapMode;
      _mapCenter = result.target;
      _selectedLatitude = result.target.latitude;
      _selectedLongitude = result.target.longitude;
      _isMapLocationLocked = true;
    });

    final targetZoom = widget.composeType == MapComposeType.event
        ? _zoomForEventRadius(_eventRadiusKm)
        : result.zoom;
    await _animateToZoom(result.target, targetZoom);
    _mapZoom = targetZoom;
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

  String _selectionPinAssetPath() {
    switch (widget.composeType) {
      case MapComposeType.note:
        return 'assets/pins/notes_pin.png';
      case MapComposeType.request:
        return 'assets/pins/requests_pin.png';
      case MapComposeType.event:
        return 'assets/pins/events_pin.png';
    }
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

  Future<void> _submit() async {
    final isValid = _formKey.currentState!.validate();
    setState(() {});
    if (!isValid) {
      return;
    }

    if (_selectedLatitude == null || _selectedLongitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.jobsErrorSelectLocation)),
      );
      return;
    }

    final price = _parseResolvedPrice();
    if (_requiresPrice() && (price == null || price <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.commonErrorInvalidPrice)),
      );
      return;
    }

    setState(() => _submitting = true);

    final result = await getIt<AddMarkerUseCase>()(
      AddMarkerParams(
        type: _markerType(),
        title: _resolvedTitle(),
        description: _resolvedDescription(),
        location: Location(
          latitude: _selectedLatitude!,
          longitude: _selectedLongitude!,
        ),
        price: price,
        category: _defaultCategory(),
        imageUrl: _selectedImages.isNotEmpty ? _selectedImages.first.path : null,
      ),
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    result.fold(
      (failure) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failure.message)));
      },
      (marker) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.mapPostCreatedSuccess(_localizedPageTitle(AppLocalizations.of(context)!)))),
        );
        navigateToPostedListingOnMap(context: context, marker: marker);
      },
    );
  }

  bool _requiresPrice() {
    if (widget.composeType == MapComposeType.request) {
      return true;
    }
    if (widget.composeType == MapComposeType.event) {
      return _eventPaidParticipation;
    }
    return false;
  }

  double? _parseResolvedPrice() {
    if (!_requiresPrice()) {
      return null;
    }
    return _parsePrice(_priceController.text);
  }

  String _resolvedTitle() {
    if (widget.composeType == MapComposeType.note) {
      final description = _descriptionController.text.trim();
      if (description.isEmpty) {
        return _defaultTitle();
      }
      final compact = description.replaceAll(RegExp(r'\s+'), ' ').trim();
      return compact.length > 56 ? '${compact.substring(0, 56)}...' : compact;
    }
    return _titleController.text.trim();
  }

  String _resolvedDescription() {
    final base = _descriptionController.text.trim();
    if (widget.composeType != MapComposeType.event) {
      return base;
    }

    final l10n = AppLocalizations.of(context)!;
    final radius = _eventRadiusKm;
    final participation = _eventPaidParticipation ? l10n.eventParticipationPaid : l10n.eventParticipationFree;
    final people = _eventUnlimitedPeople
        ? l10n.eventUnlimited
        : (_eventPeopleController.text.trim().isEmpty
              ? l10n.eventNotSet
              : _eventPeopleController.text.trim());
    final fee = _eventPaidParticipation
        ? (_priceController.text.trim().isEmpty
              ? l10n.eventNotSet
              : _priceController.text.trim())
        : '0';

    return '$base\n\n'
        '${l10n.eventDetailsHeader}'
        '${l10n.eventRadiusNotification(radius.toStringAsFixed(radius == radius.roundToDouble() ? 0 : 1))}'
        '${l10n.eventParticipationType(participation)}'
        '${l10n.eventParticipationFeeLabel(fee)}'
        '${l10n.eventPeopleNeeded(people)}';
  }

  MarkerType _markerType() {
    switch (widget.composeType) {
      case MapComposeType.note:
        return MarkerType.note;
      case MapComposeType.request:
        return MarkerType.request;
      case MapComposeType.event:
        return MarkerType.events;
    }
  }

  String _defaultCategory() {
    switch (widget.composeType) {
      case MapComposeType.note:
        return 'notes';
      case MapComposeType.request:
        return 'requests';
      case MapComposeType.event:
        return 'events';
    }
  }

  String _defaultTitle() {
    switch (widget.composeType) {
      case MapComposeType.note:
        return AppLocalizations.of(context)!.mapDefaultTitleNote;
      case MapComposeType.request:
        return AppLocalizations.of(context)!.mapDefaultTitleRequest;
      case MapComposeType.event:
        return AppLocalizations.of(context)!.mapDefaultTitleEvent;
    }
  }

  String _localizedPageTitle(AppLocalizations l10n) {
    switch (widget.composeType) {
      case MapComposeType.note:
        return l10n.plusPostNoteTitle;
      case MapComposeType.request:
        return l10n.plusPostRequestTitle;
      case MapComposeType.event:
        return l10n.plusPostEventTitle;
    }
  }

}

/// Two-option sliding-pill toggle matching the LocationTypeToggle design.
/// [rightSelected] == false → left tab active, true → right tab active.
class _SlidingToggle extends StatefulWidget {
  const _SlidingToggle({
    required this.leftLabel,
    required this.rightLabel,
    required this.rightSelected,
    required this.onChanged,
  });

  final String leftLabel;
  final String rightLabel;
  final bool rightSelected;
  final ValueChanged<bool> onChanged;

  @override
  State<_SlidingToggle> createState() => _SlidingToggleState();
}

class _SlidingToggleState extends State<_SlidingToggle>
    with SingleTickerProviderStateMixin {
  static const _bg = Color(0xFFF1F5FA);
  static const _primary = Color(0xFF2E6DA4);
  static const _border = Color(0xFFD8E2ED);
  static const _txtSub = Color(0xFF60778F);
  static const _padding = 3.0;
  static const _gap = 3.0;
  static const _duration = Duration(milliseconds: 220);

  late final AnimationController _ctrl;
  late final CurvedAnimation _anim;

  void _select(bool rightSelected) {
    rightSelected ? _ctrl.forward() : _ctrl.reverse();
    widget.onChanged(rightSelected);
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: _duration,
      value: widget.rightSelected ? 1.0 : 0.0,
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void didUpdateWidget(_SlidingToggle old) {
    super.didUpdateWidget(old);
    if (old.rightSelected != widget.rightSelected) {
      final target = widget.rightSelected ? 1.0 : 0.0;
      if ((_ctrl.value - target).abs() > 0.01) {
        widget.rightSelected ? _ctrl.forward() : _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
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
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _border),
            ),
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, _) {
                final t = _anim.value;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Stack(
                  children: [
                    // sliding pill
                    Positioned(
                      left: t * (tabWidth + _gap),
                      top: 0,
                      bottom: 0,
                      width: tabWidth,
                      child: Container(
                        decoration: BoxDecoration(
                          color: _primary,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                    // tap targets
                    Row(
                      children: [
                        _SlidingTab(
                          label: widget.leftLabel,
                          colorT: 1.0 - t,
                          txtSub: _txtSub,
                          onTap: () => _select(false),
                        ),
                        SizedBox(width: _gap),
                        _SlidingTab(
                          label: widget.rightLabel,
                          colorT: t,
                          txtSub: _txtSub,
                          onTap: () => _select(true),
                        ),
                      ],
                    ),
                  ],
                ),
                ); // ClipRRect
              },
            ),
          );
        },
      ),
    );
  }
}

class _SlidingTab extends StatelessWidget {
  const _SlidingTab({
    required this.label,
    required this.colorT,
    required this.txtSub,
    required this.onTap,
  });

  final String label;
  final double colorT;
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
          padding: const EdgeInsets.symmetric(vertical: 7),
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

class _ThousandsFormatter extends TextInputFormatter {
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
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final formatted = formatRawDigits(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _NoLeadingZeroFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.startsWith('0') && text.length > 1) {
      if (text[1] == '.' || text[1] == ',') return newValue;
      final stripped = text.replaceFirst(RegExp(r'^0+'), '');
      final result = stripped.isEmpty ? '0' : stripped;
      return newValue.copyWith(
        text: result,
        selection: TextSelection.collapsed(offset: result.length),
      );
    }
    return newValue;
  }
}

class _HoldRepeatButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onAction;
  final Color iconColor;

  const _HoldRepeatButton({
    required this.icon,
    required this.onAction,
    this.iconColor = const Color(0xFF2E6DA4),
  });

  @override
  State<_HoldRepeatButton> createState() => _HoldRepeatButtonState();
}

class _HoldRepeatButtonState extends State<_HoldRepeatButton> {
  Timer? _holdTimer;

  void _startHold() {
    widget.onAction();
    _holdTimer = Timer(const Duration(milliseconds: 400), () {
      _holdTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
        widget.onAction();
      });
    });
  }

  void _stopHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _startHold(),
      onTapUp: (_) => _stopHold(),
      onTapCancel: _stopHold,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: const Color(0xFFE8EDF5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(widget.icon, size: 18, color: widget.iconColor),
      ),
    );
  }
}
