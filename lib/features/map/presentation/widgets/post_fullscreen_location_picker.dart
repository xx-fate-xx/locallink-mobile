import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../app/di/injection.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../app/settings/app_settings_service.dart';
import '../../data/services/location_service.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/map_marker.dart';
import '../../domain/entities/search_result.dart';
import '../../domain/repositories/map_repository.dart';
import '../../domain/usecases/get_map_markers_usecase.dart';
import '../../domain/services/geocoder_service.dart';
import '../bloc/map_markers_bloc.dart';
import '../bloc/map_markers_event.dart';
import '../bloc/map_markers_state.dart';
import '../theme/map_overlay_tokens.dart';

class PostFullscreenLocationPickerResult {
  final LatLng target;
  final double zoom;
  final PostPickerMapMode mapMode;
  final String? resolvedAddress;
  final double? eventRadiusKm;

  const PostFullscreenLocationPickerResult({
    required this.target,
    required this.zoom,
    required this.mapMode,
    this.resolvedAddress,
    this.eventRadiusKm,
  });
}

enum PostPickerMapMode { scheme, hybrid, satellite }

class PostFullscreenLocationPicker extends StatefulWidget {
  final String selectionPinAssetPath;
  final LatLng initialCenter;
  final double initialZoom;
  final PostPickerMapMode initialMapMode;
  final MapRegion selectedRegion;
  final Location? currentLocation;
  final Future<Location?> Function() requestCurrentLocation;
  final double? eventRadiusKm;

  const PostFullscreenLocationPicker({
    super.key,
    required this.selectionPinAssetPath,
    required this.initialCenter,
    required this.initialZoom,
    this.initialMapMode = PostPickerMapMode.hybrid,
    required this.selectedRegion,
    required this.currentLocation,
    required this.requestCurrentLocation,
    this.eventRadiusKm,
  });

  @override
  State<PostFullscreenLocationPicker> createState() =>
      _PostFullscreenLocationPickerState();
}

