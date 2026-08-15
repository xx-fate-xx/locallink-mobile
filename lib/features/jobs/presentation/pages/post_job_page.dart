import 'dart:async';
import 'dart:io';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geocoding/geocoding.dart' hide Location;
import 'package:geolocator/geolocator.dart';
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
import '../../../../shared/widgets/location_type_toggle.dart';
import '../../../../shared/widgets/ai_regeneration_widget.dart';
import '../../../../shared/widgets/contact_mode_selector.dart';
import '../../../map/data/services/location_service.dart';
import '../../../map/presentation/bloc/map_markers_bloc.dart';
import '../../../map/presentation/utils/post_success_map_navigation.dart';
import '../../../map/presentation/bloc/map_markers_event.dart';
import '../../../map/domain/entities/location.dart';
import '../../../map/presentation/widgets/post_fullscreen_location_picker.dart';
import '../../../map/utils/map_marker_generator.dart';
import '../../domain/entities/job_category_suggestion.dart';
import '../../domain/entities/job_type.dart';
import '../../domain/usecases/get_job_details_usecase.dart';
import '../../domain/usecases/suggest_job_categories_usecase.dart';
import '../../domain/usecases/suggest_job_skills_usecase.dart';
import '../bloc/job_post/job_post_bloc.dart';
import '../bloc/job_post/job_post_event.dart';
import '../bloc/job_post/job_post_state.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../currency/presentation/bloc/currency_bloc.dart';
import 'package:locallink/l10n/app_localizations.dart';

class PostJobPage extends StatefulWidget {
  final String? initialCategoryId;
  final String? initialCategoryName;
  final String? jobId;
  final double? initialLatitude;
  final double? initialLongitude;

