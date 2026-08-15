import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:locallink/shared/utils/adaptive_fonts.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart' as yandex;

import '../../../../l10n/app_localizations.dart';
import '../../../../app/di/injection.dart';
import '../../../../app/settings/app_settings_service.dart';

import '../../../map/data/services/location_service.dart';
import '../../../map/domain/entities/location.dart';

typedef MarketMapCameraMoveCallback =
    void Function({required LatLng center, required double zoom, bool isFinished});
typedef MarketMapTapCallback = Future<void> Function(LatLng latLng);
typedef MarketYandexMapCreatedCallback =
    Future<void> Function(yandex.YandexMapController controller);

class PostListingMapSection extends StatelessWidget {
  final String selectionPinAssetPath;
  final bool isInteractiveMapEnabled;
  final bool isMapReady;
  final double? selectedLatitude;
  final double? selectedLongitude;
  final LatLng mapCenter;
  final double mapZoom;
  final MapRegion selectedRegion;
  final Location? currentLocation;
  final Uint8List? yandexUserLocationBytes;
  final double yandexUserLocationPixelRatio;
  final VoidCallback onEnableInteractiveMap;
  final bool isMapLocked;
  final VoidCallback? onUnlockMap;
  final MarketYandexMapCreatedCallback onYandexMapCreated;
  final ValueChanged<GoogleMapController> onGoogleMapCreated;
  final MarketMapTapCallback onMapTap;
  final MarketMapCameraMoveCallback onMapCameraMove;
  final VoidCallback onMapCameraIdle;
  final VoidCallback onMoveToMyLocation;
  final Future<void> Function()? onOpenFullscreenPicker;
  final double? eventRadiusKm;

  const PostListingMapSection({
    super.key,
    required this.selectionPinAssetPath,
    required this.isInteractiveMapEnabled,
    required this.isMapReady,
    required this.selectedLatitude,
    required this.selectedLongitude,
    required this.mapCenter,
    required this.mapZoom,
    required this.selectedRegion,
    required this.currentLocation,
    required this.yandexUserLocationBytes,
    this.yandexUserLocationPixelRatio = 1.0,
    required this.onEnableInteractiveMap,
    this.isMapLocked = false,
    this.onUnlockMap,
    required this.onYandexMapCreated,
    required this.onGoogleMapCreated,
    required this.onMapTap,
    required this.onMapCameraMove,
    required this.onMapCameraIdle,
    required this.onMoveToMyLocation,
    this.onOpenFullscreenPicker,
    this.eventRadiusKm,
  });

  @override
  Widget build(BuildContext context) {
    if (!isInteractiveMapEnabled) {
      return _buildMapActivator(context);
    }

    if (!isMapReady) {
      return _buildMapDeferredPlaceholder(context);
    }

    final selected = selectedLatitude != null && selectedLongitude != null
        ? LatLng(selectedLatitude!, selectedLongitude!)
        : null;

    final currentPoint = currentLocation != null
        ? LatLng(currentLocation!.latitude, currentLocation!.longitude)
        : null;

    // Keep posting map experience consistent: start on Google hybrid.
    final useYandex = false;
    final gesturesEnabled = !isMapLocked;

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
                      key: const ValueKey('post-market-yandex-map'),
                      logoAlignment: const yandex.MapAlignment(
                        horizontal: yandex.HorizontalAlignment.left,
                        vertical: yandex.VerticalAlignment.bottom,
                      ),
                      onMapCreated: onYandexMapCreated,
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
                            icon: yandexUserLocationBytes != null
                                ? yandex.PlacemarkIcon.single(
                                    yandex.PlacemarkIconStyle(
                                      image: yandex.BitmapDescriptor.fromBytes(
                                        yandexUserLocationBytes!,
                                      ),
                                      scale: 0.82 / yandexUserLocationPixelRatio,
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
                        await onMapTap(LatLng(point.latitude, point.longitude));
                      },
                      onCameraPositionChanged: (cameraPosition, _, isFinished) {
                        if (!gesturesEnabled) {
                          return;
                        }
                        onMapCameraMove(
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
                  : FutureBuilder<LocationPermission>(
                      future: Geolocator.checkPermission(),
                      builder: (context, snapshot) {
                        final permission = snapshot.data;
                        final hasLocationPermission =
                            permission == LocationPermission.whileInUse ||
                            permission == LocationPermission.always;

                        final radiusCircles = <Circle>{};
                        if (eventRadiusKm != null && selected != null) {
                          radiusCircles.add(Circle(
                            circleId: const CircleId('event_notification_radius'),
                            center: selected,
                            radius: eventRadiusKm! * 1000,
                            fillColor: const Color(0x2D3A7BD5),
                            strokeColor: const Color(0xFF3A7BD5),
                            strokeWidth: 2,
                          ));
                        }

                        return GoogleMap(
                          key: const ValueKey('post-market-google-map'),
                          initialCameraPosition: CameraPosition(
                            target: selected ?? mapCenter,
                            zoom: mapZoom,
                          ),
                          mapType: getIt<AppSettingsService>().alwaysSchematicMap
                              ? MapType.normal
                              : MapType.hybrid,
                          myLocationButtonEnabled: false,
                          myLocationEnabled: hasLocationPermission,
                          mapToolbarEnabled: false,
                          zoomGesturesEnabled: gesturesEnabled,
                          scrollGesturesEnabled: gesturesEnabled,
                          zoomControlsEnabled: false,
                          circles: radiusCircles,
                          onMapCreated: onGoogleMapCreated,
                          onCameraMove: (position) {
                            onMapCameraMove(
                              center: position.target,
                              zoom: position.zoom,
                            );
                          },
                          onCameraIdle: onMapCameraIdle,
                          onTap: gesturesEnabled ? onMapTap : (_) async {},
                          gestureRecognizers: {
                            Factory<OneSequenceGestureRecognizer>(
                              () => EagerGestureRecognizer(),
                            ),
                          },
                        );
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
              if (selectedLatitude == null || selectedLongitude == null)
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
                        color: const Color(0xFF5F6F83),
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: 10,
                bottom: 10,
                child: Material(
                  color: const Color(0xFFF1F5FA),
                  borderRadius: BorderRadius.circular(22),
                  elevation: 2,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: gesturesEnabled ? onMoveToMyLocation : null,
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
              if (onOpenFullscreenPicker != null)
                Positioned(
                  right: 10,
                  top: 10,
                  child: Material(
                    color: const Color(0xFFF1F5FA),
                    borderRadius: BorderRadius.circular(22),
                    elevation: 2,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: isMapLocked
                          ? onUnlockMap
                          : () => onOpenFullscreenPicker!.call(),
                      child: SizedBox(
                        width: 43,
                        height: 43,
                        child: Icon(
                          isMapLocked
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

  Widget _buildMapActivator(BuildContext context) {
    return Center(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: 187,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            color: const Color(0xFFEFF3F7),
            child: InkWell(
              onTap: onEnableInteractiveMap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.map_outlined,
                      size: 30,
                      color: Color(0xFF3473B1),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context)!.mapTapToOpenMap,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF3473B1),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppLocalizations.of(context)!.mapLoadMapHint,
                      textAlign: TextAlign.center,
                      style: AdaptiveFonts.soraLike(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF5F6F83),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
      ),
    );
  }

  Widget _buildSelectionPin() {
    return Image.asset(
      selectionPinAssetPath,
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
}