class _PostFullscreenLocationPickerState
    extends State<PostFullscreenLocationPicker> {
  static const double _maxZoom = 20;
  static const double _defaultZoomOnSearch = 19.0;
  static const Duration _searchDebounceDelay = Duration(milliseconds: 500);
  static const Duration _idleRecognitionDelay = Duration(seconds: 2);

  GoogleMapController? _googleMapController;
  yandex.YandexMapController? _yandexMapController;
  late final MapMarkersBloc _mapMarkersBloc;

  final TextEditingController _searchController = TextEditingController();

  late LatLng _center;
  late double _zoom;
  late PostPickerMapMode _mapMode;

  Timer? _searchDebounce;
  Timer? _idleRecognitionDebounce;
  String? _resolvedAddress;
  String? _lastResolvedAddressKey;
  bool _isResolvingAddress = false;
  bool _showSearchResults = false;
  bool _showClearSearch = false;
  bool _isSearching = false;
  bool _isMovingToMyLocation = false;
  bool _hasLocationPermission = false;
  double? _eventRadiusKm;
  late LatLng _circleCenter;

  @override
  void initState() {
    super.initState();
    _mapMarkersBloc = MapMarkersBloc(
      getMapMarkersUseCase: getIt<GetMapMarkersUseCase>(),
      mapRepository: getIt<MapRepository>(),
      geocoderService: getIt<GeocoderService>(),
    );
    _center = widget.initialCenter;
    _zoom = widget.initialZoom;
    _mapMode = getIt<AppSettingsService>().alwaysSchematicMap
        ? PostPickerMapMode.scheme
        : widget.initialMapMode;
    _eventRadiusKm = widget.eventRadiusKm;
    _circleCenter = widget.initialCenter;
    unawaited(_syncLocationPermissionState());
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _idleRecognitionDebounce?.cancel();
    _searchController.dispose();
    _mapMarkersBloc.close();
    _googleMapController = null;
    _yandexMapController = null;
    super.dispose();
  }

  bool get _useYandex {
    if (_mapMode != PostPickerMapMode.scheme) {
      return false;
    }
    return widget.selectedRegion == MapRegion.postSoviet;
  }

  Future<void> _onSearchSubmitted(
    String raw, {
    bool includeAiSuggestions = true,
  }) async {
    final query = raw.trim();
    if (query.isEmpty) {
      return;
    }
    _searchDebounce?.cancel();
    setState(() {
      _showSearchResults = true;
    });
    _requestSearch(query, includeAiSuggestions: includeAiSuggestions);
  }

  void _onSearchTextChanged() {
    final text = _searchController.text;
    setState(() {
      _showClearSearch = text.isNotEmpty;
      if (text.isEmpty) {
        _showSearchResults = false;
      }
    });

    _searchDebounce?.cancel();
    final normalized = text.trim();
    if (normalized.isEmpty) {
      _mapMarkersBloc.add(const MapMarkersSearchCleared());
      return;
    }

    _searchDebounce = Timer(_searchDebounceDelay, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _showSearchResults = true;
      });
      _requestSearch(normalized);
    });
  }

  void _requestSearch(String query, {bool includeAiSuggestions = true}) {
    _mapMarkersBloc.add(
      MapMarkersSearchRequested(
        query,
        productsAndServicesOnly: false,
        includeGeocoderPlaces: true,
        includeMarkerMatches: true,
        includeAiSuggestions: includeAiSuggestions,
        preferredLocation: widget.currentLocation,
      ),
    );
  }

  void _onClearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _showSearchResults = false;
    });
    _mapMarkersBloc.add(const MapMarkersSearchCleared());
  }

  Future<void> _onSearchResultTap(SearchResult result) async {
    setState(() {
      _showSearchResults = false;
      _searchController.clear();
    });
    FocusScope.of(context).unfocus();

    if (result.resolveKey != null) {
      // Suggest-результат: BLoC разрешает координаты и эмитит resolvedPlaceLocation.
      // BlocListener выше переместит камеру и обновит _center/_zoom.
      _mapMarkersBloc.add(SearchPlaceSelected(result));
    } else {
      // Координаты уже известны (маркеры приложения или legacy)
      final target = LatLng(
        result.location.latitude,
        result.location.longitude,
      );
      await _moveCamera(target: target, zoom: _defaultZoomOnSearch);
      if (!mounted) return;
      setState(() {
        _center = target;
        _zoom = _defaultZoomOnSearch;
      });
      _scheduleIdleLocationRecognition();
    }
  }

  Future<void> _moveToMyLocation() async {
    if (_isMovingToMyLocation) {
      return;
    }

    setState(() {
      _isMovingToMyLocation = true;
    });

    try {
      final current = await widget.requestCurrentLocation();
      await _syncLocationPermissionState();
      if (current == null || !mounted) {
        return;
      }

      final target = LatLng(current.latitude, current.longitude);
      final targetZoom = _zoom < 17.0 ? 18.8 : _zoom;

      await _moveCamera(target: target, zoom: targetZoom);

      if (!mounted) {
        return;
      }

      setState(() {
        _center = target;
        _zoom = targetZoom;
      });
      _scheduleIdleLocationRecognition();
    } finally {
      if (mounted) {
        setState(() {
          _isMovingToMyLocation = false;
        });
      }
    }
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

  Future<void> _moveCamera({
    required LatLng target,
    required double zoom,
  }) async {
    if (_useYandex) {
      await _safeMoveYandexCamera(
        yandex.CameraUpdate.newCameraPosition(
          yandex.CameraPosition(
            target: yandex.Point(
              latitude: target.latitude,
              longitude: target.longitude,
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
        CameraPosition(target: target, zoom: zoom),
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

  void _confirmSelection() {
    Navigator.of(context).pop(
      PostFullscreenLocationPickerResult(
        target: _center,
        zoom: _zoom,
        mapMode: _mapMode,
        resolvedAddress: _resolvedAddress,
        eventRadiusKm: _eventRadiusKm,
      ),
    );
  }

  void _scheduleIdleLocationRecognition() {
    _idleRecognitionDebounce?.cancel();
    _idleRecognitionDebounce = Timer(_idleRecognitionDelay, () {
      unawaited(_resolveCenterAddress());
    });
  }

  Future<void> _resolveCenterAddress() async {
    if (_isResolvingAddress) {
      return;
    }

    final key =
        '${_center.latitude.toStringAsFixed(5)}:${_center.longitude.toStringAsFixed(5)}';
    if (_lastResolvedAddressKey == key) {
      return;
    }

    setState(() {
      _isResolvingAddress = true;
    });

    try {
      final places = await geocoding.placemarkFromCoordinates(
        _center.latitude,
        _center.longitude,
      );

      if (!mounted) {
        return;
      }

      final address = _formatPlacemark(places.isNotEmpty ? places.first : null);
      setState(() {
        _resolvedAddress = address;
        _lastResolvedAddressKey = key;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _lastResolvedAddressKey = key;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isResolvingAddress = false;
        });
      }
    }
  }

  String? _formatPlacemark(geocoding.Placemark? placemark) {
    if (placemark == null) {
      return null;
    }

    final parts = <String>[
      placemark.street ?? '',
      placemark.subLocality ?? '',
      placemark.locality ?? '',
      placemark.administrativeArea ?? '',
      placemark.country ?? '',
    ].map((v) => v.trim()).where((v) => v.isNotEmpty).toList(growable: false);

    if (parts.isEmpty) {
      return null;
    }

    return parts.take(3).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final currentPoint = widget.currentLocation != null
        ? LatLng(
            widget.currentLocation!.latitude,
            widget.currentLocation!.longitude,
          )
        : null;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return BlocProvider.value(
      value: _mapMarkersBloc,
      child: BlocListener<MapMarkersBloc, MapMarkersState>(
        listener: (context, state) {
          // Камера на разрешённое место из Geocoder (suggest → BLoC → resolvePlace)
          if (state.resolvedPlaceLocation != null) {
            final target = LatLng(
              state.resolvedPlaceLocation!.latitude,
              state.resolvedPlaceLocation!.longitude,
            );
            _mapMarkersBloc.add(const MapMarkersResolvedPlaceConsumed());
            _moveCamera(target: target, zoom: _defaultZoomOnSearch).then((_) {
              if (!mounted) return;
              setState(() {
                _center = target;
                _zoom = _defaultZoomOnSearch;
              });
              _scheduleIdleLocationRecognition();
            });
          }
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(
                child: _useYandex
                    ? _buildYandexMap(currentPoint: currentPoint)
                    : _buildGoogleMap(),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -20),
                      child: _buildSelectionPin(),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                top: topInset + 10,
                child: _buildSearchAndTopActions(),
              ),
              Positioned(
                top: topInset + 72,
                left: 14,
                right: 14,
                child: BlocBuilder<MapMarkersBloc, MapMarkersState>(
                  builder: (context, markersState) {
                    final hasSearchResults =
                        _showSearchResults &&
                        markersState.searchQuery.trim().isNotEmpty;
                    if (!hasSearchResults) {
                      return const SizedBox.shrink();
                    }
                    return _buildSearchResults(markersState);
                  },
                ),
              ),
              Positioned(
                right: 14,
                bottom: 290 + bottomInset,
                child: _buildMyLocationButton(),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 10 + bottomInset,
                child: _buildBottomPanel(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchAndTopActions() {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildStickyBackButton(),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5FA),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD8E2ED), width: 1),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: BlocBuilder<MapMarkersBloc, MapMarkersState>(
              builder: (context, state) {
                final isSearchingState =
                    state.status == MarkersStatus.searching;
                _isSearching = isSearchingState;

                return TextField(
                  controller: _searchController,
                  onChanged: (_) => _onSearchTextChanged(),
                  onSubmitted: _onSearchSubmitted,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1E3552),
                  ),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context)!.mapSearchHintMap,
                    hintStyle: const TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 14,
                      color: Color(0xFF7A8EA4),
                    ),
                    prefixIcon: isSearchingState
                        ? const Padding(
                            padding: EdgeInsets.all(
                              MapOverlayTokens.searchProgressPadding,
                            ),
                            child: SizedBox(
                              width: MapOverlayTokens.searchProgressSize,
                              height: MapOverlayTokens.searchProgressSize,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : const Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: Color(0xFF5F7590),
                          ),
                    suffixIcon: _showClearSearch
                        ? IconButton(
                            onPressed: _onClearSearch,
                            splashRadius: 18,
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Color(0xFF5F7590),
                            ),
                          )
                        : null,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.only(top: 12, bottom: 12),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchResults(MapMarkersState state) {
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 360),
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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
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
            if (state.searchResults.isNotEmpty) ...[
              _buildSectionHeader(
                AppLocalizations.of(context)!.mapSectionMarkersShort,
                state.searchResults.length,
              ),
              ...state.searchResults.map(_buildMarkerResultTile),
            ],
            if (state.searchResults.isNotEmpty && state.searchPlaces.isNotEmpty)
              const Divider(height: 1),
            if (state.searchPlaces.isNotEmpty) ...[
              _buildSectionHeader(
                AppLocalizations.of(context)!.mapSectionPlaces,
                state.searchPlaces.length,
              ),
              ...state.searchPlaces.map(_buildPlaceResultTile),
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
        color: const Color(0xFF2F6EA9),
        size: 22,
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

  Widget _buildBottomPanel() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD8E2ED)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isResolvingAddress || (_resolvedAddress ?? '').isNotEmpty) ...[
            Row(
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 14,
                  color: Color(0xFF5D6F84),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _isResolvingAddress
                        ? AppLocalizations.of(context)!.mapRecognizingLocation
                        : (_resolvedAddress ?? ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: _isResolvingAddress
                          ? const Color(0xFF7E8FA3)
                          : const Color(0xFF4A5C72),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (_eventRadiusKm != null) ...[
            _buildRadiusSlider(),
            const SizedBox(height: 8),
          ],
          _buildConfirmButton(),
          const SizedBox(height: 10),
          _buildMapModeCards(),
        ],
      ),
    );
  }

  Widget _buildRadiusSlider() {
    final l10n = AppLocalizations.of(context)!;
    final radiusVal = _eventRadiusKm!;
    final radiusLabel = radiusVal == radiusVal.roundToDouble()
        ? radiusVal.toInt().toString()
        : radiusVal.toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.mapEventRadiusLabel,
                style: const TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E3552),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF2E6DA4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$radiusLabel ${l10n.mapKmUnit}',
                style: const TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 12,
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
            value: radiusVal,
            min: 1.0,
            max: 5.0,
            divisions: 8,
            onChanged: (value) {
              setState(() {
                _eventRadiusKm = value;
                _circleCenter = _center;
              });
              // Update circle in real-time
              final googleCtrl = _googleMapController;
              if (googleCtrl != null) {
                final targetZoom = 13.5 - (value - 1.0) * 0.5;
                unawaited(
                  googleCtrl.animateCamera(
                    CameraUpdate.newCameraPosition(
                      CameraPosition(target: _center, zoom: targetZoom),
                    ),
                  ),
                );
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMapModeCards() {
    return Row(
      children: [
        Expanded(
          child: _buildMapModeCard(
            mode: PostPickerMapMode.scheme,
            title: AppLocalizations.of(context)!.mapViewModeScheme,
            icon: Icons.map_outlined,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildMapModeCard(
            mode: PostPickerMapMode.hybrid,
            title: AppLocalizations.of(context)!.mapViewModeHybrid,
            icon: Icons.layers_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildMapModeCard(
            mode: PostPickerMapMode.satellite,
            title: AppLocalizations.of(context)!.mapViewModeSatellite,
            icon: Icons.satellite_alt_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildMapModeCard({
    required PostPickerMapMode mode,
    required String title,
    required IconData icon,
  }) {
    final active = _mapMode == mode;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        setState(() {
          _mapMode = mode;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF2E6DA4).withValues(alpha: 0.12)
              : const Color(0xFFF1F5FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? const Color(0xFF2E6DA4) : const Color(0xFFD8E2ED),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? const Color(0xFF2E6DA4) : const Color(0xFF60778F),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? const Color(0xFF2E6DA4)
                      : const Color(0xFF60778F),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyLocationButton() {
    return Material(
      color: const Color(0xFFF1F5FA),
      borderRadius: BorderRadius.circular(24),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: _isMovingToMyLocation ? null : _moveToMyLocation,
        child: SizedBox(
          width: 43,
          height: 43,
          child: Center(
            child: _isMovingToMyLocation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF2E6DA4),
                    ),
                  )
                : const Icon(
                    Icons.my_location_rounded,
                    size: 22,
                    color: Color(0xFF2E6DA4),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmButton() {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _confirmSelection,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          backgroundColor: const Color(0xFF2E6DA4),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          AppLocalizations.of(context)!.mapConfirmLocation,
          style: const TextStyle(
            fontFamily: 'Sora',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionPin() {
    return Image.asset(
      widget.selectionPinAssetPath,
      width: 48,
      height: 66,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.location_on_rounded,
        size: 50,
        color: Color(0xFF469BEB),
      ),
    );
  }

  Widget _buildGoogleMap() {
    final radiusCircles = <Circle>{};
    if (_eventRadiusKm != null) {
      radiusCircles.add(
        Circle(
          circleId: const CircleId('event_notification_radius'),
          center: _circleCenter,
          radius: _eventRadiusKm! * 1000,
          fillColor: const Color(0x2D3A7BD5),
          strokeColor: const Color(0xFF3A7BD5),
          strokeWidth: 2,
        ),
      );
    }

    return GoogleMap(
      key: const ValueKey('post-fullscreen-google-map'),
      initialCameraPosition: CameraPosition(target: _center, zoom: _zoom),
      mapType: _googleMapTypeFor(_mapMode),
      myLocationEnabled: _hasLocationPermission,
      myLocationButtonEnabled: false,
      mapToolbarEnabled: false,
      zoomControlsEnabled: false,
      circles: radiusCircles,
      onMapCreated: (controller) {
        _googleMapController = controller;
        _scheduleIdleLocationRecognition();
      },
      onCameraMove: (position) {
        _center = position.target;
        _zoom = position.zoom;
      },
      onCameraIdle: () {
        if (_eventRadiusKm != null && mounted) {
          setState(() {
            _circleCenter = _center;
          });
        }
        _scheduleIdleLocationRecognition();
      },
      gestureRecognizers: {
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
    );
  }

  Widget _buildYandexMap({required LatLng? currentPoint}) {
    return yandex.YandexMap(
      key: const ValueKey('post-fullscreen-yandex-map'),
      mapType: _yandexMapTypeFor(_mapMode),
      logoAlignment: const yandex.MapAlignment(
        horizontal: yandex.HorizontalAlignment.left,
        vertical: yandex.VerticalAlignment.bottom,
      ),
      onMapCreated: (controller) async {
        _yandexMapController = controller;
        await _safeMoveYandexCamera(
          yandex.CameraUpdate.newCameraPosition(
            yandex.CameraPosition(
              target: yandex.Point(
                latitude: _center.latitude,
                longitude: _center.longitude,
              ),
              zoom: _zoom,
            ),
          ),
        );
        _scheduleIdleLocationRecognition();
      },
      mapObjects: [
        if (currentPoint != null)
          yandex.CircleMapObject(
            mapId: const yandex.MapObjectId('current_user_location_circle'),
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
      ],
      onCameraPositionChanged: (cameraPosition, _, isFinished) {
        _center = LatLng(
          cameraPosition.target.latitude,
          cameraPosition.target.longitude,
        );
        _zoom = cameraPosition.zoom;

        if (isFinished && mounted) {
          _scheduleIdleLocationRecognition();
        }
      },
      zoomGesturesEnabled: true,
      scrollGesturesEnabled: true,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      gestureRecognizers: {
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
    );
  }

  Widget _buildStickyBackButton() {
    return Material(
      color: const Color(0xFFF1F5FA),
      shape: const CircleBorder(),
      clipBehavior: Clip.hardEdge,
      elevation: 2,
      child: InkWell(
        onTap: () => Navigator.of(context).maybePop(),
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

  MapType _googleMapTypeFor(PostPickerMapMode mode) {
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

  yandex.MapType _yandexMapTypeFor(PostPickerMapMode mode) {
    if (getIt<AppSettingsService>().alwaysSchematicMap)
      return yandex.MapType.vector;
    switch (mode) {
      case PostPickerMapMode.scheme:
        return yandex.MapType.vector;
      case PostPickerMapMode.hybrid:
        return yandex.MapType.hybrid;
      case PostPickerMapMode.satellite:
        return yandex.MapType.satellite;
    }
  }
}