  const PostJobPage({
    super.key,
    this.initialCategoryId,
    this.initialCategoryName,
    this.jobId,
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  State<PostJobPage> createState() => _PostJobPageState();
}

class _PostJobPageState extends State<PostJobPage> {
  static const double _backSwipeHotZoneLeft = 22;
  static const double _backSwipeHotZoneWidth = 132;
  static const double _backSwipeVelocityThreshold = 320;
  static const double _backSwipeDistanceThreshold = 56;
  static const int _maxImages = 7;
  static const LatLng _defaultMapCenter = LatLng(41.2995, 69.2401);
  static const double _selectionMaxZoom = 20;
  static const double _initialSelectionZoom = 19.2;
  static const double _metaControlWidth = 176;
  static const Duration _mapSelectionIdleDelay = Duration(seconds: 2);
  static const Duration _skillsSuggestDebounce = Duration(milliseconds: 950);
  static const Duration _categorySuggestDebounceDuration = Duration(
    milliseconds: 1600,
  );
  static const double _maxBudgetValue = 99999999999.99;
  static const int _suggestMinChars = 8;
  static Uint8List? _cachedYandexUserLocationBytes;
  static Future<void>? _yandexIconsLoadFuture;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _detailedDescriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _budgetController = TextEditingController();
  final _budgetKey = GlobalKey<FormFieldState>();
  final _workersKey = GlobalKey<FormFieldState>();
  final _skillsController = TextEditingController();
  final _workersController = TextEditingController(text: '1');
  final _photoCaptionController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final PageController _photoPageController = PageController();
  final ValueNotifier<int> _currentPhotoNotifier = ValueNotifier<int>(0);

  GoogleMapController? _googleMapController;
  yandex.YandexMapController? _yandexMapController;
  double _mapZoom = 14;
  LatLng _mapCenter = _defaultMapCenter;

  String _paymentTypeUi = 'fixed';
  String _jobTypeUi = 'one_time';
  int _workersNeeded = 1;
  String? _selectedCategoryId;
  String? _selectedCategoryName;
  double? _selectedLatitude;
  double? _selectedLongitude;
  String _locationType = 'static';
  String _contactPhoneMode = 'registered';
  String? _customPhone;
  bool _isMapLocationLocked = false;
  bool _hasLocationPermission = false;
  bool _isResolvingLocation = false;
  bool _isLoading = false;
  bool _isMapReady = false;
  final List<XFile> _selectedImages = <XFile>[];
  bool _isAnalyzingImages = false;
  bool get _isNegotiable => _paymentTypeUi == 'negotiable';
  Uint8List? _yandexUserLocationBytes;
  PostPickerMapMode _pickerMapMode = PostPickerMapMode.hybrid;

  final Set<String> _selectedSuggestedSkills = <String>{};
  final Set<String> _customSkills = <String>{};
  final Set<String> _deselectedCustomSkills = <String>{};
  List<String> _autoSkillSuggestions = const [];
  bool _isLoadingSkillSuggestions = false;
  Timer? _categorySuggestDebounce;
  Timer? _skillsDebounce;
  Timer? _mapSelectionDebounce;
  int _categorySuggestRevision = 0;
  int _skillsRequestRevision = 0;
  bool _isCategorySuggestInFlight = false;
  bool _isSkillSuggestInFlight = false;
  bool _categorySuggestQueued = false;
  bool _skillsSuggestQueued = false;
  String _lastCategorySuggestKey = '';
  String _lastSkillsSuggestKey = '';
  bool _isBackSwipeCandidate = false;
  double _backSwipeDx = 0;

  // Route-animation listener � kept so we can remove it in dispose
  void Function(AnimationStatus)? _routeAnimationListener;

  @override
  void initState() {
    super.initState();
    unawaited(AppImagePicker.prewarm());
    _titleController.addListener(_refreshContentSuggestions);
    _detailedDescriptionController.addListener(_refreshContentSuggestions);

    if (widget.initialCategoryId != null) {
      _selectedCategoryId = widget.initialCategoryId;
    }
    if ((widget.initialCategoryName ?? '').trim().isNotEmpty) {
      _selectedCategoryName = widget.initialCategoryName!.trim();
    }

    if (widget.jobId != null) {
      _loadJobData();
    }

    _scheduleDeferredMapLoad();
    _syncLocationPermissionState();

    _refreshContentSuggestions();
  }

  Future<void> _syncLocationPermissionState() async {
    final permission = await Geolocator.checkPermission();
    final hasPermission =
        permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
    if (!mounted || _hasLocationPermission == hasPermission) {
      return;
    }

    setState(() {
      _hasLocationPermission = hasPermission;
    });
  }

  void _scheduleDeferredMapLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final animation = ModalRoute.of(context)?.animation;
      if (animation == null || animation.status == AnimationStatus.completed) {
        // No push animation in progress (e.g. initial route) � load now
        _triggerMapLoad();
        return;
      }
      // Wait for the push transition to finish before loading the map
      _routeAnimationListener = (AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          animation.removeStatusListener(_routeAnimationListener!);
          _routeAnimationListener = null;
          if (mounted) _triggerMapLoad();
        }
      };
      animation.addStatusListener(_routeAnimationListener!);
    });
  }

  /// Load the map if it hasn't been loaded yet.
  /// Called both after route-animation and immediately on toggle tap.
  void _ensureMapReady() {
    if (_isMapReady) return;
    // Cancel any pending route-animation listener � we're loading now
    final animation = ModalRoute.of(context)?.animation;
    if (_routeAnimationListener != null && animation != null) {
      animation.removeStatusListener(_routeAnimationListener!);
      _routeAnimationListener = null;
    }
    _triggerMapLoad();
  }

  void _triggerMapLoad() {
    if (!mounted || _isMapReady) return;
    setState(() => _isMapReady = true);
    if (_selectedMapRegion() == MapRegion.postSoviet) {
      _prepareYandexPickerIcons();
    }
    if (widget.jobId == null) {
      if (widget.initialLatitude != null && widget.initialLongitude != null) {
        setState(() {
          _mapCenter = LatLng(widget.initialLatitude!, widget.initialLongitude!);
          _mapZoom = _selectionMaxZoom;
          _selectedLatitude = widget.initialLatitude;
          _selectedLongitude = widget.initialLongitude;
          _isMapLocationLocked = true;
        });
      } else {
        unawaited(_moveToMyLocation(forceMaxZoom: true, resolveAddress: false));
      }
    }
    _scheduleCenterSelectionCommit();
  }

  Future<void> _prepareYandexPickerIcons() async {
    final dpr =
        WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;

    if (_cachedYandexUserLocationBytes != null) {
      if (!mounted) return;
      setState(() {
        _yandexUserLocationBytes = _cachedYandexUserLocationBytes;
      });
      return;
    }

    _yandexIconsLoadFuture ??= _loadAndCacheYandexPickerIcons(pixelRatio: dpr);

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

  @override
  void dispose() {
    _titleController.removeListener(_refreshContentSuggestions);
    _detailedDescriptionController.removeListener(_refreshContentSuggestions);
    _categorySuggestDebounce?.cancel();
    _skillsDebounce?.cancel();
    _mapSelectionDebounce?.cancel();
    // Clean up route animation listener if page is disposed before route completes
    if (_routeAnimationListener != null) {
      ModalRoute.of(context)?.animation
          ?.removeStatusListener(_routeAnimationListener!);
      _routeAnimationListener = null;
    }

    _titleController.dispose();
    _detailedDescriptionController.dispose();
    _locationController.dispose();
    _budgetController.dispose();
    _skillsController.dispose();
    _workersController.dispose();
    _photoCaptionController.dispose();
    _photoPageController.dispose();
    _currentPhotoNotifier.dispose();
    _yandexMapController = null;
    _googleMapController = null;
    super.dispose();
  }

  Future<void> _loadJobData() async {
    if (widget.jobId == null) return;

    setState(() => _isLoading = true);
    try {
      final result = await getIt<GetJobDetailsUseCase>()(widget.jobId!);

      if (!mounted) return;

      result.fold(
        (failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.jobsErrorLoadJob(failure.message))),
          );
        },
        (job) {
          _titleController.text = job.title;
          _detailedDescriptionController.text = job.description;
          _locationController.text = job.location;
          final loadAuthState = context.read<AuthBloc>().state;
          final loadUserCurrency = loadAuthState is AuthAuthenticated ? loadAuthState.user.currency : 'UZS';
          final convertedBudget = context.read<CurrencyBloc>().state.convert(
            job.price,
            from: job.currency,
            to: loadUserCurrency,
          );
          _budgetController.text = _formatBudgetForInput(convertedBudget);
          _workersNeeded = job.workersNeeded > 0 ? job.workersNeeded : 1;
          _workersController.text = _workersNeeded.toString();
          _paymentTypeUi = _normalizePaymentType(job.paymentType);
          _jobTypeUi = JobTypeMapper.toJson(job.jobType);
          _locationType = job.locationType;
          _contactPhoneMode = job.contactPhoneMode;
          _customPhone = job.customPhone;
          _selectedLatitude = job.latitude;
          _selectedLongitude = job.longitude;
          _selectedCategoryId = job.categoryId;
          _selectedSuggestedSkills
            ..clear()
            ..addAll(job.skills.where((s) => _autoSkillSuggestions.contains(s)));
          _customSkills
            ..clear()
            ..addAll(job.skills.where((s) => !_autoSkillSuggestions.contains(s)));

          if (_selectedLatitude != null && _selectedLongitude != null) {
            _mapCenter = LatLng(_selectedLatitude!, _selectedLongitude!);
            _mapZoom = _selectionMaxZoom;
            _isMapLocationLocked = true;
            _scheduleCenterSelectionCommit();
          }

          setState(() {});
          _refreshContentSuggestions();
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AuthBloc>(); // Rebuild when user currency changes

    return BlocProvider(
      create: (_) => getIt<JobPostBloc>(),
      child: WillPopScope(
        onWillPop: () async {
          _navigateBackToJobs(context);
          return false;
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFF1F5FA),
          extendBody: true,
          body: BlocConsumer<JobPostBloc, JobPostState>(
            listener: (context, state) {
              if (state is JobPostSuccess) {
                // Live GPS starts only after moderation approval.
                final message = widget.jobId != null
                    ? AppLocalizations.of(context)!.jobsUpdatedSnackbar
                    : AppLocalizations.of(context)!.jobsPostedSnackbar;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(message)));
                final job = state.job;
                if (job.latitude != null && job.longitude != null) {
                  navigateToPostedListingOnMap(
                    context: context,
                    marker: mapMarkerFromJob(job),
                  );
                } else {
                  getIt<MapMarkersBloc>().add(MapMarkersRefreshRequested());
                  final token =
                      DateTime.now().microsecondsSinceEpoch.toString();
                  context.go('/jobs?reset=1&returnToken=$token');
                }
              }

              if (state is JobPostError) {
                ScaffoldMessenger.of(context).clearSnackBars();
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(state.message)));
              }
            },
            builder: (context, state) {
              if (_isLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              return Form(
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
                              padding: EdgeInsets.fromLTRB(
                                20,
                                20,
                                20,
                                40 + MediaQuery.of(context).padding.bottom,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildAiRegenerationSection(),
                                  _buildTitleInput(),
                                  const SizedBox(height: 20),
                                  _buildDescriptionInput(),
                                  const SizedBox(height: 24),
                                  LocationTypeToggle(
                                    value: _locationType,
                                    disabled: _isLoading,
                                    onChanged: (v) {
                                      setState(() => _locationType = v);
                                      _ensureMapReady();
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  // Keep map always in tree (Offstage) so the
                                  // native view isn't destroyed on live-static
                                  // toggle � avoids jank from re-initialization.
                                  Offstage(
                                    offstage: _locationType != 'static',
                                    child: Column(
                                      children: [
                                        _buildLocationPickerMap(context),
                                        const SizedBox(height: 12),
                                        _buildLocationCaption(),
                                        const SizedBox(height: 20),
                                      ],
                                    ),
                                  ),
                                  if (_locationType == 'static')
                                    const SizedBox.shrink()
                                  else
                                    const SizedBox(height: 20),
                                  _buildWorkersNeededRow(),
                                  const SizedBox(height: 14),
                                  _buildJobTypeRow(),
                                  if (!_isNegotiable) ...[
                                    const SizedBox(height: 14),
                                    _buildPriceRow(),
                                  ],
                                  const SizedBox(height: 14),
                                  _buildPaymentTypeRow(),
                                  const SizedBox(height: 24),
                                  Text(
                                    AppLocalizations.of(context)!.jobsSkillsLabel,
                                    style: AdaptiveFonts.soraLike(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF1E3552),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  _buildSkillManualInput(),
                                  const SizedBox(height: 14),
                                  _buildSkillsSuggestions(),
                                  const SizedBox(height: 28),
                                  ContactModeSelector(
                                    initialMode: _contactPhoneMode,
                                    initialCustomPhone: _customPhone,
                                    onModeChanged: (val) => setState(() => _contactPhoneMode = val),
                                    onPhoneChanged: (val) => setState(() => _customPhone = val),
                                  ),
                                  const SizedBox(height: 28),
                                  _buildPublishButton(context, isSubmitting: state is JobPostLoading),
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
              );
            },
          ),
        ),
      ),
    );
  }

  void _navigateBackToJobs(BuildContext context) {
    final openedFromMap =
        GoRouterState.of(context).uri.queryParameters['source'] == 'map';
    if (openedFromMap) {
      context.go('/map');
      return;
    }

    final categoryId = widget.initialCategoryId;
    final token = DateTime.now().microsecondsSinceEpoch.toString();
    if (categoryId != null && categoryId.isNotEmpty) {
      context.go(
        '/jobs?categoryId=${Uri.encodeComponent(categoryId)}&restoreParent=1&returnToken=$token',
      );
      return;
    }

    context.go('/jobs?returnToken=$token');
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
      _navigateBackToJobs(context);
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

  Widget _buildPhotoGallery() {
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
                final previewCacheWidth =
                    (MediaQuery.of(context).size.width *
                            MediaQuery.of(context).devicePixelRatio)
                        .round();
                const previewCacheHeight = 470; // 235 logical * 2
                final imageFile = File(_selectedImages[index].path);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Image.file(
                        imageFile,
                        fit: BoxFit.cover,
                        width: double.infinity,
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
                        width: double.infinity,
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
                              (_selectedImages.length +
                                      (hasAddSlide ? 1 : 0)) -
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
          const Icon(Icons.short_text_rounded, size: 16, color: Color(0xFF6B7F98)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AdaptiveFonts.soraLike(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF60778F),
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
              errorMode
                  ? AppLocalizations.of(context)!.commonImageUnavailable
                  : AppLocalizations.of(context)!.commonAddPhotos,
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
    final parsedBudget = _parseBudgetInput(_budgetController.text.trim());
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';

    return AiRegenerationWidget(
      images: _selectedImages,
      context: 'post_a_job',
      locale: locale,
      postingType: 'post_a_job',
      getPreviousContext: () => {
        'title': _titleController.text.trim(),
        'description': _detailedDescriptionController.text.trim(),
        'price': parsedBudget,
        'currency': userCurrency,
        'location': _locationController.text.trim(),
        'payment_type': _paymentTypeUi,
        'job_type': _jobTypeUi,
        'workers_needed': int.tryParse(_workersController.text.trim()) ?? _workersNeeded,
        'skills': [
          ..._selectedSuggestedSkills,
          ..._customSkills.where((s) => !_deselectedCustomSkills.contains(s)),
        ],
        'category_id': _selectedCategoryId,
        'category_name': _selectedCategoryName,
      },
      onRegenerated: (result) {
        setState(() {
          _titleController.text = result.title;
          _detailedDescriptionController.text = result.description;
          // Price / budget
          if (result.price != null && result.price! > 0) {
            final aiCurrency = result.currency ?? userCurrency;
            final converted = context.read<CurrencyBloc>().state.convert(
              result.price!,
              from: aiCurrency,
              to: userCurrency,
            );
            _budgetController.text = _formatBudgetForInput(converted);
          }
          // Payment type
          const validPaymentTypes = {
            'fixed', 'hourly', 'daily', 'weekly',
            'monthly', 'piecework', 'negotiable',
          };
          if (result.paymentType != null &&
              validPaymentTypes.contains(result.paymentType)) {
            _paymentTypeUi = result.paymentType!;
            if (_paymentTypeUi == 'negotiable') _budgetController.clear();
          }
          // Job type
          const validJobTypes = {
            'emergency', 'one_time', 'short_term', 'long_term', 'hashar',
          };
          if (result.jobType != null &&
              validJobTypes.contains(result.jobType)) {
            _jobTypeUi = result.jobType!;
          }
          // Workers needed
          if (result.workersNeeded != null && result.workersNeeded! > 0) {
            _workersNeeded = result.workersNeeded!;
            _workersController.text = result.workersNeeded.toString();
          }
          // Skills — add to custom skills set
          if (result.skills != null) {
            for (final skill in result.skills!) {
              if (skill.isNotEmpty) _customSkills.add(skill);
            }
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
        if ((value ?? '').trim().isEmpty) {
          return AppLocalizations.of(context)!.jobsErrorEnterTitle;
        }
        return null;
      },
    );
  }

  Widget _buildDescriptionInput() {
    return TextFormField(
      controller: _detailedDescriptionController,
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
        if ((value ?? '').trim().isEmpty) {
          return AppLocalizations.of(context)!.jobsErrorEnterDescription;
        }
        return null;
      },
    );
  }

  Widget _buildLocationPickerMap(BuildContext context) {
    if (!_isMapReady) {
      return _buildMapDeferredPlaceholder(context);
    }

    final selected = _selectedLatitude != null && _selectedLongitude != null
        ? LatLng(_selectedLatitude!, _selectedLongitude!)
        : null;
    final currentLocation = _locationService().currentLocation;
    final currentPoint = currentLocation != null
        ? LatLng(currentLocation.latitude, currentLocation.longitude)
        : null;
    final useYandex =
      _pickerMapMode == PostPickerMapMode.scheme &&
      _selectedMapRegion() == MapRegion.postSoviet;
    final gesturesEnabled = !_isMapLocationLocked;

    return Center(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: 187,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              useYandex
                  ? yandex.YandexMap(
                      key: const ValueKey('post-job-yandex-map'),
                      mapType: _yandexMapTypeForPicker(_pickerMapMode),
                      logoAlignment: const yandex.MapAlignment(
                        horizontal: yandex.HorizontalAlignment.left,
                        vertical: yandex.VerticalAlignment.bottom,
                      ),
                      onMapCreated: (controller) async {
                        _yandexMapController = controller;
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
                        if (!mounted) return;
                        _scheduleCenterSelectionCommit();
                      },
                      mapObjects: [
                        if (currentPoint != null)
                          yandex.CircleMapObject(
                            mapId: const yandex.MapObjectId(
                              'current_user_location_circle',
                            ),
                            circle: yandex.Circle(
                              center: yandex.Point(
                                latitude: currentPoint.latitude,
                                longitude: currentPoint.longitude,
                              ),
                              radius: 10,
                            ),
                            fillColor: const Color(0x331A9EFF),
                            strokeColor: const Color(0xFF1A9EFF),
                            strokeWidth: 2,
                          ),
                        if (currentPoint != null)
                          yandex.PlacemarkMapObject(
                            mapId: const yandex.MapObjectId(
                              'current_user_location',
                            ),
                            point: yandex.Point(
                              latitude: currentPoint.latitude,
                              longitude: currentPoint.longitude,
                            ),
                            opacity: 0.9,
                            icon: _yandexUserLocationBytes != null
                                ? yandex.PlacemarkIcon.single(
                                    yandex.PlacemarkIconStyle(
                                      image: yandex.BitmapDescriptor.fromBytes(
                                        _yandexUserLocationBytes!,
                                      ),
                                      scale: 0.82 /
                                          WidgetsBinding
                                              .instance
                                              .platformDispatcher
                                              .views
                                              .first
                                              .devicePixelRatio,
                                      anchor: const Offset(0.5, 0.5),
                                    ),
                                  )
                                : null,
                          ),
                      ],
                      onMapTap: (point) async {
                        if (!gesturesEnabled) {
                          return;
                        }
                        await _handleMapTap(
                          LatLng(point.latitude, point.longitude),
                        );
                      },
                      onCameraPositionChanged: (cameraPosition, _, isFinished) {
                        if (!gesturesEnabled) {
                          return;
                        }
                        _handleMapCameraMove(
                          center: LatLng(
                            cameraPosition.target.latitude,
                            cameraPosition.target.longitude,
                          ),
                          zoom: cameraPosition.zoom,
                          isFinished: isFinished,
                        );
                      },
                      zoomGesturesEnabled: gesturesEnabled,
                      scrollGesturesEnabled: gesturesEnabled,
                      rotateGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                      gestureRecognizers: {
                        Factory<OneSequenceGestureRecognizer>(
                          () => EagerGestureRecognizer(),
                        ),
                      },
                    )
                  : GoogleMap(
                      key: const ValueKey('post-job-google-map'),
                      initialCameraPosition: CameraPosition(
                        target: selected ?? _mapCenter,
                        zoom: _mapZoom,
                      ),
                      mapType: _googleMapTypeForPicker(_pickerMapMode),
                      myLocationButtonEnabled: false,
                      myLocationEnabled: _hasLocationPermission,
                      mapToolbarEnabled: false,
                      zoomGesturesEnabled: gesturesEnabled,
                      scrollGesturesEnabled: gesturesEnabled,
                      zoomControlsEnabled: false,
                      onMapCreated: (controller) {
                        _googleMapController = controller;
                        _scheduleCenterSelectionCommit();
                      },
                      onCameraMove: (position) {
                        _handleMapCameraMove(
                          center: position.target,
                          zoom: position.zoom,
                        );
                      },
                      onCameraIdle: _scheduleCenterSelectionCommit,
                      onTap: (latLng) async {
                        if (!gesturesEnabled) {
                          return;
                        }
                        await _handleMapTap(latLng);
                      },
                      gestureRecognizers: {
                        Factory<OneSequenceGestureRecognizer>(
                          () => EagerGestureRecognizer(),
                        ),
                      },
                    ),
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -16),
                      child: _buildSelectionPin(),
                    ),
                  ),
                ),
              ),
              if (_selectedLatitude == null || _selectedLongitude == null)
                Positioned(
                  left: 8,
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5FA).withValues(alpha: 0.93),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      AppLocalizations.of(context)!.commonMapSelectHint,
                      textAlign: TextAlign.center,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF60778F),
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: 10,
                bottom: 10,
                child: Material(
                  color: const Color(0xFFF1F5FA),
                  borderRadius: BorderRadius.circular(20),
                  elevation: 1,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _moveToMyLocation,
                    child: const SizedBox(
                      width: 43,
                      height: 43,
                      child: Icon(
                        Icons.my_location_rounded,
                        size: 22,
                        color: Color(0xFF2E6DA4),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 10,
                top: 10,
                child: Material(
                  color: const Color(0xFFF1F5FA),
                  borderRadius: BorderRadius.circular(20),
                  elevation: 1,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _isMapLocationLocked
                        ? () {
                            setState(() {
                              _isMapLocationLocked = false;
                            });
                          }
                        : _openFullscreenMapPicker,
                    child: SizedBox(
                      width: 43,
                      height: 43,
                      child: Icon(
                        _isMapLocationLocked
                            ? Icons.lock_rounded
                            : Icons.open_in_full_rounded,
                        size: 22,
                        color: const Color(0xFF2E6DA4),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMapDeferredPlaceholder(BuildContext context) {
    return Center(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: 187,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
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
                    AppLocalizations.of(context)!.commonMapLoading,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF60778F),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionPin() {
    return Image.asset(
      'assets/pins/jobs_pin.png',
      width: 42,
      height: 58,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.location_on_rounded,
        size: 46,
        color: Color(0xFF469BEB),
      ),
    );
  }

  void _handleMapCameraMove({
    required LatLng center,
    required double zoom,
    bool isFinished = false,
  }) {
    if (_isMapLocationLocked) {
      return;
    }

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

    setState(() {
      _mapCenter = latLng;
    });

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
      if (!mounted) return;
      _mapZoom = _selectionMaxZoom;
    }

    if (!mounted) return;
    await _resolveLocationName();
  }

  Future<void> _animateToZoom(LatLng center, double zoom) async {
    final useYandex =
        _pickerMapMode == PostPickerMapMode.scheme &&
        _selectedMapRegion() == MapRegion.postSoviet;

    if (useYandex) {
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
    ).catchError((_) {});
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
    await _syncLocationPermissionState();

    if (current == null) {
      if (!mounted) return;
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
      selectionPinAssetPath: 'assets/pins/jobs_pin.png',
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
      await _resolveLocationName();
    }
  }

  MapType _googleMapTypeForPicker(PostPickerMapMode mode) {
    if (getIt<AppSettingsService>().alwaysSchematicMap) return MapType.normal;
    switch (mode) {
      case PostPickerMapMode.scheme:
        return MapType.normal;
      case PostPickerMapMode.hybrid:
        return MapType.hybrid;
      case PostPickerMapMode.satellite:
        return MapType.satellite;
    }
  }

  yandex.MapType _yandexMapTypeForPicker(PostPickerMapMode mode) {
    if (getIt<AppSettingsService>().alwaysSchematicMap) return yandex.MapType.vector;
    switch (mode) {
      case PostPickerMapMode.scheme:
        return yandex.MapType.vector;
      case PostPickerMapMode.hybrid:
        return yandex.MapType.hybrid;
      case PostPickerMapMode.satellite:
        return yandex.MapType.satellite;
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

  Widget _buildLocationCaption() {
    if (_isResolvingLocation) {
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

    if (_locationController.text.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Row(
      children: [
        const Icon(Icons.location_on, size: 14, color: Color(0xFF9E9E9E)),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            _locationController.text.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AdaptiveFonts.soraLike(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF7A8EA4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWorkersNeededRow() {
    return _buildInputShell(
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.jobsWorkersNeeded,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                Expanded(
                  child: TextFormField(
                    key: _workersKey,
                    controller: _workersController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, _NoLeadingZeroFormatter()],
                    textAlign: TextAlign.center,
                    style: AdaptiveFonts.soraLike(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E3552),
                    ),
                    decoration: InputDecoration(
                      hintText: '1',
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
                      final parsed = int.tryParse(value?.trim() ?? '');
                      if (parsed == null || parsed <= 0) {
                        return AppLocalizations.of(context)!.commonInvalid;
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                _buildWorkerCounterButton(
                  icon: Icons.remove,
                  onTap: () {
                    final current = int.tryParse(_workersController.text.trim()) ?? 1;
                    if (current > 1) {
                      _workersController.text = (current - 1).toString();
                    }
                  },
                ),
                const SizedBox(width: 6),
                _buildWorkerCounterButton(
                  icon: Icons.add,
                  onTap: () {
                    final current = int.tryParse(_workersController.text.trim()) ?? 0;
                    if (current < 9999) {
                      _workersController.text = (current + 1).toString();
                    }
                  },
                ),
              ],
                ),
                if (_workersKey.currentState?.errorText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _workersKey.currentState!.errorText!,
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
    );
  }

  Widget _buildWorkerCounterButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return _HoldRepeatButton(
      icon: icon,
      onAction: onTap,
    );
  }

  Widget _buildPriceRow() {
    if (_isNegotiable) {
      return const SizedBox.shrink();
    }
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';
    return _buildInputShell(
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
                        key: _budgetKey,
                        controller: _budgetController,
                        enabled: !_isNegotiable,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          _ThousandsBudgetFormatter(),
                        ],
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
                          final parsed = _parseBudgetInput(value);
                          if (parsed == null ||
                              parsed <= 0 ||
                              parsed > _maxBudgetValue) {
                            return AppLocalizations.of(context)!.commonErrorInvalidAmount;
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
                if (_budgetKey.currentState?.errorText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _budgetKey.currentState!.errorText!,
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
    );
  }

  Widget _buildJobTypeRow() {
    return _buildInputShell(
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.jobsJobTypeLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Expanded(
            child: _buildMetaSelectorButton(
              label: _jobTypeLabel(_jobTypeUi),
              onTap: _openJobTypePicker,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentTypeRow() {
    return _buildInputShell(
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.jobsPaymentTypeLabel,
              style: AdaptiveFonts.soraLike(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E3552),
              ),
            ),
          ),
          Expanded(
            child: _buildMetaSelectorButton(
              label: _paymentTypeLabel(_paymentTypeUi),
              onTap: _openPaymentTypePicker,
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

  Future<void> _openPaymentTypePicker() async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await _showMetaPickerSheet(
      title: l10n.jobsPaymentTypePickerTitle,
      selectedValue: _paymentTypeUi,
      options: [
        _MetaOption('fixed', l10n.jobsPaymentFixed),
        _MetaOption('hourly', l10n.jobsPaymentHourly),
        _MetaOption('daily', l10n.jobsPaymentDaily),
        _MetaOption('weekly', l10n.jobsPaymentWeekly),
        _MetaOption('monthly', l10n.jobsPaymentMonthly),
        _MetaOption('piecework', l10n.jobsPaymentPiecework),
        _MetaOption('negotiable', _paymentTypeLabel('negotiable')),
      ],
    );

    if (!mounted || selected == null || selected == _paymentTypeUi) {
      return;
    }

    setState(() {
      _paymentTypeUi = selected;
      if (selected == 'negotiable') {
        _budgetController.clear();
      }
    });
  }

  Future<void> _openJobTypePicker() async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await _showMetaPickerSheet(
      title: l10n.jobsJobTypePickerTitle,
      selectedValue: _jobTypeUi,
      options: [
        _MetaOption('emergency', l10n.jobsTypeEmergency),
        _MetaOption('one_time', l10n.jobsTypeOneTime),
        _MetaOption('short_term', l10n.jobsTypeShortTerm),
        _MetaOption('long_term', l10n.jobsTypeLongTerm),
        _MetaOption('hashar', l10n.jobsTypeHashar),
      ],
    );

    if (!mounted || selected == null || selected == _jobTypeUi) {
      return;
    }

    setState(() => _jobTypeUi = selected);
    _lastCategorySuggestKey = '';
    _refreshCategorySuggestions();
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
            border: isSelected ? Border.all(
              color: const Color(0xFF2E6DA4),
              width: 1.5,
            ) : null,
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

  String _paymentTypeLabel(String value) {
    final l10n = AppLocalizations.of(context)!;
    switch (value) {
      case 'hourly':
        return l10n.jobsPaymentHourly;
      case 'daily':
        return l10n.jobsPaymentDaily;
      case 'weekly':
        return l10n.jobsPaymentWeekly;
      case 'monthly':
        return l10n.jobsPaymentMonthly;
      case 'piecework':
        return l10n.jobsPaymentPiecework;
      case 'negotiable':
        return l10n.marketNegotiable;
      case 'fixed':
      default:
        return l10n.jobsPaymentFixed;
    }
  }

  String _jobTypeLabel(String value) {
    final l10n = AppLocalizations.of(context)!;
    switch (value) {
      case 'emergency':
        return l10n.jobsTypeEmergency;
      case 'short_term':
        return l10n.jobsTypeShortTerm;
      case 'long_term':
        return l10n.jobsTypeLongTerm;
      case 'hashar':
        return l10n.jobsTypeHashar;
      case 'one_time':
      default:
        return l10n.jobsTypeOneTime;
    }
  }

  Widget _buildSkillManualInput() {
    final l10n = AppLocalizations.of(context)!;
    return _buildInputShell(
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: _skillsController,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _addCustomSkill(),
              style: AdaptiveFonts.soraLike(fontSize: 14, fontWeight: FontWeight.w400, color: const Color(0xFF1E3552)),
              decoration: InputDecoration(
                hintText: l10n.jobsCustomSkillsHint,
                hintStyle: AdaptiveFonts.soraLike(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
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
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _skillsController,
            builder: (context, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              return GestureDetector(
                onTap: hasText ? _addCustomSkill : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: hasText ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '+',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: hasText ? Colors.white : const Color(0xFF8DAABF),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _addCustomSkill() {
    final text = _skillsController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _customSkills.add(text);
      _skillsController.clear();
    });
  }

  // _buildCustomSkillChip is no longer used — custom chips are rendered inline in _buildSkillsSuggestions

  Widget _buildSkillsSuggestions() {
    if (_isLoadingSkillSuggestions) {
      return const SizedBox(
        height: 24,
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (_autoSkillSuggestions.isEmpty && _customSkills.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        // ── active (selected) first ──────────────────────────────────
        ..._autoSkillSuggestions
            .where((s) => _selectedSuggestedSkills.contains(s))
            .map((skill) => _buildSuggestedChip(skill)),
        ..._customSkills
            .where((s) => !_deselectedCustomSkills.contains(s))
            .map((skill) => _buildCustomChip(skill, selected: true)),
        // ── inactive (unselected) after ──────────────────────────────
        ..._autoSkillSuggestions
            .where((s) => !_selectedSuggestedSkills.contains(s))
            .map((skill) => _buildSuggestedChip(skill)),
        ..._customSkills
            .where((s) => _deselectedCustomSkills.contains(s))
            .map((skill) => _buildCustomChip(skill, selected: false)),
      ],
    );
  }

  Widget _buildSuggestedChip(String skill) {
    final active = _selectedSuggestedSkills.contains(skill);
    return FilterChip(
      showCheckmark: false,
      label: Text(
        skill,
        style: AdaptiveFonts.soraLike(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: active ? Colors.white : const Color(0xFF2E6DA4),
        ),
      ),
      selected: active,
      selectedColor: const Color(0xFF2E6DA4),
      backgroundColor: const Color(0xFFF1F5FA),
      side: BorderSide(
        color: active ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
      ),
      onSelected: (selected) {
        setState(() {
          if (selected) {
            _selectedSuggestedSkills.add(skill);
          } else {
            _selectedSuggestedSkills.remove(skill);
          }
        });
      },
    );
  }

  Widget _buildCustomChip(String skill, {required bool selected}) {
    return FilterChip(
      showCheckmark: false,
      label: Text(
        skill,
        style: AdaptiveFonts.soraLike(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : const Color(0xFF2E6DA4),
        ),
      ),
      selected: selected,
      selectedColor: const Color(0xFF2E6DA4),
      backgroundColor: const Color(0xFFF1F5FA),
      side: BorderSide(
        color: selected ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
      ),
      onSelected: (val) {
        setState(() {
          if (val) {
            _deselectedCustomSkills.remove(skill);
          } else {
            _deselectedCustomSkills.add(skill);
          }
        });
      },
    );
  }

  Widget _buildPublishButton(BuildContext context, {bool isSubmitting = false}) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: isSubmitting ? null : () => _submit(context),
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
                widget.jobId != null
                    ? AppLocalizations.of(context)!.commonSave
                    : AppLocalizations.of(context)!.commonPublish,
                style: AdaptiveFonts.soraLike(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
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
        onTap: () => _navigateBackToJobs(context),
        child: SizedBox(
          width: 44,
          height: 44,
          child: const Icon(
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

  Future<void> _submit(BuildContext context) async {
    final isValid = _formKey.currentState!.validate();
    setState(() {});
    if (!isValid) {
      return;
    }

    if (_locationType == 'static' &&
        (_selectedLatitude == null || _selectedLongitude == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.jobsErrorSelectLocation)),
      );
      return;
    }

    final categoryId = widget.jobId != null
        ? (_selectedCategoryId ?? widget.initialCategoryId)
        : null;

    final budget = _parseBudgetInput(_budgetController.text.trim()) ?? 0;
    final skills = {
      ..._selectedSuggestedSkills,
      ..._customSkills.where((s) => !_deselectedCustomSkills.contains(s)),
    }.toList();

    final detailedDescription = _detailedDescriptionController.text.trim();
    final authState = context.read<AuthBloc>().state;
    final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';

    context.read<JobPostBloc>().add(
      SubmitJobPost(
        jobId: widget.jobId,
        title: _titleController.text.trim(),
        shortDescription: _buildShortDescription(detailedDescription),
        detailedDescription: detailedDescription,
        price: _isNegotiable ? 0.0 : budget.toDouble(),
        currency: userCurrency,
        paymentType: _paymentTypeUi,
        jobType: _jobTypeUi,
        categoryId: categoryId,
        location: _locationController.text.trim(),
        workersNeeded: int.tryParse(_workersController.text.trim()) ?? _workersNeeded,
        skills: skills,
        imagePaths: _selectedImages.map((image) => image.path).toList(),
        latitude: _selectedLatitude,
        longitude: _selectedLongitude,
        locationType: _locationType,
        contactPhoneMode: _contactPhoneMode,
        customPhone: _customPhone,
      ),
    );
  }

  String _buildShortDescription(String detailedDescription) {
    final normalized = detailedDescription
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.length <= 180) {
      return normalized;
    }
    return normalized.substring(0, 180).trimRight();
  }

  String _normalizePaymentType(String raw) {
    final value = raw.trim().toLowerCase();
    switch (value) {
      case 'hourly':
      case 'daily':
      case 'weekly':
      case 'monthly':
      case 'piecework':
      case 'fixed':
      case 'negotiable':
        return value;
      default:
        return 'fixed';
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

  Future<void> _resolveLocationName() async {
    if (_selectedLatitude == null || _selectedLongitude == null) {
      return;
    }

    setState(() {
      _isResolvingLocation = true;
    });

    try {
      final placemarks = await placemarkFromCoordinates(
        _selectedLatitude!,
        _selectedLongitude!,
      );

      if (!mounted) {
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
        _locationController.text = parts.join(', ');
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
    } finally {
      if (mounted) {
        setState(() {
          _isResolvingLocation = false;
        });
      }
    }
  }

  Future<void> _pickImages() async {
    final remainingSlots = _maxImages - _selectedImages.length;
    final result = await pickAndFilterImages(
      context: context,
      picker: _imagePicker,
      remainingSlots: remainingSlots,
      totalLimit: _maxImages,
      imageQuality: 80,
      maxDimension: 800,
      alreadySelected: _selectedImages,
      initialCaption: _photoCaptionController.text,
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
      final parsedBudget = _parseBudgetInput(_budgetController.text.trim());
      final authState = context.read<AuthBloc>().state;
      final userCurrency = authState is AuthAuthenticated ? authState.user.currency : 'UZS';
      final userFields = <String, dynamic>{
        'title': _titleController.text.trim(),
        'description': _detailedDescriptionController.text.trim(),
        'price': parsedBudget,
        'currency': userCurrency,
        'location': _locationController.text.trim(),
        'payment_type': _paymentTypeUi,
        'job_type': _jobTypeUi,
        'skills': [
          ..._selectedSuggestedSkills,
          ..._customSkills.where((s) => !_deselectedCustomSkills.contains(s)),
        ],
        'category_id': _selectedCategoryId,
        'category_name': _selectedCategoryName,
      };
      final result = await aiService.analyze(
        _selectedImages,
        'post_a_job',
        locale: locale,
        postingType: 'post_a_job',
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
        if (_detailedDescriptionController.text.trim().isEmpty &&
            result.description.isNotEmpty) {
          _detailedDescriptionController.text = result.description;
          filledFields.add('description');
        }
        if (_budgetController.text.trim().isEmpty &&
            result.price != null &&
            result.price! > 0) {
          final aiCurrency = result.currency ?? userCurrency;
          final convertedAiBudget = context.read<CurrencyBloc>().state.convert(
            result.price!,
            from: aiCurrency,
            to: userCurrency,
          );
          _budgetController.text = _formatBudgetForInput(convertedAiBudget);
          filledFields.add('budget');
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
      debugPrint('?? AI analysis error in job form: $e');
    } finally {
      if (mounted) {
        setState(() => _isAnalyzingImages = false);
      }
    }
  }

  void _refreshSkillSuggestions() {
    _skillsDebounce?.cancel();
    _skillsDebounce = Timer(_skillsSuggestDebounce, () {
      _queueSkillSuggestionsFetch();
    });
  }

  void _refreshCategorySuggestions() {
    _categorySuggestDebounce?.cancel();
    _categorySuggestDebounce = Timer(_categorySuggestDebounceDuration, () {
      _queueCategorySuggestionsFetch();
    });
  }

  void _refreshContentSuggestions() {
    _refreshCategorySuggestions();
    _refreshSkillSuggestions();
  }

  void _queueCategorySuggestionsFetch() {
    if (_isCategorySuggestInFlight) {
      _categorySuggestQueued = true;
      return;
    }
    _fetchCategorySuggestionsFromBackend();
  }

  void _queueSkillSuggestionsFetch() {
    if (_isSkillSuggestInFlight) {
      _skillsSuggestQueued = true;
      return;
    }
    _fetchSkillSuggestionsFromBackend();
  }

  String _suggestionRequestKey(String title, String detailedDescription) {
    final normalizedTitle = title.trim().toLowerCase();
    final normalizedDescription = detailedDescription.trim().toLowerCase();
    return '$normalizedTitle|$normalizedDescription';
  }

  bool _hasEnoughSuggestionInput(String title, String detailedDescription) {
    final combined = '${title.trim()} ${detailedDescription.trim()}'.trim();
    if (combined.length < _suggestMinChars) {
      return false;
    }

    final words = combined
        .split(RegExp(r'\s+'))
        .where((item) => item.trim().length >= 2)
        .length;
    return words >= 2;
  }

  Future<void> _fetchCategorySuggestionsFromBackend() async {
    final title = _titleController.text.trim();
    final detailedDescription = _detailedDescriptionController.text.trim();
    final requestKey = _suggestionRequestKey(title, detailedDescription);
    final hasInput = _hasEnoughSuggestionInput(title, detailedDescription);

    if (!hasInput) {
      if (!mounted) {
        return;
      }

      _lastCategorySuggestKey = '';

      return;
    }

    if (requestKey == _lastCategorySuggestKey) {
      return;
    }

    _isCategorySuggestInFlight = true;
    _lastCategorySuggestKey = requestKey;

    final requestRevision = ++_categorySuggestRevision;
    if (mounted) {
      setState(() {});
    }

    try {
      final result = await getIt<SuggestJobCategoriesUseCase>()(
        SuggestJobCategoriesParams(
          title: title,
          detailedDescription: detailedDescription,
          jobType: _jobTypeUi,
          maxCount: 3,
        ),
      );

      if (!mounted || requestRevision != _categorySuggestRevision) {
        return;
      }

      if (result.isLeft()) {
        return;
      }

      final suggestions = result.getOrElse(() => const []);

      setState(() {
        final hasSelectedCategory =
            _selectedCategoryId != null && _selectedCategoryId!.isNotEmpty;
        if (!hasSelectedCategory &&
            widget.initialCategoryId == null &&
            suggestions.isNotEmpty) {
          _selectedCategoryId = suggestions.first.categoryId;
          _selectedCategoryName = suggestions.first.name;
        } else if ((_selectedCategoryName ?? '').trim().isEmpty &&
            hasSelectedCategory) {
          JobCategorySuggestion? matched;
          for (final item in suggestions) {
            if (item.categoryId == _selectedCategoryId) {
              matched = item;
              break;
            }
          }
          if (matched != null) {
            _selectedCategoryName = matched.name;
          }
        }
      });
    } catch (_) {
      if (!mounted || requestRevision != _categorySuggestRevision) {
        return;
      }
    } finally {
      _isCategorySuggestInFlight = false;
      if (_categorySuggestQueued) {
        _categorySuggestQueued = false;
        _queueCategorySuggestionsFetch();
      }
    }
  }

  Future<void> _fetchSkillSuggestionsFromBackend() async {
    final title = _titleController.text.trim();
    final detailedDescription = _detailedDescriptionController.text.trim();
    final requestKey = _suggestionRequestKey(title, detailedDescription);

    final hasInput = _hasEnoughSuggestionInput(title, detailedDescription);
    if (!hasInput) {
      if (!mounted) {
        return;
      }

      _lastSkillsSuggestKey = '';

      setState(() {
        _autoSkillSuggestions = const [];
        _selectedSuggestedSkills.clear();
        _isLoadingSkillSuggestions = false;
      });
      return;
    }

    if (requestKey == _lastSkillsSuggestKey) {
      return;
    }

    _isSkillSuggestInFlight = true;
    _lastSkillsSuggestKey = requestKey;

    final requestRevision = ++_skillsRequestRevision;
    if (mounted) {
      setState(() {
        _isLoadingSkillSuggestions = true;
      });
    }

    try {
      final shortDescription = _buildShortDescription(detailedDescription);
      final result = await getIt<SuggestJobSkillsUseCase>()(
        SuggestJobSkillsParams(
          title: title,
          shortDescription: shortDescription,
          detailedDescription: detailedDescription,
        ),
      );

      if (!mounted || requestRevision != _skillsRequestRevision) {
        return;
      }

      result.fold(
        (_) => setState(() => _isLoadingSkillSuggestions = false),
        (skills) => setState(() {
          _autoSkillSuggestions = skills;
          _selectedSuggestedSkills.removeWhere(
            (skill) => !_autoSkillSuggestions.contains(skill),
          );
          _isLoadingSkillSuggestions = false;
        }),
      );
    } catch (_) {
      if (!mounted || requestRevision != _skillsRequestRevision) {
        return;
      }
      setState(() => _isLoadingSkillSuggestions = false);
    } finally {
      _isSkillSuggestInFlight = false;
      if (_skillsSuggestQueued) {
        _skillsSuggestQueued = false;
        _queueSkillSuggestionsFetch();
      }
    }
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

class _MetaOption {
  final String value;
  final String label;

  const _MetaOption(this.value, this.label);
}

class _HoldRepeatButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onAction;

  const _HoldRepeatButton({required this.icon, required this.onAction});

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
        child: Icon(widget.icon, size: 18, color: const Color(0xFF2E6DA4)),
      ),
    );
  }
}
